const db = require('./src/config/database');

(async () => {
  try {
    const [classes] = await db.query('SELECT id, name FROM classes LIMIT 1');
    const classId = classes[0].id;
    console.log('Testing classId:', classId, classes[0].name);

    const queryDate = '2026-10-19';
    const monthStr = '2026-10';

    // Weekly
    const dateCondAttendancesW = `AND YEARWEEK(a.date, 1) = YEARWEEK('${queryDate}', 1)`;
    const dateCondLeavesW = `AND YEARWEEK(lp.date, 1) = YEARWEEK('${queryDate}', 1)`;

    const queryWeekly = `
      SELECT
        s.id AS student_id,
        s.id AS user_id,
        s.name AS student_name,
        COALESCE(s.nis, '-') AS nisn,
        COALESCE(c.name, '-') AS class_name,
        (
          SELECT COUNT(DISTINCT a.id) FROM attendances a
          WHERE (a.user_id = s.id OR a.user_id = u_map.id)
            AND LOWER(a.status) = 'hadir' ${dateCondAttendancesW}
        ) AS total_hadir,
        (
          SELECT COUNT(DISTINCT a.id) FROM attendances a
          WHERE (a.user_id = s.id OR a.user_id = u_map.id)
            AND LOWER(a.status) IN ('alpha','alfa') ${dateCondAttendancesW}
        ) AS total_alpha,
        (
          SELECT COUNT(DISTINCT a.id) FROM attendances a
          WHERE (a.user_id = s.id OR a.user_id = u_map.id)
            AND LOWER(a.status) IN ('alpha','alfa') ${dateCondAttendancesW}
        ) AS total_alfa,
        (
          SELECT COUNT(DISTINCT lp.id) FROM leave_permits lp
          WHERE (lp.user_id = s.id OR lp.user_id = u_map.id)
            AND LOWER(lp.type) = 'izin' AND LOWER(lp.status) = 'approved'
            ${dateCondLeavesW}
        ) AS total_izin,
        (
          SELECT COUNT(DISTINCT lp.id) FROM leave_permits lp
          WHERE (lp.user_id = s.id OR lp.user_id = u_map.id)
            AND LOWER(lp.type) = 'sakit' AND LOWER(lp.status) = 'approved'
            ${dateCondLeavesW}
        ) AS total_sakit
      FROM students s
      LEFT JOIN classes c ON c.id = s.class_id
      LEFT JOIN users u_map ON TRIM(u_map.nis_nip) = TRIM(s.nis)
      WHERE s.class_id = ?
      ORDER BY s.name ASC;
    `;

    const [rowsWeekly] = await db.query(queryWeekly, [classId]);
    console.log('Weekly OK! Count:', rowsWeekly.length, 'sample:', rowsWeekly[0]);

    // Monthly
    const yr = monthStr.slice(0, 4);
    const mo = monthStr.slice(5, 7);
    const dateCondAttendancesM = `AND YEAR(a.date) = '${yr}' AND MONTH(a.date) = '${mo}'`;
    const dateCondLeavesM = `AND YEAR(lp.date) = '${yr}' AND MONTH(lp.date) = '${mo}'`;

    const queryMonthly = `
      SELECT
        s.id AS student_id,
        s.id AS user_id,
        s.name AS student_name,
        COALESCE(s.nis, '-') AS nisn,
        COALESCE(c.name, '-') AS class_name,
        (
          SELECT COUNT(DISTINCT a.id) FROM attendances a
          WHERE (a.user_id = s.id OR a.user_id = u_map.id)
            AND LOWER(a.status) = 'hadir' ${dateCondAttendancesM}
        ) AS total_hadir,
        (
          SELECT COUNT(DISTINCT a.id) FROM attendances a
          WHERE (a.user_id = s.id OR a.user_id = u_map.id)
            AND LOWER(a.status) IN ('alpha','alfa') ${dateCondAttendancesM}
        ) AS total_alpha,
        (
          SELECT COUNT(DISTINCT a.id) FROM attendances a
          WHERE (a.user_id = s.id OR a.user_id = u_map.id)
            AND LOWER(a.status) IN ('alpha','alfa') ${dateCondAttendancesM}
        ) AS total_alfa,
        (
          SELECT COUNT(DISTINCT lp.id) FROM leave_permits lp
          WHERE (lp.user_id = s.id OR lp.user_id = u_map.id)
            AND LOWER(lp.type) = 'izin' AND LOWER(lp.status) = 'approved'
            ${dateCondLeavesM}
        ) AS total_izin,
        (
          SELECT COUNT(DISTINCT lp.id) FROM leave_permits lp
          WHERE (lp.user_id = s.id OR lp.user_id = u_map.id)
            AND LOWER(lp.type) = 'sakit' AND LOWER(lp.status) = 'approved'
            ${dateCondLeavesM}
        ) AS total_sakit
      FROM students s
      LEFT JOIN classes c ON c.id = s.class_id
      LEFT JOIN users u_map ON TRIM(u_map.nis_nip) = TRIM(s.nis)
      WHERE s.class_id = ?
      ORDER BY s.name ASC;
    `;

    const [rowsMonthly] = await db.query(queryMonthly, [classId]);
    console.log('Monthly OK! Count:', rowsMonthly.length, 'sample:', rowsMonthly[0]);

  } catch (err) {
    console.error('Test error:', err);
  } finally {
    process.exit(0);
  }
})();

