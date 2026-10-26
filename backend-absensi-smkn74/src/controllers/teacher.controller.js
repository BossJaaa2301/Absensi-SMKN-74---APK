const db = require('../config/database');
const bcrypt = require('bcrypt');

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

// Mengambil ringkasan statistik kehadiran hari ini untuk Dashboard Guru
const getDashboardStats = async (req, res) => {
  try {
    const now = new Date();
    const options = { timeZone: 'Asia/Jakarta', year: 'numeric', month: '2-digit', day: '2-digit' };
    const formatter = new Intl.DateTimeFormat('en-GB', options);
    const parts = formatter.formatToParts(now);
    const today = `${parts.find(p => p.type === 'year').value}-${parts.find(p => p.type === 'month').value}-${parts.find(p => p.type === 'day').value}`;

    // Hitung total siswa
    const [totalStudents] = await db.query('SELECT COUNT(*) AS total FROM users WHERE role = "student" OR role IS NULL');
    
    // Hitung statistik kehadiran hari ini
    const [attendanceStats] = await db.query(`
      SELECT 
        SUM(CASE WHEN status = 'hadir' THEN 1 ELSE 0 END) AS hadir,
        SUM(CASE WHEN status IN ('alpha', 'alfa') THEN 1 ELSE 0 END) AS alpha,
        SUM(CASE WHEN check_out_time IS NOT NULL THEN 1 ELSE 0 END) AS pulang
      FROM attendances
      WHERE date = ?
    `, [today]);

    // Hitung izin/sakit hari ini yang approved
    const [leaveStats] = await db.query(`
      SELECT 
        SUM(CASE WHEN type = 'izin' THEN 1 ELSE 0 END) AS izin,
        SUM(CASE WHEN type = 'sakit' THEN 1 ELSE 0 END) AS sakit
      FROM leave_permits
      WHERE date = ? AND status = 'approved'
    `, [today]);

    const total = totalStudents[0]?.total || 0;
    const hadir = attendanceStats[0]?.hadir || 0;
    const alpha = attendanceStats[0]?.alpha || 0;
    const izin = leaveStats[0]?.izin || 0;
    const sakit = leaveStats[0]?.sakit || 0;
    const belumAbsen = Math.max(0, total - (hadir + alpha + izin + sakit));

    return res.status(200).json({
      success: true,
      data: {
        total_students: total,
        hadir: hadir,
        izin: izin,
        sakit: sakit,
        alpha: alpha + belumAbsen,
        pulang: attendanceStats[0]?.pulang || 0,
      }
    });
  } catch (error) {
    console.error('❌ Error Teacher Dashboard Stats:', error);
    return res.status(500).json({ success: false, message: error.message });
  }
};

// Mengambil daftar seluruh absensi siswa hari ini untuk dipantau guru
const getTodayAttendanceList = async (req, res) => {
  try {
    const now = new Date();
    const options = { timeZone: 'Asia/Jakarta', year: 'numeric', month: '2-digit', day: '2-digit' };
    const formatter = new Intl.DateTimeFormat('en-GB', options);
    const parts = formatter.formatToParts(now);
    const today = `${parts.find(p => p.type === 'year').value}-${parts.find(p => p.type === 'month').value}-${parts.find(p => p.type === 'day').value}`;

    const query = `
      SELECT u.id, u.nis_nip AS nisn, u.name AS student_name,
      COALESCE(c.name, 'X Seni Karawitan') AS class_name,
      COALESCE(a.status, 'BELUM ABSEN') AS status,
      COALESCE(a.check_in_time, '-') AS check_in_time,
      COALESCE(a.check_out_time, '-') AS check_out_time,
      a.notes
      FROM users u
      LEFT JOIN attendances a ON u.id = a.user_id AND a.date = ?
      LEFT JOIN classes c ON u.class_id = c.id
      WHERE u.role = 'student' OR u.role IS NULL
      ORDER BY c.name ASC, u.name ASC
    `;
    const [rows] = await db.query(query, [today]);
    return res.json({ success: true, data: rows });
  } catch (error) {
    console.error('❌ Error Teacher Attendance List:', error);
    return res.status(500).json({ success: false, message: error.message });
  }
};

// 🔥 REKAP ABSENSI PER KELAS (Harian, Mingguan, Bulanan) DENGAN AGREGASI ANTI-DUPLIKAT
const getAttendanceRecapByClass = async (req, res) => {
  try {
    const { class_id, type = 'daily', date } = req.query;
    const targetDate = date || new Date().toISOString().split('T')[0];

    if (!class_id) {
      return res.status(400).json({ success: false, message: 'Class ID wajib diisi.' });
    }

    let dateFilter = '';
    const queryParams = [];

    if (type === 'daily') {
      dateFilter = 'AND a.date = ?';
      queryParams.push(targetDate);
    } else if (type === 'weekly') {
      const d = new Date(targetDate);
      const day = d.getDay();
      const diff = d.getDate() - day + (day === 0 ? -6 : 1);
      const startOfWeek = new Date(new Date(targetDate).setDate(diff)).toISOString().split('T')[0];
      const endOfWeek = new Date(new Date(targetDate).setDate(diff + 6)).toISOString().split('T')[0];
      dateFilter = 'AND a.date BETWEEN ? AND ?';
      queryParams.push(startOfWeek, endOfWeek);
    } else if (type === 'monthly') {
      const [year, month] = targetDate.split('-');
      dateFilter = 'AND YEAR(a.date) = ? AND MONTH(a.date) = ?';
      queryParams.push(year, month);
    }

    queryParams.push(class_id);

    const query = `
      SELECT 
        u.id AS user_id,
        u.nis_nip AS nisn,
        u.name AS student_name,
        COALESCE(SUM(CASE WHEN a.status = 'hadir' THEN 1 ELSE 0 END), 0) AS total_hadir,
        COALESCE(SUM(CASE WHEN a.status = 'izin' THEN 1 ELSE 0 END), 0) AS total_izin,
        COALESCE(SUM(CASE WHEN a.status = 'sakit' THEN 1 ELSE 0 END), 0) AS total_sakit,
        COALESCE(SUM(CASE WHEN a.status IN ('alpha', 'alfa') THEN 1 ELSE 0 END), 0) AS total_alfa,
        MAX(a.status) AS status,
        MAX(a.check_in_time) AS jam_masuk,
        MAX(a.check_out_time) AS jam_keluar,
        MAX(a.notes) AS notes
      FROM users u
      LEFT JOIN attendances a ON u.id = a.user_id ${dateFilter}
      WHERE u.class_id = ? AND (u.role = 'student' OR u.role IS NULL)
      GROUP BY u.id, u.nis_nip, u.name
      ORDER BY u.name ASC
    `;

    const [rows] = await db.query(query, queryParams);

    return res.status(200).json({
      success: true,
      class_id: class_id,
      period_type: type,
      target_date: targetDate,
      count: rows.length,
      data: rows
    });
  } catch (error) {
    console.error('❌ Error Attendance Recap By Class:', error);
    return res.status(500).json({ success: false, message: error.message });
  }
};

// Tambah Guru Baru oleh Admin
const addTeacher = async (req, res) => {
  const connection = await db.getConnection();
  try {
    await connection.beginTransaction();

    let { nip, name, gender, password } = req.body;
    nip = String(nip || '').trim();
    name = String(name || '').trim();
    gender = String(gender || 'L').trim().toUpperCase();
    password = String(password || '').trim();

    if (!nip || !name) {
      return res.status(400).json({
        success: false,
        message: 'NIP dan Nama Guru wajib diisi.',
      });
    }

    if (!password) {
      password = nip;
    }

    // 1. Cek duplikasi NIP di users
    const [existing] = await connection.query(
      'SELECT id FROM users WHERE nis_nip = ?',
      [nip]
    );
    if (existing.length > 0) {
      return res.status(400).json({
        success: false,
        message: `Guru dengan NIP ${nip} sudah terdaftar di sistem.`,
      });
    }

    // 2. Hash password dengan bcrypt
    const hashedPassword = await bcrypt.hash(password, 10);

    // 3. Masukkan ke tabel teachers
    const [teacherResult] = await connection.query(
      'INSERT INTO teachers (nip, name, gender) VALUES (?, ?, ?)',
      [nip, name, gender === 'P' ? 'P' : 'L']
    );

    // 4. Masukkan ke tabel users dengan role guru
    const [userResult] = await connection.query(
      'INSERT INTO users (nis_nip, name, password, role) VALUES (?, ?, ?, "guru")',
      [nip, name, hashedPassword]
    );

    await connection.commit();
    connection.release();

    return res.status(201).json({
      success: true,
      message: `Guru ${name} berhasil didaftarkan dan akun siap digunakan.`,
      data: {
        id: teacherResult.insertId,
        user_id: userResult.insertId,
        nip,
        name,
        gender,
      },
    });
  } catch (error) {
    await connection.rollback();
    connection.release();
    console.error('❌ Error Tambah Guru:', error);
    return res.status(500).json({
      success: false,
      message: 'Gagal mendaftarkan guru: ' + error.message,
    });
  }
};

// Update Data Guru oleh Admin
const updateTeacher = async (req, res) => {
  const connection = await db.getConnection();
  try {
    await connection.beginTransaction();

    const id = req.params.id;
    let { nip, name, gender, password } = req.body;
    nip = String(nip || '').trim();
    name = String(name || '').trim();
    gender = String(gender || 'L').trim().toUpperCase();
    password = password ? String(password).trim() : '';

    if (!nip || !name) {
      connection.release();
      return res.status(400).json({
        success: false,
        message: 'NIP dan Nama Guru wajib diisi.',
      });
    }

    // Cari data guru berdasarkan id primary key pada tabel teachers
    const [teacherRows] = await connection.query(
      'SELECT id, nip FROM teachers WHERE id = ?',
      [id]
    );

    if (teacherRows.length === 0) {
      connection.release();
      return res.status(404).json({
        success: false,
        message: 'Data guru tidak ditemukan.',
      });
    }

    const oldNip = teacherRows[0].nip;
    const teacherId = teacherRows[0].id;

    // Cek duplikasi NIP baru jika berubah
    if (nip !== oldNip) {
      const [dup] = await connection.query(
        'SELECT id FROM teachers WHERE nip = ? AND id != ?',
        [nip, teacherId]
      );
      if (dup.length > 0) {
        connection.release();
        return res.status(400).json({
          success: false,
          message: `NIP ${nip} sudah digunakan oleh guru lain.`,
        });
      }
    }

    // Update tabel teachers
    await connection.query(
      `UPDATE teachers 
       SET nip = ?, name = ?, gender = ?
       WHERE id = ?`,
      [nip, name, gender === 'P' ? 'P' : 'L', teacherId]
    );

    // Update tabel users berdasarkan NIP lama
    if (password) {
      const hashedPassword = await bcrypt.hash(password, 10);
      await connection.query(
        `UPDATE users 
         SET nis_nip = ?, name = ?, password = ?
         WHERE nis_nip = ? AND role = 'guru'`,
        [nip, name, hashedPassword, oldNip]
      );
    } else {
      await connection.query(
        `UPDATE users 
         SET nis_nip = ?, name = ?
         WHERE nis_nip = ? AND role = 'guru'`,
        [nip, name, oldNip]
      );
    }

    await connection.commit();
    connection.release();

    return res.status(200).json({
      success: true,
      message: `Data guru ${name} berhasil diperbarui.`,
    });
  } catch (error) {
    await connection.rollback();
    connection.release();
    console.error('❌ Error Update Guru:', error);
    return res.status(500).json({
      success: false,
      message: 'Gagal memperbarui data guru: ' + error.message,
    });
  }
};

// Hapus Data Guru oleh Admin
const deleteTeacher = async (req, res) => {
  const connection = await db.getConnection();
  try {
    await connection.beginTransaction();

    const id = req.params.id;

    const [teacherRows] = await connection.query(
      'SELECT id, nip, name FROM teachers WHERE id = ?',
      [id]
    );

    if (teacherRows.length === 0) {
      connection.release();
      return res.status(404).json({ success: false, message: 'Data guru tidak ditemukan.' });
    }

    const targetTeacherId = teacherRows[0].id;
    const targetNip = teacherRows[0].nip;

    if (targetTeacherId) {
      const [schedules] = await connection.query(
        'SELECT id FROM teacher_schedules WHERE teacher_id = ?',
        [targetTeacherId]
      );
      const scheduleIds = schedules.map(s => s.id);

      if (scheduleIds.length > 0) {
        await connection.query(
          `DELETE FROM teacher_subject_attendances WHERE kbm_id IN (?)`,
          [scheduleIds]
        );
      }

      await connection.query('DELETE FROM teacher_schedules WHERE teacher_id = ?', [targetTeacherId]);
    }

    await connection.query('DELETE FROM teachers WHERE id = ?', [targetTeacherId]);
    await connection.query('DELETE FROM users WHERE nis_nip = ? AND role = "guru"', [targetNip]);

    await connection.commit();
    connection.release();

    return res.status(200).json({
      success: true,
      message: 'Data guru beserta jadwal dan relasinya berhasil dihapus.',
    });
  } catch (error) {
    await connection.rollback();
    connection.release();
    console.error('❌ Error Delete Guru:', error);
    return res.status(500).json({
      success: false,
      message: 'Gagal menghapus data guru: ' + error.message,
    });
  }
};

// Ambil seluruh daftar guru
const getAllTeachers = async (req, res) => {
  try {
    const [rows] = await db.query(`
      SELECT 
        t.id AS id,
        u.id AS user_id,
        t.nip AS nip,
        t.name AS name,
        COALESCE(t.gender, 'L') AS gender
      FROM teachers t
      LEFT JOIN users u ON TRIM(u.nis_nip) = TRIM(t.nip) AND u.role = 'guru'
      ORDER BY t.name ASC
    `);

    return res.status(200).json({
      success: true,
      count: rows.length,
      data: rows,
    });
  } catch (error) {
    console.error('❌ Error Get All Teachers:', error);
    return res.status(500).json({ success: false, message: 'Gagal memuat daftar guru.' });
  }
};

// --- CRUD & MANAJEMEN JADWAL KBM GURU ---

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
             CASE WHEN tsa.id IS NOT NULL THEN TRUE ELSE FALSE END AS is_attended,
             TIME_FORMAT(tsa.check_in_time, '%H:%i') AS attendance_time
      FROM teacher_schedules k
      INNER JOIN classes c ON c.id = k.class_id
      INNER JOIN users u ON u.id = k.teacher_id
      LEFT JOIN teacher_subject_attendances tsa 
        ON tsa.kbm_id = k.id AND tsa.date = CURDATE()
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

// --- TAMBAHAN FUNGSI PRESENSI KBM GURU (DENGAN PENGAMANAN FALLBACK ABSOLUT) ---
const createTeacherSubjectAttendance = async (req, res) => {
  try {
    const { kbm_id, class_id } = req.body;

    if (!kbm_id || !class_id) {
      return res.status(400).json({ success: false, message: 'KBM ID dan Class ID wajib diisi.' });
    }

    // 1. Ambil data mentah dari tabel teacher_schedules berdasarkan kbm_id
    const [scheduleRows] = await db.query(
      'SELECT teacher_id, subject_name FROM teacher_schedules WHERE id = ?',
      [kbm_id]
    );

    let teacherId = null;
    let subjectName = "Mata Pelajaran Umum";
    let teacherName = "Guru Pengajar";

    if (scheduleRows.length > 0) {
      teacherId = scheduleRows[0].teacher_id || null;
      if (scheduleRows[0].subject_name && String(scheduleRows[0].subject_name).trim() !== '') {
        subjectName = String(scheduleRows[0].subject_name).trim();
      }
    }

    // 2. Cari nama guru secara terpisah ke tabel teachers berdasarkan teacher_id
    if (teacherId) {
      const [teacherRows] = await db.query('SELECT name FROM teachers WHERE id = ?', [teacherId]);
      if (teacherRows.length > 0 && teacherRows[0].name) {
        teacherName = teacherRows[0].name;
      }
    }

    // Jika di tabel teachers tidak ketemu, coba cari di tabel users berdasarkan ID
    if (teacherName === "Guru Pengajar" && teacherId) {
      const [userRows] = await db.query('SELECT name FROM users WHERE id = ?', [teacherId]);
      if (userRows.length > 0 && userRows[0].name) {
        teacherName = userRows[0].name;
      }
    }

    // 3. Cek apakah sudah pernah absen di tanggal yang sama untuk kbm_id ini
    const [existingAttendance] = await db.query(
      'SELECT id FROM teacher_subject_attendances WHERE kbm_id = ? AND date = CURDATE()',
      [kbm_id]
    );

    if (existingAttendance.length > 0) {
      return res.status(200).json({
        success: true,
        message: 'Absen sudah tercatat sebelumnya di database.',
      });
    }

    // 4. Simpan ke tabel teacher_subject_attendances (dijamin tidak ada yang null/kosong)
    const [result] = await db.query(
      `INSERT INTO teacher_subject_attendances 
         (teacher_id, teacher_name, kbm_id, subject_name, class_id, date, check_in_time, status, created_at, updated_at) 
       VALUES (?, ?, ?, ?, ?, CURDATE(), NOW(), 'hadir', NOW(), NOW())`,
      [teacherId, teacherName, kbm_id, subjectName, class_id]
    );

    return res.status(200).json({
      success: true,
      message: 'Absen masuk berhasil direkam.',
      data: {
        id: result.insertId,
        check_in_time: new Date().toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit' }),
      },
    });
  } catch (error) {
    console.error('❌ Error Record Teacher Subject Attendance:', error);
    return res.status(500).json({ success: false, message: error.message });
  }
};

module.exports = {
  getDashboardStats,
  getTodayAttendanceList,
  getAttendanceRecapByClass,
  addTeacher,
  updateTeacher,
  deleteTeacher,
  getAllTeachers,
  getTeacherAttendanceSchedules,
  getTeacherSchedulesByTeacherId,
  createTeacherAttendanceSchedule,
  updateTeacherAttendanceSchedule,
  deleteTeacherAttendanceSchedule,
  createTeacherSubjectAttendance,
};