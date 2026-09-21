// (Fungsi: Logika Login, Ganti Password, & Lupa Password - Multi-Role & Secure Edition)

const db = require('../config/database');
const bcrypt = require('bcrypt');
const xss = require('xss'); 
const { cleanAvatarUrl } = require('../utils/helpers');

const loginAdminOrUser = async (req, res) => {
  try {
    let { nis_nip, password } = req.body;

    // 1. Sanitasi input dari serangan XSS (Cross-Site Scripting)
    nis_nip = xss(String(nis_nip || '').trim());
    password = String(password || '').trim();

    if (!nis_nip || !password) {
      return res.status(400).json({ 
        success: false, 
        message: 'NIS/NIP dan Password wajib diisi.' 
      });
    }

    // 2. AMAN DARI SQL INJECTION: Menggunakan Prepared Statement (?) serta mengambil data kelas secara dinamis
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

    // 3. Verifikasi Hashed Password menggunakan Bcrypt
    if (user.password && (user.password.startsWith('$2b$') || user.password.startsWith('$2a$'))) {
      isPasswordValid = await bcrypt.compare(password, user.password);
    } else {
      // Fallback untuk password lama yang belum ter-hash (otomatis di-hash setelah login berhasil)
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

    // 4. Penyesuaian Metadata Berdasarkan Role secara Dinamis (Tanpa Hardcode Jurusan)
    let majorText = user.class_name || '-';
    let classNameText = user.class_name || '-';

    if (user.role === 'admin') {
      majorText = 'Administrator Sistem';
      classNameText = 'Full Access';
    } else if (user.role === 'guru') {
      majorText = 'Dewan Guru / Pengajar';
      classNameText = user.class_name || 'Pengajar Akademik';
    } else {
      // Untuk siswa: Menampilkan nama kelas murni dari database (misal: "X Seni Karawitan")
      majorText = user.class_name || 'Siswa Aktif';
      classNameText = user.class_name || '-';
    }

    // 5. Kirim respons data user yang aman ke client Flutter
    res.json({
      success: true,
      message: 'Login berhasil',
      data: {
        id: user.id,
        nis_nip: user.nis_nip,
        name: user.name,
        role: user.role, // Bernilai: 'siswa', 'guru', atau 'admin'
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

module.exports = { 
  loginAdminOrUser, 
  changePassword, 
  forgotPassword 
};