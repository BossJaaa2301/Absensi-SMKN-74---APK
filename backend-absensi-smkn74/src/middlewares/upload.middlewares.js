//(Fungsi: Konfigurasi Multer Memory & Multer-S3)

const multer = require('multer');
const multerS3 = require('multer-s3');
const { s3Client, bucketName } = require('../config/s3');
const { sanitizeFileName } = require('../utils/helpers');

const uploadMemory = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 5 * 1024 * 1024 },
});

const uploadAvatarS3 = multer({
  storage: multerS3({
    s3: s3Client,
    bucket: bucketName,
    metadata: (req, file, cb) => cb(null, { fieldName: file.fieldname }),
    key: (req, file, cb) => {
      const safeOriginalName = sanitizeFileName(file.originalname || 'avatar.jpg');
      const fileName = `avatars/avatar-${Date.now()}-${safeOriginalName}`;
      cb(null, fileName);
    },
  }),
  limits: { fileSize: 5 * 1024 * 1024 },
});

module.exports = { uploadMemory, uploadAvatarS3 };