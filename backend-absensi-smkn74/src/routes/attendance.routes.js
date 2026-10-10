const express = require('express');
const router = express.Router();
const attendanceController = require('../controllers/attendance.controller');
const { uploadMemory } = require('../middlewares/upload.middleware');

router.post('/check-in', uploadMemory.single('selfie'), attendanceController.checkIn);
router.post('/check-out', uploadMemory.single('selfie'), attendanceController.checkOut);
router.get('/history/:user_id', attendanceController.getHistory);
router.get('/summary/:userId', attendanceController.getAttendanceSummary);
router.get('/class-report', attendanceController.getClassAttendanceReport);

module.exports = router;