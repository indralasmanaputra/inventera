'use strict';

/**
 * Logika autentikasi: login, rotasi refresh token, logout, profil.
 *
 * Masa berlaku refresh token:
 * - Login tanpa rememberMe → config.auth.refreshTokenTtlSeconds (1 hari).
 * - Login dengan rememberMe → config.auth.refreshTokenRememberTtlSeconds (30 hari).
 * - Refresh (rotasi) → token baru mewarisi DURASI token lama (sesi geser):
 *   sesi "Ingat saya" tetap 30 hari sejak pemakaian terakhir.
 */
const crypto = require('node:crypto');
const bcrypt = require('bcryptjs');

const { config } = require('../config/env');
const { pool, withTransaction } = require('../config/database');
const users = require('../repositories/user.repository');
const refreshTokens = require('../repositories/refreshToken.repository');
const tokens = require('./token.service');
const { toAuthUser } = require('../mappers/user.mapper');
const HttpError = require('../utils/httpError');
const ErrorCodes = require('../constants/errorCodes');

/** Cost bcrypt yang sama dengan hash di database (seed.sql memakai 12). */
const BCRYPT_COST = 12;

/**
 * Hash pembanding untuk email yang tidak terdaftar: bcrypt tetap dijalankan
 * agar waktu respons "email tidak ada" ≈ "kata sandi salah" (mencegah
 * enumerasi akun lewat perbedaan waktu). Dibuat sekali saat modul dimuat.
 */
const dummyHashPromise = bcrypt.hash(crypto.randomBytes(16).toString('hex'), BCRYPT_COST);

const invalidCredentials = () =>
  new HttpError(401, ErrorCodes.AUTH_INVALID_CREDENTIALS, 'Email atau kata sandi salah.');
const accountDisabled = () =>
  new HttpError(401, ErrorCodes.AUTH_ACCOUNT_DISABLED, 'Akun ini dinonaktifkan. Hubungi admin.');
const invalidRefreshToken = () =>
  new HttpError(
    401,
    ErrorCodes.AUTH_REFRESH_TOKEN_INVALID,
    'Sesi berakhir atau tidak valid. Silakan masuk kembali.',
  );

function buildSession(user, refreshToken) {
  return {
    accessToken: tokens.signAccessToken(user),
    refreshToken,
    expiresIn: config.auth.accessTokenTtlSeconds,
    user: toAuthUser(user),
  };
}

/**
 * @param {{ email: string, password: string, rememberMe: boolean }} input
 *   email sudah dinormalisasi oleh validator.
 */
async function login({ email, password, rememberMe }) {
  const user = await users.findByEmail(pool, email);
  const hash = user ? user.password_hash : await dummyHashPromise;
  const passwordMatches = await bcrypt.compare(password, hash);

  // Pesan yang sama untuk email tidak terdaftar & kata sandi salah.
  if (!user || !passwordMatches) throw invalidCredentials();
  // Status nonaktif hanya diungkap kepada yang mengetahui kata sandinya.
  if (!user.is_active) throw accountDisabled();

  const refreshToken = tokens.generateRefreshToken();
  const ttlSeconds = rememberMe ? config.auth.refreshTokenRememberTtlSeconds : config.auth.refreshTokenTtlSeconds;

  await withTransaction(async (conn) => {
    await refreshTokens.insert(conn, {
      userId: user.id,
      tokenHash: tokens.hashRefreshToken(refreshToken),
      ttlSeconds,
    });
    await users.touchLastLogin(conn, user.id);
  });

  return buildSession(user, refreshToken);
}

/**
 * Rotasi: token lama di-revoke dan token baru diterbitkan dalam SATU
 * transaksi. Token yang tidak ada, kedaluwarsa, atau sudah di-revoke → 401.
 */
async function refresh(rawRefreshToken) {
  const tokenHash = tokens.hashRefreshToken(rawRefreshToken);

  return withTransaction(async (conn) => {
    const stored = await refreshTokens.findByHashForUpdate(conn, tokenHash);
    if (!stored || stored.is_revoked || stored.is_expired) throw invalidRefreshToken();

    const user = await users.findById(conn, stored.user_id);
    if (!user) throw invalidRefreshToken();
    if (!user.is_active) throw accountDisabled();

    const newRefreshToken = tokens.generateRefreshToken();
    await refreshTokens.revokeById(conn, stored.id);
    await refreshTokens.insert(conn, {
      userId: user.id,
      tokenHash: tokens.hashRefreshToken(newRefreshToken),
      ttlSeconds: stored.ttl_seconds,
    });

    return buildSession(user, newRefreshToken);
  });
}

/**
 * Me-revoke refresh token. Idempoten: token yang tidak dikenal atau sudah
 * di-revoke tetap dianggap berhasil (tidak membocorkan keberadaan token).
 */
async function logout(rawRefreshToken) {
  await refreshTokens.revokeByHash(pool, tokens.hashRefreshToken(rawRefreshToken));
}

/** Profil user pemilik access token; user yang hilang/nonaktif → 401. */
async function getCurrentUser(userId) {
  const user = await users.findById(pool, userId);
  if (!user) {
    throw new HttpError(401, ErrorCodes.AUTH_TOKEN_INVALID, 'Token akses tidak valid.');
  }
  if (!user.is_active) throw accountDisabled();
  return toAuthUser(user);
}

module.exports = { login, refresh, logout, getCurrentUser };
