'use strict';

const { Router } = require('express');
const { ping, describeDbError } = require('../config/database');

const router = Router();

/**
 * GET /api/v1/health
 * 200 { status: "ok",    db: "connected" }    — SELECT 1 berhasil
 * 503 { status: "error", db: "disconnected" } — database tidak dapat dihubungi
 */
router.get('/', async (req, res) => {
  try {
    await ping();
    res.json({ status: 'ok', db: 'connected' });
  } catch (err) {
    // Detail hanya di log server; klien cukup tahu DB tidak tersedia.
    console.error(`[health] ${describeDbError(err)}`);
    res.status(503).json({ status: 'error', db: 'disconnected' });
  }
});

module.exports = router;
