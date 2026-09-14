//(Fungsi: Membersihkan URL Avatar dan Sanitasi Nama File)

const path = require('path');
const { bucketName, publicDomain } = require('../config/s3');

const cleanAvatarUrl = (url) => {
  if (!url) return null;
  let urlString = String(url).replace(/\\/g, '');
  const oldHosts = ['10.10.10.31', 'localhost:9000', '127.0.0.1:9000'];
  const hasOldHost = oldHosts.some((host) => urlString.includes(host));

  if (hasOldHost) {
    const marker = `/${bucketName}/`;
    const parts = urlString.split(marker);
    if (parts.length > 1) {
      return `${publicDomain}/${bucketName}/${parts[1]}`;
    }
  }
  return urlString;
};

const sanitizeFileName = (originalName) => {
  let fileName = path.basename(originalName || 'file').replace(/\\/g, '');
  fileName = fileName.replace(/[^a-zA-Z0-9._-]/g, '_');
  if (!fileName) fileName = 'file';
  return fileName;
};

module.exports = { cleanAvatarUrl, sanitizeFileName };