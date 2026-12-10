'use strict';

/**
 * Router utama API v1 — dipasang di `/api/v1` oleh app.js.
 * Router fitur (auth, products, sales, ...) ditambahkan di sini pada tahap
 * berikutnya.
 */
const { Router } = require('express');
const healthRoutes = require('./health.routes');
const authRoutes = require('./auth.routes');

const router = Router();

router.use('/health', healthRoutes);
router.use('/auth', authRoutes);

module.exports = router;
