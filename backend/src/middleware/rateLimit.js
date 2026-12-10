'use strict';

/**
 * Rate limit login per alamat IP.
 *
 * Hanya percobaan GAGAL (401) yang dihitung: login berhasil, galat validasi,
 * atau database mati tidak menghabiskan jatah. Setelah
 * LOGIN_RATE_LIMIT_MAX kegagalan dalam LOGIN_RATE_LIMIT_WINDOW_MINUTES,
 * semua percobaan dari IP itu ditolak 429 sampai jendela waktu berakhir.
 *
 * Penyimpanan di memori proses: cukup untuk satu instance server. Bila nanti
 * dijalankan beberapa instance, ganti store (mis. Redis).
 */
const { rateLimit } = require('express-rate-limit');

const { config } = require('../config/env');
const ErrorCodes = require('../constants/errorCodes');

const { windowMs, maxFailedAttempts } = config.auth.loginRateLimit;

const loginRateLimiter = rateLimit({
  windowMs,
  limit: maxFailedAttempts,
  standardHeaders: 'draft-8',
  legacyHeaders: false,
  skipSuccessfulRequests: true,
  requestWasSuccessful: (req, res) => res.statusCode !== 401,
  handler: (req, res) => {
    const resetTime = req.rateLimit && req.rateLimit.resetTime;
    const retryAfterSeconds = resetTime
      ? Math.max(1, Math.ceil((resetTime.getTime() - Date.now()) / 1000))
      : Math.ceil(windowMs / 1000);
    const minutes = Math.ceil(retryAfterSeconds / 60);
    res.set('Retry-After', String(retryAfterSeconds));
    res.status(429).json({
      status: 'error',
      error: {
        code: ErrorCodes.AUTH_TOO_MANY_ATTEMPTS,
        message: `Terlalu banyak percobaan masuk. Coba lagi dalam ${minutes} menit.`,
      },
    });
  },
});

module.exports = { loginRateLimiter };
