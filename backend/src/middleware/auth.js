'use strict';

/**
 * Middleware otorisasi untuk route yang butuh login.
 *
 *   router.get('/me', requireAuth, handler)
 *   router.delete('/:id', requireAuth, requireRole('admin'), handler)
 *
 * requireAuth bersifat stateless: hanya memverifikasi JWT, tanpa query DB.
 * Akibatnya, perubahan role atau penonaktifan akun berlaku paling lambat
 * saat access token habis (bawaan 15 menit), karena /auth/refresh selalu
 * memeriksa ulang is_active di database.
 */
const jwt = require('jsonwebtoken');

const { verifyAccessToken } = require('../services/token.service');
const HttpError = require('../utils/httpError');
const ErrorCodes = require('../constants/errorCodes');
const { ALL_ROLES } = require('../constants/roles');

const BEARER = /^Bearer\s+(\S+)\s*$/i;

/** Mengisi `req.auth = { userId: string, role: 'admin'|'staff' }`. */
function requireAuth(req, res, next) {
  const header = req.get('authorization');
  if (!header) {
    throw new HttpError(401, ErrorCodes.AUTH_TOKEN_MISSING, 'Token akses diperlukan. Silakan masuk.');
  }

  const match = BEARER.exec(header);
  if (!match) {
    throw new HttpError(401, ErrorCodes.AUTH_TOKEN_INVALID, 'Format header Authorization harus "Bearer <token>".');
  }

  let payload;
  try {
    payload = verifyAccessToken(match[1]);
  } catch (err) {
    if (err instanceof jwt.TokenExpiredError) {
      throw new HttpError(401, ErrorCodes.AUTH_TOKEN_EXPIRED, 'Token akses kedaluwarsa.');
    }
    throw new HttpError(401, ErrorCodes.AUTH_TOKEN_INVALID, 'Token akses tidak valid.');
  }

  req.auth = { userId: payload.sub, role: payload.role };
  next();
}

/**
 * Membatasi route untuk role tertentu. Pasang SETELAH requireAuth.
 * @param {...('admin'|'staff')} allowedRoles
 */
function requireRole(...allowedRoles) {
  const unknown = allowedRoles.filter((r) => !ALL_ROLES.includes(r));
  if (allowedRoles.length === 0 || unknown.length > 0) {
    // Galat pemrograman — gagal saat start, bukan saat request.
    throw new Error(`requireRole: role tidak dikenal (${unknown.join(', ') || 'kosong'}).`);
  }

  return function roleGuard(req, res, next) {
    if (!req.auth) {
      throw new HttpError(401, ErrorCodes.AUTH_TOKEN_MISSING, 'Token akses diperlukan. Silakan masuk.');
    }
    if (!allowedRoles.includes(req.auth.role)) {
      throw new HttpError(403, ErrorCodes.FORBIDDEN, 'Anda tidak memiliki akses untuk tindakan ini.');
    }
    next();
  };
}

module.exports = { requireAuth, requireRole };
