const express = require('express');
const router = express.Router();
const db = require('../config/database');
const { addTeacher, updateTeacher, deleteTeacher, getAllTeachers } = require('../controllers/teacher.controller');

// ─── Manajemen Guru untuk Admin ─────────────────────────────────────────────
router.post('/admin/teachers', addTeacher);
router.get('/admin/teachers', getAllTeachers);
router.put('/admin/teachers/:id', updateTeacher);
router.delete('/admin/teachers/:id', deleteTeacher);
router.post('/teachers', addTeacher);
router.get('/teachers', getAllTeachers);
router.put('/teachers/:id', updateTeacher);
router.delete('/teachers/:id', deleteTeacher);

// Endpoint Statistik Dashboard Guru
router.get('/dashboard-stats', async (req, res) => {
  try {
    const now = new Date();
    const options = { timeZone: 'Asia/Jakarta', year: 'numeric', month: '2-digit', day: '2-digit' };
    const formatter = new Intl.DateTimeFormat('en-GB', options);
    const parts = formatter.formatToParts(now);
    const today = `${parts.find(p => p.type === 'year').value}-${parts.find(p => p.type === 'month').value}-${parts.find(p => p.type === 'day').value}`;

    const [totalStudents] = await db.query('SELECT COUNT(*) AS total FROM users WHERE role = "student" OR role IS NULL');
    
    const [attendanceStats] = await db.query(`
      SELECT 
        SUM(CASE WHEN status = 'hadir' THEN 1 ELSE 0 END) AS hadir,
        SUM(CASE WHEN status = 'alpha' THEN 1 ELSE 0 END) AS alpha,
        SUM(CASE WHEN check_out_time IS NOT NULL THEN 1 ELSE 0 END) AS pulang
      FROM attendances
      WHERE date = ?
    `, [today]);

    const [leaveStats] = await db.query(`
      SELECT 
        SUM(CASE WHEN type = 'izin' THEN 1 ELSE 0 END) AS izin,
        SUM(CASE WHEN type = 'sakit' THEN 1 ELSE 0 END) AS sakit
      FROM leave_permits
      WHERE date = ? AND status = 'approved'
    `, [today]);

    const total = totalStudents[0]?.total || 0;
    const hadir = attendanceStats[0]?.hadir || 0;
    const alpha = attendanceStats[0]?.alpha || 0;
    const izin = leaveStats[0]?.izin || 0;
    const sakit = leaveStats[0]?.sakit || 0;
    const belumAbsen = Math.max(0, total - (hadir + alpha + izin + sakit));

    return res.status(200).json({
      success: true,
      data: {
        total_students: total,
        hadir: hadir,
        izin: izin,
        sakit: sakit,
        alpha: alpha + belumAbsen,
        pulang: attendanceStats[0]?.pulang || 0,
      }
    });
  } catch (error) {
    console.error('❌ Error Teacher Dashboard Stats:', error);
    return res.status(500).json({ success: false, message: error.message });
  }
});

// Endpoint Daftar Kehadiran Seluruh Siswa Hari Ini untuk Guru
router.get('/today-attendance', async (req, res) => {
  try {
    const now = new Date();
    const options = { timeZone: 'Asia/Jakarta', year: 'numeric', month: '2-digit', day: '2-digit' };
    const formatter = new Intl.DateTimeFormat('en-GB', options);
    const parts = formatter.formatToParts(now);
    const today = `${parts.find(p => p.type === 'year').value}-${parts.find(p => p.type === 'month').value}-${parts.find(p => p.type === 'day').value}`;

    const query = `
      SELECT u.id, u.nis_nip AS nisn, u.name AS student_name,
      COALESCE(c.name, 'X Seni Karawitan') AS class_name,
      COALESCE(a.status, 'BELUM ABSEN') AS status,
      COALESCE(a.check_in_time, '-') AS check_in_time,
      COALESCE(a.check_out_time, '-') AS check_out_time,
      a.notes
      FROM users u
      LEFT JOIN attendances a ON u.id = a.user_id AND a.date = ?
      LEFT JOIN classes c ON u.class_id = c.id
      WHERE u.role = 'student' OR u.role IS NULL
      ORDER BY c.name ASC, u.name ASC
    `;
    const [rows] = await db.query(query, [today]);
    return res.json({ success: true, data: rows });
  } catch (error) {
    console.error('❌ Error Teacher Attendance List:', error);
    return res.status(500).json({ success: false, message: error.message });
  }
});

// ─── Rekap Kehadiran Per Kelas (Harian / Mingguan / Bulanan) ────────────────
// Tersedia di: GET /api/v1/teacher/attendance-recap-by-class
router.get('/attendance-recap-by-class', async (req, res) => {
  try {
    const classId = (req.query.class_id || '').toString().trim();
    const periodType = (req.query.type || 'daily').toString().trim();
    const dateQuery = (req.query.date || new Date().toISOString().slice(0, 10)).toString().trim();

    if (!classId) {
      return res.status(400).json({ success: false, message: 'Parameter class_id wajib diisi.' });
    }

    // Pastikan format tanggal selalu YYYY-MM-DD
    let queryDate = dateQuery;
    if (dateQuery.includes('-') && dateQuery.indexOf('-') === 2) {
      // Format DD-MM-YYYY → ubah ke YYYY-MM-DD
      const parts = dateQuery.split('-');
      if (parts.length === 3) {
        queryDate = `${parts[2]}-${parts[1]}-${parts[0]}`;
      }
    }

    // Ambil bulan (YYYY-MM) dari queryDate
    let monthStr = queryDate.slice(0, 7); // "YYYY-MM"

    // ── MODE HARIAN ──────────────────────────────────────────────────────────
    if (periodType === 'daily') {
      const query = `
        SELECT 
            s.id          AS student_id,
            s.name        AS student_name,
            COALESCE(s.nis, '-') AS nisn,
            COALESCE(c.name, '-') AS class_name,
            COALESCE(
              a.status,
              CASE 
                WHEN LOWER(lp.type) = 'izin' AND LOWER(lp.status) = 'approved' THEN 'izin'
                WHEN LOWER(lp.type) = 'sakit' AND LOWER(lp.status) = 'approved' THEN 'sakit'
                ELSE 'belum absen'
              END
            ) AS status,
            COALESCE(a.check_in_time,  '-') AS jam_masuk,
            COALESCE(a.check_in_time,  '-') AS check_in_time,
            COALESCE(a.check_out_time, '-') AS jam_keluar,
            COALESCE(a.check_out_time, '-') AS check_out_time,
            COALESCE(a.notes, lp.reason, 'Tanpa Keterangan') AS keterangan,
            COALESCE(a.notes, lp.reason, '-')                AS notes,
            CASE WHEN LOWER(COALESCE(a.status,'')) = 'hadir'               THEN 1 ELSE 0 END AS total_hadir,
            CASE WHEN LOWER(COALESCE(a.status,'')) IN ('alpha','alfa')      THEN 1 ELSE 0 END AS total_alpha,
            CASE WHEN LOWER(COALESCE(a.status,'')) IN ('alpha','alfa')      THEN 1 ELSE 0 END AS total_alfa,
            CASE WHEN LOWER(COALESCE(lp.type,'')) = 'izin'  AND LOWER(lp.status) = 'approved' THEN 1 ELSE 0 END AS total_izin,
            CASE WHEN LOWER(COALESCE(lp.type,'')) = 'sakit' AND LOWER(lp.status) = 'approved' THEN 1 ELSE 0 END AS total_sakit
        FROM students s
        LEFT JOIN classes c ON c.id = s.class_id
        LEFT JOIN users  u  ON TRIM(u.nis_nip) = TRIM(s.nis)
        LEFT JOIN attendances  a  ON (a.user_id = s.id OR a.user_id = u.id) AND DATE(a.date) = ?
        LEFT JOIN leave_permits lp ON (lp.user_id = s.id OR lp.user_id = u.id)
                                   AND DATE(lp.date) = ?
                                   AND LOWER(lp.status) = 'approved'
        WHERE s.class_id = ?
        ORDER BY s.name ASC;
      `;
      const [rows] = await db.query(query, [queryDate, queryDate, classId]);
      return res.status(200).json({
        success: true,
        class_id: parseInt(classId, 10),
        period_type: periodType,
        target_date: queryDate,
        count: rows.length,
        data: rows,
      });
    }

    // ── MODE MINGGUAN / BULANAN ───────────────────────────────────────────────
    let dateCondAttendances, dateCondLeaves;
    if (periodType === 'weekly') {
      dateCondAttendances = `AND YEARWEEK(a.date, 1) = YEARWEEK('${queryDate}', 1)`;
      dateCondLeaves      = `AND YEARWEEK(lp.date, 1) = YEARWEEK('${queryDate}', 1)`;
    } else {
      // monthly (default)
      const yr  = monthStr.slice(0, 4);
      const mo  = monthStr.slice(5, 7);
      dateCondAttendances = `AND YEAR(a.date) = '${yr}' AND MONTH(a.date) = '${mo}'`;
      dateCondLeaves      = `AND YEAR(lp.date) = '${yr}' AND MONTH(lp.date) = '${mo}'`;
    }

    const query = `
      SELECT
        s.id   AS student_id,
        s.name AS student_name,
        COALESCE(s.nis, '-') AS nisn,
        COALESCE(c.name, '-') AS class_name,
        u_map.id AS mapped_user_id,
        (
          SELECT COUNT(DISTINCT a.id) FROM attendances a
          WHERE (a.user_id = s.id OR a.user_id = u_map.id)
            AND LOWER(a.status) = 'hadir' ${dateCondAttendances}
        ) AS total_hadir,
        (
          SELECT COUNT(DISTINCT a.id) FROM attendances a
          WHERE (a.user_id = s.id OR a.user_id = u_map.id)
            AND LOWER(a.status) IN ('alpha','alfa') ${dateCondAttendances}
        ) AS total_alpha,
        (
          SELECT COUNT(DISTINCT a.id) FROM attendances a
          WHERE (a.user_id = s.id OR a.user_id = u_map.id)
            AND LOWER(a.status) IN ('alpha','alfa') ${dateCondAttendances}
        ) AS total_alfa,
        (
          SELECT COUNT(DISTINCT lp.id) FROM leave_permits lp
          WHERE (lp.user_id = s.id OR lp.user_id = u_map.id)
            AND LOWER(lp.type) = 'izin' AND LOWER(lp.status) = 'approved'
            ${dateCondLeaves}
        ) AS total_izin,
        (
          SELECT COUNT(DISTINCT lp.id) FROM leave_permits lp
          WHERE (lp.user_id = s.id OR lp.user_id = u_map.id)
            AND LOWER(lp.type) = 'sakit' AND LOWER(lp.status) = 'approved'
            ${dateCondLeaves}
        ) AS total_sakit
      FROM students s
      LEFT JOIN classes c ON c.id = s.class_id
      LEFT JOIN users u_map ON TRIM(u_map.nis_nip) = TRIM(s.nis)
      WHERE s.class_id = ?
      ORDER BY s.name ASC;
    `;
    const [rows] = await db.query(query, [classId]);
    return res.status(200).json({
      success: true,
      class_id: parseInt(classId, 10),
      period_type: periodType,
      target_date: queryDate,
      count: rows.length,
      data: rows,
    });

  } catch (error) {
    console.error('❌ Error Teacher Recap By Class:', error);
    return res.status(500).json({
      success: false,
      message: 'Gagal memuat rekapitulasi kehadiran kelas.',
      error: error.message,
    });
  }
});

// ─── ABSEN MAPEL: Status Kehadiran Guru Per Kelas & Tanggal ─────────────────
// GET /api/v1/teacher/subject-attendance?class_id=4&date=2026-10-09
router.get('/subject-attendance', async (req, res) => {
  try {
    const classId = (req.query.class_id || '').toString().trim();
    const dateQuery = (req.query.date || new Date().toISOString().slice(0, 10)).toString().trim();
    const teacherId = (req.query.teacher_id || '').toString().trim();

    if (!classId) {
      return res.status(400).json({ success: false, message: 'Parameter class_id wajib diisi.' });
    }

    // Jadwal absen guru dibuat oleh admin di teacher_schedules.
    let querySchedules = `
      SELECT k.id, k.teacher_id, k.subject_name, k.subject_code, k.jam_ke, k.day, 
             TIME_FORMAT(k.start_time, '%H:%i') AS start_time,
             TIME_FORMAT(k.end_time, '%H:%i')   AS end_time,
             u.name AS teacher_name,
             u.nis_nip AS teacher_nip
      FROM teacher_schedules k
      LEFT JOIN users u ON k.teacher_id = u.id
      WHERE k.class_id = ?
    `;
    const paramsSchedules = [classId];
    if (teacherId) {
      querySchedules += ' AND k.teacher_id = ?';
      paramsSchedules.push(teacherId);
    } else {
      querySchedules += ' AND k.teacher_id IS NOT NULL';
    }
    querySchedules += " ORDER BY FIELD(k.day, 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'), k.start_time ASC";

    const [scheduleRows] = await db.query(querySchedules, paramsSchedules);

    // Ambil data absen mapel guru yang sudah tercatat pada tanggal tersebut
    const [attendedRows] = await db.query(`
      SELECT kbm_id, TIME_FORMAT(check_in_time, '%H:%i:%s') AS check_in_time, status
      FROM teacher_subject_attendances
      WHERE class_id = ? AND date = ?
    `, [classId, dateQuery]);

    // Buat map kbm_id -> attended
    const attendedMap = {};
    for (const row of attendedRows) {
      attendedMap[row.kbm_id] = { check_in_time: row.check_in_time, status: row.status };
    }

    // Gabungkan jadwal dengan status kehadiran
    const result = scheduleRows.map(k => ({
      ...k,
      is_attended: !!attendedMap[k.id],
      attendance_time: attendedMap[k.id]?.check_in_time || null,
      attendance_status: attendedMap[k.id]?.status || null,
    }));

    return res.status(200).json({
      success: true,
      class_id: parseInt(classId, 10),
      date: dateQuery,
      count: result.length,
      data: result,
    });
  } catch (error) {
    console.error('❌ Error Get Subject Attendance:', error);
    return res.status(500).json({ success: false, message: 'Gagal memuat data absen mapel.' });
  }
});

// ─── ABSEN MAPEL: Catat Kehadiran Guru (Check-In Per Jadwal KBM) ────────────
// POST /api/v1/teacher/subject-attendance
// Body: { kbm_id: 6, class_id: 4 }. Date and valid schedule window are server-controlled.
router.post('/subject-attendance', async (req, res) => {
  try {
    const body = req.body || {};
    const kbmId = Number.parseInt(body.kbm_id, 10);
    const classId = Number.parseInt(body.class_id, 10);
    if (!Number.isSafeInteger(kbmId) || kbmId <= 0 ||
        !Number.isSafeInteger(classId) || classId <= 0) {
      return res.status(400).json({ success: false, message: 'Parameter kbm_id dan class_id wajib diisi.' });
    }

    const now = new Date();
    const wibParts = new Intl.DateTimeFormat('en-GB', {
      timeZone: 'Asia/Jakarta',
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit',
      hourCycle: 'h23',
    }).formatToParts(now);
    const getWibPart = (type) => wibParts.find((part) => part.type === type)?.value;
    const today = `${getWibPart('year')}-${getWibPart('month')}-${getWibPart('day')}`;
    const currentMinutes =
      Number(getWibPart('hour')) * 60 + Number(getWibPart('minute'));
    const todayName = new Intl.DateTimeFormat('en-US', {
      timeZone: 'Asia/Jakarta',
      weekday: 'long',
    }).format(now);
    const dayNames = {
      Monday: 'Senin',
      Tuesday: 'Selasa',
      Wednesday: 'Rabu',
      Thursday: 'Kamis',
      Friday: 'Jumat',
      Saturday: 'Sabtu',
      Sunday: 'Minggu',
    };
    const todayInIndonesian = dayNames[todayName];

    const [scheduleRows] = await db.query(
      `SELECT id, class_id, day, subject_name, jam_ke,
              TIME_FORMAT(start_time, '%H:%i') AS start_time,
              TIME_FORMAT(end_time, '%H:%i') AS end_time
       FROM teacher_schedules
       WHERE id = ? AND class_id = ?`,
      [kbmId, classId]
    );
    if (scheduleRows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Jadwal tidak ditemukan untuk kelas yang dipilih.',
      });
    }

    const schedule = scheduleRows[0];
    if (schedule.day !== todayInIndonesian) {
      return res.status(400).json({
        success: false,
        message: `Absen hanya dapat dilakukan pada hari jadwal (${schedule.day}). Hari ini ${todayInIndonesian}.`,
      });
    }

    const parseTimeToMinutes = (time) => {
      const match = /^(\d{2}):(\d{2})$/.exec(time || '');
      if (!match) return null;
      const hours = Number(match[1]);
      const minutes = Number(match[2]);
      if (hours > 23 || minutes > 59) return null;
      return hours * 60 + minutes;
    };
    const startMinutes = parseTimeToMinutes(schedule.start_time);
    const endMinutes = parseTimeToMinutes(schedule.end_time);
    if (startMinutes === null || endMinutes === null || endMinutes <= startMinutes) {
      console.error('Waktu jadwal KBM tidak valid:', schedule);
      return res.status(500).json({
        success: false,
        message: 'Waktu jadwal tidak valid. Hubungi administrator.',
      });
    }
    if (currentMinutes < startMinutes - 15 || currentMinutes > endMinutes) {
      return res.status(400).json({
        success: false,
        message: `Absen dibuka 15 menit sebelum jadwal (${schedule.start_time}) hingga jadwal selesai (${schedule.end_time}) WIB.`,
      });
    }

    // Cek apakah sudah pernah absen untuk jadwal ini pada tanggal ini
    const [existing] = await db.query(
      'SELECT id FROM teacher_subject_attendances WHERE kbm_id = ? AND date = ?',
      [kbmId, today]
    );

    if (existing.length > 0) {
      return res.status(400).json({
        success: false,
        message: 'Guru sudah melakukan absen masuk pada jadwal ini hari ini.',
      });
    }

    const timeStr = `${getWibPart('hour')}:${getWibPart('minute')}:${getWibPart('second')}`;

    // Ambil teacher_id dari token jika ada (opsional)
    const teacherId = req.user?.id || null;

    await db.query(`
      INSERT INTO teacher_subject_attendances (teacher_id, kbm_id, class_id, date, check_in_time, status)
      VALUES (?, ?, ?, ?, ?, 'hadir')
    `, [teacherId, kbmId, classId, today, timeStr]);

    return res.status(201).json({
      success: true,
      message: `Berhasil absen masuk: ${schedule.subject_name || 'Mapel'} (Jam ke-${schedule.jam_ke || '-'})`,
      data: {
        kbm_id: kbmId,
        class_id: classId,
        date: today,
        check_in_time: timeStr,
        subject_name: schedule.subject_name || '-',
        jam_ke: schedule.jam_ke || '-',
      },
    });
  } catch (error) {
    console.error('❌ Error Post Subject Attendance:', error);
    return res.status(500).json({ success: false, message: 'Gagal mencatat absen mapel.' });
  }
});

module.exports = router;