const express = require('express');
const router = express.Router();
const { getKbmByClass, createKbm, updateKbm, deleteKbm } = require('../controllers/kbm.controller');

// Endpoint Siswa (Mengambil jadwal berdasarkan ID kelas)
router.get('/kbm/:classId', getKbmByClass);

// Endpoint Admin (Manajemen CRUD Jadwal KBM)
router.post('/kbm', createKbm);           // Tambah jadwal
router.put('/kbm/:id', updateKbm);        // Update jadwal berdasarkan ID KBM
router.delete('/kbm/:id', deleteKbm);     // Hapus jadwal berdasarkan ID KBM

module.exports = router;