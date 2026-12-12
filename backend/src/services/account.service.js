'use strict';

/**
 * Profil akun milik pengguna yang sedang masuk: ganti kata sandi dan foto
 * profil. Pemilik ditentukan dari access token (req.auth.userId), bukan dari
 * body/URL, jadi pengguna hanya bisa mengubah akunnya sendiri.
 *
 * Setiap fungsi menerima [db] opsional: bila diberikan (koneksi transaksi),
 * pemanggil yang mengatur COMMIT/ROLLBACK — dipakai pengujian ke MySQL asli.
 */
const bcrypt = require('bcryptjs');

const { withTransaction } = require('../config/database');
const users = require('../repositories/user.repository');
const refreshTokens = require('../repositories/refreshToken.repository');
const tokens = require('./token.service');
const photoStorage = require('./photoStorage.service');
const { toAuthUser } = require('../mappers/user.mapper');
const HttpError = require('../utils/httpError');
const ErrorCodes = require('../constants/errorCodes');

/** Sama dengan auth.service.js & seed.sql. */
const BCRYPT_COST = 12;

const userGone = () => new HttpError(401, ErrorCodes.AUTH_TOKEN_INVALID, 'Token akses tidak valid.');
const accountDisabled = () =>
  new HttpError(401, ErrorCodes.AUTH_ACCOUNT_DISABLED, 'Akun ini dinonaktifkan. Hubungi admin.');
const wrongPassword = () => new HttpError(401, ErrorCodes.AUTH_WRONG_PASSWORD, 'Kata sandi lama salah.');

/** Koneksi pemanggil (tanpa COMMIT) atau transaksi baru. */
function run(db, fn) {
  return db ? fn(db) : withTransaction(fn);
}

/** Mengunci baris user aktif; hilang/nonaktif → 401 (sesi tidak berlaku lagi). */
async function lockActiveUser(conn, userId) {
  const user = await users.lockById(conn, userId);
  if (!user) throw userGone();
  if (!user.is_active) throw accountDisabled();
  return user;
}

/**
 * Ganti kata sandi. Kata sandi lama salah → 401 AUTH_WRONG_PASSWORD.
 * Setelah berhasil, semua refresh token lain milik user di-revoke (perangkat
 * lain harus masuk ulang); [refreshToken] = sesi yang dipertahankan.
 *
 * @param {string} userId
 * @param {{ currentPassword: string, newPassword: string, refreshToken: string|null }} input
 * @returns {Promise<{ revokedSessions: number }>}
 */
async function changePassword(userId, { currentPassword, newPassword, refreshToken }, db) {
  return run(db, async (conn) => {
    const user = await lockActiveUser(conn, userId);
    if (!(await bcrypt.compare(currentPassword, user.password_hash))) throw wrongPassword();

    await users.updatePassword(conn, user.id, await bcrypt.hash(newPassword, BCRYPT_COST));
    const keepHash = refreshToken ? tokens.hashRefreshToken(refreshToken) : null;
    const revokedSessions = await refreshTokens.revokeAllForUserExcept(conn, user.id, keepHash);
    return { revokedSessions };
  });
}

/**
 * Mengganti foto profil:
 *   1. file baru ditulis ke disk (di luar transaksi);
 *   2. transaksi: kunci user, set photo_path baru;
 *   3. gagal → file baru dihapus; berhasil → file lama dihapus.
 *
 * @param {{ buffer: Buffer, format: 'png'|'jpeg' }} photo sudah divalidasi
 * @returns {Promise<object>} AuthUser dengan photoUrl baru
 */
async function replaceUserPhoto(userId, { buffer, format }, db) {
  const newPath = await photoStorage.saveUserPhoto(buffer, format);
  let result;
  try {
    result = await run(db, async (conn) => {
      const user = await lockActiveUser(conn, userId);
      await users.setPhotoPath(conn, user.id, newPath);
      return { user: { ...user, photo_path: newPath }, oldPath: user.photo_path };
    });
  } catch (err) {
    await photoStorage.deleteStoredPhoto(newPath);
    throw err;
  }
  await photoStorage.deleteStoredPhoto(result.oldPath);
  return toAuthUser(result.user);
}

/** Menghapus foto profil. Idempoten: tanpa foto → tetap berhasil. */
async function removeUserPhoto(userId, db) {
  const result = await run(db, async (conn) => {
    const user = await lockActiveUser(conn, userId);
    if (user.photo_path) await users.setPhotoPath(conn, user.id, null);
    return { user: { ...user, photo_path: null }, oldPath: user.photo_path };
  });
  await photoStorage.deleteStoredPhoto(result.oldPath);
  return toAuthUser(result.user);
}

module.exports = { changePassword, replaceUserPhoto, removeUserPhoto };
