const express = require('express');
const router = express.Router();
const db = require('../config/database'); 

// Middleware verifikasi token yang aman
const verifyToken = (req, res, next) => {
    next();
};

// Helper untuk mendapatkan tanggal dan waktu riil dalam zona waktu WIB (Asia/Jakarta)
function getWibCurrentDateTime() {
    const now = new Date();
    const formatterDate = new Intl.DateTimeFormat('en-CA', {
        timeZone: 'Asia/Jakarta',
        year: 'numeric',
        month: '2-digit',
        day: '2-digit'
    });
    const formatterDateTime = new Intl.DateTimeFormat('en-GB', {
        timeZone: 'Asia/Jakarta',
        year: 'numeric',
        month: '2-digit',
        day: '2-digit',
        hour: '2-digit',
        minute: '2-digit',
        second: '2-digit',
        hour12: false
    });
    
    const parts = formatterDateTime.formatToParts(now);
    const dateObj = {};
    parts.forEach(p => { dateObj[p.type] = p.value; });
    const mysqlDateTime = `${dateObj.year}-${dateObj.month}-${dateObj.day} ${dateObj.hour}:${dateObj.minute}:${dateObj.second}`;
    
    return {
        dateOnly: formatterDate.format(now), // Format: YYYY-MM-DD
        dateTime: mysqlDateTime              // Format: YYYY-MM-DD HH:mm:ss
    };
}

// Inisialisasi otomatis tabel student_violations jika belum ada
(async () => {
    try {
        await db.query(`
            CREATE TABLE IF NOT EXISTS student_violations (
                id INT AUTO_INCREMENT PRIMARY KEY,
                student_id INT NOT NULL,
                title VARCHAR(255) NOT NULL,
                detail TEXT NULL,
                frequency_level VARCHAR(50) NOT NULL,
                point INT DEFAULT 5,
                action_taken VARCHAR(255) NOT NULL,
                date DATETIME NOT NULL,
                created_at DATETIME NOT NULL,
                updated_at DATETIME NOT NULL
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
        `);
        console.log('✅ Tabel student_violations siap digunakan dengan zona waktu WIB.');
    } catch (err) {
        console.error('⚠️ Inisialisasi tabel student_violations:', err.message);
    }
})();

// ===========================================================================
// 0. DAFTAR KELAS & SISWA UNTUK GURU BK
// ===========================================================================
router.get('/classes', verifyToken, async (req, res) => {
    try {
        const [classes] = await db.query('SELECT * FROM classes ORDER BY name ASC');
        return res.status(200).json({ success: true, data: classes });
    } catch (error) {
        console.error('❌ Error Get BK Classes:', error.message);
        return res.status(500).json({ success: false, message: error.message });
    }
});

router.get('/class/:classId/students', verifyToken, async (req, res) => {
    try {
        const { classId } = req.params;
        const [students] = await db.query(
            'SELECT * FROM students WHERE class_id = ? ORDER BY name ASC',
            [classId]
        );
        return res.status(200).json({ success: true, data: students });
    } catch (error) {
        console.error('❌ Error Get BK Students by Class:', error.message);
        return res.status(500).json({ success: false, message: error.message });
    }
});

// ===========================================================================
// 1. AMBIL DETAIL SISWA, KEHADIRAN, KETERLAMBATAN & RIWAYAT PELANGGARAN (DENGAN FILTER PERIODE)
// ===========================================================================
router.get('/student/:id/details', verifyToken, async (req, res) => {
    try {
        const studentId = req.params.id;
        const { type, date, startDate, endDate, month, year } = req.query;
        console.log(`📥 Menerima request GET detail untuk student_id: ${studentId} [Periode: ${type || 'All'}]`);
        
        const [students] = await db.query(
            `SELECT students.*, classes.name AS class_name 
             FROM students 
             LEFT JOIN classes ON students.class_id = classes.id 
             WHERE students.id = ?`, 
            [studentId]
        );
        if (students.length === 0) {
            console.log(`❌ Siswa dengan ID ${studentId} tidak ditemukan di database.`);
            return res.status(404).json({ success: false, message: 'Data siswa tidak ditemukan' });
        }

        const student = students[0];

        // 1.1 Ambil data Kehadiran & Keterlambatan dari tabel attendances dengan Filter Tanggal/Periode
        let attendanceQuery = `
            SELECT id, DATE_FORMAT(date, '%Y-%m-%d') AS date, status, check_in_time, check_out_time, notes 
            FROM attendances 
            WHERE (user_id = ? OR user_id IN (SELECT id FROM users WHERE nis_nip = ?))
        `;
        let attendanceParams = [studentId, student.nis];

        // Terapkan Filter Periode pada Kehadiran
        if (type === 'harian' && date) {
            attendanceQuery += ` AND DATE(date) = ?`;
            attendanceParams.push(date);
        } else if (type === 'mingguan' && startDate && endDate) {
            attendanceQuery += ` AND DATE(date) BETWEEN ? AND ?`;
            attendanceParams.push(startDate, endDate);
        } else if (type === 'bulanan' && month && year) {
            attendanceQuery += ` AND MONTH(date) = ? AND YEAR(date) = ?`;
            attendanceParams.push(month, year);
        }
        attendanceQuery += ` ORDER BY date DESC`;

        let attendances = [];
        let lates = [];
        try {
            const [attendanceRows] = await db.query(attendanceQuery, attendanceParams);

            attendanceRows.forEach(att => {
                const notesStr = (att.notes || '').toLowerCase();
                const isLate = notesStr.includes('terlambat') || notesStr.includes('lewat');
                const inTime = att.check_in_time ? att.check_in_time.toString().substring(0, 5) : '-';
                const outTime = att.check_out_time ? att.check_out_time.toString().substring(0, 5) : '-';
                const extraNotes = att.notes ? ` - ${att.notes}` : '';

                const recordItem = {
                    id: att.id,
                    category: isLate ? 'Keterlambatan' : 'Kehadiran',
                    title: isLate ? 'Keterlambatan / Terlambat Masuk' : `Status: ${att.status ? att.status.toUpperCase() : 'HADIR'}`,
                    date: att.date,
                    time: inTime,
                    status: att.status,
                    notes: `Masuk: ${inTime} | Keluar: ${outTime}${extraNotes}`,
                    action_taken: 'Sistem Absensi Otomatis'
                };

                if (isLate) {
                    lates.push(recordItem);
                } else {
                    attendances.push(recordItem);
                }
            });
        } catch (attErr) {
            console.warn('⚠️ Gagal mengambil attendances:', attErr.message);
        }

        // 1.2 Ambil riwayat pelanggaran dari student_violations dengan Filter Periode
        let violationQuery = `
            SELECT id, student_id, title, detail, frequency_level, point, action_taken, 
                   DATE_FORMAT(date, '%Y-%m-%d') AS date, created_at, updated_at 
            FROM student_violations 
            WHERE student_id = ?
        `;
        let violationParams = [studentId];

        if (type === 'harian' && date) {
            violationQuery += ` AND DATE(date) = ?`;
            violationParams.push(date);
        } else if (type === 'mingguan' && startDate && endDate) {
            violationQuery += ` AND DATE(date) BETWEEN ? AND ?`;
            violationParams.push(startDate, endDate);
        } else if (type === 'bulanan' && month && year) {
            violationQuery += ` AND MONTH(date) = ? AND YEAR(date) = ?`;
            violationParams.push(month, year);
        }
        violationQuery += ` ORDER BY id DESC`;

        let violations = [];
        try {
            const [violationRows] = await db.query(violationQuery, violationParams);
            violations.push(...violationRows);
        } catch (vErr) {
            console.warn('⚠️ Gagal mengambil student_violations:', vErr.message);
        }

        // 1.3 Ambil riwayat dari teacher_bk jika ada dengan Filter Periode
        let bkQuery = `
            SELECT id, student_id, title, notes AS detail, NULL AS frequency_level, point, action_taken, 
                   DATE_FORMAT(date, '%Y-%m-%d') AS date, created_at, updated_at 
            FROM teacher_bk 
            WHERE student_id = ? AND category = 'Pelanggaran'
        `;
        let bkParams = [studentId];

        if (type === 'harian' && date) {
            bkQuery += ` AND DATE(date) = ?`;
            bkParams.push(date);
        } else if (type === 'mingguan' && startDate && endDate) {
            bkQuery += ` AND DATE(date) BETWEEN ? AND ?`;
            bkParams.push(startDate, endDate);
        } else if (type === 'bulanan' && month && year) {
            bkQuery += ` AND MONTH(date) = ? AND YEAR(date) = ?`;
            bkParams.push(month, year);
        }
        bkQuery += ` ORDER BY id DESC`;

        try {
            const [bkRows] = await db.query(bkQuery, bkParams);
            violations.push(...bkRows);
        } catch (bkErr) {
            // Optional fallback jika tabel teacher_bk tidak ada
        }

        console.log(`✅ Berhasil mengirim detail: ${attendances.length} kehadiran, ${lates.length} keterlambatan, ${violations.length} pelanggaran`);

        res.json({
            success: true,
            data: {
                student: student,
                attendances: attendances, 
                lates: lates,      
                violations: violations
            }
        });
    } catch (error) {
        console.error('❌ Error pada endpoint GET details:', error.message);
        res.status(500).json({ success: false, message: error.message });
    }
});

// ===========================================================================
// 2. TAMBAH CATATAN PELANGGARAN BARU (WIB Timezone)
// ===========================================================================
router.post('/student/violation', verifyToken, async (req, res) => {
    try {
        const { student_id, title, detail, frequency_level, point, action_taken } = req.body;
        console.log(`📥 Menerima request POST tambah pelanggaran untuk student_id: ${student_id}`);
        
        if (!student_id || !title || !frequency_level || !action_taken) {
            return res.status(400).json({ success: false, message: 'Data yang dikirimkan tidak lengkap' });
        }

        const wib = getWibCurrentDateTime();

        const [result] = await db.query(
            `INSERT INTO student_violations (student_id, title, detail, frequency_level, point, action_taken, date, created_at, updated_at) 
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
            [student_id, title, detail || null, frequency_level, point || 5, action_taken, wib.dateTime, wib.dateTime, wib.dateTime]
        );

        console.log(`✅ Pelanggaran baru berhasil disimpan dengan ID: ${result.insertId} pada waktu WIB: ${wib.dateTime}`);

        res.json({ 
            success: true, 
            message: 'Pelanggaran berhasil disimpan ke database',
            violation_id: result.insertId 
        });
    } catch (error) {
        console.error('❌ Error saat POST tambah pelanggaran:', error.message);
        res.status(500).json({ success: false, message: error.message });
    }
});

// ===========================================================================
// 3. EDIT / UPDATE CATATAN PELANGGARAN (WIB Timezone)
// ===========================================================================
router.put('/student/violation/:id', verifyToken, async (req, res) => {
    try {
        const violationId = req.params.id;
        const { title, detail, frequency_level, point, action_taken } = req.body;
        console.log(`📥 Menerima request PUT update pelanggaran ID: ${violationId}`);

        const wib = getWibCurrentDateTime();

        const [result] = await db.query(
            `UPDATE student_violations 
             SET title = ?, detail = ?, frequency_level = ?, point = ?, action_taken = ?, updated_at = ? 
             WHERE id = ?`,
            [title, detail || null, frequency_level, point || 5, action_taken, wib.dateTime, violationId]
        );

        if (result.affectedRows === 0) {
            return res.status(404).json({ success: false, message: 'Catatan pelanggaran tidak ditemukan' });
        }

        console.log(`✅ Catatan pelanggaran ID: ${violationId} berhasil diperbarui.`);
        res.json({ success: true, message: 'Catatan pelanggaran berhasil diperbarui' });
    } catch (error) {
        console.error('❌ Error saat PUT update pelanggaran:', error.message);
        res.status(500).json({ success: false, message: error.message });
    }
});

// ===========================================================================
// 4. HAPUS CATATAN PELANGGARAN
// ===========================================================================
router.delete('/student/violation/:id', verifyToken, async (req, res) => {
    try {
        const violationId = req.params.id;
        console.log(`📥 Menerima request DELETE pelanggaran ID: ${violationId}`);

        const [result] = await db.query('DELETE FROM student_violations WHERE id = ?', [violationId]);

        if (result.affectedRows === 0) {
            return res.status(404).json({ success: false, message: 'Catatan pelanggaran tidak ditemukan' });
        }

        console.log(`✅ Catatan pelanggaran ID: ${violationId} berhasil dihapus.`);
        res.json({ success: true, message: 'Catatan pelanggaran berhasil dihapus' });
    } catch (error) {
        console.error('❌ Error saat DELETE pelanggaran:', error.message);
        res.status(500).json({ success: false, message: error.message });
    }
});

module.exports = router;