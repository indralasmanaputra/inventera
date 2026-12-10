'use strict';

const { config } = require('../config/env');

/**
 * Error handler terpusat — dipasang paling akhir di app.js.
 *
 * Format respons galat selalu:
 *   { status: "error", error: { code, message } }
 *
 * - Galat dengan `status`/`statusCode` 4xx dianggap aman ditampilkan; `code`
 *   dan `message`-nya diteruskan ke klien.
 * - Galat 5xx (termasuk galat tak terduga dan galat MySQL) dicatat lengkap
 *   di log, tetapi klien hanya menerima pesan umum agar detail internal
 *   (query, struktur tabel) tidak bocor. Di luar production, pesan aslinya
 *   ikut dikirim di `error.detail` untuk memudahkan debugging.
 */
// eslint-disable-next-line no-unused-vars -- Express mengenali error handler dari 4 parameter.
function errorHandler(err, req, res, next) {
  // Body JSON tidak valid (dari express.json()).
  if (err && err.type === 'entity.parse.failed') {
    return res.status(400).json({
      status: 'error',
      error: { code: 'INVALID_JSON', message: 'Body request bukan JSON yang valid.' },
    });
  }

  // Body melebihi batas ukuran express.json().
  if (err && err.type === 'entity.too.large') {
    return res.status(413).json({
      status: 'error',
      error: { code: 'PAYLOAD_TOO_LARGE', message: 'Ukuran body request terlalu besar.' },
    });
  }

  const rawStatus = Number(err && (err.status || err.statusCode));
  const status = Number.isInteger(rawStatus) && rawStatus >= 400 && rawStatus <= 599 ? rawStatus : 500;

  if (status < 500) {
    return res.status(status).json({
      status: 'error',
      error: {
        code: (err && typeof err.code === 'string' && err.code) || 'BAD_REQUEST',
        message: (err && err.message) || 'Permintaan tidak valid.',
      },
    });
  }

  console.error(`[error] ${req.method} ${req.originalUrl}`, err);

  const body = {
    status: 'error',
    error: { code: 'INTERNAL_ERROR', message: 'Terjadi kesalahan pada server.' },
  };
  if (!config.isProduction && err && err.message) body.error.detail = err.message;

  // Header mungkin sudah terkirim (mis. galat di tengah streaming).
  if (res.headersSent) return req.socket.destroy();
  return res.status(status).json(body);
}

module.exports = errorHandler;
