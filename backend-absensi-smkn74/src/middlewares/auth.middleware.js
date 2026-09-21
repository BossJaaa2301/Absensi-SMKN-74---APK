const jwt = require('jsonwebtoken');
const JWT_SECRET = process.env.JWT_SECRET || 'kunci_rahasia_sangat_aman_smkn74';

// Middleware Autorisasi Token & Cek Role Admin
const verifyAdmin = (req, res, next) => {
  try {
    const authHeader = req.headers['authorization'];
    
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      return res.status(401).json({ success: false, message: 'Akses ditolak! Token tidak ditemukan.' });
    }

    const token = authHeader.split(' ')[1];

    // Verifikasi Token JWT secara aman
    jwt.verify(token, JWT_SECRET, (err, decoded) => {
      if (err) {
        return res.status(403).json({ success: false, message: 'Token tidak valid atau sudah kedaluwarsa.' });
      }

      // Cek apakah user memiliki hak akses role admin
      if (decoded.role !== 'admin') {
        return res.status(403).json({ success: false, message: 'Akses dilarang! Anda bukan Administrator.' });
      }

      // Simpan data user ke request untuk digunakan di controller
      req.user = decoded;
      next();
    });
  } catch (error) {
    return res.status(500).json({ success: false, message: 'Kesalahan internal pada autentikasi.' });
  }
};

module.exports = { verifyAdmin };