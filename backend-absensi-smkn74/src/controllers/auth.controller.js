//(Fungsi: Logika Login, Ganti Password, & Lupa Password)

const db = require('../config/database');
const bcrypt = require('bcrypt');
const { cleanAvatarUrl } = require('../utils/helpers');

const login = async (req, res) => {
  const { nis_nip, password } = req.body;
  try {
    const query = `
      SELECT u.*, c.name AS class_name 
      FROM users u 
      LEFT JOIN classes c ON u.class_id = c.id 
      WHERE TRIM(u.nis_nip) = TRIM(?)
    `;
    const [rows] = await db.query(query, [String(nis_nip || '').trim()]);

    if (rows.length === 0) {
      return res.status(404).json({ success: false, message: 'NIS / Identitas tidak ditemukan.' });
    }

    const user = rows[0];
    let isPasswordValid = false;
    if (user.password && (user.password.startsWith('$2b$') || user.password.startsWith('$2a$'))) {
      isPasswordValid = await bcrypt.compare(password, user.password);
    } else {
      isPasswordValid = (String(user.password || '').trim() === String(password || '').trim());
      if (isPasswordValid) {
        const hashedPassword = await bcrypt.hash(password, 10);
        await db.query('UPDATE users SET password = ? WHERE id = ?', [hashedPassword, user.id]);
      }
    }

    if (!isPasswordValid) {
      return res.status(400).json({ success: false, message: 'Password salah.' });
    }

    res.json({
      success: true,
      message: 'Login berhasil',
      data: {
        id: user.id,
        nis_nip: user.nis_nip,
        name: user.name,
        role: user.role,
        class_id: user.class_id,
        class_name: user.class_name || 'XII RPL 1',
        major: 'Rekayasa Perangkat Lunak',
        avatar_url: cleanAvatarUrl(user.avatar_url),
      },
    });
  } catch (error) {
    console.error('❌ Error Login:', error);
    res.status(500).json({ success: false, message: error.message });
  }
};

const changePassword = async (req, res) => {
  const { user_id, old_password, new_password } = req.body;
  try {
    const [rows] = await db.query('SELECT id, password FROM users WHERE id = ?', [user_id]);
    if (rows.length === 0) return res.status(404).json({ success: false, message: 'User tidak ditemukan.' });

    const user = rows[0];
    let isOldValid = false;
    if (user.password && (user.password.startsWith('$2b$') || user.password.startsWith('$2a$'))) {
      isOldValid = await bcrypt.compare(old_password, user.password);
    } else {
      isOldValid = (String(user.password || '').trim() === String(old_password || '').trim());
    }

    if (!isOldValid) return res.status(400).json({ success: false, message: 'Password lama salah!' });

    const hashedNewPassword = await bcrypt.hash(new_password, 10);
    await db.query('UPDATE users SET password = ? WHERE id = ?', [hashedNewPassword, user_id]);

    res.json({ success: true, message: 'Password berhasil diperbarui!' });
  } catch (error) {
    console.error('❌ Error Change Password:', error);
    res.status(500).json({ success: false, message: error.message });
  }
};

const forgotPassword = async (req, res) => {
  const { nis_nip, new_password } = req.body;
  if (!nis_nip || !new_password) {
    return res.status(400).json({ success: false, message: 'NIS/NIP dan Password baru wajib diisi.' });
  }
  try {
    const [rows] = await db.query('SELECT id, name FROM users WHERE TRIM(nis_nip) = TRIM(?)', [nis_nip]);
    if (rows.length === 0) return res.status(404).json({ success: false, message: 'NIS / NIP tidak terdaftar.' });

    const user = rows[0];
    const hashedPassword = await bcrypt.hash(new_password, 10);
    await db.query('UPDATE users SET password = ? WHERE id = ?', [hashedPassword, user.id]);

    res.json({ success: true, message: `Password untuk akun ${user.name} berhasil direset.` });
  } catch (error) {
    console.error('❌ Error Forgot Password:', error);
    res.status(500).json({ success: false, message: error.message });
  }
};

module.exports = { login, changePassword, forgotPassword };