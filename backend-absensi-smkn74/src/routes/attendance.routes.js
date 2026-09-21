const express = require('express');
const router = express.Router();
const attendanceController = require('../controllers/attendance.controller');
const { uploadMemory } = require('../middlewares/upload.middleware');

router.post('/check-in', uploadMemory.single('selfie'), attendanceController.checkIn);
router.get('/history/:user_id', attendanceController.getHistory);
router.get('/summary/:userId', attendanceController.getAttendanceSummary); // <--- Endpoint baru untuk rekap ringkasan kehadiran

module.exports = router;