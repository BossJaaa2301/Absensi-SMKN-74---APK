// (Fungsi: Proses Check-in, Check-out, History & Summary Rekap - Aman dari SQL Injection & XSS)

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
  const timeStartLimit = 6 * 60;       // 06:00 WIB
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
    // Validasi User ID menggunakan Parameter Binding (Aman dari SQL Injection)
    const [userRows] = await db.query(
      'SELECT id, name, nis_nip FROM users WHERE TRIM(CAST(id AS CHAR)) = TRIM(?)', 
      [user_id]
    );
    if (userRows.length === 0) {
      return res.status(404).json({ success: false, message: 'QR Code / User ID Tidak Valid!' });
    }

    const student = userRows[0];

    // Mencegah absen 2x pada hari yang sama
    const [existing] = await db.query(
      'SELECT id, status FROM attendances WHERE user_id = ? AND date = ?', 
      [user_id, today]
    );
    if (existing.length > 0) {
      return res.status(400).json({ 
        success: false, 
        message: `Siswa an. ${student.name} sudah melakukan absensi hari ini dengan status: ${existing[0].status.toUpperCase()}` 
      });
    }

    // Tentukan Status Berdasarkan Aturan Waktu:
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
      attendanceNotes = `Terlambat pukul ${timeString} WIB - Otomatis Alpha`;
    }

    // Menyimpan data absensi dengan Prepared Statement (Aman SQL Injection)
    await db.query(`
      INSERT INTO attendances (user_id, date, check_in_time, status, notes, latitude, longitude, distance_meters, device_id, selfie_path, created_at, updated_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, NOW(), NOW())
    `, [user_id, today, timeString, attendanceStatus, attendanceNotes, latitude, longitude, distanceVal, device_id || 'SCANNER_APP']);

    if (attendanceStatus === 'alpha') {
      return res.status(200).json({
        success: false,
        is_alpha: true,
        message: `Absen Tercatat Alpha! Scan pukul ${timeString} WIB melewati batas jam 07:00 WIB.`,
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

// 1.1. Fungsi Check-out (Absen Keluar) pukul 15:00 s.d. 17:00 WIB
const checkOut = async (req, res) => {
  const user_id = sanitizeInput(String(req.body.user_id || ''));
  const latitude = req.body.latitude;
  const longitude = req.body.longitude;
  const distance_meters = req.body.distance_meters;

  // Validasi Radius Maksimal 120 Meter
  const distanceVal = parseFloat(distance_meters || '0');
  if (distanceVal > 120.0) {
    return res.status(400).json({
      success: false,
      message: `Absen Keluar Tertolak! Posisi Anda ${Math.round(distanceVal)}m di luar radius maksimal 120 meter SMKN 74 Jakarta.`,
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

  // Konvensi Waktu Sesi Absen Keluar: 15:00 sampai 17:00 WIB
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
      'SELECT id, name FROM users WHERE TRIM(CAST(id AS CHAR)) = TRIM(?)', 
      [user_id]
    );
    if (userRows.length === 0) {
      return res.status(404).json({ success: false, message: 'QR Code / User ID Tidak Valid!' });
    }
    const student = userRows[0];

    // Cek apakah siswa sudah melakukan absen masuk hari ini
    const [attendanceRows] = await db.query(
      'SELECT id, status, check_out_time FROM attendances WHERE user_id = ? AND date = ?', 
      [user_id, today]
    );

    if (attendanceRows.length === 0) {
      return res.status(400).json({ 
        success: false, 
        message: `Siswa an. ${student.name} belum melakukan absen masuk hari ini.` 
      });
    }

    const attendanceRecord = attendanceRows[0];

    if (attendanceRecord.status === 'alpha') {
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

    // Update kolom check_out_time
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

// 2. Fungsi Mengambil Riwayat Absensi (Diperbaiki: Menggunakan c.name untuk menghindari error kolom major)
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

// 3. Fungsi Rekapitulasi Ringkasan Kehadiran Bulan Ini (Hadir / Izin / Sakit / Alpha)
const getAttendanceSummary = async (req, res) => {
  try {
    const userId = sanitizeInput(req.params.userId || req.params.user_id);

    if (!userId) {
      return res.status(400).json({ success: false, message: 'User ID tidak valid!' });
    }

    // Mendapatkan bulan aktif saat ini di zona waktu Asia/Jakarta (WIB)
    const now = new Date();
    const options = { timeZone: 'Asia/Jakarta', year: 'numeric', month: '2-digit' };
    const formatter = new Intl.DateTimeFormat('en-GB', options);
    const parts = formatter.formatToParts(now);
    const year = parts.find(p => p.type === 'year').value;
    const month = parts.find(p => p.type === 'month').value;
    const currentMonth = `${year}-${month}`; // Format YYYY-MM WIB

    // Query Hitung Hadir & Alpha (Aman dari SQL Injection dengan parameter binding)
    const [attendancesRows] = await db.query(`
      SELECT 
        SUM(CASE WHEN status = 'hadir' THEN 1 ELSE 0 END) AS hadir,
        SUM(CASE WHEN status = 'alpha' THEN 1 ELSE 0 END) AS alpha
      FROM attendances
      WHERE user_id = ? AND DATE_FORMAT(date, '%Y-%m') = ?
    `, [userId, currentMonth]);

    // Query Hitung Izin & Sakit yang sudah disetujui (approved) dari leave_permits
    const [leaveRows] = await db.query(`
      SELECT 
        SUM(CASE WHEN type = 'izin' THEN 1 ELSE 0 END) AS izin,
        SUM(CASE WHEN type = 'sakit' THEN 1 ELSE 0 END) AS sakit
      FROM leave_permits
      WHERE user_id = ? AND DATE_FORMAT(date, '%Y-%m') = ? AND status = 'approved'
    `, [userId, currentMonth]);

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
        alpha: alpha
      }
    });
  } catch (error) {
    console.error('❌ Error Attendance Summary:', error);
    return res.status(500).json({ success: false, message: 'Gagal memuat ringkasan absensi.' });
  }
};

module.exports = { checkIn, checkOut, getHistory, getAttendanceSummary };