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

module.exports = { validateLogin, validateRefreshToken };
