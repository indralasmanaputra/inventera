'use strict';

/**
 * Access token (JWT) dan refresh token (opaque).
 *
 * - Access token : HS256, umur config.auth.accessTokenTtlSeconds (bawaan
 *                  15 menit). Payload hanya { sub, role } ditambah klaim
 *                  standar iat/exp — tidak ada data pribadi.
 * - Refresh token: 32 byte acak (base64url, 43 karakter). Database hanya
 *                  menyimpan hash SHA-256-nya (hex, 64 karakter).
 */
const crypto = require('node:crypto');
const jwt = require('jsonwebtoken');

const { config } = require('../config/env');
const { ALL_ROLES } = require('../constants/roles');

const ALGORITHM = 'HS256';

/** @param {{ id: number|string, role: string }} user */
function signAccessToken(user) {
  return jwt.sign({ role: user.role }, config.auth.jwtSecret, {
    algorithm: ALGORITHM,
    subject: String(user.id),
    expiresIn: config.auth.accessTokenTtlSeconds,
  });
}

/**
 * Memverifikasi tanda tangan, algoritma, dan masa berlaku.
 * Melempar `TokenExpiredError` bila kedaluwarsa, `JsonWebTokenError` bila
 * tidak valid (termasuk payload yang tidak sesuai format).
 *
 * @returns {{ sub: string, role: string }}
 */
function verifyAccessToken(token) {
  // `algorithms` wajib dikunci agar token "alg: none"/algoritma lain ditolak.
  const payload = jwt.verify(token, config.auth.jwtSecret, { algorithms: [ALGORITHM] });
  if (
    typeof payload !== 'object' ||
    payload === null ||
    typeof payload.sub !== 'string' ||
    !/^[1-9][0-9]*$/.test(payload.sub) ||
    !ALL_ROLES.includes(payload.role)
  ) {
    throw new jwt.JsonWebTokenError('payload token tidak valid');
  }
  return { sub: payload.sub, role: payload.role };
}

function generateRefreshToken() {
  return crypto.randomBytes(32).toString('base64url');
}

/** SHA-256 hex — nilai yang disimpan di refresh_tokens.token_hash. */
function hashRefreshToken(token) {
  return crypto.createHash('sha256').update(token, 'utf8').digest('hex');
}

module.exports = { signAccessToken, verifyAccessToken, generateRefreshToken, hashRefreshToken };
