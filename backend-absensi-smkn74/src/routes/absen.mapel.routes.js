const express = require('express');
const router = express.Router();
const absenMapelController = require('../controllers/absen.mapel.controller');

router.post('/jadwal-absen-mapel', absenMapelController.simpanJadwalAbsenMapel);

module.exports = router;