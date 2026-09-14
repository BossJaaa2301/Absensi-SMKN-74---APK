//(Fungsi: Upload Foto Profil & Get Profile)

const db = require('../config/database');
const { bucketName, publicDomain } = require('../config/s3');
const { cleanAvatarUrl } = require('../utils/helpers');

const uploadProfilePicture = async (req, res) => {
  const user_id = req.body.user_id;
  if (!user_id) return res.status(400).json({ success: false, message: 'User ID tidak ditemukan.' });
  if (!req.file) return res.status(400).json({ success: false, message: 'Foto profil wajib diunggah.' });

  let avatar_key = req.file.key.replace(/\\/g, '');
  const avatar_url = `${publicDomain}/${bucketName}/${avatar_key}`;

  try {
    const [users] = await db.query('SELECT id FROM users WHERE id = ?', [user_id]);
    if (users.length === 0) return res.status(404).json({ success: false, message: 'User ID tidak ditemukan.' });

    await db.query('UPDATE users SET avatar_url = ? WHERE id = ?', [avatar_url, user_id]);

    res.json({ success: true, message: 'Foto profil berhasil diperbarui!', avatar_url });
  } catch (error) {
    console.error('❌ Error Update Profile Picture:', error.message);
    res.status(500).json({ success: false, message: error.message });
  }
};

const getProfile = async (req, res) => {
  const { user_id } = req.params;
  try {
    const query = `
      SELECT u.id, u.nis_nip, u.name, u.role, u.class_id, u.avatar_url, c.name AS class_name
      FROM users u
      LEFT JOIN classes c ON u.class_id = c.id
      WHERE u.id = ?
    `;
    const [rows] = await db.query(query, [user_id]);
    if (rows.length === 0) return res.status(404).json({ success: false, message: 'User tidak ditemukan.' });

    const user = rows[0];
    res.json({
      success: true,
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
    console.error('❌ Error Get Profile:', error);
    res.status(500).json({ success: false, message: error.message });
  }
};

module.exports = { uploadProfilePicture, getProfile };