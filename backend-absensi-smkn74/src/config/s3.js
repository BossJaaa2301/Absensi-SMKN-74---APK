//(Fungsi: Inisialisasi AWS SDK S3 untuk MinIO / S3-Compatible)

const { S3Client } = require('@aws-sdk/client-s3');
require('dotenv').config();

const defaultRailwayDomain = 'https://absensi-smkn-74-apk-production.up.railway.app';

const minioInternalEndpoint =
  process.env.MINIO_INTERNAL_ENDPOINT ||
  process.env.MINIO_ENDPOINT ||
  'http://127.0.0.1:9000';

const publicDomain = (
  process.env.PUBLIC_DOMAIN ||
  process.env.RAILWAY_PUBLIC_DOMAIN_URL ||
  defaultRailwayDomain
).replace(/\/+$/, '');

const bucketName = process.env.AWS_S3_BUCKET_NAME || 'bucket-absensi-smkn74';

const s3Client = new S3Client({
  endpoint: minioInternalEndpoint,
  region: process.env.AWS_REGION || 'us-east-1',
  credentials: {
    accessKeyId: process.env.AWS_ACCESS_KEY_ID || 'minioadmin',
    secretAccessKey: process.env.AWS_SECRET_ACCESS_KEY || 'minioadmin',
  },
  forcePathStyle: true,
});

module.exports = { s3Client, minioInternalEndpoint, publicDomain, bucketName };