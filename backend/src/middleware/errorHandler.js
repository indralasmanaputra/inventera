'use strict';

const { config } = require('../config/env');
const { describeDbError, isDbUnavailableError } = require('../config/database');
const ErrorCodes = require('../constants/errorCodes');

/**
 * Error handler terpusat — dipasang paling akhir di app.js.
 *
 * Format respons galat selalu:
 *   { status: "error", error: { code, message, details? } }
 *
 * - Galat dengan `status`/`statusCode` 4xx (mis. HttpError) dianggap aman
 *   ditampilkan; `code`, `message`, dan `details`-nya diteruskan ke klien.
 * - Galat koneksi database → 503 DB_UNAVAILABLE.
 * - Galat 5xx lain (termasuk galat tak terduga dan galat query MySQL)
 *   dicatat lengkap di log, tetapi klien hanya menerima pesan umum agar
 *   detail internal (query, struktur tabel) tidak bocor. Di luar production,
 *   pesan aslinya ikut dikirim di `error.detail` untuk memudahkan debugging.
 *
 * Body request TIDAK pernah dicatat (bisa berisi kata sandi atau token).
 */
// eslint-disable-next-line no-unused-vars -- Express mengenali error handler dari 4 parameter.
function errorHandler(err, req, res, next) {
  // Header mungkin sudah terkirim (mis. galat di tengah streaming).
  if (res.headersSent) {
    console.error(`[error] ${req.method} ${req.originalUrl} (header sudah terkirim)`, err);
    return req.socket.destroy();
  }

  // Body JSON tidak valid (dari express.json()).
  if (err && err.type === 'entity.parse.failed') {
    return send(res, 400, ErrorCodes.INVALID_JSON, 'Body request bukan JSON yang valid.');
  }

  // Body melebihi batas ukuran express.json().
  if (err && err.type === 'entity.too.large') {
    return send(res, 413, ErrorCodes.PAYLOAD_TOO_LARGE, 'Ukuran body request terlalu besar.');
  }

  if (isDbUnavailableError(err)) {
    console.error(`[db] ${req.method} ${req.originalUrl}: ${describeDbError(err)}`);
    return send(res, 503, ErrorCodes.DB_UNAVAILABLE, 'Layanan sedang tidak tersedia. Coba lagi nanti.');
  }

  const rawStatus = Number(err && (err.status || err.statusCode));
  const status = Number.isInteger(rawStatus) && rawStatus >= 400 && rawStatus <= 599 ? rawStatus : 500;

  if (status < 500) {
    const code = (err && typeof err.code === 'string' && err.code) || 'BAD_REQUEST';
    const message = (err && err.message) || 'Permintaan tidak valid.';
    return send(res, status, code, message, err && err.details, undefined, err && err.extra);
  }

  console.error(`[error] ${req.method} ${req.originalUrl}`, err);
  const detail = !config.isProduction && err && err.message ? err.message : undefined;
  return send(res, status, ErrorCodes.INTERNAL_ERROR, 'Terjadi kesalahan pada server.', undefined, detail);
}

function send(res, status, code, message, details, detail, extra) {
  const error = { code, message };
  // Data pendukung (mis. available) tidak boleh menimpa field baku.
  if (extra && typeof extra === 'object') {
    for (const [key, value] of Object.entries(extra)) {
      if (!['code', 'message', 'details', 'detail'].includes(key)) error[key] = value;
    }
  }
  if (details !== undefined) error.details = details;
  if (detail !== undefined) error.detail = detail;
  return res.status(status).json({ status: 'error', error });
}

module.exports = errorHandler;
