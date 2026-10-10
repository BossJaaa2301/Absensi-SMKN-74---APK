const db = require('../config/database');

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
        SUM(CASE WHEN status = 'alpha' THEN 1 ELSE 0 END) AS alpha,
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
        alpha: alpha + belumAbsen, // Siswa yang belum absen dikategorikan alpha/belum hadir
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

// Tambah Guru Baru oleh Admin (Tersinkronisasi ke Tabel teachers & users)
const addTeacher = async (req, res) => {
  const connection = await db.getConnection();
  try {
    await connection.beginTransaction();

    let { nip, name, gender, password } = req.body;
    nip = String(nip || '').trim();
    name = String(name || '').trim();
    gender = String(gender || 'L').trim().toUpperCase();
    password = String(password || '').trim();

    if (!nip || !name || !password) {
      return res.status(400).json({
        success: false,
        message: 'NIP, Nama Guru, dan Password wajib diisi.',
      });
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
    const bcrypt = require('bcrypt');
    const hashedPassword = await bcrypt.hash(password, 10);

    // 3. Masukkan ke tabel teachers
    const [teacherResult] = await connection.query(
      'INSERT INTO teachers (nip, name, gender) VALUES (?, ?, ?)',
      [nip, name, gender === 'P' ? 'P' : 'L']
    );

    // 4. Masukkan ke tabel users dengan role guru
    await connection.query(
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

// Ambil seluruh daftar guru untuk dropdown di admin
const getAllTeachers = async (req, res) => {
  try {
    const [rows] = await db.query(`
      SELECT 
        u.id AS user_id,
        u.nis_nip AS nip,
        u.name,
        COALESCE(t.gender, 'L') AS gender
      FROM users u
      LEFT JOIN teachers t ON TRIM(t.nip) = TRIM(u.nis_nip)
      WHERE u.role = 'guru'
      ORDER BY u.name ASC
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

module.exports = {
  getDashboardStats,
  getTodayAttendanceList,
  addTeacher,
  getAllTeachers,
};