const db = require('../config/database');

// Simpan Jadwal Absen Mapel Guru (Jam 1 - 8 Saja, Tanpa Kode/Keterangan)
exports.simpanJadwalAbsenMapel = async (req, res) => {
    try {
        const { kelas_id, hari, guru_id, jam_ke, nama_mapel, jam_mulai, jam_selesai } = req.body;

        // Validasi ketat Jam Ke 1 sampai 8
        if (!jam_ke || jam_ke < 1 || jam_ke > 8) {
            return res.status(400).json({ 
                success: false, 
                message: 'Jam ke untuk absen mapel guru harus antara Jam Ke-1 sampai Jam Ke-8.' 
            });
        }

        const query = `
            INSERT INTO jadwal_absen_mapel 
            (kelas_id, hari, guru_id, jam_ke, nama_mapel, jam_mulai, jam_selesai) 
            VALUES (?, ?, ?, ?, ?, ?, ?)
        `;

        const values = [
            kelas_id, 
            hari, 
            guru_id || null, 
            jam_ke, 
            nama_mapel, 
            jam_mulai, 
            jam_selesai
        ];

        await db.execute(query, values);

        return res.status(200).json({
            success: true,
            message: 'Jadwal Absen Mapel Guru berhasil disimpan.'
        });

    } catch (error) {
        console.error(error);
        return res.status(500).json({
            success: false,
            message: 'Terjadi kesalahan pada server.',
            error: error.message
        });
    }
};