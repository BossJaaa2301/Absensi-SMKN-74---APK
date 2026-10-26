// (Fungsi: Proses Check-in, Check-out, History, Summary Rekap, & Laporan Rekap Kelas Real-Time Harian/Mingguan/Bulanan)

const db = require('../config/database');

// Fungsi helper sederhana untuk membersihkan string dari potensi script berbahaya (XSS prevention pada respons)
const sanitizeInput = (input) => {
  if (typeof input !== 'string') return input;
  return input
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#x27;')
    .replace(/\//g, '&#x2F;');
};

// 1. Fungsi Check-in dengan Validasi Jam Masuk, Sesi Keluar, Radius, & Alpha Otomatis (Aman SQL Injection)
const checkIn = async (req, res) => {
  const user_id = sanitizeInput(String(req.body.user_id || ''));
  const device_id = sanitizeInput(String(req.body.device_id || ''));
  const latitude = req.body.latitude;
  const longitude = req.body.longitude;
  const distance_meters = req.body.distance_meters;

  // Validasi Radius Maksimal 120 Meter
  const distanceVal = parseFloat(distance_meters || '0');
  if (distanceVal > 120.0) {
    return res.status(400).json({
      success: false,
      message: `Absen Tertolak! Posisi Anda ${Math.round(distanceVal)}m di luar radius maksimal 120 meter SMKN 74 Jakarta.`,
    });
  }

  // Dapatkan waktu akurat berbasis zona waktu Asia/Jakarta (WIB)
  const now = new Date();
  const options = { timeZone: 'Asia/Jakarta', hour12: false, year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit' };
  const formatter = new Intl.DateTimeFormat('en-GB', options);
  const parts = formatter.formatToParts(now);
  
  const year = parts.find(p => p.type === 'year').value;
  const month = parts.find(p => p.type === 'month').value;
  const day = parts.find(p => p.type === 'day').value;
  const today = `${year}-${month}-${day}`; // Format YYYY-MM-DD WIB

  const currentHour = parseInt(parts.find(p => p.type === 'hour').value, 10);
  const currentMinute = parseInt(parts.find(p => p.type === 'minute').value, 10);
  const currentSecond = parts.find(p => p.type === 'second').value;
  const timeString = `${currentHour.toString().padStart(2, '0')}:${currentMinute.toString().padStart(2, '0')}:${currentSecond}`;

  const totalMinutesNow = currentHour * 60 + currentMinute;

  // Konvensi Waktu dalam Menit dari pukul 00:00 WIB
  const timeStartLimit = 6 * 60;      // 06:00 WIB
  const timeNormalLimit = 6 * 60 + 30; // 06:30 WIB
  const timeMaxLateLimit = 7 * 60;     // 07:00 WIB
  const sessionOutStart = 15 * 60;     // 15:00 WIB
  const sessionOutEnd = 17 * 60;       // 17:00 WIB

  // Validasi: Belum jam 06:00 WIB pagi
  if (totalMinutesNow < timeStartLimit) {
    return res.status(400).json({ 
      success: false, 
      message: 'Sesi absensi belum dibuka. Pembukaan absensi mulai pukul 06:00 WIB.' 
    });
  }

  // Validasi Sesi Absen Keluar (15:00 - 17:00 WIB)
  if (totalMinutesNow >= sessionOutStart && totalMinutesNow <= sessionOutEnd) {
    return res.status(400).json({
      success: false,
      message: 'Saat ini adalah sesi absensi keluar (15:00 - 17:00 WIB). Gunakan menu absen keluar.'
    });
  }

  // Jika lewat dari jam 17:00 WIB
  if (currentHour >= 17) {
    return res.status(400).json({ 
      success: false, 
      message: 'Sesi absensi hari ini telah ditutup.' 
    });
  }

  try {
    // Validasi User ID atau NIS/NIP menggunakan Parameter Binding (Aman dari SQL Injection)
    const [userRows] = await db.query(
      'SELECT id, name, nis_nip FROM users WHERE TRIM(CAST(id AS CHAR)) = TRIM(?) OR TRIM(nis_nip) = TRIM(?)', 
      [user_id, user_id]
    );
    if (userRows.length === 0) {
      return res.status(404).json({ success: false, message: 'QR Code / User ID Tidak Valid!' });
    }

    const student = userRows[0];

    // Mencegah absen 2x pada hari yang sama
    const [existing] = await db.query(
      'SELECT id, status FROM attendances WHERE user_id = ? AND date = ?', 
      [student.id, today]
    );
    if (existing.length > 0) {
      return res.status(400).json({ 
        success: false, 
        message: `Siswa an. ${student.name} sudah melakukan absensi hari ini dengan status: ${existing[0].status.toUpperCase()}` 
      });
    }

    // Tentukan Status Berdasarkan Aturan Waktu (Standarisasi string status 'alpha' agar konsisten)
    let attendanceStatus = 'hadir';
    let attendanceNotes = 'Tepat Waktu';

    if (totalMinutesNow > timeStartLimit && totalMinutesNow <= timeNormalLimit) {
      attendanceStatus = 'hadir';
      attendanceNotes = 'Tepat Waktu';
    } else if (totalMinutesNow > timeNormalLimit && totalMinutesNow <= timeMaxLateLimit) {
      const lateMinutes = totalMinutesNow - timeNormalLimit;
      attendanceStatus = 'hadir';
      attendanceNotes = `Terlambat ${lateMinutes} menit`;
    } else if (totalMinutesNow > timeMaxLateLimit) {
      attendanceStatus = 'alpha';
      attendanceNotes = `Terlambat pukul ${timeString} WIB - Otomatis Alfa`;
    }

    // Menyimpan data absensi dengan Prepared Statement (Aman SQL Injection)
    await db.query(`
      INSERT INTO attendances (user_id, date, check_in_time, status, notes, latitude, longitude, distance_meters, device_id, selfie_path, created_at, updated_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, NOW(), NOW())
    `, [student.id, today, timeString, attendanceStatus, attendanceNotes, latitude, longitude, distanceVal, device_id || 'SCANNER_APP']);

    if (attendanceStatus === 'alpha') {
      return res.status(200).json({
        success: false,
        is_alpha: true,
        message: `Absen Tercatat Alfa! Scan pukul ${timeString} WIB melewati batas jam 07:00 WIB.`,
        student_name: student.name,
        notes: attendanceNotes,
      });
    }

    return res.status(201).json({
      success: true,
      message: `Absensi Berhasil! Siswa ${student.name} dicatat HADIR (${attendanceNotes}).`,
      student_name: student.name,
      notes: attendanceNotes,
    });
  } catch (error) {
    console.error('❌ Error Check-in:', error);
    return res.status(500).json({ success: false, message: `Gagal Memproses Absensi: ${error.message}` });
  }
};

// 1.1. Fungsi Check-out (Absen Keluar)
const checkOut = async (req, res) => {
  const user_id = sanitizeInput(String(req.body.user_id || ''));
  const latitude = req.body.latitude;
  const longitude = req.body.longitude;
  const distance_meters = req.body.distance_meters;

  const distanceVal = parseFloat(distance_meters || '0');
  if (distanceVal > 120.0) {
    return res.status(400).json({
      success: false,
      message: `Absen Keluar Tertolak! Posisi Anda ${Math.round(distanceVal)}m di luar radius maksimal 120 meter SMKN 74 Jakarta.`,
    });
  }

  const now = new Date();
  const options = { timeZone: 'Asia/Jakarta', hour12: false, year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit' };
  const formatter = new Intl.DateTimeFormat('en-GB', options);
  const parts = formatter.formatToParts(now);
  
  const year = parts.find(p => p.type === 'year').value;
  const month = parts.find(p => p.type === 'month').value;
  const day = parts.find(p => p.type === 'day').value;
  const today = `${year}-${month}-${day}`;

  const currentHour = parseInt(parts.find(p => p.type === 'hour').value, 10);
  const currentMinute = parseInt(parts.find(p => p.type === 'minute').value, 10);
  const currentSecond = parts.find(p => p.type === 'second').value;
  const timeString = `${currentHour.toString().padStart(2, '0')}:${currentMinute.toString().padStart(2, '0')}:${currentSecond}`;

  const totalMinutesNow = currentHour * 60 + currentMinute;
  const sessionOutStart = 15 * 60; // 15:00 WIB
  const sessionOutEnd = 17 * 60;   // 17:00 WIB

  if (totalMinutesNow < sessionOutStart) {
    return res.status(400).json({ 
      success: false, 
      message: 'Sesi absen keluar belum dibuka. Absen keluar dimulai pukul 15:00 WIB.' 
    });
  }

  if (totalMinutesNow > sessionOutEnd) {
    return res.status(400).json({ 
      success: false, 
      message: 'Sesi absen keluar telah ditutup (Maksimal pukul 17:00 WIB).' 
    });
  }

  try {
    const [userRows] = await db.query(
      'SELECT id, name FROM users WHERE TRIM(CAST(id AS CHAR)) = TRIM(?) OR TRIM(nis_nip) = TRIM(?)', 
      [user_id, user_id]
    );
    if (userRows.length === 0) {
      return res.status(404).json({ success: false, message: 'QR Code / User ID Tidak Valid!' });
    }
    const student = userRows[0];

    const [attendanceRows] = await db.query(
      'SELECT id, status, check_out_time FROM attendances WHERE user_id = ? AND date = ?', 
      [student.id, today]
    );

    if (attendanceRows.length === 0) {
      return res.status(400).json({ 
        success: false, 
        message: `Siswa an. ${student.name} belum melakukan absen masuk hari ini.` 
      });
    }

    const attendanceRecord = attendanceRows[0];

    if (attendanceRecord.status.toLowerCase() === 'alpha') {
      return res.status(400).json({ 
        success: false, 
        message: `Absen Keluar Ditolak! Status kehadiran hari ini tercatat Alpha.` 
      });
    }

    if (attendanceRecord.check_out_time !== null) {
      return res.status(400).json({ 
        success: false, 
        message: `Siswa an. ${student.name} sudah melakukan absen keluar hari ini pada pukul ${attendanceRecord.check_out_time}.` 
      });
    }

    await db.query(`
      UPDATE attendances 
      SET check_out_time = ?, updated_at = NOW() 
      WHERE id = ?
    `, [timeString, attendanceRecord.id]);

    return res.status(200).json({
      success: true,
      message: `Absen Keluar Berhasil! Hati-hati di jalan, ${student.name}.`,
      student_name: student.name,
      check_out_time: timeString,
    });

  } catch (error) {
    console.error('❌ Error Check-out:', error);
    return res.status(500).json({ success: false, message: `Gagal Memproses Absen Keluar: ${error.message}` });
  }
};

// 2. Fungsi Mengambil Riwayat Absensi
const getHistory = async (req, res) => {
  const user_id = sanitizeInput(req.params.user_id);
  try {
    const query = `
      SELECT a.id, a.user_id, u.nis_nip AS nisn, u.name AS student_name,
      COALESCE(c.name, 'X Seni Karawitan') AS class_name,
      COALESCE(c.name, 'Seni Karawitan') AS major_name, 
      'SMKN 74 Jakarta' AS school_name,
      a.date,
      DATE_FORMAT(a.date, '%d-%m-%Y') AS formatted_date,
      COALESCE(a.check_in_time, '00:00:00') AS check_in_time, 
      a.check_out_time, a.status, a.distance_meters, a.selfie_path, a.notes
      FROM attendances a
      JOIN users u ON a.user_id = u.id
      LEFT JOIN classes c ON u.class_id = c.id
      WHERE a.user_id = ?
      ORDER BY a.date DESC, a.check_in_time DESC
    `;
    const [rows] = await db.query(query, [user_id]);
    return res.json({ success: true, data: rows });
  } catch (error) {
    console.error('❌ Error History:', error);
    return res.status(500).json({ success: false, message: error.message });
  }
};

// 3. Fungsi Rekapitulasi Ringkasan Kehadiran Bulan Ini (Hanya menghitung status riil 'alpha'/'alfa', tidak mencakup baris kosong)
const getAttendanceSummary = async (req, res) => {
  try {
    const userId = sanitizeInput(req.params.userId || req.params.user_id);

    if (!userId) {
      return res.status(400).json({ success: false, message: 'User ID tidak valid!' });
    }

    // Pencarian mapping ID yang valid (baik dari tabel users maupun students)
    const [userCheck] = await db.query(
      `SELECT u.id AS user_id FROM users u 
       LEFT JOIN students s ON TRIM(s.nis) = TRIM(u.nis_nip) 
       WHERE u.id = ? OR u.nis_nip = ? OR s.id = ?`, 
      [userId, userId, userId]
    );

    const actualUserId = userCheck.length > 0 ? userCheck[0].user_id : userId;

    // Dapatkan tanggal awal dan akhir bulan berjalan secara dinamis (Format YYYY-MM-DD)
    const now = new Date();
    const year = now.getFullYear();
    const month = String(now.getMonth() + 1).padStart(2, '0');
    const startDate = `${year}-${month}-01`;
    const lastDay = new Date(year, now.getMonth() + 1, 0).getDate();
    const endDate = `${year}-${month}-${lastDay}`;

    const [attendancesRows] = await db.query(`
      SELECT 
        SUM(CASE WHEN LOWER(status) = 'hadir' THEN 1 ELSE 0 END) AS hadir,
        SUM(CASE WHEN LOWER(status) IN ('alpha', 'alfa') THEN 1 ELSE 0 END) AS alpha,
        SUM(CASE WHEN LOWER(status) IN ('alpha', 'alfa') THEN 1 ELSE 0 END) AS alfa
      FROM attendances
      WHERE (user_id = ? OR user_id = ?) 
      AND date BETWEEN ? AND ?
    `, [userId, actualUserId, startDate, endDate]);

    const [leaveRows] = await db.query(`
      SELECT 
        SUM(CASE WHEN LOWER(type) = 'izin' THEN 1 ELSE 0 END) AS izin,
        SUM(CASE WHEN LOWER(type) = 'sakit' THEN 1 ELSE 0 END) AS sakit
      FROM leave_permits
      WHERE (user_id = ? OR user_id = ?) 
      AND date BETWEEN ? AND ? 
      AND LOWER(status) = 'approved'
    `, [userId, actualUserId, startDate, endDate]);

    const hadir = parseInt(attendancesRows[0]?.hadir || 0, 10);
    const alpha = parseInt(attendancesRows[0]?.alpha || 0, 10);
    const izin = parseInt(leaveRows[0]?.izin || 0, 10);
    const sakit = parseInt(leaveRows[0]?.sakit || 0, 10);

    return res.status(200).json({
      success: true,
      data: {
        hadir: hadir,
        izin: izin,
        sakit: sakit,
        alpha: alpha,
        alfa: alpha
      }
    });
  } catch (error) {
    console.error('❌ Error Attendance Summary:', error);
    return res.status(500).json({ success: false, message: 'Gagal memuat ringkasan absensi.' });
  }
};

// 4. PEMBARUAN: Fungsi Rekap Kehadiran Berdasarkan Kelas (Menggunakan Subquery Terisolasi untuk Harian, Mingguan, & Bulanan agar Aman dari ONLY_FULL_GROUP_BY)
const getClassAttendanceReport = async (req, res) => {
  try {
    const rawClassId = sanitizeInput(req.query.class_id || req.query.class_name || '');
    const periode = sanitizeInput(req.query.periode || 'harian').toLowerCase();
    const dateInput = sanitizeInput(req.query.date || req.query.tanggal || '');

    if (!rawClassId || !dateInput) {
      return res.status(400).json({ success: false, message: 'Parameter class_id dan date/tanggal wajib diisi!' });
    }

    // Parsing class_id menjadi Integer untuk memastikan konsistensi tipe data di sisi Flutter
    const classId = parseInt(rawClassId, 10);

    const [yearStr, monthStr, dayStr] = dateInput.split('-');
    const year = parseInt(yearStr, 10);
    const month = parseInt(monthStr, 10) - 1; 
    const day = parseInt(dayStr, 10);

    const targetDate = new Date(year, month, day);
    let startDate, endDate;

    if (periode === 'mingguan' || periode === 'weekly') {
      const dayOfWeek = targetDate.getDay();
      const diffToMonday = targetDate.getDate() - dayOfWeek + (dayOfWeek === 0 ? -6 : 1);
      
      const start = new Date(year, month, diffToMonday);
      const end = new Date(year, month, diffToMonday + 6);

      startDate = `${start.getFullYear()}-${String(start.getMonth() + 1).padStart(2, '0')}-${String(start.getDate()).padStart(2, '0')}`;
      endDate = `${end.getFullYear()}-${String(end.getMonth() + 1).padStart(2, '0')}-${String(end.getDate()).padStart(2, '0')}`;
    } else if (periode === 'bulanan' || periode === 'monthly') {
      const start = new Date(year, month, 1);
      const end = new Date(year, month + 1, 0);

      startDate = `${start.getFullYear()}-${String(start.getMonth() + 1).padStart(2, '0')}-${String(start.getDate()).padStart(2, '0')}`;
      endDate = `${end.getFullYear()}-${String(end.getMonth() + 1).padStart(2, '0')}-${String(end.getDate()).padStart(2, '0')}`;
    } else {
      startDate = dateInput;
      endDate = dateInput;
    }

    if (periode === 'harian' || periode === 'daily') {
      const query = `
        SELECT 
            s.id AS student_id,
            s.name AS student_name,
            COALESCE(s.nis_nip, '-') AS nisn,
            COALESCE(a.status, 'belum absen') AS status,
            COALESCE(a.check_in_time, '-') AS check_in_time,
            COALESCE(a.check_out_time, '-') AS check_out_time,
            COALESCE(a.notes, '-') AS notes
        FROM users s
        LEFT JOIN (
            SELECT sub.user_id, sub.status, sub.check_in_time, sub.check_out_time, sub.notes
            FROM attendances sub
            JOIN (
                SELECT MAX(id) AS max_id 
                FROM attendances 
                WHERE DATE(date) = ? 
                GROUP BY user_id
            ) latest ON sub.id = latest.max_id
        ) a ON s.id = a.user_id
        WHERE s.class_id = ? AND s.role IN ('student', 'siswa')
        ORDER BY s.name ASC;
      `;
      const [rows] = await db.query(query, [startDate, classId]);
      
      return res.status(200).json({
        success: true,
        class_id: classId,
        period_type: periode,
        target_date: startDate,
        count: rows.length,
        data: rows
      });
    } else {
      // PERBAIKAN MINGGUAN & BULANAN: Menggunakan subquery terisolasi tanpa klausa GROUP BY di level utama, sehingga sepenuhnya kompatibel dengan mode ONLY_FULL_GROUP_BY
      const query = `
        SELECT 
          s.id AS student_id,
          s.name AS student_name,
          COALESCE(s.nis_nip, '-') AS nisn,
          COALESCE(h.total_hadir, 0) AS total_hadir,
          COALESCE(l_izin.total_izin, 0) AS total_izin,
          COALESCE(l_sakit.total_sakit, 0) AS total_sakit,
          COALESCE(a_alpha.total_alpha, 0) AS total_alpha
        FROM users s
        LEFT JOIN (
          SELECT user_id, COUNT(DISTINCT id) AS total_hadir 
          FROM attendances 
          WHERE DATE_FORMAT(date, '%Y-%m-%d') BETWEEN ? AND ? AND LOWER(status) = 'hadir' 
          GROUP BY user_id
        ) h ON h.user_id = s.id
        LEFT JOIN (
          SELECT user_id, COUNT(DISTINCT id) AS total_alpha 
          FROM attendances 
          WHERE DATE_FORMAT(date, '%Y-%m-%d') BETWEEN ? AND ? AND LOWER(status) IN ('alpha', 'alfa')
          GROUP BY user_id
        ) a_alpha ON a_alpha.user_id = s.id
        LEFT JOIN (
          SELECT user_id, COUNT(DISTINCT id) AS total_izin 
          FROM leave_permits 
          WHERE DATE_FORMAT(date, '%Y-%m-%d') BETWEEN ? AND ? AND LOWER(type) = 'izin' AND LOWER(status) = 'approved' 
          GROUP BY user_id
        ) l_izin ON l_izin.user_id = s.id
        LEFT JOIN (
          SELECT user_id, COUNT(DISTINCT id) AS total_sakit 
          FROM leave_permits 
          WHERE DATE_FORMAT(date, '%Y-%m-%d') BETWEEN ? AND ? AND LOWER(type) = 'sakit' AND LOWER(status) = 'approved' 
          GROUP BY user_id
        ) l_sakit ON l_sakit.user_id = s.id
        WHERE s.class_id = ? AND s.role IN ('student', 'siswa')
        ORDER BY s.name ASC
      `;

      const [rows] = await db.query(query, [
        startDate, endDate, // hadir
        startDate, endDate, // alpha
        startDate, endDate, // izin
        startDate, endDate, // sakit
        classId
      ]);

      return res.status(200).json({
        success: true,
        class_id: classId,
        period_type: periode,
        target_date: startDate,
        count: rows.length,
        data: rows
      });
    }

  } catch (error) {
    console.error('❌ Error Class Attendance Report:', error);
    return res.status(500).json({ success: false, message: `Gagal memuat laporan kelas: ${error.message}` });
  }
};

module.exports = { 
  checkIn, 
  checkOut, 
  getHistory, 
  getAttendanceSummary, 
  getClassAttendanceReport 
};