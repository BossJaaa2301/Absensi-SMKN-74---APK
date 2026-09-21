const express = require('express');
const router = express.Router();
const authController = require('../controllers/auth.controller');

router.post('/login', authController.loginAdminOrUser);
router.put('/change-password', authController.changePassword);
router.post('/forgot-password', authController.forgotPassword);

module.exports = router;