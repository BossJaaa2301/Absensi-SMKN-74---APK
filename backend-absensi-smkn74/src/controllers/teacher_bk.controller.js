const db = require('../config/database');

// Helper untuk mendapatkan tanggal dan waktu saat ini dalam zona waktu WIB (Asia/Jakarta)
function getWibDateTime() {
    const now = new Date();
    // Mengonversi waktu ke zona WIB menggunakan Intl
    const formatterDate = new Intl.DateTimeFormat('en-CA', {
        timeZone: 'Asia/Jakarta',
        year: 'numeric',
        month: '2-digit',
        day: '2-digit'
    });
    const formatterTime = new Intl.DateTimeFormat('en-GB', {
        timeZone: 'Asia/Jakarta',
        hour: '2-digit',
        minute: '2-digit',
        second: '2-digit',
        hour12: false
    });

    return {
        date: formatterDate.format(now), // Format: YYYY-MM-DD
        time: formatterTime.format(now)  // Format: HH:mm:ss
    };
}

// 1. Ambil semua data kelas untuk dropdown
exports.getClasses = async (req, res) => {
    try {
        const [classes] = await db.query('SELECT id, name, name AS class_name FROM classes ORDER BY name ASC');
        res.status(200).json({ success: true, data: classes });
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
};

// 2. Ambil daftar siswa berdasarkan ID Kelas
exports.getStudentsByClass = async (req, res) => {
    try {
        const { classId } = req.params;
        const [students] = await db.query(
            'SELECT * FROM students WHERE class_id = ? ORDER BY name ASC', 
            [classId]
        );
        res.status(200).json({ success: true, data: students });
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
};

// 3. Ambil Detail Siswa & 3 Data Utama (Kehadiran, Keterlambatan, Pelanggaran) dari tabel teacher_bk
exports.getStudentBkDetails = async (req, res) => {
    try {
        const { studentId } = req.params;

        // Ambil data siswa & kelasnya
        const [studentRows] = await db.query(
            `SELECT students.*, classes.name AS class_name 
             FROM students 
             JOIN classes ON students.class_id = classes.id 
             WHERE students.id = ?`, 
            [studentId]
        );

        if (studentRows.length === 0) {
            return res.status(404).json({ success: false, message: 'Siswa tidak ditemukan' });
        }

        const student = studentRows[0];

        // Ambil semua rekam jejak dari tabel tunggal teacher_bk diurutkan dari yang terbaru
        const [records] = await db.query(
            'SELECT * FROM teacher_bk WHERE student_id = ? ORDER BY date DESC, time DESC', 
            [studentId]
        );

        // Memastikan pencocokan kategori dilakukan secara case-insensitive atau trim
        const attendances = records.filter(r => r.category && r.category.trim().toLowerCase() === 'kehadiran');
        const lates = records.filter(r => r.category && r.category.trim().toLowerCase() === 'keterlambatan');
        
        // Memastikan data pelanggaran tersaring dengan akurat
        const violations = records.filter(r => r.category && (
            r.category.trim().toLowerCase() === 'pelanggaran' || 
            r.category.toLowerCase().includes('pelanggaran')
        ));

        res.status(200).json({
            success: true,
            data: {
                student,
                attendances,
                lates,
                violations
            }
        });
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
};

// 4. Tambah Catatan Baru ke teacher_bk (Kehadiran / Keterlambatan / Pelanggaran) dengan Zona Waktu WIB
exports.storeBkRecord = async (req, res) => {
    try {
        const { studentId } = req.params;
        let { category, date, time, status, title, detail, frequency_level, point, action_taken, notes } = req.body;

        // Dapatkan waktu riil berbasis WIB (Asia/Jakarta) jika tanggal/waktu dari client kosong
        const wib = getWibDateTime();
        const recordDate = date ? date : wib.date;
        const recordTime = time ? time : wib.time;

        // Auto-detect kategori jika tidak dikirim dari frontend
        let resolvedCategory = category;
        if (!resolvedCategory) {
            resolvedCategory = 'pelanggaran'; 
        }

        let finalNotes = notes;
        if (detail && !finalNotes) {
            finalNotes = detail;
        }

        await db.query(
            `INSERT INTO teacher_bk 
             (student_id, category, date, time, status, title, point, action_taken, notes, created_at, updated_at) 
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NOW(), NOW())`,
            [
                studentId, 
                resolvedCategory.trim().toLowerCase(), 
                recordDate, 
                recordTime, 
                status || null, 
                title || null, 
                point || 5, 
                action_taken || null, 
                finalNotes || null
            ]
        );

        res.status(201).json({ success: true, message: 'Catatan BK berhasil ditambahkan' });
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
};

// 5. Update / Edit Catatan Pelanggaran / BK berdasarkan ID unik baris
exports.updateBkRecord = async (req, res) => {
    try {
        const { recordId } = req.params;
        let { title, detail, frequency_level, point, action_taken, notes } = req.body;

        let finalNotes = notes;
        if (detail && !finalNotes) {
            finalNotes = detail;
        }

        await db.query(
            `UPDATE teacher_bk 
             SET title = ?, point = ?, action_taken = ?, notes = ?, updated_at = NOW() 
             WHERE id = ?`,
            [
                title || null,
                point || 5,
                action_taken || null,
                finalNotes || null,
                recordId
            ]
        );

        res.status(200).json({ success: true, message: 'Catatan berhasil diperbarui' });
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
};

// 6. Hapus Catatan BK secara spesifik berdasarkan ID unik baris (Mencegah data lain ikut terhapus)
exports.deleteBkRecord = async (req, res) => {
    try {
        const { recordId } = req.params; // ID unik dari baris tabel teacher_bk
        
        await db.query('DELETE FROM teacher_bk WHERE id = ?', [recordId]);

        res.status(200).json({ success: true, message: 'Catatan berhasil dihapus' });
    } catch (error) {
        res.status(500).json({ success: false, message: error.message });
    }
};