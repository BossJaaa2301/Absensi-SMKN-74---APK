// (Mengatur Middleware Utama, Proxy MinIO, dan Penggabungan Routes)

const express = require('express');
const cors = require('cors');
const { GetObjectCommand } = require('@aws-sdk/client-s3');
const path = require('path');
const { s3Client, bucketName, minioInternalEndpoint, publicDomain } = require('./config/s3');

const authRoutes = require('./routes/auth.routes');
const attendanceRoutes = require('./routes/attendance.routes');
const userRoutes = require('./routes/user.routes');
const leaveRoutes = require('./routes/leave.routes'); 
const apiRoutes = require('./routes/api'); 
const kbmRoutes = require('./routes/kbm.routes'); 
const studentRoutes = require('./routes/student.routes'); 
const teacherAttendanceScheduleRoutes = require('./routes/teacher-attendance-schedule.routes');
const teacherRoutes = require('./routes/teacher.routes'); 

// PERBAIKAN: Mengarah tepat ke file teacher_bk_routes.js (sesuai struktur file Anda)
const teacherBkRoutes = require('./routes/teacher_bk_routes'); 

const errorHandler = require('./middlewares/errorHandler');

const app = express();

app.use(cors());
app.use(express.json());

// ======================================================
// PROXY FILE MINIO (Mendukung Gambar & PDF)
// ======================================================
const bucketFileRegex = new RegExp(`^/${bucketName}/(avatars|selfies|leaves)/(.+)$`);
app.get(bucketFileRegex, async (req, res) => {
  try {
    const match = req.path.match(bucketFileRegex);
    if (!match) return res.status(404).json({ success: false, message: 'File tidak ditemukan.' });

    const folder = match[1];
    let fileName = decodeURIComponent(match[2]).replace(/\\/g, '');

    if (fileName.includes('..') || fileName.startsWith('/')) {
      return res.status(400).json({ success: false, message: 'Path file tidak valid.' });
    }

    const objectKey = `${folder}/${fileName}`;
    const command = new GetObjectCommand({ Bucket: bucketName, Key: objectKey });
    const response = await s3Client.send(command);

    if (!response.Body) return res.status(404).json({ success: false, message: 'File tidak ditemukan di MinIO.' });

    const extension = path.extname(objectKey).toLowerCase();
    const contentTypes = {
      '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.png': 'image/png',
      '.webp': 'image/webp', '.gif': 'image/gif', '.bmp': 'image/bmp', '.svg': 'image/svg+xml',
      '.pdf': 'application/pdf', // Dukungan file PDF aktif
    };

    res.setHeader('Content-Type', response.ContentType || contentTypes[extension] || 'application/octet-stream');
    if (response.ContentLength) res.setHeader('Content-Length', String(response.ContentLength));
    
    // Header agar file PDF/gambar dapat di-cache dengan baik oleh browser/aplikasi
    res.setHeader('Cache-Control', 'public, max-age=31536000, immutable');

    if (response.Body && typeof response.Body.pipe === 'function') {
      response.Body.pipe(res);
    } else {
      const chunks = [];
      for await (const chunk of response.Body) chunks.push(chunk);
      res.end(Buffer.concat(chunks));
    }
  } catch (error) {
    console.error('❌ Gagal mengambil file dari MinIO:', error.message);
    if (!res.headersSent) res.status(404).json({ success: false, message: 'File tidak ditemukan di MinIO.', error: error.message });
  }
});

// ======================================================
// STATUS SERVER
// ======================================================
app.get('/', async (req, res) => {
  res.json({
    success: true,
    message: 'API Absensi SMKN 74 Active (MySQL + MinIO)!',
    minio: { bucket: bucketName, internal_endpoint: minioInternalEndpoint, public_domain: publicDomain },
  });
});

// ======================================================
// API ROUTES
// ======================================================
app.use('/api/v1/auth', authRoutes);
app.use('/api/v1/attendance', attendanceRoutes);
app.use('/api/v1/users', userRoutes);
app.use('/api/v1', leaveRoutes); 
app.use('/api/v1/teacher-bk', teacherBkRoutes);
app.use('/teacher-bk', teacherBkRoutes);
app.use('/api/v1', apiRoutes); 
app.use('/api/v1', kbmRoutes); 
app.use('/api/v1', studentRoutes); 
app.use('/api/v1', teacherAttendanceScheduleRoutes);
// Mendaftarkan route guru dengan prefix /api/v1/teacher
app.use('/api/v1/teacher', teacherRoutes); 

// Mendaftarkan route Teacher BK (Pelanggaran Siswa)
 

// Fallback root & api prefix agar request Dio dengan variasi path tetap dapat diakses
app.use('/api', apiRoutes);
app.use('/teacher', teacherRoutes);
app.use('/', apiRoutes); 

// ======================================================
// GLOBAL ERROR HANDLER
// ======================================================
app.use(errorHandler);

module.exports = app;