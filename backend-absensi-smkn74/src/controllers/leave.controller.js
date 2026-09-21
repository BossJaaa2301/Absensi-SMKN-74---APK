const db = require('../config/database');
const { s3Client, bucketName, publicDomain } = require('../config/s3');
const { PutObjectCommand } = require('@aws-sdk/client-s3');
const { sanitizeFileName } = require('../utils/helpers');

// 1. Fungsi Mengirim Pengajuan Izin / Sakit (Siswa)
exports.submitLeavePermit = async (req, res) => {
  try {
    const { user_id, type, date, reason } = req.body;

    // Diperbarui: Hanya memvalidasi field utama agar tidak gagal jika ada data opsional
    if (!user_id || !type || !date) {
      return res.status(400).json({ success: false, message: 'User ID, tipe, dan tanggal wajib diisi!' });
    }

    let attachmentUrl = null;

    // Jika ada file lampiran (surat dokter / foto bukti)
    if (req.file) {
      const safeOriginalName = sanitizeFileName(req.file.originalname || 'attachment.jpg');
      const fileName = `leaves/leave-${Date.now()}-${safeOriginalName}`;

      await s3Client.send(new PutObjectCommand({
        Bucket: bucketName,
        Key: fileName,
        Body: req.file.buffer,
        ContentType: req.file.mimetype,
      }));

      attachmentUrl = `${publicDomain}/${bucketName}/${fileName}`;
    }

    // Simpan data pengajuan ke database tabel leave_permits
    const query = `
      INSERT INTO leave_permits (user_id, type, date, reason, attachment_path, status)
      VALUES (?, ?, ?, ?, ?, 'pending')
    `;

    // Menggunakan reason atau string kosong jika tidak disertakan
    await db.query(query, [user_id, type, date, reason || '', attachmentUrl]);

    return res.status(200).json({
      success: true,
      message: 'Pengajuan izin/sakit berhasil dikirim dan menunggu persetujuan.',
      data: {
        user_id,
        type,
        date,
        reason: reason || '',
        attachment: attachmentUrl
      }
    });
  } catch (error) {
    console.error('❌ LEAVE PERMIT ERROR:', error);
    return res.status(500).json({ success: false, message: `Gagal memproses pengajuan: ${error.message}` });
  }
};

// 2. Fungsi Mengambil Riwayat Pengajuan Izin / Sakit Siswa
exports.getStudentLeavePermits = async (req, res) => {
  try {
    const { userId } = req.params;

    if (!userId) {
      return res.status(400).json({ success: false, message: 'ID user wajib diisi.' });
    }

    const query = `
      SELECT
        lp.id,
        lp.user_id,
        lp.type,
        lp.date,
        DATE_FORMAT(lp.date, '%d-%m-%Y') AS formatted_date,
        lp.reason,
        lp.attachment_path,
        lp.status,
        lp.created_at
      FROM leave_permits lp
      WHERE lp.user_id = ?
      ORDER BY lp.date DESC
    `;

    const [rows] = await db.query(query, [userId]);
    return res.json({ success: true, data: rows });
  } catch (error) {
    console.error('❌ Error get student leave permits:', error);
    return res.status(500).json({ success: false, message: error.message });
  }
};

// 3. Fungsi Mengambil Daftar Pengajuan Pending (Admin)
exports.getPendingLeaves = async (req, res) => {
  try {
    const query = `
      SELECT lp.id, lp.user_id, u.name AS student_name, u.nis_nip AS nisn, 
      COALESCE(c.name, '-') AS class_name, lp.type, lp.date, 
      DATE_FORMAT(lp.date, '%d-%m-%Y') AS formatted_date, 
      lp.reason, lp.attachment_path, lp.status, lp.created_at
      FROM leave_permits lp
      JOIN users u ON lp.user_id = u.id
      LEFT JOIN classes c ON u.class_id = c.id
      WHERE LOWER(lp.status) = 'pending'
      ORDER BY lp.created_at DESC
    `;
    const [rows] = await db.query(query);
    return res.json({ success: true, data: rows });
  } catch (error) {
    console.error('❌ Error get pending leaves:', error);
    return res.status(500).json({ success: false, message: error.message });
  }
};

// 4. Fungsi Memperbarui Status Izin / Sakit (Admin Approve/Reject)
exports.updateLeavePermitStatus = async (req, res) => {
  try {
    const { permit_id, status } = req.body;

    if (!['approved', 'rejected'].includes(status)) {
      return res.status(400).json({ success: false, message: 'Status tidak valid.' });
    }

    await db.query(
      'UPDATE leave_permits SET status = ? WHERE id = ?', 
      [status, permit_id]
    );

    return res.status(200).json({
      success: true,
      message: `Pengajuan izin berhasil ${status === 'approved' ? 'disetujui' : 'ditolak'}.`,
    });
  } catch (error) {
    console.error('❌ Error Update Permit Status:', error);
    return res.status(500).json({ success: false, message: `Gagal memperbarui status: ${error.message}` });
  }
};