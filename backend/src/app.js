'use strict';

/**
 * Setup aplikasi Express (tanpa listen) — dipisah dari server.js agar mudah
 * diuji dan dipakai ulang.
 */
const express = require('express');
const cors = require('cors');

const { config } = require('./config/env');
const apiRoutes = require('./routes');
const { MEDIA_ROUTE } = require('./services/photoStorage.service');
const notFound = require('./middleware/notFound');
const errorHandler = require('./middleware/errorHandler');

const app = express();

app.disable('x-powered-by');
// Dibutuhkan agar req.ip (dipakai rate limit) adalah IP klien asli bila
// server berada di belakang proxy. 0 = akses langsung (bawaan).
app.set('trust proxy', config.trustProxy);

// CORS: dibutuhkan saat aplikasi dipratinjau lewat Flutter web.
// Autentikasi nanti memakai header Authorization (bukan cookie), jadi
// credentials tidak diaktifkan.
app.use(
  cors({
    origin: config.corsOrigin,
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
    allowedHeaders: ['Content-Type', 'Authorization', 'Idempotency-Key'],
    // Header respons yang boleh dibaca JavaScript (Flutter web).
    exposedHeaders: ['Idempotency-Replayed', 'Location', 'Retry-After'],
    maxAge: 600,
  }),
);

app.use(express.json({ limit: '1mb' }));

// File foto produk: GET /media/products/<uuid>.jpg — publik (nama acak tidak
// bisa ditebak) agar bisa dibuka Image.network tanpa header Authorization.
// Nama file tidak pernah dipakai ulang, jadi aman di-cache selamanya.
app.use(
  MEDIA_ROUTE,
  express.static(config.uploadsDir, {
    index: false,
    dotfiles: 'ignore',
    redirect: false,
    maxAge: '365d',
    immutable: true,
    setHeaders: (res) => res.set('X-Content-Type-Options', 'nosniff'),
  }),
);

app.use('/api/v1', apiRoutes);

app.use(notFound);
app.use(errorHandler);

module.exports = app;
