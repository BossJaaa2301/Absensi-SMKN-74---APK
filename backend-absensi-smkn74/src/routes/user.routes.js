const express = require('express');
const router = express.Router();
const userController = require('../controllers/user.controller');
const { uploadAvatarS3 } = require('../middlewares/upload.middleware');

router.post('/profile-picture', (req, res, next) => {
  uploadAvatarS3.single('avatar')(req, res, (err) => {
    if (err) {
      return res.status(400).json({ success: false, message: `Gagal Unggah Avatar ke MinIO: ${err.message}` });
    }
    next();
  });
}, userController.uploadProfilePicture);

router.get('/profile/:user_id', userController.getProfile);

module.exports = router;