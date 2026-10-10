const express = require('express');
const router = express.Router();
const { verifyAdmin } = require('../middlewares/auth.middleware');
const {
  getTeacherAttendanceSchedules,
  createTeacherAttendanceSchedule,
  updateTeacherAttendanceSchedule,
  deleteTeacherAttendanceSchedule,
} = require('../controllers/teacher-attendance-schedule.controller');

router.get('/admin/teacher-attendance-schedules', verifyAdmin, getTeacherAttendanceSchedules);
router.post('/admin/teacher-attendance-schedules', verifyAdmin, createTeacherAttendanceSchedule);
router.put('/admin/teacher-attendance-schedules/:id', verifyAdmin, updateTeacherAttendanceSchedule);
router.delete('/admin/teacher-attendance-schedules/:id', verifyAdmin, deleteTeacherAttendanceSchedule);

module.exports = router;
