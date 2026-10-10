const express = require('express');
const router = express.Router();
const bcrypt = require('bcrypt');
const db = require('../config/database');
const { loginAdminOrUser, getPicketDailyMonitoring } = require('../controllers/auth.controller');
const { verifyAdmin } = require('../middlewares/auth.middleware');
const { getAdminDashboardStats } = require('../controllers/admin.controller');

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

router.get('/admin/dashboard-stats', verifyAdmin, getAdminDashboardStats);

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
            COALESCE(a.status, 'belum absen') AS status,
            COALESCE(a.check_in_time, '-') AS jam_masuk,
            COALESCE(a.check_in_time, '-') AS check_in_time,
            COALESCE(a.check_out_time, '-') AS jam_keluar,
            COALESCE(a.check_out_time, '-') AS check_out_time,
            COALESCE(a.notes, lp.reason, 'Tanpa Keterangan') AS keterangan,
            COALESCE(a.notes, lp.reason, '-') AS notes
        FROM students s
        LEFT JOIN classes c ON s.class_id = c.id
        LEFT JOIN users u ON TRIM(u.nis_nip) = TRIM(s.nis)
        LEFT JOIN attendances a ON (a.user_id = s.id OR a.user_id = u.id) AND DATE(a.date) = ?
        LEFT JOIN leave_permits lp ON (lp.user_id = s.id OR lp.user_id = u.id) AND DATE(lp.date) = ? AND LOWER(lp.status) = 'approved'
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

    let dateConditionAttendances = "";
    let dateConditionLeaves = "";

    if (periodType === 'weekly') {
      dateConditionAttendances = `AND YEARWEEK(a.date, 1) = YEARWEEK('${queryDate}', 1)`;
      dateConditionLeaves = `AND YEARWEEK(lp.date, 1) = YEARWEEK('${queryDate}', 1)`;
    } else {
      dateConditionAttendances = `AND YEAR(a.date) = '${monthStr.slice(0, 4)}' AND MONTH(a.date) = '${monthStr.slice(5, 7)}'`;
      dateConditionLeaves = `AND YEAR(lp.date) = '${monthStr.slice(0, 4)}' AND MONTH(lp.date) = '${monthStr.slice(5, 7)}'`;
    }

    const query = `
      SELECT 
        s.id AS user_id,
        s.name AS student_name,
        COALESCE(s.nis, '-') AS nisn,
        COALESCE(c.name, '-') AS class_name,
        u_map.id AS mapped_user_id,
        (
          SELECT COUNT(DISTINCT a.id) FROM attendances a 
          WHERE (a.user_id = s.id OR a.user_id = u_map.id)
          AND LOWER(a.status) = 'hadir' ${dateConditionAttendances}
        ) AS total_hadir,
        (
          SELECT COUNT(DISTINCT a.id) FROM attendances a 
          WHERE (a.user_id = s.id OR a.user_id = u_map.id)
          AND (LOWER(a.status) IN ('alpha', 'alfa')) ${dateConditionAttendances}
        ) AS total_alpha,
        (
          SELECT COUNT(DISTINCT a.id) FROM attendances a 
          WHERE (a.user_id = s.id OR a.user_id = u_map.id)
          AND (LOWER(a.status) IN ('alpha', 'alfa')) ${dateConditionAttendances}
        ) AS total_alfa,
        (
          SELECT COUNT(DISTINCT lp.id) FROM leave_permits lp 
          WHERE (lp.user_id = s.id OR lp.user_id = u_map.id)
          AND LOWER(lp.type) = 'izin' AND LOWER(lp.status) = 'approved' 
          ${dateConditionLeaves}
        ) AS total_izin,
        (
          SELECT COUNT(DISTINCT lp.id) FROM leave_permits lp 
          WHERE (lp.user_id = s.id OR lp.user_id = u_map.id)
          AND LOWER(lp.type) = 'sakit' AND LOWER(lp.status) = 'approved' 
          ${dateConditionLeaves}
        ) AS total_sakit
      FROM students s
      LEFT JOIN classes c ON s.class_id = c.id
      LEFT JOIN users u_map ON TRIM(u_map.nis_nip) = TRIM(s.nis)
      WHERE s.class_id = ?
      ORDER BY s.name ASC;
    `;

    const [rows] = await db.query(query, [classId]);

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

router.put('/admin/students/:id', verifyAdmin, async (req, res) => {
  const connection = await db.getConnection();
  try {
    await connection.beginTransaction();

    const studentId = sanitizeInput(req.params.id);
    const nis = sanitizeInput(String(req.body.nis || req.body.nis_nip || ''));
    const name = sanitizeInput(String(req.body.name || ''));
    const password = String(req.body.password || '');
    const class_id = sanitizeInput(String(req.body.class_id || ''));

    if (!studentId || !nis || !name || !class_id) {
      connection.release();
      return res.status(400).json({ success: false, message: 'ID, NIS, Nama, dan Kelas wajib diisi!' });
    }

    await connection.query(
      'UPDATE students SET nis = ?, name = ?, class_id = ? WHERE id = ?',
      [nis, name, class_id, studentId]
    );

    if (password && password.trim() !== '') {
      const hashedPassword = await bcrypt.hash(password, 10);
      await connection.query(
        'UPDATE users SET nis_nip = ?, name = ?, password = ?, class_id = ? WHERE id = ? OR nis_nip = ?',
        [nis, name, hashedPassword, class_id, studentId, nis]
      );
    } else {
      await connection.query(
        'UPDATE users SET nis_nip = ?, name = ?, class_id = ? WHERE id = ? OR nis_nip = ?',
        [nis, name, class_id, studentId, nis]
      );
    }

    await connection.commit();
    connection.release();

    return res.status(200).json({
      success: true,
      message: 'Data siswa berhasil diperbarui!',
    });

  } catch (error) {
    await connection.rollback();
    connection.release();
    console.error('❌ Error Update Siswa:', error);
    
    if (error.code === 'ER_DUP_ENTRY') {
      return res.status(400).json({ success: false, message: 'NIS sudah terdaftar di sistem!' });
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
// ENDPOINT BARU: JADWAL ABSEN MAPEL GURU (MENGATASI ERROR 404)
// ============================================================
router.post('/jadwal-absen-mapel', verifyAdmin, async (req, res) => {
  try {
    const kelas_id = sanitizeInput(String(req.body.kelas_id || ''));
    const hari = sanitizeInput(String(req.body.hari || ''));
    const guru_id = sanitizeInput(String(req.body.guru_id || ''));
    const jam_ke = sanitizeInput(String(req.body.jam_ke || ''));
    const nama_mapel = sanitizeInput(String(req.body.nama_mapel || ''));
    const jam_mulai = sanitizeInput(String(req.body.jam_mulai || ''));
    const jam_selesai = sanitizeInput(String(req.body.jam_selesai || ''));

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

    const jamKeNum = parseInt(jam_ke, 10);
    if (isNaN(jamKeNum) || jamKeNum < 1 || jamKeNum > 8) {
      return res.status(400).json({
        success: false,
        message: 'Jam ke harus berada di antara Jam Ke-1 sampai Jam Ke-8.',
      });
    }

    // Sesuaikan nama tabel database Anda jika berbeda (misal: teacher_schedules atau kbm)
    const query = `
      INSERT INTO kbm (class_id, teacher_id, subject_name, jam_ke, day, start_time, end_time, created_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, NOW())
    `;

    await db.query(query, [
      kelas_id,
      guru_id,
      nama_mapel,
      `Jam Ke-${jamKeNum}`,
      hari,
      jam_mulai,
      jam_selesai
    ]);

    return res.status(200).json({
      success: true,
      message: 'Jadwal Absen Mapel Guru berhasil disimpan ke database!',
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
router.get('/picket/daily-monitoring', getPicketDailyMonitoring);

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
            COALESCE(
              a.status, 
              CASE 
                WHEN LOWER(lp.type) = 'izin' THEN 'izin'
                WHEN LOWER(lp.type) = 'sakit' THEN 'sakit'
                ELSE 'belum absen'
              END
            ) AS status,
            COALESCE(a.check_in_time, '-') AS jam_masuk,
            COALESCE(a.check_in_time, '-') AS check_in_time,
            COALESCE(a.check_out_time, '-') AS jam_keluar,
            COALESCE(a.check_out_time, '-') AS check_out_time,
            COALESCE(a.notes, lp.reason, 'Tanpa Keterangan') AS keterangan,
            COALESCE(a.notes, lp.reason, '-') AS notes,
            CASE WHEN LOWER(COALESCE(a.status, '')) = 'hadir' THEN 1 ELSE 0 END AS total_hadir,
            CASE WHEN LOWER(COALESCE(a.status, '')) IN ('alpha', 'alfa') THEN 1 ELSE 0 END AS total_alpha,
            CASE WHEN LOWER(COALESCE(a.status, '')) IN ('alpha', 'alfa') THEN 1 ELSE 0 END AS total_alfa,
            CASE WHEN LOWER(COALESCE(lp.type, '')) = 'izin' AND LOWER(lp.status) = 'approved' THEN 1 ELSE 0 END AS total_izin,
            CASE WHEN LOWER(COALESCE(lp.type, '')) = 'sakit' AND LOWER(lp.status) = 'approved' THEN 1 ELSE 0 END AS total_sakit
        FROM students s
        LEFT JOIN users u ON TRIM(u.nis_nip) = TRIM(s.nis)
        LEFT JOIN attendances a ON (a.user_id = s.id OR a.user_id = u.id) AND DATE(a.date) = ?
        LEFT JOIN leave_permits lp ON (lp.user_id = s.id OR lp.user_id = u.id) AND DATE(lp.date) = ? AND LOWER(lp.status) = 'approved'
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
        data: rows
      });
    }

    let dateConditionAttendances = "";
    let dateConditionLeaves = "";

    if (periodType === 'weekly') {
      dateConditionAttendances = `AND YEARWEEK(a.date, 1) = YEARWEEK('${queryDate}', 1)`;
      dateConditionLeaves = `AND YEARWEEK(lp.date, 1) = YEARWEEK('${queryDate}', 1)`;
    } else {
      dateConditionAttendances = `AND YEAR(a.date) = '${monthStr.slice(0, 4)}' AND MONTH(a.date) = '${monthStr.slice(5, 7)}'`;
      dateConditionLeaves = `AND YEAR(lp.date) = '${monthStr.slice(0, 4)}' AND MONTH(lp.date) = '${monthStr.slice(5, 7)}'`;
    }

    const query = `
      SELECT 
        s.id AS user_id,
        s.name AS student_name,
        COALESCE(s.nis, '-') AS nisn,
        u_map.id AS mapped_user_id,
        (
          SELECT COUNT(DISTINCT a.id) FROM attendances a 
          WHERE (a.user_id = s.id OR a.user_id = u_map.id)
          AND LOWER(a.status) = 'hadir' ${dateConditionAttendances}
        ) AS total_hadir,
        (
          SELECT COUNT(DISTINCT a.id) FROM attendances a 
          WHERE (a.user_id = s.id OR a.user_id = u_map.id)
          AND (LOWER(a.status) IN ('alpha', 'alfa')) ${dateConditionAttendances}
        ) AS total_alpha,
        (
          SELECT COUNT(DISTINCT a.id) FROM attendances a 
          WHERE (a.user_id = s.id OR a.user_id = u_map.id)
          AND (LOWER(a.status) IN ('alpha', 'alfa')) ${dateConditionAttendances}
        ) AS total_alfa,
        (
          SELECT COUNT(DISTINCT lp.id) FROM leave_permits lp 
          WHERE (lp.user_id = s.id OR lp.user_id = u_map.id)
          AND LOWER(lp.type) = 'izin' AND LOWER(lp.status) = 'approved' 
          ${dateConditionLeaves}
        ) AS total_izin,
        (
          SELECT COUNT(DISTINCT lp.id) FROM leave_permits lp 
          WHERE (lp.user_id = s.id OR lp.user_id = u_map.id)
          AND LOWER(lp.type) = 'sakit' AND LOWER(lp.status) = 'approved' 
          ${dateConditionLeaves}
        ) AS total_sakit
      FROM students s
      LEFT JOIN users u_map ON TRIM(u_map.nis_nip) = TRIM(s.nis)
      WHERE s.class_id = ?
      ORDER BY s.name ASC;
    `;

    const [rows] = await db.query(query, [classId]);

    return res.status(200).json({
      success: true,
      class_id: parseInt(classId, 10),
      period_type: periodType,
      target_date: queryDate,
      count: rows.length,
      data: rows,
    });
  } catch (error) {
    console.error('❌ Error Teacher Recap By Class:', error);
    return res.status(500).json({
      success: false,
      message: 'Gagal memuat rekapitulasi kehadiran kelas untuk guru.',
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

// ─── Manajemen Guru untuk Admin ──────────────────────────────
const { addTeacher, getAllTeachers } = require('../controllers/teacher.controller');
router.post('/admin/teachers', addTeacher);
router.get('/admin/teachers', getAllTeachers);

module.exports = router;