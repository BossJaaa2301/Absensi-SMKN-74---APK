// controllers/teacherScheduleController.js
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
    schedule.startTime, 
    schedule.endTime,   
  ];
  let excludeSql = '';
  if (excludedId !== null) {
    excludeSql = 'AND id <> ?';
    params.push(excludedId);
  }

  const [overlaps] = await db.query(
    `SELECT id FROM teacher_schedules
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

// 1. Ambil Semua Jadwal (Untuk Admin)
const getTeacherAttendanceSchedules = async (req, res) => {
  try {
    const [rows] = await db.query(`
      SELECT k.id, k.class_id, c.name AS class_name, k.teacher_id,
             u.name AS teacher_name, u.nis_nip AS teacher_nip,
             k.subject_name, k.jam_ke, k.day,
             TIME_FORMAT(k.start_time, '%H:%i') AS start_time,
             TIME_FORMAT(k.end_time, '%H:%i') AS end_time
      FROM teacher_schedules k
      INNER JOIN classes c ON c.id = k.class_id
      INNER JOIN users u ON u.id = k.teacher_id
      ORDER BY FIELD(k.day, 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'),
               k.start_time ASC, c.name ASC
    `);
    return res.status(200).json({ success: true, data: rows });
  } catch (error) {
    console.error('Gagal mengambil jadwal absen guru:', error);
    return res.status(500).json({ success: false, message: 'Gagal memuat jadwal absen guru.' });
  }
};

// 2. Ambil Jadwal Berdasarkan ID Guru Tertentu (Untuk Dashboard Guru / Flutter)
// Dilengkapi LEFT JOIN ke teacher_subject_attendances agar status absen hari ini ikut terkirim
const getTeacherSchedulesByTeacherId = async (req, res) => {
  try {
    const teacherId = parsePositiveId(req.params.teacherId);
    if (!teacherId) {
      return res.status(400).json({ success: false, message: 'ID guru tidak valid.' });
    }

    const [rows] = await db.query(`
      SELECT k.id, k.class_id, c.name AS class_name, k.teacher_id,
             u.name AS teacher_name, k.subject_name, k.jam_ke, k.day,
             TIME_FORMAT(k.start_time, '%H:%i') AS start_time,
             TIME_FORMAT(k.end_time, '%H:%i') AS end_time,
             CASE 
               WHEN tsa.id IS NOT NULL THEN TRUE 
               ELSE FALSE 
             END AS is_attended,
             tsa.check_in_time AS attendance_time
      FROM teacher_schedules k
      INNER JOIN classes c ON c.id = k.class_id
      INNER JOIN users u ON u.id = k.teacher_id
      LEFT JOIN teacher_subject_attendances tsa 
        ON tsa.kbm_id = k.id AND tsa.date = CURRENT_DATE()
      WHERE k.teacher_id = ?
      ORDER BY FIELD(k.day, 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'),
               k.start_time ASC
    `, [teacherId]);

    return res.status(200).json({ success: true, count: rows.length, data: rows });
  } catch (error) {
    console.error('Gagal mengambil jadwal guru:', error);
    return res.status(500).json({ success: false, message: 'Gagal memuat jadwal guru.' });
  }
};

// 3. Tambah Jadwal Baru (Admin CRUD)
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

    // Perbaikan otomatisasi Tahun Akademik (syntax error string dibersihkan)
    const now = new Date();
    const currentYear = now.getFullYear();
    const currentMonth = now.getMonth() + 1;
    const academicYear = currentMonth >= 7 
      ? `${currentYear}/${currentYear + 1}` 
      : `${currentYear - 1}/${currentYear}`;

    const [result] = await db.query(
      `INSERT INTO teacher_schedules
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
      message: `Jadwal absen guru berhasil ditambahkan (TA: ${academicYear}).`,
      data: { id: result.insertId, academic_year: academicYear },
    });
  } catch (error) {
    console.error('Gagal menambahkan jadwal absen guru:', error);
    return res.status(500).json({ success: false, message: `Gagal menambahkan jadwal absen guru: ${error.message}` });
  }
};

// 4. Perbarui Jadwal (Admin CRUD)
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
      'SELECT id FROM teacher_schedules WHERE id = ?',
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
      `UPDATE teacher_schedules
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

// 5. Hapus Jadwal (Admin CRUD)
const deleteTeacherAttendanceSchedule = async (req, res) => {
  try {
    const id = parsePositiveId(req.params.id);
    if (!id) return res.status(400).json({ success: false, message: 'ID jadwal tidak valid.' });

    const [existingRows] = await db.query(
      'SELECT id FROM teacher_schedules WHERE id = ?',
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

    await db.query('DELETE FROM teacher_schedules WHERE id = ?', [id]);
    return res.status(200).json({ success: true, message: 'Jadwal absen guru berhasil dihapus.' });
  } catch (error) {
    console.error('Gagal menghapus jadwal absen guru:', error);
    return res.status(500).json({ success: false, message: 'Gagal menghapus jadwal absen guru.' });
  }
};

module.exports = {
  getTeacherAttendanceSchedules,
  getTeacherSchedulesByTeacherId,
  createTeacherAttendanceSchedule,
  updateTeacherAttendanceSchedule,
  deleteTeacherAttendanceSchedule,
};