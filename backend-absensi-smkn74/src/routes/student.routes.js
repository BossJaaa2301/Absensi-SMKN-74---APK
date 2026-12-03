const express = require('express');
const router = express.Router();
const studentController = require('../controllers/student.controller');

// Endpoint untuk menambah siswa (yang otomatis masuk ke tabel students & users)
router.post('/admin/students', studentController.addStudent);

// Endpoint untuk memperbarui data siswa berdasarkan ID
router.put('/admin/students/:id', studentController.updateStudent);

// Endpoint untuk menghapus siswa berdasarkan ID
router.delete('/admin/students/:id', studentController.deleteStudent);

module.exports = router;