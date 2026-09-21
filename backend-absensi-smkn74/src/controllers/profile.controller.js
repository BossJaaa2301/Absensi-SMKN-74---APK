const db = require('../config/database');
const { s3Client, bucketName, publicDomain } = require('../config/s3');
const { PutObjectCommand, DeleteObjectCommand } = require('@aws-sdk/client-s3');
const { sanitizeFileName } = require('../utils/helpers');
const sharp = require('sharp');

// Fungsi untuk memperbarui foto profil siswa
const updateProfilePhoto = async (req, res) => {
  const { user_id } = req.body;

  if (!req.file) {
    return res.status(400).json({ success: false, message: 'File foto baru wajib disertakan.' });
  }

  try {
    // 1. Ambil data user/siswa saat ini untuk mengecek apakah sudah punya foto lama
    const [userRows] = await db.query('SELECT id, avatar_url FROM users WHERE id = ?', [user_id]);
    if (userRows.length === 0) {
      return res.status(404).json({ success: false, message: 'Data pengguna tidak ditemukan.' });
    }

    const currentUser = userRows[0];
    const oldAvatarUrl = currentUser.avatar_url;

    // 2. PROSES MEMBERSIHKAN FILE LAMA DI MINIO (Jika ada foto lama)
    if (oldAvatarUrl && oldAvatarUrl.startsWith(publicDomain)) {
      try {
        // Ekstrak 'Key' (path file di dalam bucket) dari URL publik MinIO
        // Contoh URL: https://domain.com/bucket-name/profiles/file-123.jpg
        // Key yang dibutuhkan: profiles/file-123.jpg
        const urlObj = new URL(oldAvatarUrl);
        const pathSegments = urlObj.pathname.split('/').filter(Boolean);
        
        // Hapus nama bucket dari segment pertama jika URL menyertakan nama bucket
        if (pathSegments[0] === bucketName) {
          pathSegments.shift();
        }
        const oldFileKey = pathSegments.join('/');

        if (oldFileKey) {
          // Kirim perintah hapus ke MinIO / S3
          await s3Client.send(new DeleteObjectCommand({
            Bucket: bucketName,
            Key: oldFileKey,
          }));
          console.log(`🗑️ Berhasil menghapus foto profil lama: ${oldFileKey}`);
        }
      } catch (deleteError) {
        // Jangan hentikan proses jika gagal menghapus file lama, cukup catat log error-nya
        console.error('⚠️ Gagal menghapus file lama dari MinIO:', deleteError.message);
      }
    }

    // 3. Kompres gambar baru menggunakan Sharp agar ukuran file optimal
    const compressedBuffer = await sharp(req.file.buffer)
      .rotate()
      .resize(500, 500, { fit: 'cover' }) // Sesuaikan ukuran standar foto profil (misal 500x500 px)
      .jpeg({ quality: 80 })
      .toBuffer();

    // 4. Unggah foto baru ke MinIO
    const safeOriginalName = sanitizeFileName(req.file.originalname || 'avatar.jpg');
    const newFileName = `profiles/avatar-${user_id}-${Date.now()}-${safeOriginalName}`;

    await s3Client.send(new PutObjectCommand({
      Bucket: bucketName,
      Key: newFileName,
      Body: compressedBuffer,
      ContentType: 'image/jpeg',
    }));

    const newAvatarUrl = `${publicDomain}/${bucketName}/${newFileName}`;

    // 5. Perbarui URL foto baru ke dalam database MySQL
    await db.query('UPDATE users SET avatar_url = ? WHERE id = ?', [newAvatarUrl, user_id]);

    return res.status(200).json({
      success: true,
      message: 'Foto profil berhasil diperbarui!',
      avatar_url: newAvatarUrl,
    });

  } catch (error) {
    console.error('❌ Error Update Profile Photo:', error);
    return res.status(500).json({
      success: false,
      message: `Gagal memperbarui foto profil: ${error.message}`,
    });
  }
};

module.exports = { updateProfilePhoto };