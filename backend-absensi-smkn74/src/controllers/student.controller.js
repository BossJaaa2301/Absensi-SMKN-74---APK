const db = require('../config/database');
const bcrypt = require('bcrypt');
const xss = require('xss');

// Fungsi: Admin Menambahkan Siswa Baru (Sinkronisasi Tabel students & users)
const addStudent = async (req, res) => {
  const connection = await db.getConnection();
  try {
    // --- DEBUG LOG ---
    console.log('📥 DATA MASUK KE ADD STUDENT:', req.body);
    // -----------------

    await connection.beginTransaction();

    let { nis, name, email, password, class_id, gender } = req.body;

    // Sanitasi input dasar
    nis = xss(String(nis || '').trim());
    name = xss(String(name || '').trim());
    email = xss(String(email || '').trim());
    password = String(password || '').trim();

    if (!nis || !name || !password || !class_id) {
      console.log('❌ Validasi Gagal: Data tidak lengkap', { nis, name, password: password ? 'ADA' : 'KOSONG', class_id });
      return res.status(400).json({ 
        success: false, 
        message: 'NIS, Nama, Password, dan Kelas wajib diisi.' 
      });
    }

    // 1. Masukkan data ke tabel students
    await connection.query(
      'INSERT INTO students (nis, name, class_id, gender) VALUES (?, ?, ?, ?)',
      [nis, name, class_id, gender || 'L']
    );
    console.log('✅ Sukses insert ke tabel students');

    // 2. Hash password menggunakan bcrypt untuk keamanan akun
    const hashedPassword = await bcrypt.hash(password, 10);

    // 3. Masukkan juga ke tabel users agar akun tersebut bisa dipakai LOGIN di aplikasi
    await connection.query(
      'INSERT INTO users (nis_nip, name, email, password, role, class_id) VALUES (?, ?, ?, ?, ?, ?)',
      [nis, name, email || null, hashedPassword, 'siswa', class_id]
    );
    console.log('✅ Sukses insert ke tabel users');

    await connection.commit();
    connection.release();

    return res.status(201).json({
      success: true,
      message: 'Siswa berhasil didaftarkan dan akun login siap digunakan.',
    });

  } catch (error) {
    await connection.rollback();
    connection.release();
    console.error('❌ ERROR DETAIL SAAT TAMBAH SISWA:', error); // Lihat error asli di sini!
    
    if (error.code === 'ER_DUP_ENTRY') {
      return res.status(400).json({ 
        success: false, 
        message: 'NIS atau Email sudah terdaftar di sistem.' 
      });
    }
    
    return res.status(500).json({ 
      success: false, 
      message: error.message 
    });
  }
};

module.exports = {
  addStudent,
};