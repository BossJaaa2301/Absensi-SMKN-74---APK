const db = require('../config/database');
const bcrypt = require('bcrypt');
const xss = require('xss');

// Fungsi: Admin Menambahkan Siswa Baru (Sinkronisasi Tabel students & users)
const addStudent = async (req, res) => {
  // ... (kode addStudent yang sudah ada tetap di sini) ...
};

// Fungsi: Admin Memperbarui Data Siswa (Sinkronisasi Tabel students & users)
const updateStudent = async (req, res) => {
  const connection = await db.getConnection();
  try {
    const { id } = req.params; // ID siswa yang sedang diedit dari URL parameter
    console.log(`📥 DATA MASUK KE UPDATE STUDENT (ID: ${id}):`, req.body);

    await connection.beginTransaction();

    let { nis, name, email, password, class_id, gender } = req.body;

    // Sanitasi input dasar
    nis = xss(String(nis || '').trim());
    name = xss(String(name || '').trim());
    email = xss(String(email || '').trim());
    password = String(password || '').trim();

    if (!nis || !name || !class_id) {
      await connection.rollback();
      connection.release();
      console.log('❌ Validasi Gagal: Data wajib tidak lengkap', { nis, name, class_id });
      return res.status(400).json({ 
        success: false, 
        message: 'NIS, Nama, dan Kelas wajib diisi.' 
      });
    }

    // 1. Ambil data siswa lama untuk mengetahui NIS lama (sebagai penghubung ke tabel users)
    const [oldStudentRows] = await connection.query('SELECT * FROM students WHERE id = ?', [id]);
    if (oldStudentRows.length === 0) {
      await connection.rollback();
      connection.release();
      return res.status(404).json({ success: false, message: 'Data siswa tidak ditemukan.' });
    }
    const oldNis = oldStudentRows[0].nis;

    // 2. Cek duplikasi NIS di tabel students (pastikan NIS baru tidak dipakai oleh siswa lain selain ID ini)
    const [dupStudent] = await connection.query(
      'SELECT id FROM students WHERE nis = ? AND id != ?',
      [nis, id]
    );
    if (dupStudent.length > 0) {
      await connection.rollback();
      connection.release();
      return res.status(400).json({ 
        success: false, 
        message: 'NIS sudah digunakan oleh siswa lain.' 
      });
    }

    // 3. Cek duplikasi Email di tabel users (jika email diisi dan dipakai oleh user lain)
    if (email) {
      const [dupEmail] = await connection.query(
        'SELECT id FROM users WHERE email = ? AND nis_nip != ?',
        [email, oldNis]
      );
      if (dupEmail.length > 0) {
        await connection.rollback();
        connection.release();
        return res.status(400).json({ 
          success: false, 
          message: 'Email sudah terdaftar oleh pengguna lain.' 
        });
      }
    }

    // 4. Update data ke tabel students
    await connection.query(
      'UPDATE students SET nis = ?, name = ?, class_id = ?, gender = ? WHERE id = ?',
      [nis, name, class_id, gender || 'L', id]
    );
    console.log('✅ Sukses update tabel students');

    // 5. Update data ke tabel users menggunakan `WHERE nis_nip = oldNis` secara spesifik (Tanpa OR)
    if (password) {
      const hashedPassword = await bcrypt.hash(password, 10);
      await connection.query(
        'UPDATE users SET nis_nip = ?, name = ?, email = ?, password = ?, class_id = ? WHERE nis_nip = ?',
        [nis, name, email || null, hashedPassword, class_id, oldNis]
      );
    } else {
      await connection.query(
        'UPDATE users SET nis_nip = ?, name = ?, email = ?, class_id = ? WHERE nis_nip = ?',
        [nis, name, email || null, class_id, oldNis]
      );
    }
    console.log('✅ Sukses update tabel users');

    await connection.commit();
    connection.release();

    return res.status(200).json({
      success: true,
      message: 'Data siswa dan akun login berhasil diperbarui.',
    });

  } catch (error) {
    await connection.rollback();
    connection.release();
    
    // Debug detail error SQL di terminal
    console.error('❌ ERROR DETAIL SAAT UPDATE SISWA:', {
      code: error.code,
      errno: error.errno,
      sqlMessage: error.sqlMessage,
      sql: error.sql
    });
    
    if (error.code === 'ER_DUP_ENTRY') {
      return res.status(400).json({ 
        success: false, 
        message: `Duplikat terdeteksi pada database: ${error.sqlMessage}` 
      });
    }
    
    return res.status(500).json({ 
      success: false, 
      message: error.message 
    });
  }
};

// Fungsi: Admin Menghapus Data Siswa (Sinkronisasi Tabel students & users)
const deleteStudent = async (req, res) => {
  const connection = await db.getConnection();
  try {
    const { id } = req.params; // ID siswa dari URL parameter (/admin/students/:id)
    console.log(`🗑️ DATA MASUK KE DELETE STUDENT (ID: ${id})`);

    await connection.beginTransaction();

    // 1. Ambil data siswa terlebih dahulu untuk mendapatkan NIS/nis_nip sebagai acuan hapus di tabel users
    const [studentRows] = await connection.query('SELECT * FROM students WHERE id = ?', [id]);
    if (studentRows.length === 0) {
      await connection.rollback();
      connection.release();
      return res.status(404).json({ 
        success: false, 
        message: 'Data siswa tidak ditemukan.' 
      });
    }

    const studentNis = studentRows[0].nis;

    // 2. Hapus data dari tabel students
    await connection.query('DELETE FROM students WHERE id = ?', [id]);
    console.log('✅ Sukses hapus data dari tabel students');

    // 3. Hapus data akun login terkait di tabel users berdasarkan nis_nip
    await connection.query('DELETE FROM users WHERE nis_nip = ?', [studentNis]);
    console.log('✅ Sukses hapus data dari tabel users');

    await connection.commit();
    connection.release();

    return res.status(200).json({
      success: true,
      message: 'Data siswa dan akun login berhasil dihapus.',
    });

  } catch (error) {
    await connection.rollback();
    connection.release();

    console.error('❌ ERROR DETAIL SAAT HAPUS SISWA:', {
      code: error.code,
      errno: error.errno,
      sqlMessage: error.sqlMessage,
      sql: error.sql
    });

    return res.status(500).json({ 
      success: false, 
      message: error.message 
    });
  }
};

module.exports = {
  addStudent,
  updateStudent,
  deleteStudent,
};