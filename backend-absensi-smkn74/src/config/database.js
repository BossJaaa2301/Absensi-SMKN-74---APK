// (Fungsi: Koneksi MySQL Pool & Tes Koneksi)

const mysql = require('mysql2/promise');
require('dotenv').config();

const db = mysql.createPool({
  host: process.env.DB_HOST || '127.0.0.1',
  port: parseInt(process.env.DB_PORT || '3306', 10),
  user: process.env.DB_USER || 'root',
  password: String(process.env.DB_PASSWORD ?? process.env.DB_PASS ?? ''),
  database: process.env.DB_NAME || 'db_absensi_smkn74',
  timezone: '+07:00', // ⬅️ Tambahan untuk kunci zona waktu ke WIB (GMT+7)
  waitForConnections: true,
  connectionLimit: 10,
  queueLimit: 0,
});

(async () => {
  try {
    const connection = await db.getConnection();
    console.log('✅ Berhasil terhubung ke Database MySQL!');
    connection.release();
  } catch (error) {
    console.error('❌ Gagal terhubung ke Database MySQL:', error.message);
  }
})();

module.exports = db;