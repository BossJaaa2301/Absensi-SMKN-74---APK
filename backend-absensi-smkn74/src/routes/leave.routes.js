const express = require('express');
const router = express.Router();
const leaveController = require('../controllers/leave.controller');
const { uploadMemory } = require('../middlewares/upload.middleware');

// Endpoint untuk mengirim pengajuan izin atau sakit (Siswa) - Disesuaikan agar cocok dengan Flutter
router.post('/leave-permit/submit', uploadMemory.single('attachment'), leaveController.submitLeavePermit);
router.get('/leave-permit/student/:userId', leaveController.getStudentLeavePermits);

// ==========================================
// ENDPOINT ADMIN
// ==========================================
router.get('/admin/leave-permits', leaveController.getPendingLeaves);
router.put('/admin/leave-permit/update-status', leaveController.updateLeavePermitStatus);

module.exports = router;