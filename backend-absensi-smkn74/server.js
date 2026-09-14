//(Fungsi: Hanya untuk menjalankan server HTTP)

require('dotenv').config();
const app = require('./src/app');

const PORT = parseInt(process.env.PORT || '5000', 10);
const minioInternalEndpoint = process.env.MINIO_INTERNAL_ENDPOINT || 'http://127.0.0.1:9000';
const publicDomain = process.env.PUBLIC_DOMAIN || 'https://spiral-bunny-cassette.ngrok-free.dev';
const bucketName = process.env.AWS_S3_BUCKET_NAME || 'bucket-absensi-smkn74';

app.listen(PORT, '0.0.0.0', () => {
  console.log('');
  console.log('==========================================');
  console.log('🚀 API ABSENSI SMKN 74 BERJALAN (MODULAR)');
  console.log('==========================================');
  console.log(`🌐 Port       : ${PORT}`);
  console.log(`🗄️  Database   : ${process.env.DB_NAME || 'db_absensi_smkn74'}`);
  console.log(`📦 MinIO      : ${minioInternalEndpoint}`);
  console.log(`🪣 Bucket     : ${bucketName}`);
  console.log(`🌍 Public URL : ${publicDomain}`);
  console.log('==========================================');
  console.log('');
});