const db = require('../config/database');

// Helper untuk validasi format jam ketat (HH:MM atau HH.MM) dari 00:00 sampai 23:59
const isValidTimeFormat = (timeStr) => {
  if (!timeStr) return false;
  const timeRegex = /^([0-1]?[0-9]|2[0-3])[\.:][0-5][0-9]$/;
  return timeRegex.hasMatch ? timeRegex.hasMatch(timeStr.trim()) : timeRegex.test(timeStr.trim());
};

// 1. GET: Mengambil Jadwal Berdasarkan Class ID (Untuk Siswa)
const getKbmByClass = async (req, res) => {
  try {
    const { classId } = req.params;

    if (!classId) {
      return res.status(400).json({ success: false, message: 'Class ID tidak valid!' });
    }

    const query = `
      SELECT k.*, c.name AS class_name, u.name AS teacher_name, u.nis_nip AS teacher_nip 
      FROM kbm k
      JOIN classes c ON k.class_id = c.id
      LEFT JOIN users u ON k.teacher_id = u.id
      WHERE k.class_id = ?
      ORDER BY FIELD(k.day, 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'), k.start_time ASC
    `;

    const [rows] = await db.query(query, [classId]);

    return res.status(200).json({
      success: true,
      message: 'Berhasil mengambil data jadwal KBM',
      data: rows,
    });
  } catch (error) {
    console.error('❌ Error Get KBM By Class:', error);
    return res.status(500).json({ success: false, message: 'Gagal memuat jadwal KBM dari server.' });
  }
};

// 2. POST: Menambah Jadwal KBM Baru (Untuk Admin - Dilengkapi Validasi Anti-Redundan & Bentrok Jam)
const createKbm = async (req, res) => {
  try {
    let { class_id, teacher_id, subject_name, subject_code, jam_ke, day, start_time, end_time, academic_year } = req.body;

    if (!class_id || !subject_name || !day || !start_time || !end_time) {
      return res.status(400).json({ 
        success: false, 
        message: 'Field wajib (class_id, subject_name, day, start_time, end_time) harus diisi!' 
      });
    }

    // Penyesuaian otomatis untuk opsi khusus (Upacara, Pembiasan Pagi, Istirahat, Ishoma)
    const upperSubject = subject_name.trim().toUpperCase();
    
    if (upperSubject.includes('UPACARA')) {
      subject_name = 'UPACARA PENGIBARAN BENDERA';
      subject_code = subject_code || '-';
      jam_ke = '0'; // Masuk ke Jam Ke-0
      start_time = start_time || '06:30';
      end_time = end_time || '07:30';
    } else if (upperSubject.includes('PEMBIASAAN')) {
      subject_name = 'Kegiatan Rutin Pembiasaan Pagi';
      subject_code = subject_code || '-';
      jam_ke = '0'; // Masuk ke Jam Ke-0
      start_time = start_time || '06:30';
      end_time = end_time || '07:30';
    } else if (upperSubject === 'ISTIRAHAT') {
      subject_name = 'ISTIRAHAT';
      subject_code = '-';
      jam_ke = jam_ke || 'Istirahat';
      start_time = '09:45';
      end_time = '10:05';
    } else if (upperSubject === 'PRAMUKA / RAPAT GURU') {
      subject_name = 'PRAMUKA / RAPAT GURU';
      subject_code = '-';
      jam_ke = jam_ke || 'pramuka / rapat guru';
      start_time = '13:45';
      end_time = '15:00';
    } else if (upperSubject === 'ISHOMA') {
      subject_name = 'ISHOMA';
      subject_code = '-';
      jam_ke = jam_ke || 'Ishoma';
      start_time = '12:30';
      end_time = '13:30';
    }

    // Validasi ketat format jam mulai & jam selesai untuk menolak input teks acak/sampah
    if (!isValidTimeFormat(start_time) || !isValidTimeFormat(end_time)) {
      return res.status(400).json({
        success: false,
        message: 'Format jam mulai atau jam selesai tidak valid! Gunakan format HH:MM (contoh: 06.30 atau 06:30).',
      });
    }

    // Standarisasi pemisah jam menggunakan titik dua (:) untuk database
    const formattedStartTime = start_time.replace('.', ':');
    const formattedEndTime = end_time.replace('.', ':');

    // =========================================================================
    // VALIDASI PENCEGAHAN DUPLIKASI / REDUNDAN & BENTROK WAKTU (DI SISI BACKEND)
    // =========================================================================
    
    // 1. Cek duplikasi Jam Ke pada kelas dan hari yang sama (jika jam_ke diisi)
    if (jam_ke) {
      const [existingJamKe] = await db.query(
        'SELECT id FROM kbm WHERE class_id = ? AND day = ? AND jam_ke = ?',
        [class_id, day, jam_ke]
      );
      if (existingJamKe.length > 0) {
        return res.status(400).json({
          success: false,
          message: `Jam ke "${jam_ke}" sudah terdaftar pada kelas dan hari ${day} tersebut!`,
        });
      }
    }

    // 2. Cek bentrok waktu mulai (start_time) yang sama pada kelas dan hari yang sama
    const [existingTime] = await db.query(
      'SELECT id FROM kbm WHERE class_id = ? AND day = ? AND start_time = ?',
      [class_id, day, formattedStartTime]
    );
    if (existingTime.length > 0) {
      return res.status(400).json({
        success: false,
        message: `Waktu mulai "${formattedStartTime}" sudah terisi jadwal lain di kelas dan hari ${day} yang sama!`,
      });
    }

    // 3. Cek bentrok rentang waktu (overlap time) agar tidak ada jadwal bertumpuk
    const [overlapping] = await db.query(
      `SELECT id FROM kbm 
       WHERE class_id = ? AND day = ? 
       AND ((? < end_time) AND (? > start_time))`,
      [class_id, day, formattedStartTime, formattedEndTime]
    );
    if (overlapping.length > 0) {
      return res.status(400).json({
        success: false,
        message: 'Rentang waktu jadwal bentrok atau bertumpang tindih dengan jadwal KBM yang sudah ada!',
      });
    }

    // Proses Insert ke Database
    const query = `
      INSERT INTO kbm (class_id, teacher_id, subject_name, subject_code, jam_ke, day, start_time, end_time, academic_year)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    `;

    const [result] = await db.query(query, [
      class_id,
      teacher_id || null,
      subject_name,
      subject_code || null,
      jam_ke || 'Jam Ke-1',
      day,
      formattedStartTime,
      formattedEndTime,
      academic_year || '2026/2027',
    ]);

    return res.status(201).json({
      success: true,
      message: 'Jadwal KBM berhasil ditambahkan.',
      data: { id: result.insertId, ...req.body },
    });
  } catch (error) {
    console.error('❌ Error Create KBM:', error);
    return res.status(500).json({ success: false, message: 'Gagal menambahkan jadwal KBM.' });
  }
};

// 3. PUT: Mengubah / Update Jadwal KBM (Untuk Admin - Dilengkapi Validasi Anti-Redundan)
const updateKbm = async (req, res) => {
  try {
    const { id } = req.params;
    let { class_id, teacher_id, subject_name, subject_code, jam_ke, day, start_time, end_time, academic_year } = req.body;

    const [existing] = await db.query('SELECT * FROM kbm WHERE id = ?', [id]);
    if (existing.length === 0) {
      return res.status(404).json({ success: false, message: 'Jadwal KBM tidak ditemukan.' });
    }

    // Gunakan data lama jika field tertentu tidak dikirimkan saat update
    const currentData = existing[0];
    const targetClassId = class_id || currentData.class_id;
    const targetDay = day || currentData.day;
    const targetJamKe = jam_ke || currentData.jam_ke;

    // Penyesuaian otomatis jika di-update menjadi Kegiatan Khusus / Istirahat
    const upperSubject = subject_name ? subject_name.trim().toUpperCase() : '';
    
    if (upperSubject.includes('UPACARA')) {
      subject_name = 'UPACARA PENGIBARAN BENDERA';
      subject_code = subject_code || '-';
      jam_ke = '0'; // Masuk ke Jam Ke-0
      start_time = start_time || '06:30';
      end_time = end_time || '07:30';
    } else if (upperSubject.includes('PEMBIASAN')) {
      subject_name = 'Kegiatan Rutin Pembiasaan Pagi';
      subject_code = subject_code || '-';
      jam_ke = '0'; // Masuk ke Jam Ke-0
      start_time = start_time || '06:30';
      end_time = end_time || '07:30';
    } else if (upperSubject === 'ISTIRAHAT') {
      subject_name = 'ISTIRAHAT';
      subject_code = '-';
      jam_ke = 'Istirahat';
      start_time = '09:45';
      end_time = '10:05';
    } else if (upperSubject === 'RAPAT GURU / PRAMUKA') {
      subject_name = 'RAPAT GURU / PRAMUKA';
      subject_code = '-';
      jam_ke = 'pramuka / rapat guru';
      start_time = '13:45';
      end_time = '15:00';
    } else if (upperSubject === 'ISHOMA') {
      subject_name = 'ISHOMA';
      subject_code = '-';
      jam_ke = 'Ishoma';
      start_time = '12:30';
      end_time = '13:30';
    }

    // Validasi ketat format jam mulai & jam selesai saat update jika diisi
    let formattedStartTime = currentData.start_time;
    let formattedEndTime = currentData.end_time;

    if (start_time && end_time) {
      if (!isValidTimeFormat(start_time) || !isValidTimeFormat(end_time)) {
        return res.status(400).json({
          success: false,
          message: 'Format jam mulai atau jam selesai tidak valid! Gunakan format HH:MM (contoh: 06.30 atau 06:30).',
        });
      }
      formattedStartTime = start_time.replace('.', ':');
      formattedEndTime = end_time.replace('.', ':');
    }

    // =========================================================================
    // VALIDASI PENCEGAHAN DUPLIKASI SAAT UPDATE (Kecuali untuk ID miliknya sendiri)
    // =========================================================================

    // 1. Cek duplikasi Jam Ke
    if (targetJamKe) {
      const [existingJamKe] = await db.query(
        'SELECT id FROM kbm WHERE class_id = ? AND day = ? AND jam_ke = ? AND id != ?',
        [targetClassId, targetDay, targetJamKe, id]
      );
      if (existingJamKe.length > 0) {
        return res.status(400).json({
          success: false,
          message: `Jam ke "${targetJamKe}" sudah digunakan oleh jadwal lain pada kelas dan hari tersebut!`,
        });
      }
    }

    // 2. Cek duplikasi / bentrok waktu mulai (start_time) - dioptimalkan dengan mengabaikan ID sendiri
    const [existingTime] = await db.query(
      'SELECT id FROM kbm WHERE class_id = ? AND day = ? AND start_time = ? AND id != ?',
      [targetClassId, targetDay, formattedStartTime, id]
    );
    if (existingTime.length > 0) {
      return res.status(400).json({
        success: false,
        message: `Waktu mulai "${formattedStartTime}" sudah terisi jadwal lain di kelas dan hari yang sama!`,
      });
    }

    // 3. Cek bentrok rentang waktu (overlap) saat update dengan pengecualian ID miliknya sendiri
    const [overlapping] = await db.query(
      `SELECT id FROM kbm 
       WHERE class_id = ? AND day = ? AND id != ?
       AND ((? < end_time) AND (? > start_time))`,
      [targetClassId, targetDay, id, formattedStartTime, formattedEndTime]
    );
    if (overlapping.length > 0) {
      return res.status(400).json({
        success: false,
        message: 'Rentang waktu jadwal yang diubah bentrok dengan jadwal KBM lain!',
      });
    }

    // Proses Update ke Database
    const query = `
      UPDATE kbm 
      SET class_id = ?, teacher_id = ?, subject_name = ?, subject_code = ?, jam_ke = ?, day = ?, start_time = ?, end_time = ?, academic_year = ?
      WHERE id = ?
    `;

    await db.query(query, [
      targetClassId,
      teacher_id !== undefined ? teacher_id : currentData.teacher_id,
      subject_name || currentData.subject_name,
      subject_code !== undefined ? subject_code : currentData.subject_code,
      targetJamKe,
      targetDay,
      formattedStartTime,
      formattedEndTime,
      academic_year || currentData.academic_year,
      id,
    ]);

    return res.status(200).json({
      success: true,
      message: 'Jadwal KBM berhasil diperbarui.',
    });
  } catch (error) {
    console.error('❌ Error Update KBM:', error);
    return res.status(500).json({ success: false, message: 'Gagal memperbarui jadwal KBM.' });
  }
};

// 4. DELETE: Menghapus Jadwal KBM (Untuk Admin)
const deleteKbm = async (req, res) => {
  try {
    const { id } = req.params;

    const [existing] = await db.query('SELECT id FROM kbm WHERE id = ?', [id]);
    if (existing.length === 0) {
      return res.status(404).json({ success: false, message: 'Jadwal KBM tidak ditemukan.' });
    }

    await db.query('DELETE FROM kbm WHERE id = ?', [id]);

    return res.status(200).json({
      success: true,
      message: 'Jadwal KBM berhasil dihapus.',
    });
  } catch (error) {
    console.error('❌ Error Delete KBM:', error);
    return res.status(500).json({ success: false, message: 'Gagal menghapus jadwal KBM.' });
  }
};

module.exports = {
  getKbmByClass,
  createKbm,
  updateKbm,
  deleteKbm,
};