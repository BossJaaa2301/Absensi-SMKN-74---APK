const express = require('express');
const router = express.Router();
const studentController = require('../controllers/student.controller');

// Endpoint untuk menambah siswa (yang otomatis masuk ke tabel students & users)
router.post('/admin/students', studentController.addStudent);

module.exports = router;