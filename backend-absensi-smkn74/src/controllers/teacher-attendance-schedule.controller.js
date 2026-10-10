const db = require('../config/database');

const ALLOWED_DAYS = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'];

const parsePositiveId = (value) => {
  const id = Number(value);
  return Number.isSafeInteger(id) && id > 0 ? id : null;
};

const parseJamKe = (value) => {
  const match = /^Jam Ke-?([1-8])$/i.exec(String(value ?? '').trim());
  if (match) return Number(match[1]);

  const jamKe = Number(value);
  return Number.isInteger(jamKe) && jamKe >= 1 && jamKe <= 8 ? jamKe : null;
};

const parseTime = (value) => {
  const match = /^([01]\d|2[0-3]):([0-5]\d)$/.exec(String(value ?? '').trim());
  return match ? `${match[1]}:${match[2]}:00` : null;
};

const validateSchedule = (body) => {
  const classId = parsePositiveId(body.class_id ?? body.kelas_id);
  const teacherId = parsePositiveId(body.teacher_id ?? body.guru_id);
  const jamKe = parseJamKe(body.jam_ke);
  const day = String(body.day ?? body.hari ?? '').trim();
  const subjectName = String(body.subject_name ?? body.nama_mapel ?? '').trim();
  const startTime = parseTime(body.start_time ?? body.jam_mulai);
  const endTime = parseTime(body.end_time ?? body.jam_selesai);

  if (!classId || !teacherId || !jamKe || !subjectName ||
      !ALLOWED_DAYS.includes(day) || !startTime || !endTime) {
    return { error: 'Lengkapi kelas, guru, hari, mata pelajaran, jam ke-1 sampai 8, dan waktu yang valid.' };
  }
  if (endTime <= startTime) {
    return { error: 'Waktu selesai harus setelah waktu mulai.' };
  }

  return {
    data: {
      classId,
      teacherId,
      jamKe: `Jam Ke-${jamKe}`,
      day,
      subjectName,
      startTime,
      endTime,
    },
  };
};

const ensureNoConflict = async (schedule, excludedId = null) => {
  const params = [
    schedule.day,
    schedule.classId,
    schedule.jamKe,
    schedule.classId,
    schedule.teacherId,
    schedule.endTime,
    schedule.startTime,
  ];
  let excludeSql = '';
  if (excludedId !== null) {
    excludeSql = 'AND id <> ?';
    params.push(excludedId);
  }

  const [overlaps] = await db.query(
    `SELECT id FROM kbm
     WHERE day = ?
       AND (
         (class_id = ? AND jam_ke = ?)
         OR (
           (class_id = ? OR teacher_id = ?)
           AND start_time < ? AND end_time > ?
         )
       ) ${excludeSql}
     LIMIT 1`,
    params
  );
  return overlaps.length > 0;
};

const getTeacherAttendanceSchedules = async (req, res) => {
  try {
    const [rows] = await db.query(`
      SELECT k.id, k.class_id, c.name AS class_name, k.teacher_id,
             u.name AS teacher_name, u.nis_nip AS teacher_nip,
             k.subject_name, k.jam_ke, k.day,
             TIME_FORMAT(k.start_time, '%H:%i') AS start_time,
             TIME_FORMAT(k.end_time, '%H:%i') AS end_time
      FROM kbm k
      INNER JOIN classes c ON c.id = k.class_id
      INNER JOIN users u ON u.id = k.teacher_id
      WHERE k.teacher_id IS NOT NULL
      ORDER BY FIELD(k.day, 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'),
               k.start_time ASC, c.name ASC
    `);
    return res.status(200).json({ success: true, data: rows });
  } catch (error) {
    console.error('Gagal mengambil jadwal absen guru:', error);
    return res.status(500).json({ success: false, message: 'Gagal memuat jadwal absen guru.' });
  }
};

const createTeacherAttendanceSchedule = async (req, res) => {
  try {
    const validated = validateSchedule(req.body || {});
    if (validated.error) {
      return res.status(400).json({ success: false, message: validated.error });
    }
    const schedule = validated.data;

    const [[classRow], [teacherRow]] = await Promise.all([
      db.query('SELECT id FROM classes WHERE id = ?', [schedule.classId]),
      db.query('SELECT id FROM users WHERE id = ?', [schedule.teacherId]),
    ]);
    if (!classRow.length || !teacherRow.length) {
      return res.status(400).json({ success: false, message: 'Kelas atau guru tidak ditemukan.' });
    }
    if (await ensureNoConflict(schedule)) {
      return res.status(409).json({
        success: false,
        message: 'Jadwal bentrok dengan jadwal kelas atau jadwal mengajar guru lainnya.',
      });
    }

    const academicYear =
      String(req.body.academic_year || '2026/2027').trim() || '2026/2027';
    const [result] = await db.query(
      `INSERT INTO kbm
         (class_id, teacher_id, subject_name, subject_code, jam_ke, day, start_time, end_time, academic_year)
       VALUES (?, ?, ?, NULL, ?, ?, ?, ?, ?)`,
      [
        schedule.classId,
        schedule.teacherId,
        schedule.subjectName,
        schedule.jamKe,
        schedule.day,
        schedule.startTime,
        schedule.endTime,
        academicYear,
      ]
    );
    return res.status(201).json({
      success: true,
      message: 'Jadwal absen guru berhasil ditambahkan.',
      data: { id: result.insertId },
    });
  } catch (error) {
    console.error('Gagal menambahkan jadwal absen guru:', error);
    return res.status(500).json({ success: false, message: 'Gagal menambahkan jadwal absen guru.' });
  }
};

const updateTeacherAttendanceSchedule = async (req, res) => {
  try {
    const id = parsePositiveId(req.params.id);
    if (!id) return res.status(400).json({ success: false, message: 'ID jadwal tidak valid.' });

    const validated = validateSchedule(req.body || {});
    if (validated.error) {
      return res.status(400).json({ success: false, message: validated.error });
    }
    const schedule = validated.data;

    const [existingRows] = await db.query(
      'SELECT id FROM kbm WHERE id = ? AND teacher_id IS NOT NULL',
      [id]
    );
    if (!existingRows.length) {
      return res.status(404).json({ success: false, message: 'Jadwal absen guru tidak ditemukan.' });
    }

    const [[classRow], [teacherRow]] = await Promise.all([
      db.query('SELECT id FROM classes WHERE id = ?', [schedule.classId]),
      db.query('SELECT id FROM users WHERE id = ?', [schedule.teacherId]),
    ]);
    if (!classRow.length || !teacherRow.length) {
      return res.status(400).json({ success: false, message: 'Kelas atau guru tidak ditemukan.' });
    }
    if (await ensureNoConflict(schedule, id)) {
      return res.status(409).json({
        success: false,
        message: 'Jadwal bentrok dengan jadwal kelas atau jadwal mengajar guru lainnya.',
      });
    }

    await db.query(
      `UPDATE kbm
       SET class_id = ?, teacher_id = ?, subject_name = ?, jam_ke = ?,
           day = ?, start_time = ?, end_time = ?
       WHERE id = ?`,
      [
        schedule.classId,
        schedule.teacherId,
        schedule.subjectName,
        schedule.jamKe,
        schedule.day,
        schedule.startTime,
        schedule.endTime,
        id,
      ]
    );
    return res.status(200).json({ success: true, message: 'Jadwal absen guru berhasil diperbarui.' });
  } catch (error) {
    console.error('Gagal memperbarui jadwal absen guru:', error);
    return res.status(500).json({ success: false, message: 'Gagal memperbarui jadwal absen guru.' });
  }
};

const deleteTeacherAttendanceSchedule = async (req, res) => {
  try {
    const id = parsePositiveId(req.params.id);
    if (!id) return res.status(400).json({ success: false, message: 'ID jadwal tidak valid.' });

    const [existingRows] = await db.query(
      'SELECT id FROM kbm WHERE id = ? AND teacher_id IS NOT NULL',
      [id]
    );
    if (!existingRows.length) {
      return res.status(404).json({ success: false, message: 'Jadwal absen guru tidak ditemukan.' });
    }

    const [attendanceRows] = await db.query(
      'SELECT id FROM teacher_subject_attendances WHERE kbm_id = ? LIMIT 1',
      [id]
    );
    if (attendanceRows.length) {
      return res.status(409).json({
        success: false,
        message: 'Jadwal tidak dapat dihapus karena sudah memiliki riwayat absensi.',
      });
    }

    await db.query('DELETE FROM kbm WHERE id = ?', [id]);
    return res.status(200).json({ success: true, message: 'Jadwal absen guru berhasil dihapus.' });
  } catch (error) {
    console.error('Gagal menghapus jadwal absen guru:', error);
    return res.status(500).json({ success: false, message: 'Gagal menghapus jadwal absen guru.' });
  }
};

module.exports = {
  getTeacherAttendanceSchedules,
  createTeacherAttendanceSchedule,
  updateTeacherAttendanceSchedule,
  deleteTeacherAttendanceSchedule,
};
