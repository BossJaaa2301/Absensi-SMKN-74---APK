const db = require('../config/database');

// 1. GET: Rekap / Statistik Dashboard Admin
const getAdminDashboardStats = async (req, res) => {
  try {
    const [totalStudents] = await db.query('SELECT COUNT(*) AS total FROM users WHERE role = "siswa"');
    const [totalClasses] = await db.query('SELECT COUNT(*) AS total FROM classes');
    const [totalSchedules] = await db.query('SELECT COUNT(*) AS total FROM kbm');

    return res.status(200).json({
      success: true,
      data: {
        students_count: totalStudents[0].total,
        classes_count: totalClasses[0].total,
        schedules_count: totalSchedules[0].total,
      }
    });
  } catch (error) {
    console.error('❌ Error Admin Stats:', error);
    return res.status(500).json({ success: false, message: 'Gagal memuat statistik admin.' });
  }
};

// 2. GET: Mengambil data QR siswa untuk Dashboard Admin
const getAdminStudentsQr = async (req, res) => {
  try {
    // Menggunakan kolom 'nis_nip' dan 'c.name as class_name' yang sesuai dengan struktur database Anda
    const [students] = await db.query(`
      SELECT 
        u.id, 
        u.name, 
        u.nis_nip AS nis, 
        u.class_id,
        c.name AS class_name
      FROM users u
      LEFT JOIN classes c ON u.class_id = c.id
      WHERE u.role IN ('siswa', 'student')
    `);

    return res.status(200).json({
      success: true,
      message: 'Berhasil mengambil data QR siswa',
      data: students
    });
  } catch (error) {
    console.error('❌ Error Get Admin Students QR:', error);
    return res.status(500).json({ success: false, message: 'Gagal mengambil data QR siswa: ' + error.message });
  }
};

module.exports = { 
  getAdminDashboardStats, 
  getAdminStudentsQr 
};