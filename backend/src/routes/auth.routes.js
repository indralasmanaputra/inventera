'use strict';

const { Router } = require('express');

const controller = require('../controllers/auth.controller');
const { requireAuth } = require('../middleware/auth');
const { loginRateLimiter } = require('../middleware/rateLimit');
const { productPhotoUpload } = require('../middleware/upload');

const router = Router();

router.post('/login', loginRateLimiter, controller.login);
router.post('/refresh', controller.refresh);
router.post('/logout', controller.logout);
router.get('/me', requireAuth, controller.me);
// Kata sandi lama salah (401) dihitung oleh rate limit yang sama dengan login.
router.put('/password', requireAuth, loginRateLimiter, controller.changePassword);
// Penerima multipart yang sama dengan foto produk (field "photo", maks. 5 MB).
router.put('/me/photo', requireAuth, productPhotoUpload, controller.replacePhoto);
router.delete('/me/photo', requireAuth, controller.removePhoto);

module.exports = router;
