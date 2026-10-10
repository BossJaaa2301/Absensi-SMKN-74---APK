const express = require('express');
const router = express.Router();
const { getKbmByClass, createKbm, updateKbm, deleteKbm } = require('../controllers/kbm.controller');
const { verifyAdmin } = require('../middlewares/auth.middleware');

// Endpoint Siswa (Mengambil jadwal berdasarkan ID kelas)
router.get('/kbm/:classId', getKbmByClass);

// Endpoint Admin (Manajemen CRUD Jadwal KBM)
router.post('/kbm', verifyAdmin, createKbm);           // Tambah jadwal
router.put('/kbm/:id', verifyAdmin, updateKbm);        // Update jadwal berdasarkan ID KBM
router.delete('/kbm/:id', verifyAdmin, deleteKbm);     // Hapus jadwal berdasarkan ID KBM

module.exports = router;