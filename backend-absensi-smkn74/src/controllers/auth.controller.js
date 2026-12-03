// (Fungsi: Logika Login, Ganti Password, Lupa Password, & Picket Monitoring - Fixed)

const db = require('../config/database');
const bcrypt = require('bcrypt');
const xss = require('xss'); 
const jwt = require('jsonwebtoken');
const { cleanAvatarUrl } = require('../utils/helpers');

// Ambil kunci rahasia JWT
const JWT_SECRET = process.env.JWT_SECRET || 'kunci_rahasia_sangat_aman_smkn74';

const loginAdminOrUser = async (req, res) => {
  try {
    let { nis_nip, password } = req.body;

    nis_nip = xss(String(nis_nip || '').trim());
    password = String(password || '').trim();

    if (!nis_nip || !password) {
      return res.status(400).json({ 
        success: false, 
        message: 'NIS/NIP dan Password wajib diisi.' 
      });
    }

    const query = `
      SELECT u.*, c.name AS class_name 
      FROM users u 
      LEFT JOIN classes c ON u.class_id = c.id 
      WHERE TRIM(u.nis_nip) = TRIM(?)
      LIMIT 1
    `;
    const [rows] = await db.query(query, [nis_nip]);

    if (rows.length === 0) {
      return res.status(404).json({ 
        success: false, 
        message: 'NIS / NIP / Identitas tidak ditemukan.' 
      });
    }

    const user = rows[0];
    let isPasswordValid = false;

    if (user.password && (user.password.startsWith('$2b$') || user.password.startsWith('$2a$'))) {
      isPasswordValid = await bcrypt.compare(password, user.password);
    } else {
      isPasswordValid = (String(user.password || '').trim() === password);
      if (isPasswordValid) {
        const hashedPassword = await bcrypt.hash(password, 10);
        await db.query('UPDATE users SET password = ? WHERE id = ?', [hashedPassword, user.id]);
      }
    }

    if (!isPasswordValid) {
      return res.status(400).json({ 
        success: false, 
        message: 'Password salah.' 
      });
    }

    const token = jwt.sign(
      { 
        id: user.id, 
        nis_nip: user.nis_nip, 
        role: user.role 
      }, 
      JWT_SECRET, 
      { expiresIn: '7d' }
    );

    let majorText = user.class_name || '-';
    let classNameText = user.class_name || '-';

    if (user.role === 'admin') {
      majorText = 'Administrator Sistem';
      classNameText = 'Full Access';
    } else if (user.role === 'bk') {
      majorText = 'Guru Bimbingan Konseling';
      classNameText = 'Manajemen & Rekap Siswa';
    } else if (user.role === 'piket' || user.role === 'guru_piket') {
      majorText = 'Dewan Guru / Guru Piket';
      classNameText = 'Monitoring Harian';
    } else if (user.role === 'guru') {
      majorText = 'Dewan Guru / Pengajar';
      classNameText = user.class_name || 'Pengajar Akademik';
    } else {
      majorText = user.class_name || 'Siswa Aktif';
      classNameText = user.class_name || '-';
    }

    res.json({
      success: true,
      message: 'Login berhasil',
      token: token,
      data: {
        id: user.id,
        nis_nip: user.nis_nip,
        name: user.name,
        role: user.role,
        class_id: user.class_id,
        class_name: classNameText,
        major: majorText,
        avatar_url: cleanAvatarUrl(user.avatar_url),
      },
    });

  } catch (error) {
    console.error('❌ Error Login:', error);
    res.status(500).json({ 
      success: false, 
      message: 'Terjadi kesalahan pada server saat proses login.' 
    });
  }
};

const changePassword = async (req, res) => {
  try {
    let { user_id, old_password, new_password } = req.body;

    user_id = xss(String(user_id || '').trim());
    old_password = String(old_password || '').trim();
    new_password = String(new_password || '').trim();

    if (!user_id || !old_password || !new_password) {
      return res.status(400).json({ 
        success: false, 
        message: 'Semua kolom pergantian password wajib diisi.' 
      });
    }

    const [rows] = await db.query('SELECT id, password FROM users WHERE id = ? LIMIT 1', [user_id]);
    if (rows.length === 0) {
      return res.status(404).json({ success: false, message: 'User tidak ditemukan.' });
    }

    const user = rows[0];
    let isOldValid = false;

    if (user.password && (user.password.startsWith('$2b$') || user.password.startsWith('$2a$'))) {
      isOldValid = await bcrypt.compare(old_password, user.password);
    } else {
      isOldValid = (String(user.password || '').trim() === old_password);
    }

    if (!isOldValid) {
      return res.status(400).json({ success: false, message: 'Password lama salah!' });
    }

    const hashedNewPassword = await bcrypt.hash(new_password, 10);
    await db.query('UPDATE users SET password = ? WHERE id = ?', [hashedNewPassword, user_id]);

    res.json({ success: true, message: 'Password berhasil diperbarui!' });

  } catch (error) {
    console.error('❌ Error Change Password:', error);
    res.status(500).json({ success: false, message: 'Terjadi kesalahan pada server.' });
  }
};

const forgotPassword = async (req, res) => {
  try {
    let { nis_nip, new_password } = req.body;

    nis_nip = xss(String(nis_nip || '').trim());
    new_password = String(new_password || '').trim();

    if (!nis_nip || !new_password) {
      return res.status(400).json({ success: false, message: 'NIS/NIP dan Password baru wajib diisi.' });
    }

    const [rows] = await db.query('SELECT id, name FROM users WHERE TRIM(nis_nip) = TRIM(?) LIMIT 1', [nis_nip]);
    if (rows.length === 0) {
      return res.status(404).json({ success: false, message: 'NIS / NIP tidak terdaftar.' });
    }

    const user = rows[0];
    const hashedPassword = await bcrypt.hash(new_password, 10);
    
    await db.query('UPDATE users SET password = ? WHERE id = ?', [hashedPassword, user.id]);

    res.json({ success: true, message: `Password untuk akun ${user.name} berhasil direset.` });

  } catch (error) {
    console.error('❌ Error Forgot Password:', error);
    res.status(500).json({ success: false, message: 'Terjadi kesalahan pada server.' });
  }
};

// ─── FUNGSI PICKET DAILY MONITORING (Fixed & Synced) ───
const getPicketDailyMonitoring = async (req, res) => {
  try {
    const selectedDate = req.query.date || req.params.date;

    if (!selectedDate) {
      return res.status(400).json({ success: false, message: 'Parameter tanggal wajib disertakan.' });
    }

    // 1. Statistik Ringkasan Kehadiran Harian
    const [summaryRows] = await db.query(`
      SELECT 
        SUM(CASE WHEN LOWER(status) = 'hadir' THEN 1 ELSE 0 END) AS hadir,
        SUM(CASE WHEN LOWER(status) IN ('alpha', 'alfa') THEN 1 ELSE 0 END) AS alfa
      FROM attendances
      WHERE DATE(date) = ?
    `, [selectedDate]);

    // 2. Statistik Izin & Sakit yang disetujui berdasarkan tanggal pilihan
    const [leaveSummaryRows] = await db.query(`
      SELECT 
        SUM(CASE WHEN LOWER(type) = 'izin' THEN 1 ELSE 0 END) AS izin,
        SUM(CASE WHEN LOWER(type) = 'sakit' THEN 1 ELSE 0 END) AS sakit
      FROM leave_permits
      WHERE DATE(date) = ? AND LOWER(status) = 'approved'
    `, [selectedDate]);

    // 3. List Detail Kehadiran Seluruh Siswa Berdasarkan Tabel Students (Termasuk class_name)
    const [attendanceList] = await db.query(`
      SELECT 
        s.id AS student_id,
        s.name AS student_name,
        COALESCE(s.nis, u.nis_nip, '-') AS nis_nip,
        COALESCE(c.name, '-') AS class_name,
        CASE 
          WHEN LOWER(a.status) IN ('alpha', 'alfa') THEN 'alfa'
          ELSE COALESCE(a.status, 'belum absen')
        END AS status,
        COALESCE(a.date, ?) AS date,
        COALESCE(a.check_in_time, '-') AS check_in_time,
        COALESCE(a.check_out_time, '-') AS check_out_time,
        COALESCE(a.notes, '-') AS notes
      FROM students s
      LEFT JOIN classes c ON s.class_id = c.id
      LEFT JOIN users u ON TRIM(u.nis_nip) = TRIM(s.nis)
      LEFT JOIN attendances a ON (a.user_id = s.id OR a.user_id = u.id) AND DATE(a.date) = ?
      ORDER BY c.name ASC, s.name ASC
    `, [selectedDate, selectedDate]);

    // 4. List Pengajuan Izin / Sakit (Leave Permits)
    const [leavesList] = await db.query(`
      SELECT 
        lp.*, 
        COALESCE(u.name, s.name) AS student_name, 
        COALESCE(u.nis_nip, s.nis, '-') AS nis_nip, 
        COALESCE(c.name, '-') AS class_name
      FROM leave_permits lp
      LEFT JOIN users u ON lp.user_id = u.id
      LEFT JOIN students s ON s.id = lp.user_id OR s.nis = u.nis_nip
      LEFT JOIN classes c ON s.class_id = c.id
      WHERE DATE(lp.date) = ?
      ORDER BY lp.created_at DESC
    `, [selectedDate]);

    return res.status(200).json({
      success: true,
      summary: {
        hadir: parseInt(summaryRows[0]?.hadir || 0, 10),
        izin: parseInt(leaveSummaryRows[0]?.izin || 0, 10),
        sakit: parseInt(leaveSummaryRows[0]?.sakit || 0, 10),
        alfa: parseInt(summaryRows[0]?.alfa || 0, 10),
      },
      attendance_list: attendanceList,
      leaves_list: leavesList,
    });

  } catch (error) {
    console.error('❌ Error Picket Monitoring:', error);
    return res.status(500).json({ success: false, message: 'Gagal memuat data monitoring piket.' });
  }
};

module.exports = { 
  loginAdminOrUser, 
  changePassword, 
  forgotPassword,
  getPicketDailyMonitoring 
};