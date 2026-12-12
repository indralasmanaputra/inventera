'use strict';

/**
 * Validasi body request auth. Mengembalikan nilai yang sudah dinormalisasi,
 * atau melempar HttpError 422 VALIDATION_ERROR dengan
 * details: [{ field, message }].
 */
const HttpError = require('../utils/httpError');
const ErrorCodes = require('../constants/errorCodes');

// Sama dengan LoginValidator di Flutter (mobile/lib/features/auth/domain/login_validator.dart).
const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;
const EMAIL_MAX = 254;
// Batas atas untuk mencegah body raksasa membebani bcrypt; bukan aturan kata sandi.
const PASSWORD_MAX = 1024;
const REFRESH_TOKEN_MAX = 512;
// Sama dengan LoginValidator.minPasswordLength di Flutter.
const PASSWORD_MIN = 8;

function asObject(body) {
  return body !== null && typeof body === 'object' && !Array.isArray(body) ? body : {};
}

function fail(details) {
  throw new HttpError(422, ErrorCodes.VALIDATION_ERROR, details[0].message, details);
}

/** @returns {{ email: string, password: string, rememberMe: boolean }} */
function validateLogin(rawBody) {
  const body = asObject(rawBody);
  const details = [];

  let email = '';
  if (typeof body.email !== 'string' || body.email.trim() === '') {
    details.push({ field: 'email', message: 'Alamat email wajib diisi.' });
  } else {
    email = body.email.trim().toLowerCase();
    if (email.length > EMAIL_MAX || !EMAIL_PATTERN.test(email)) {
      details.push({ field: 'email', message: 'Format alamat email tidak valid.' });
    }
  }

  // Kata sandi TIDAK di-trim (spasi bagian dari kata sandi), sama seperti Flutter.
  const password = body.password;
  if (typeof password !== 'string' || password.trim() === '') {
    details.push({ field: 'password', message: 'Kata sandi wajib diisi.' });
  } else if (password.length > PASSWORD_MAX) {
    details.push({ field: 'password', message: `Kata sandi maksimal ${PASSWORD_MAX} karakter.` });
  }

  const rememberMe = body.rememberMe === undefined ? false : body.rememberMe;
  if (typeof rememberMe !== 'boolean') {
    details.push({ field: 'rememberMe', message: 'rememberMe harus bernilai true atau false.' });
  }

  if (details.length > 0) fail(details);
  return { email, password, rememberMe };
}

/** @returns {string} refresh token mentah */
function validateRefreshToken(rawBody) {
  const body = asObject(rawBody);
  const token = body.refreshToken;
  if (typeof token !== 'string' || token.trim() === '') {
    fail([{ field: 'refreshToken', message: 'Refresh token wajib diisi.' }]);
  }
  if (token.length > REFRESH_TOKEN_MAX) {
    fail([{ field: 'refreshToken', message: 'Refresh token tidak valid.' }]);
  }
  return token.trim();
}

/**
 * Body PUT /auth/password: `{ currentPassword, newPassword, refreshToken? }`.
 * Kata sandi TIDAK di-trim. [refreshToken] opsional: sesi yang dipertahankan
 * (sesi lain di-logout); tanpa itu semua sesi di-logout.
 *
 * @returns {{ currentPassword: string, newPassword: string, refreshToken: string|null }}
 */
function validateChangePassword(rawBody) {
  const body = asObject(rawBody);
  const details = [];

  const { currentPassword, newPassword } = body;
  if (typeof currentPassword !== 'string' || currentPassword.trim() === '') {
    details.push({ field: 'currentPassword', message: 'Kata sandi lama wajib diisi.' });
  } else if (currentPassword.length > PASSWORD_MAX) {
    details.push({ field: 'currentPassword', message: `Kata sandi maksimal ${PASSWORD_MAX} karakter.` });
  }

  if (typeof newPassword !== 'string' || newPassword.trim() === '') {
    details.push({ field: 'newPassword', message: 'Kata sandi baru wajib diisi.' });
  } else if (newPassword.length < PASSWORD_MIN) {
    details.push({ field: 'newPassword', message: `Kata sandi baru minimal ${PASSWORD_MIN} karakter.` });
  } else if (newPassword.length > PASSWORD_MAX) {
    details.push({ field: 'newPassword', message: `Kata sandi maksimal ${PASSWORD_MAX} karakter.` });
  } else if (newPassword === currentPassword) {
    details.push({ field: 'newPassword', message: 'Kata sandi baru harus berbeda dari kata sandi lama.' });
  }

  let refreshToken = null;
  if (body.refreshToken !== undefined && body.refreshToken !== null) {
    if (typeof body.refreshToken !== 'string' || body.refreshToken.length > REFRESH_TOKEN_MAX) {
      details.push({ field: 'refreshToken', message: 'Refresh token tidak valid.' });
    } else if (body.refreshToken.trim() !== '') {
      refreshToken = body.refreshToken.trim();
    }
  }

  if (details.length > 0) fail(details);
  return { currentPassword, newPassword, refreshToken };
}

module.exports = {
  validateLogin,
  validateRefreshToken,
  validateChangePassword,
  PASSWORD_MIN,
  // Dipakai ulang validator kelola pengguna (user.validator.js).
  PASSWORD_MAX,
  EMAIL_PATTERN,
  EMAIL_MAX,
};
