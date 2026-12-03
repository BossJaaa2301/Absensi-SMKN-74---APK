const express = require('express');
const router = express.Router();
const bcrypt = require('bcrypt');
const db = require('../config/database');
const { loginAdminOrUser } = require('../controllers/auth.controller');
const { verifyAdmin } = require('../middlewares/auth.middleware');
const { getAdminDashboardStats, getAdminStudentsQr } = require('../controllers/admin.controller');

// Import Controller Manajemen Guru
const { addTeacher, updateTeacher, deleteTeacher, getAllTeachers } = require('../controllers/teacher.controller');

// Fungsi helper sederhana untuk membersihkan string dari potensi script berbahaya (XSS prevention)
const sanitizeInput = (input) => {
  if (typeof input !== 'string') return input;
  return input
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#x27;')
    .replace(/\//g, '&#x2F;');
};

// ============================================================
// 1. ROUTE AUTENTIKASI (PUBLIK)
// ============================================================
router.post('/auth/login', loginAdminOrUser);

// ============================================================
// 1.1. ROUTE CHECK-IN ABSENSI (QR CODE / SCANNER)
// ============================================================
router.post('/attendance/check-in', async (req, res) => {
  try {
    const user_id = sanitizeInput(String(req.body.user_id || ''));
    const class_id = sanitizeInput(String(req.body.class_id || ''));
    const latitude = sanitizeInput(String(req.body.latitude || ''));
    const longitude = sanitizeInput(String(req.body.longitude || ''));
    const distance_meters = sanitizeInput(String(req.body.distance_meters || '0'));
    const device_id = sanitizeInput(String(req.body.device_id || ''));

    if (!user_id) {
      return res.status(400).json({ success: false, message: 'User ID wajib disertakan!' });
    }

    const [userRows] = await db.query(
      'SELECT id, nis_nip FROM users WHERE id = ? OR nis_nip = ?', 
      [user_id, user_id]
    );

    const targetUserId = userRows.length > 0 ? userRows[0].id : user_id;

    const [existingCheck] = await db.query(
      'SELECT id, status FROM attendances WHERE user_id = ? AND date = CURRENT_DATE()',
      [targetUserId]
    );

    if (existingCheck.length > 0) {
      return res.status(400).json({
        success: false,
        message: `Siswa ini sudah tercatat absen hari ini dengan status: ${existingCheck[0].status.toUpperCase()}`,
      });
    }

    const options = { timeZone: 'Asia/Jakarta', hour12: false, hour: '2-digit', minute: '2-digit', second: '2-digit' };
    const wibTimeString = new Date().toLocaleTimeString('en-GB', options); 
    const [currentHour, currentMinute] = wibTimeString.split(':').map(Number);

    let attendanceStatus = 'hadir';
    let notes = 'Check-in via QR Scanner';

    if (currentHour > 7 || (currentHour === 7 && currentMinute > 0)) {
      attendanceStatus = 'alfa';
      notes = `Terlambat pukul ${wibTimeString} WIB - Otomatis Alfa`;
    }

    const query = `
      INSERT INTO attendances (user_id, class_id, status, date, check_in_time, latitude, longitude, distance_meters, device_id, notes, created_at)
      VALUES (?, ?, ?, CURRENT_DATE(), CURRENT_TIME(), ?, ?, ?, ?, ?, NOW())
    `;

    await db.query(query, [
      targetUserId,
      class_id || null,
      attendanceStatus,
      latitude || null,
      longitude || null,
      distance_meters,
      device_id || 'SCANNER_APP',
      notes
    ]);

    if (attendanceStatus === 'alfa') {
      return res.status(200).json({
        success: true, 
        is_alpha: true,  
        message: `Absen Tercatat Alfa! Scan pukul ${wibTimeString} WIB melewati batas jam 07:00 WIB.`,
      });
    }

    return res.status(201).json({
      success: true,
      is_alpha: false,
      message: 'Kehadiran berhasil dicatat!',
    });
  } catch (error) {
    console.error('❌ Error Check-In:', error);
    return res.status(500).json({ success: false, message: 'Gagal memproses absensi di server.' });
  }
});

router.get('/attendance/history/:userId', async (req, res) => {
  try {
    const userId = sanitizeInput(req.params.userId);
    const query = `
      SELECT a.* FROM attendances a
      LEFT JOIN users u ON a.user_id = u.id
      LEFT JOIN students s ON s.id = a.user_id OR s.nis = u.nis_nip
      WHERE a.user_id = ? OR u.nis_nip = ? OR s.id = ?
      ORDER BY a.date DESC, a.check_in_time DESC
    `;
    const [rows] = await db.query(query, [userId, userId, userId]);
    return res.status(200).json({ success: true, data: rows });
  } catch (error) {
    console.error('❌ Error Get History:', error);
    return res.status(500).json({ success: false, message: 'Gagal mengambil riwayat absensi.' });
  }
});

router.get('/attendance/summary/:userId', async (req, res) => {
  try {
    const userId = sanitizeInput(req.params.userId);
    
    const [userCheck] = await db.query(
      `SELECT u.id AS user_id FROM users u 
       LEFT JOIN students s ON s.nis = u.nis_nip 
       WHERE u.id = ? OR u.nis_nip = ? OR s.id = ?`, 
      [userId, userId, userId]
    );

    const actualUserId = userCheck.length > 0 ? userCheck[0].user_id : userId;

    const [rows] = await db.query(`
      SELECT 
        SUM(CASE WHEN LOWER(status) = 'hadir' THEN 1 ELSE 0 END) AS hadir,
        SUM(CASE WHEN LOWER(status) = 'izin' THEN 1 ELSE 0 END) AS izin,
        SUM(CASE WHEN LOWER(status) = 'sakit' THEN 1 ELSE 0 END) AS sakit,
        SUM(CASE WHEN LOWER(status) IN ('alpha', 'alfa') OR LOWER(status) LIKE '%alpha%' OR LOWER(status) LIKE '%alfa%' THEN 1 ELSE 0 END) AS alpha,
        SUM(CASE WHEN LOWER(status) IN ('alpha', 'alfa') OR LOWER(status) LIKE '%alpha%' OR LOWER(status) LIKE '%alfa%' THEN 1 ELSE 0 END) AS alfa
      FROM attendances 
      WHERE (user_id = ? OR user_id = ?) 
      AND MONTH(date) = MONTH(CURRENT_DATE()) AND YEAR(date) = YEAR(CURRENT_DATE())
    `, [userId, actualUserId]);

    return res.status(200).json({ success: true, data: rows[0] || { hadir: 0, izin: 0, sakit: 0, alpha: 0, alfa: 0 } });
  } catch (error) {
    console.error('❌ Error Summary:', error);
    return res.status(500).json({ success: false, message: 'Gagal memuat ringkasan.' });
  }
});

router.get('/leave-permit/student/:userId', async (req, res) => {
  try {
    const userId = sanitizeInput(req.params.userId);

    const query = `
      SELECT 
        id, 
        user_id, 
        type, 
        date, 
        DATE_FORMAT(date, '%d-%m-%Y') AS formatted_date, 
        reason, 
        status, 
        created_at 
      FROM leave_permits 
      WHERE user_id = ? 
      ORDER BY date DESC
    `;

    const [rows] = await db.query(query, [userId]);

    return res.status(200).json({
      success: true,
      data: rows,
    });
  } catch (error) {
    console.error('❌ Error Get Student Leave Permits:', error);
    return res.status(500).json({
      success: false,
      message: 'Gagal mengambil riwayat perizinan siswa.',
      error: error.message,
    });
  }
});

router.post('/leave-permit/submit', async (req, res) => {
  try {
    const user_id = sanitizeInput(String(req.body?.user_id || ''));
    const type = sanitizeInput(String(req.body?.type || '')); 
    const date = sanitizeInput(String(req.body?.date || '')); 
    const reason = sanitizeInput(String(req.body?.reason || ''));
    const attachment = sanitizeInput(String(req.body?.attachment || req.body?.photo || ''));

    if (!user_id || !type || !date) {
      return res.status(400).json({ success: false, message: 'Data pengajuan tidak lengkap!' });
    }

    if (!attachment || attachment.trim() === '') {
      return res.status(400).json({ 
        success: false, 
        message: 'Wajib melampirkan foto / surat bukti untuk pengajuan Izin atau Sakit!' 
      });
    }

    const query = `
      INSERT INTO leave_permits (user_id, type, date, reason, attachment, status, created_at)
      VALUES (?, ?, ?, ?, ?, 'pending', NOW())
    `;
    await db.query(query, [user_id, type, date, reason, attachment]);

    return res.status(200).json({
      success: true,
      message: 'Pengajuan izin/sakit berhasil dikirim dan menunggu persetujuan.',
    });
  } catch (error) {
    console.error('❌ Error Submit Permit:', error);
    return res.status(500).json({ success: false, message: 'Gagal mengirim pengajuan.', error: error.message });
  }
});

// ============================================================
// 2. ROUTE KELAS
// ============================================================
router.get('/classes', async (req, res) => {
  try {
    const [rows] = await db.query('SELECT id, name FROM classes ORDER BY name ASC');
    return res.status(200).json({
      success: true,
      data: rows,
    });
  } catch (error) {
    console.error('❌ Error Get Classes:', error);
    return res.status(500).json({ 
      success: false, 
      message: 'Gagal memuat daftar kelas dari server.' 
    });
  }
});

router.get('/teacher/classes', async (req, res) => {
  try {
    const [rows] = await db.query('SELECT id, name FROM classes ORDER BY name ASC');
    return res.status(200).json({
      success: true,
      data: rows,
    });
  } catch (error) {
    console.error('❌ Error Get Teacher Classes:', error);
    return res.status(500).json({ 
      success: false, 
      message: 'Gagal memuat daftar kelas untuk guru.' 
    });
  }
});

router.get('/students', async (req, res) => {
  try {
    const classId = sanitizeInput(req.query.class_id || '');
    let query = 'SELECT s.*, c.name as class_name FROM students s JOIN classes c ON s.class_id = c.id';
    let params = [];

    if (classId) {
      query += ' WHERE s.class_id = ?';
      params.push(classId);
    }
    
    query += ' ORDER BY s.name ASC';

    const [rows] = await db.query(query, params);
    return res.status(200).json({ success: true, data: rows });
  } catch (error) {
    console.error('❌ Error Get Students:', error);
    return res.status(500).json({ success: false, message: 'Gagal mengambil data siswa.' });
  }
});

router.delete('/students/:id', verifyAdmin, async (req, res) => {
  try {
    const studentId = sanitizeInput(req.params.id);
    await db.query('DELETE FROM students WHERE id = ?', [studentId]);
    return res.status(200).json({ success: true, message: 'Siswa berhasil dihapus.' });
  } catch (error) {
    console.error('❌ Error Delete Student:', error);
    return res.status(500).json({ success: false, message: 'Gagal menghapus siswa.' });
  }
});

// ============================================================
// 3. ROUTE MANAJEMEN GURU (ADMIN)
// ============================================================
router.post('/admin/teachers', verifyAdmin, addTeacher);
router.get('/admin/teachers', verifyAdmin, getAllTeachers);
router.put('/admin/teachers/:id', verifyAdmin, updateTeacher);
router.delete('/admin/teachers/:id', verifyAdmin, deleteTeacher);

// ============================================================
// 3.1. ROUTE GURU BK (BIMBINGAN KONSELING) - TABEL `teacher_bk`
// ============================================================
router.get('/teacher-bk/classes', async (req, res) => {
  try {
    const [classes] = await db.query('SELECT * FROM classes ORDER BY name ASC');
    return res.status(200).json({ success: true, data: classes });
  } catch (error) {
    console.error('❌ Error Get BK Classes:', error);
    return res.status(500).json({ success: false, message: error.message });
  }
});

router.get('/teacher-bk/class/:classId/students', async (req, res) => {
  try {
    const { classId } = req.params;
    const [students] = await db.query(
      'SELECT * FROM students WHERE class_id = ? ORDER BY name ASC', 
      [classId]
    );
    return res.status(200).json({ success: true, data: students });
  } catch (error) {
    console.error('❌ Error Get BK Students by Class:', error);
    return res.status(500).json({ success: false, message: error.message });
  }
});

router.get('/teacher-bk/student/:studentId/details', async (req, res) => {
  try {
    const { studentId } = req.params;
    
    // Ambil data siswa & kelas
    const [studentRows] = await db.query(
      `SELECT students.*, classes.name AS class_name 
       FROM students 
       JOIN classes ON students.class_id = classes.id 
       WHERE students.id = ?`, 
      [studentId]
    );

    if (studentRows.length === 0) {
      return res.status(404).json({ success: false, message: 'Siswa tidak ditemukan' });
    }

    const student = studentRows[0];

    // 1. Ambil catatan manual dari tabel teacher_bk
    const [bkRecords] = await db.query(
      `SELECT id, student_id, category, DATE_FORMAT(date, '%Y-%m-%d') AS date, time, status, title, point, action_taken, notes FROM teacher_bk WHERE student_id = ? ORDER BY date DESC`, 
      [studentId]
    );

    // 2. Ambil data Kehadiran otomatis dari tabel attendances
    const [attendanceRows] = await db.query(
      `SELECT id, DATE_FORMAT(date, '%Y-%m-%d') AS date, status, check_in_time, check_out_time, notes 
       FROM attendances 
       WHERE user_id = ? OR user_id IN (SELECT id FROM users WHERE nis_nip = ?)
       ORDER BY date DESC`,
      [studentId, student.nis]
    );

    const normalAttendances = [];
    const systemLates = [];

    attendanceRows.forEach(att => {
      const notesStr = (att.notes || '').toLowerCase();
      const isLate = notesStr.includes('terlambat') || notesStr.includes('lewat');
      
      const recordItem = {
        id: att.id,
        category: isLate ? 'Keterlambatan' : 'Kehadiran',
        title: isLate ? 'Keterlambatan / Terlambat Masuk' : `Status: ${att.status.toUpperCase()}`,
        date: att.date,
        time: att.check_in_time,
        status: att.status,
        notes: `Masuk: ${att.check_in_time ? att.check_in_time.toString().substring(0, 5) : '-'} | Keluar: ${att.check_out_time ? att.check_out_time.toString().substring(0, 5) : '-'}
${att.notes || ''}`,
        action_taken: 'Sistem Absensi Otomatis'
      };

      if (isLate) {
        systemLates.push(recordItem);
      } else {
        normalAttendances.push(recordItem);
      }
    });

    // Gabungkan data kehadiran sistem dengan catatan BK kategori Kehadiran
    const attendances = [
      ...normalAttendances,
      ...bkRecords.filter(r => r.category === 'Kehadiran')
    ];

    const lates = [
      ...systemLates,
      ...bkRecords.filter(r => r.category === 'Keterlambatan')
    ];

    const violations = bkRecords.filter(r => r.category === 'Pelanggaran');

    return res.status(200).json({
      success: true,
      data: {
        student,
        attendances,
        lates,
        violations
      }
    });
  } catch (error) {
    console.error('❌ Error Get BK Student Details:', error);
    return res.status(500).json({ success: false, message: error.message });
  }
});

router.post('/teacher-bk/student/:studentId/record', async (req, res) => {
  try {
    const { studentId } = req.params;
    const { category, date, time, status, title, point, action_taken, notes } = req.body;

    await db.query(
      `INSERT INTO teacher_bk 
       (student_id, category, date, time, status, title, point, action_taken, notes, created_at, updated_at) 
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NOW(), NOW())`,
      [
        studentId, 
        category, 
        date, 
        time || null, 
        status || null, 
        title || null, 
        point || 0, 
        action_taken || null, 
        notes || null
      ]
    );

    return res.status(201).json({ success: true, message: 'Catatan BK berhasil ditambahkan' });
  } catch (error) {
    console.error('❌ Error Store BK Record:', error);
    return res.status(500).json({ success: false, message: error.message });
  }
});

// ============================================================
// 4. ROUTE ADMIN DASHBOARD & REKAP
// ============================================================
router.get('/admin/dashboard-stats', verifyAdmin, getAdminDashboardStats);
router.get('/admin/students-qr', verifyAdmin, getAdminStudentsQr);

router.get('/admin/attendance-recap-by-class', verifyAdmin, async (req, res) => {
  try {
    const classId = sanitizeInput(req.query.class_id || '');
    const periodType = sanitizeInput(req.query.type || 'monthly'); 
    const dateQuery = sanitizeInput(req.query.date || new Date().toISOString().slice(0, 10)); 

    if (!classId) {
      return res.status(400).json({
        success: false,
        message: 'Parameter class_id wajib diisi untuk rekap per kelas.',
      });
    }

    let monthStr = '';
    if (dateQuery.includes('-')) {
      const parts = dateQuery.split('-');
      if (parts[0].length === 4) {
        monthStr = `${parts[0]}-${parts[1]}`;
      } else if (parts.length === 3) {
        monthStr = `${parts[2]}-${parts[1]}`;
      }
    }
    if (!monthStr) {
      monthStr = new Date().toISOString().slice(0, 7);
    }

    let queryDate = dateQuery;
    if (dateQuery.includes('-') && dateQuery.indexOf('-') === 2) {
      const parts = dateQuery.split('-');
      if (parts.length === 3) {
        queryDate = `${parts[2]}-${parts[1]}-${parts[0]}`;
      }
    }

    if (periodType === 'daily') {
      const query = `
        SELECT 
            s.id AS user_id,
            s.name AS student_name,
            COALESCE(s.nis, '-') AS nisn,
            COALESCE(c.name, '-') AS class_name,
            COALESCE(a.status, lp.type, 'belum absen') AS status,
            COALESCE(a.check_in_time, '-') AS jam_masuk,
            COALESCE(a.check_in_time, '-') AS check_in_time,
            COALESCE(a.check_out_time, '-') AS jam_keluar,
            COALESCE(a.check_out_time, '-') AS check_out_time,
            COALESCE(a.notes, lp.reason, 'Tanpa Keterangan') AS keterangan,
            COALESCE(a.notes, lp.reason, '-') AS notes
        FROM students s
        LEFT JOIN classes c ON s.class_id = c.id
        LEFT JOIN users u ON TRIM(u.nis_nip) = TRIM(s.nis)
        LEFT JOIN (
            SELECT sub.user_id, sub.status, sub.check_in_time, sub.check_out_time, sub.notes
            FROM attendances sub
            JOIN (
                SELECT MAX(id) AS max_id 
                FROM attendances 
                WHERE DATE(date) = ? 
                GROUP BY user_id
            ) latest ON sub.id = latest.max_id
        ) a ON a.user_id = u.id
        LEFT JOIN (
            SELECT l_sub.user_id, l_sub.status, l_sub.type, l_sub.reason
            FROM leave_permits l_sub
            JOIN (
                SELECT MAX(id) AS max_id 
                FROM leave_permits 
                WHERE DATE(date) = ? AND LOWER(status) = 'approved'
                GROUP BY user_id
            ) l_latest ON l_sub.id = l_latest.max_id
        ) lp ON lp.user_id = u.id
        WHERE s.class_id = ?
        ORDER BY s.name ASC;
      `;
      const [rows] = await db.query(query, [queryDate, queryDate, classId]);

      return res.status(200).json({
        success: true,
        class_id: parseInt(classId, 10),
        period_type: periodType,
        target_date: queryDate,
        count: rows.length,
        data: rows,
      });
    }

    let dateCondition = "";
    let queryParams = [];

    if (periodType === 'weekly') {
      dateCondition = "AND YEARWEEK(date, 1) = YEARWEEK(?, 1)";
      queryParams.push(queryDate);
    } else {
      dateCondition = "AND YEAR(date) = ? AND MONTH(date) = ?";
      queryParams.push(monthStr.slice(0, 4), monthStr.slice(5, 7));
    }

    queryParams.push(classId);

    const query = `
      SELECT 
        s.id AS user_id,
        s.name AS student_name,
        COALESCE(s.nis, '-') AS nisn,
        COALESCE(c.name, '-') AS class_name,
        COALESCE(h.total_hadir, 0) AS total_hadir,
        COALESCE(a_alpha.total_alpha, 0) AS total_alpha,
        COALESCE(a_alpha.total_alpha, 0) AS total_alfa,
        COALESCE(l_izin.total_izin, 0) AS total_izin,
        COALESCE(l_sakit.total_sakit, 0) AS total_sakit
      FROM students s
      LEFT JOIN classes c ON s.class_id = c.id
      LEFT JOIN users u ON TRIM(u.nis_nip) = TRIM(s.nis)
      LEFT JOIN (
        SELECT user_id, COUNT(DISTINCT id) AS total_hadir 
        FROM attendances 
        WHERE LOWER(status) = 'hadir' ${dateCondition}
        GROUP BY user_id
      ) h ON h.user_id = u.id
      LEFT JOIN (
        SELECT user_id, COUNT(DISTINCT id) AS total_alpha 
        FROM attendances 
        WHERE LOWER(status) IN ('alpha', 'alfa') ${dateCondition}
        GROUP BY user_id
      ) a_alpha ON a_alpha.user_id = u.id
      LEFT JOIN (
        SELECT user_id, COUNT(DISTINCT id) AS total_izin 
        FROM leave_permits 
        WHERE LOWER(type) = 'izin' AND LOWER(status) = 'approved'
        GROUP BY user_id
      ) l_izin ON l_izin.user_id = u.id
      LEFT JOIN (
        SELECT user_id, COUNT(DISTINCT id) AS total_sakit 
        FROM leave_permits 
        WHERE LOWER(type) = 'sakit' AND LOWER(status) = 'approved'
        GROUP BY user_id
      ) l_sakit ON l_sakit.user_id = u.id
      WHERE s.class_id = ?
      ORDER BY s.name ASC;
    `;

    const finalQueryParams = periodType === 'weekly' 
      ? [queryDate, queryDate, classId] 
      : [monthStr.slice(0, 4), monthStr.slice(5, 7), monthStr.slice(0, 4), monthStr.slice(5, 7), classId];

    const [rows] = await db.query(query, finalQueryParams);

    return res.status(200).json({
      success: true,
      class_id: classId,
      period_type: periodType,
      target_date: queryDate,
      data: rows,
    });
  } catch (error) {
    console.error('❌ Error Recap By Class:', error);
    return res.status(500).json({
      success: false,
      message: 'Gagal memuat rekapitulasi kehadiran per kelas.',
      error: error.message,
    });
  }
});

router.get('/admin/leave-permits', verifyAdmin, async (req, res) => {
  try {
    const query = `
      SELECT lp.id, lp.user_id, u.name AS student_name, u.nis AS nisn,
      COALESCE(c.name, '-') AS class_name, lp.type, 
      DATE_FORMAT(lp.date, '%d-%m-%Y') AS formatted_date, lp.reason, lp.status
      FROM leave_permits lp
      JOIN students u ON lp.user_id = u.id
      LEFT JOIN classes c ON u.class_id = c.id
      WHERE LOWER(lp.status) = 'pending'
      ORDER BY lp.date DESC
    `;
    const [rows] = await db.query(query);
    return res.status(200).json({ success: true, data: rows });
  } catch (error) {
    console.error('❌ Error Get Permits:', error);
    return res.status(500).json({ success: false, message: 'Gagal memuat data izin.', error: error.message });
  }
});

router.put('/admin/leave-permit/update-status', verifyAdmin, async (req, res) => {
  try {
    const permitId = sanitizeInput(String(req.body.permit_id || ''));
    const status = sanitizeInput(req.body.status || ''); 

    if (!['approved', 'rejected'].includes(status)) {
      return res.status(400).json({ success: false, message: 'Status tidak valid.' });
    }

    await db.query('UPDATE leave_permits SET status = ? WHERE id = ?', [status, permitId]);

    return res.status(200).json({
      success: true,
      message: `Pengajuan izin berhasil ${status === 'approved' ? 'disetujui' : 'ditolak'}.`,
    });
  } catch (error) {
    console.error('❌ Error Update Permit Status:', error);
    return res.status(500).json({ success: false, message: 'Gagal memperbarui status.' });
  }
});

router.post('/admin/students', verifyAdmin, async (req, res) => {
  const connection = await db.getConnection();
  try {
    await connection.beginTransaction();

    const nis = sanitizeInput(String(req.body.nis || req.body.nis_nip || ''));
    const name = sanitizeInput(String(req.body.name || ''));
    const email = sanitizeInput(String(req.body.email || ''));
    const password = String(req.body.password || ''); 
    const class_id = sanitizeInput(String(req.body.class_id || ''));
    const gender = sanitizeInput(String(req.body.gender || 'L'));

    if (!nis || !name || !class_id || !password) {
      connection.release();
      return res.status(400).json({ success: false, message: 'NIS, Nama, Password, dan Kelas wajib diisi!' });
    }

    const [studentResult] = await connection.query(
      'INSERT INTO students (nis, name, class_id, gender, created_at) VALUES (?, ?, ?, ?, NOW())',
      [nis, name, class_id, gender]
    );

    const hashedPassword = await bcrypt.hash(password, 10);

    await connection.query(
      'INSERT INTO users (nis_nip, name, email, password, role, class_id, created_at) VALUES (?, ?, ?, ?, ?, ?, NOW())',
      [nis, name, email || null, hashedPassword, 'siswa', class_id]
    );

    await connection.commit();
    connection.release();

    return res.status(201).json({
      success: true,
      message: 'Siswa baru berhasil ditambahkan dan akun login aktif!',
      data: {
        id: studentResult.insertId,
        nis,
        name,
        class_id,
        gender
      }
    });

  } catch (error) {
    await connection.rollback();
    connection.release();
    console.error('❌ Error Tambah Siswa & Sinkronisasi User:', error);
    
    if (error.code === 'ER_DUP_ENTRY') {
      return res.status(400).json({ success: false, message: 'NIS atau Email sudah terdaftar di sistem!' });
    }
    
    return res.status(500).json({ success: false, message: 'Gagal menambahkan siswa ke server.', error: error.message });
  }
});

// ============================================================
// PERBAIKAN ENDPOINT UPDATE SISWA (MENGHINDARI EROR DUPLIKAT)
// ============================================================
router.put('/admin/students/:id', verifyAdmin, async (req, res) => {
  const connection = await db.getConnection();
  try {
    await connection.beginTransaction();

    const studentId = sanitizeInput(req.params.id);
    const nis = sanitizeInput(String(req.body.nis || req.body.nis_nip || ''));
    const name = sanitizeInput(String(req.body.name || ''));
    const email = sanitizeInput(String(req.body.email || ''));
    const password = String(req.body.password || '');
    const class_id = sanitizeInput(String(req.body.class_id || ''));

    if (!studentId || !nis || !name || !class_id) {
      await connection.rollback();
      connection.release();
      return res.status(400).json({ success: false, message: 'ID, NIS, Nama, dan Kelas wajib diisi!' });
    }

    // 1. Ambil data siswa lama untuk mengetahui NIS lama
    const [oldStudentRows] = await connection.query('SELECT * FROM students WHERE id = ?', [studentId]);
    if (oldStudentRows.length === 0) {
      await connection.rollback();
      connection.release();
      return res.status(404).json({ success: false, message: 'Data siswa tidak ditemukan.' });
    }
    const oldNis = oldStudentRows[0].nis;

    // 2. Cek duplikasi NIS (pastikan NIS baru tidak dipakai siswa lain selain ID ini)
    const [dupStudent] = await connection.query(
      'SELECT id FROM students WHERE nis = ? AND id != ?',
      [nis, studentId]
    );
    if (dupStudent.length > 0) {
      await connection.rollback();
      connection.release();
      return res.status(400).json({ success: false, message: 'NIS sudah digunakan oleh siswa lain.' });
    }

    // 3. Cek duplikasi Email (jika diisi dan dipakai pengguna lain)
    if (email) {
      const [dupEmail] = await connection.query(
        'SELECT id FROM users WHERE email = ? AND nis_nip != ?',
        [email, oldNis]
      );
      if (dupEmail.length > 0) {
        await connection.rollback();
        connection.release();
        return res.status(400).json({ success: false, message: 'Email sudah terdaftar oleh pengguna lain.' });
      }
    }

    // 4. Update tabel students
    await connection.query(
      'UPDATE students SET nis = ?, name = ?, class_id = ? WHERE id = ?',
      [nis, name, class_id, studentId]
    );

    // 5. Update tabel users menggunakan target spesifik `nis_nip = oldNis` (Tanpa OR)
    if (password && password.trim() !== '') {
      const hashedPassword = await bcrypt.hash(password, 10);
      await connection.query(
        'UPDATE users SET nis_nip = ?, name = ?, email = ?, password = ?, class_id = ? WHERE nis_nip = ?',
        [nis, name, email || null, hashedPassword, class_id, oldNis]
      );
    } else {
      await connection.query(
        'UPDATE users SET nis_nip = ?, name = ?, email = ?, class_id = ? WHERE nis_nip = ?',
        [nis, name, email || null, class_id, oldNis]
      );
    }

    await connection.commit();
    connection.release();

    return res.status(200).json({
      success: true,
      message: 'Data siswa dan akun login berhasil diperbarui!',
    });

  } catch (error) {
    await connection.rollback();
    connection.release();
    console.error('❌ Error Update Siswa:', error);
    
    if (error.code === 'ER_DUP_ENTRY') {
      return res.status(400).json({ success: false, message: 'NIS atau Email sudah terdaftar di sistem!' });
    }
    
    return res.status(500).json({ success: false, message: 'Gagal memperbarui data siswa di server.', error: error.message });
  }
});

router.post('/kbm', verifyAdmin, async (req, res) => {
  try {
    const class_id = sanitizeInput(String(req.body.class_id || ''));
    const subject_name = sanitizeInput(String(req.body.subject_name || ''));
    const subject_code = sanitizeInput(String(req.body.subject_code || ''));
    const jam_ke = sanitizeInput(String(req.body.jam_ke || ''));
    const day = sanitizeInput(String(req.body.day || ''));
    const start_time = sanitizeInput(String(req.body.start_time || ''));
    const end_time = sanitizeInput(String(req.body.end_time || ''));
    const academic_year = sanitizeInput(String(req.body.academic_year || ''));

    const allowedDays = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'];
    if (!allowedDays.includes(day)) {
      return res.status(400).json({
        success: false,
        message: 'Jadwal KBM hanya diperbolehkan untuk hari Senin sampai Jumat.',
      });
    }

    const query = `
      REPLACE INTO kbm (class_id, subject_name, subject_code, jam_ke, day, start_time, end_time, academic_year)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    `;
    
    await db.query(query, [class_id, subject_name, subject_code, jam_ke, day, start_time, end_time, academic_year]);

    return res.status(200).json({
      success: true,
      message: 'Jadwal KBM berhasil disimpan dan diperbarui!',
    });
  } catch (error) {
    console.error('❌ Error Replace KBM:', error);
    return res.status(500).json({
      success: false,
      message: 'Gagal menyimpan jadwal ke database.',
      error: error.message,
    });
  }
});

// ============================================================
// ENDPOINT JADWAL ABSEN MAPEL GURU
// ============================================================
router.post('/jadwal-absen-mapel', verifyAdmin, async (req, res) => {
  try {
    const kelas_id = sanitizeInput(String(req.body.kelas_id || req.body.class_id || ''));
    const hari = sanitizeInput(String(req.body.hari || req.body.day || ''));
    const guru_id = sanitizeInput(String(req.body.guru_id || req.body.teacher_id || ''));
    const jam_ke = sanitizeInput(String(req.body.jam_ke || ''));
    const nama_mapel = sanitizeInput(String(req.body.nama_mapel || req.body.subject_name || ''));
    const jam_mulai = sanitizeInput(String(req.body.jam_mulai || req.body.start_time || ''));
    const jam_selesai = sanitizeInput(String(req.body.jam_selesai || req.body.end_time || ''));

    if (!kelas_id || !hari || !guru_id || !jam_ke || !nama_mapel || !jam_mulai || !jam_selesai) {
      return res.status(400).json({
        success: false,
        message: 'Semua kolom formulir jadwal absen mapel guru wajib diisi!',
      });
    }

    const allowedDays = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'];
    if (!allowedDays.includes(hari)) {
      return res.status(400).json({
        success: false,
        message: 'Hari hanya diperbolehkan Senin sampai Jumat.',
      });
    }

    const jamKeNum = parseInt(jam_ke.replace(/[^0-9]/g, ''), 10);
    if (isNaN(jamKeNum) || jamKeNum < 1 || jamKeNum > 8) {
      return res.status(400).json({
        success: false,
        message: 'Jam ke harus berada di antara Jam Ke-1 sampai Jam Ke-8.',
      });
    }

    const formattedJamKe = `Jam Ke-${jamKeNum}`;

    const [overlaps] = await db.query(
      `SELECT id FROM teacher_schedules
       WHERE day = ?
         AND (
           (class_id = ? AND jam_ke = ?)
           OR (
             (class_id = ? OR teacher_id = ?)
             AND start_time < ? AND end_time > ?
           )
         )
       LIMIT 1`,
      [hari, kelas_id, formattedJamKe, kelas_id, guru_id, jam_mulai, jam_selesai]
    );

    if (overlaps.length > 0) {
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

    const query = `
      INSERT INTO teacher_schedules (class_id, teacher_id, subject_name, jam_ke, day, start_time, end_time, academic_year, created_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, NOW())
    `;

    const [result] = await db.query(query, [
      kelas_id,
      guru_id,
      nama_mapel,
      formattedJamKe,
      hari,
      jam_mulai,
      jam_selesai,
      academicYear
    ]);

    return res.status(200).json({
      success: true,
      message: `Jadwal Absen Mapel Guru berhasil disimpan (TA: ${academicYear})!`,
      data: { id: result.insertId, academic_year: academicYear }
    });
  } catch (error) {
    console.error('❌ Error Simpan Jadwal Absen Mapel Guru:', error);
    return res.status(500).json({
      success: false,
      message: 'Gagal menyimpan jadwal absen mapel guru ke database.',
      error: error.message,
    });
  }
});

// ============================================================
// ENDPOINT AMBIL JADWAL MENGAJAR GURU (UNTUK DASHBOARD GURU)
// ============================================================
router.get('/teacher/schedules/:teacherId', async (req, res) => {
  try {
    const teacherId = sanitizeInput(req.params.teacherId);

    if (!teacherId) {
      return res.status(400).json({
        success: false,
        message: 'Teacher ID wajib disertakan.',
      });
    }

    const query = `
      SELECT 
        ts.id,
        ts.class_id,
        c.name AS class_name,
        ts.teacher_id,
        ts.subject_name,
        ts.jam_ke,
        ts.day,
        ts.start_time,
        ts.end_time,
        ts.academic_year,
        CASE 
          WHEN tsa.id IS NOT NULL THEN TRUE 
          ELSE FALSE 
        END AS is_attended,
        tsa.check_in_time AS attendance_time
      FROM teacher_schedules ts
      LEFT JOIN classes c ON ts.class_id = c.id
      LEFT JOIN teacher_subject_attendances tsa 
        ON tsa.kbm_id = ts.id AND tsa.date = CURRENT_DATE()
      WHERE ts.teacher_id = ?
      ORDER BY 
        FIELD(ts.day, 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'),
        ts.start_time ASC
    `;

    const [rows] = await db.query(query, [teacherId]);

    return res.status(200).json({
      success: true,
      count: rows.length,
      data: rows,
    });
  } catch (error) {
    console.error('❌ Error Get Teacher Schedules:', error);
    return res.status(500).json({
      success: false,
      message: 'Gagal memuat jadwal mengajar guru dari server.',
      error: error.message,
    });
  }
});

// ============================================================
// ENDPOINT ABSENSI MAPEL GURU (UNTUK CHECK-IN KBM)
// ============================================================
router.post('/teacher/subject-attendance', async (req, res) => {
  try {
    const kbm_id = sanitizeInput(String(req.body.kbm_id || ''));
    const class_id = sanitizeInput(String(req.body.class_id || ''));

    if (!kbm_id) {
      return res.status(400).json({
        success: false,
        message: 'KBM ID wajib disertakan!',
      });
    }

    const [scheduleRows] = await db.query(
      'SELECT id, teacher_id, class_id, subject_name FROM teacher_schedules WHERE id = ?',
      [kbm_id]
    );

    if (scheduleRows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Jadwal KBM tidak ditemukan di server.',
      });
    }

    const schedule = scheduleRows[0];

    const [existingAttendance] = await db.query(
      `SELECT id, check_in_time FROM teacher_subject_attendances 
       WHERE kbm_id = ? AND date = CURRENT_DATE()`,
      [kbm_id]
    );

    if (existingAttendance.length > 0) {
      return res.status(200).json({
        success: true,
        message: 'Absensi untuk mata pelajaran ini sudah tercatat sebelumnya.',
        data: {
          check_in_time: existingAttendance[0].check_in_time,
        },
      });
    }

    const insertQuery = `
      INSERT INTO teacher_subject_attendances (kbm_id, teacher_id, class_id, date, check_in_time, status, created_at)
      VALUES (?, ?, ?, CURRENT_DATE(), CURRENT_TIME(), 'hadir', NOW())
    `;

    const [result] = await db.query(insertQuery, [
      kbm_id,
      schedule.teacher_id,
      class_id || schedule.class_id,
    ]);

    const [insertedRows] = await db.query(
      'SELECT check_in_time FROM teacher_subject_attendances WHERE id = ?',
      [result.insertId]
    );

    const checkInTime = insertedRows.length > 0 ? insertedRows[0].check_in_time : new Date().toLocaleTimeString('en-GB', { hour12: false });

    return res.status(201).json({
      success: true,
      message: 'Absen masuk mata pelajaran berhasil dicatat!',
      data: {
        id: result.insertId,
        check_in_time: checkInTime,
      },
    });
  } catch (error) {
    console.error('❌ Error Teacher Subject Attendance:', error);
    return res.status(500).json({
      success: false,
      message: 'Gagal mencatat absensi mata pelajaran di server.',
      error: error.message,
    });
  }
});

// ============================================================
// 4. ROUTE KBM SISWA
// ============================================================
router.get('/kbm/:class_id', async (req, res) => {
  try {
    const class_id = sanitizeInput(req.params.class_id);

    if (!class_id) {
      return res.status(400).json({
        success: false,
        message: 'Parameter class_id tidak boleh kosong.',
      });
    }

    const query = `
      SELECT id, class_id, subject_name, subject_code, jam_ke, day, start_time, end_time, academic_year
      FROM kbm
      WHERE class_id = ? AND day IN ('Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat')
      ORDER BY 
        FIELD(day, 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'),
        CAST(SUBSTRING_INDEX(jam_ke, '-', -1) AS UNSIGNED) ASC
    `;

    const [rows] = await db.query(query, [class_id]);

    return res.status(200).json({
      success: true,
      data: rows,
    });
  } catch (error) {
    console.error('❌ Error Get KBM by Class:', error);
    return res.status(500).json({
      success: false,
      message: 'Gagal memuat jadwal KBM dari server.',
      error: error.message,
    });
  }
});

// ============================================================
// 5. ROUTE GURU PIKET & DASHBOARD GURU
// ============================================================
router.get('/picket/daily-monitoring', async (req, res) => {
  try {
    const dateQuery = sanitizeInput(req.query.date || new Date().toISOString().slice(0, 10));
    
    const [attendanceRows] = await db.query(`
      SELECT 
        s.id AS student_id,
        s.name AS student_name,
        COALESCE(s.nis, u.nis_nip, '-') AS nis_nip,
        COALESCE(c.name, '-') AS class_name,
        COALESCE(
          MAX(a.status), 
          CASE 
            WHEN LOWER(MAX(lp.type)) = 'izin' THEN 'izin'
            WHEN LOWER(MAX(lp.type)) = 'sakit' THEN 'sakit'
            ELSE 'belum absen'
          END
        ) AS status,
        COALESCE(MAX(a.date), ?) AS date,
        COALESCE(MIN(a.check_in_time), '-') AS check_in_time,
        COALESCE(MAX(a.check_out_time), '-') AS check_out_time,
        COALESCE(MAX(a.notes), MAX(lp.reason), '-') AS notes
      FROM students s
      LEFT JOIN classes c ON s.class_id = c.id
      LEFT JOIN users u ON TRIM(u.nis_nip) = TRIM(s.nis)
      LEFT JOIN attendances a ON (a.user_id = s.id OR a.user_id = u.id) AND DATE(a.date) = ?
      LEFT JOIN leave_permits lp ON (lp.user_id = s.id OR lp.user_id = u.id) AND DATE(lp.date) = ? AND LOWER(lp.status) = 'approved'
      GROUP BY s.id, s.name, s.nis, u.nis_nip, c.name
      ORDER BY c.name ASC, s.name ASC
    `, [dateQuery, dateQuery, dateQuery, dateQuery]);

    const [leaveRows] = await db.query(`
      SELECT 
        lp.id, 
        lp.user_id, 
        COALESCE(u.name, s.name) AS student_name, 
        COALESCE(u.nis_nip, s.nis, '-') AS nis_nip,
        COALESCE(c.name, '-') AS class_name, 
        lp.type, 
        lp.date, 
        lp.reason, 
        lp.status
      FROM leave_permits lp
      LEFT JOIN users u ON lp.user_id = u.id
      LEFT JOIN students s ON s.id = lp.user_id OR s.nis = u.nis_nip
      LEFT JOIN classes c ON s.class_id = c.id
      WHERE DATE(lp.date) = ?
    `, [dateQuery]);

    let hadirCount = 0;
    let alfaCount = 0;
    let izinCount = 0;
    let sakitCount = 0;

    attendanceRows.forEach(row => {
      const st = String(row.status).toLowerCase();
      if (st === 'hadir') hadirCount++;
      else if (st === 'alfa' || st === 'alpha') alfaCount++;
      else if (st === 'izin') izinCount++;
      else if (st === 'sakit') sakitCount++;
    });

    return res.status(200).json({
      success: true,
      summary: {
        hadir: hadirCount,
        izin: izinCount,
        sakit: sakitCount,
        alfa: alfaCount
      },
      attendance_list: attendanceRows,
      leaves_list: leaveRows
    });
  } catch (error) {
    console.error('❌ Error Picket Daily Monitoring:', error);
    return res.status(500).json({ success: false, message: 'Gagal memuat monitoring guru piket.' });
  }
});

router.get('/teacher/attendance-recap-by-class', async (req, res) => {
  try {
    const classId = sanitizeInput(req.query.class_id || '');
    const periodType = sanitizeInput(req.query.type || 'daily'); 
    const dateQuery = sanitizeInput(req.query.date || new Date().toISOString().slice(0, 10)); 

    if (!classId) {
      return res.status(400).json({ success: false, message: 'Parameter class_id wajib diisi.' });
    }

    let monthStr = '';
    if (dateQuery.includes('-')) {
      const parts = dateQuery.split('-');
      if (parts[0].length === 4) {
        monthStr = `${parts[0]}-${parts[1]}`;
      } else if (parts.length === 3) {
        monthStr = `${parts[2]}-${parts[1]}`;
      }
    }
    if (!monthStr) {
      monthStr = new Date().toISOString().slice(0, 7);
    }

    let queryDate = dateQuery;
    if (dateQuery.includes('-') && dateQuery.indexOf('-') === 2) {
      const parts = dateQuery.split('-');
      if (parts.length === 3) {
        queryDate = `${parts[2]}-${parts[1]}-${parts[0]}`;
      }
    }

    if (periodType === 'daily') {
      const query = `
        SELECT 
            s.id AS student_id,
            s.name AS student_name,
            COALESCE(s.nis, '-') AS nisn,
            COALESCE(c.name, '-') AS class_name,
            COALESCE(a.status, lp.type, 'belum absen') AS status,
            COALESCE(a.check_in_time, '-') AS jam_masuk,
            COALESCE(a.check_in_time, '-') AS check_in_time,
            COALESCE(a.check_out_time, '-') AS jam_keluar,
            COALESCE(a.check_out_time, '-') AS check_out_time,
            COALESCE(a.notes, lp.reason, 'Tanpa Keterangan') AS notes
        FROM students s
        LEFT JOIN classes c ON s.class_id = c.id
        LEFT JOIN users u ON TRIM(u.nis_nip) = TRIM(s.nis)
        LEFT JOIN (
            SELECT sub.user_id, sub.status, sub.check_in_time, sub.check_out_time, sub.notes
            FROM attendances sub
            JOIN (
                SELECT MAX(id) AS max_id 
                FROM attendances 
                WHERE DATE(date) = ? 
                GROUP BY user_id
            ) latest ON sub.id = latest.max_id
        ) a ON a.user_id = u.id
        LEFT JOIN (
            SELECT l_sub.user_id, l_sub.status, l_sub.type, l_sub.reason
            FROM leave_permits l_sub
            JOIN (
                SELECT MAX(id) AS max_id 
                FROM leave_permits 
                WHERE DATE(date) = ? AND LOWER(status) = 'approved'
                GROUP BY user_id
            ) l_latest ON l_sub.id = l_latest.max_id
        ) lp ON lp.user_id = u.id
        WHERE s.class_id = ?
        ORDER BY s.name ASC;
      `;
      const [rows] = await db.query(query, [queryDate, queryDate, classId]);

      return res.status(200).json({
        success: true,
        class_id: classId,
        period_type: periodType,
        target_date: queryDate,
        count: rows.length,
        data: rows,
      });
    }

    let dateCondition = "";
    if (periodType === 'weekly') {
      dateCondition = "AND YEARWEEK(date, 1) = YEARWEEK(?, 1)";
    } else {
      dateCondition = "AND YEAR(date) = ? AND MONTH(date) = ?";
    }

    const query = `
      SELECT 
        s.id AS student_id,
        s.name AS student_name,
        COALESCE(s.nis, '-') AS nisn,
        COALESCE(c.name, '-') AS class_name,
        COALESCE(h.total_hadir, 0) AS total_hadir,
        COALESCE(a_alpha.total_alpha, 0) AS total_alpha,
        COALESCE(a_alpha.total_alpha, 0) AS total_alfa,
        COALESCE(l_izin.total_izin, 0) AS total_izin,
        COALESCE(l_sakit.total_sakit, 0) AS total_sakit
      FROM students s
      LEFT JOIN classes c ON s.class_id = c.id
      LEFT JOIN users u ON TRIM(u.nis_nip) = TRIM(s.nis)
      LEFT JOIN (
        SELECT user_id, COUNT(DISTINCT id) AS total_hadir 
        FROM attendances 
        WHERE LOWER(status) = 'hadir' ${dateCondition}
        GROUP BY user_id
      ) h ON h.user_id = u.id
      LEFT JOIN (
        SELECT user_id, COUNT(DISTINCT id) AS total_alpha 
        FROM attendances 
        WHERE LOWER(status) IN ('alpha', 'alfa') ${dateCondition}
        GROUP BY user_id
      ) a_alpha ON a_alpha.user_id = u.id
      LEFT JOIN (
        SELECT user_id, COUNT(DISTINCT id) AS total_izin 
        FROM leave_permits 
        WHERE LOWER(type) = 'izin' AND LOWER(status) = 'approved'
        GROUP BY user_id
      ) l_izin ON l_izin.user_id = u.id
      LEFT JOIN (
        SELECT user_id, COUNT(DISTINCT id) AS total_sakit 
        FROM leave_permits 
        WHERE LOWER(type) = 'sakit' AND LOWER(status) = 'approved'
        GROUP BY user_id
      ) l_sakit ON l_sakit.user_id = u.id
      WHERE s.class_id = ?
      ORDER BY s.name ASC;
    `;

    const queryParams = periodType === 'weekly' 
      ? [queryDate, queryDate, classId] 
      : [monthStr.slice(0, 4), monthStr.slice(5, 7), monthStr.slice(0, 4), monthStr.slice(5, 7), classId];

    const [rows] = await db.query(query, queryParams);

    return res.status(200).json({
      success: true,
      class_id: classId,
      period_type: periodType,
      target_date: queryDate,
      count: rows.length,
      data: rows,
    });
  } catch (error) {
    console.error('❌ Error Teacher Recap By Class:', error);
    return res.status(500).json({
      success: false,
      message: 'Gagal memuat rekapitulasi kehadiran per kelas.',
      error: error.message,
    });
  }
});

router.get('/teacher/dashboard-stats', async (req, res) => {
  try {
    const now = new Date();
    const options = { timeZone: 'Asia/Jakarta', year: 'numeric', month: '2-digit', day: '2-digit' };
    const formatter = new Intl.DateTimeFormat('en-GB', options);
    const parts = formatter.formatToParts(now);
    const today = `${parts.find(p => p.type === 'year').value}-${parts.find(p => p.type === 'month').value}-${parts.find(p => p.type === 'day').value}`;

    const [totalStudents] = await db.query('SELECT COUNT(*) AS total FROM students');
    
    const [attendanceStats] = await db.query(`
      SELECT 
        SUM(CASE WHEN LOWER(status) = 'hadir' THEN 1 ELSE 0 END) AS hadir,
        SUM(CASE WHEN LOWER(status) IN ('alpha', 'alfa') OR LOWER(status) LIKE '%alpha%' OR LOWER(status) LIKE '%alfa%' THEN 1 ELSE 0 END) AS alfa,
        SUM(CASE WHEN check_out_time IS NOT NULL THEN 1 ELSE 0 END) AS pulang
      FROM attendances
      WHERE date = ?
    `, [today]);

    const [leaveStats] = await db.query(`
      SELECT 
        SUM(CASE WHEN LOWER(type) = 'izin' THEN 1 ELSE 0 END) AS izin,
        SUM(CASE WHEN LOWER(type) = 'sakit' THEN 1 ELSE 0 END) AS sakit
      FROM leave_permits
      WHERE date = ? AND LOWER(status) = 'approved'
    `, [today]);

    const total = totalStudents[0]?.total || 0;
    const hadir = attendanceStats[0]?.hadir || 0;
    const alfa = attendanceStats[0]?.alfa || 0;
    const izin = leaveStats[0]?.izin || 0;
    const sakit = leaveStats[0]?.sakit || 0;
    const belumAbsen = Math.max(0, total - (hadir + alfa + izin + sakit));

    return res.status(200).json({
      success: true,
      data: {
        total_students: total,
        hadir: hadir,
        izin: izin,
        sakit: sakit,
        alpha: alfa + belumAbsen,
        pulang: attendanceStats[0]?.pulang || 0,
      }
    });
  } catch (error) {
    console.error('❌ Error Teacher Dashboard Stats:', error);
    return res.status(500).json({ success: false, message: error.message });
  }
});

router.get('/teacher/today-attendance', async (req, res) => {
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
});

module.exports = router;