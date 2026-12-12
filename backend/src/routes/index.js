'use strict';

/**
 * Router utama API v1 — dipasang di `/api/v1` oleh app.js.
 * Router fitur (auth, products, sales, ...) ditambahkan di sini pada tahap
 * berikutnya.
 */
const { Router } = require('express');
const healthRoutes = require('./health.routes');
const authRoutes = require('./auth.routes');
const categoriesRoutes = require('./categories.routes');
const productsRoutes = require('./products.routes');
const stockMovementsRoutes = require('./stockMovements.routes');
const salesRoutes = require('./sales.routes');
const usersRoutes = require('./users.routes');

const router = Router();

router.use('/health', healthRoutes);
router.use('/auth', authRoutes);
router.use('/categories', categoriesRoutes);
router.use('/products', productsRoutes);
router.use('/stock-movements', stockMovementsRoutes);
router.use('/sales', salesRoutes);
router.use('/users', usersRoutes);

module.exports = router;
