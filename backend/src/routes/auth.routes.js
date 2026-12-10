'use strict';

const { Router } = require('express');

const controller = require('../controllers/auth.controller');
const { requireAuth } = require('../middleware/auth');
const { loginRateLimiter } = require('../middleware/rateLimit');

const router = Router();

router.post('/login', loginRateLimiter, controller.login);
router.post('/refresh', controller.refresh);
router.post('/logout', controller.logout);
router.get('/me', requireAuth, controller.me);

module.exports = router;
