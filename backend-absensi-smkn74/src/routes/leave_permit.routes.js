// ============================================================
// ENDPOINT: SISWA MENGIRIM PENGAJUAN IZIN / SAKIT (DENGAN DUKUNGAN LAMPIRAN)
// ============================================================
router.post('/leave-permit/submit', async (req, res) => {
  try {
    const user_id = sanitizeInput(req.body.user_id);
    const type = sanitizeInput(req.body.type); // 'izin' atau 'sakit'
    const date = sanitizeInput(req.body.date); // format YYYY-MM-DD
    const reason = sanitizeInput(req.body.reason);
    
    // Ambil path lampiran jika ada file yang diunggah dari aplikasi Flutter
    let attachment_path = null;
    if (req.file) {
      attachment_path = `${req.protocol}://${req.get('host')}/bucket-absensi-smkn74/leaves/${req.file.filename}`;
    }

    const query = `
      INSERT INTO leave_permits (user_id, type, date, reason, attachment_path, status, created_at)
      VALUES (?, ?, ?, ?, ?, 'pending', NOW())
    `;
    await db.query(query, [user_id, type, date, reason, attachment_path]);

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
// ENDPOINT: ADMIN / GURU MELIHAT DAFTAR PERMINTAAN PENDING
// ============================================================
router.get('/admin/leave-permits', verifyAdmin, async (req, res) => {
  try {
    const query = `
      SELECT lp.id, lp.user_id, u.name AS student_name, u.nis_nip AS nisn,
      COALESCE(c.name, '-') AS class_name, lp.type, 
      DATE_FORMAT(lp.date, '%d-%m-%Y') AS formatted_date, lp.reason, lp.status, lp.attachment_path
      FROM leave_permits lp
      JOIN users u ON lp.user_id = u.id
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

// ============================================================
// ENDPOINT: ADMIN / GURU APPROVE ATAU REJECT IZIN
// ============================================================
router.put('/admin/leave-permit/update-status', verifyAdmin, async (req, res) => {
  try {
    const permitId = sanitizeInput(String(req.body.permit_id));
    const status = sanitizeInput(req.body.status); // 'approved' atau 'rejected'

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
    return res.status(500).json({ success: false, message: 'Gagal memperbarui status.', error: error.message });
  }
});