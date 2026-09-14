const express = require('express');
const router = express.Router();
const attendanceController = require('../controllers/attendance.controller');
const { uploadMemory } = require('../middlewares/upload.middleware');

router.post('/check-in', uploadMemory.single('selfie'), attendanceController.checkIn);
router.get('/history/:user_id', attendanceController.getHistory);

module.exports = router;