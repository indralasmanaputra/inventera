'use strict';

/**
 * Kelola pengguna (khusus admin): daftar, tambah, ubah (nama/role/aktif),
 * dan reset kata sandi.
 *
 * - Email unik tanpa membedakan huruf besar/kecil: email disimpan lowercase
 *   dan kolomnya ber-collation _ci (uq_users_email).
 * - Pengguna TIDAK pernah dihapus (dirujuk transaksi & riwayat stok);
 *   penonaktifan lewat is_active.
 * - Admin tidak boleh menonaktifkan atau menurunkan role akunnya sendiri,
 *   agar tidak terkunci dari fitur admin → 409 USER_SELF_LOCKOUT.
 * - Penonaktifan dan reset kata sandi me-revoke semua refresh token
 *   pengguna itu: sesinya berakhir paling lambat saat access token habis.
 *   Perubahan role berlaku saat refresh berikutnya (token dibuat dari DB).
 *
 * Setiap fungsi menerima [db] opsional: bila diberikan (koneksi transaksi),
 * pemanggil yang mengatur COMMIT/ROLLBACK — dipakai pengujian ke MySQL asli.
 */
const bcrypt = require('bcryptjs');

const { pool, withTransaction } = require('../config/database');
const users = require('../repositories/user.repository');
const refreshTokens = require('../repositories/refreshToken.repository');
const { toManagedUser } = require('../mappers/user.mapper');
const { Roles } = require('../constants/roles');
const HttpError = require('../utils/httpError');
const ErrorCodes = require('../constants/errorCodes');

/** Sama dengan auth.service.js, account.service.js & seed.sql. */
const BCRYPT_COST = 12;

// ---- Galat ------------------------------------------------------------------

function userNotFound(id) {
  return new HttpError(404, ErrorCodes.USER_NOT_FOUND, 'Pengguna tidak ditemukan.', undefined, { id: String(id) });
}

function emailDuplicate(email) {
  return new HttpError(409, ErrorCodes.EMAIL_DUPLICATE, `Email ${email} sudah dipakai pengguna lain.`, undefined, {
    email,
  });
}

function selfLockout(field) {
  const message =
    field === 'isActive'
      ? 'Anda tidak dapat menonaktifkan akun Anda sendiri.'
      : 'Anda tidak dapat menurunkan role akun Anda sendiri.';
  return new HttpError(409, ErrorCodes.USER_SELF_LOCKOUT, message, undefined, { field });
}

/** Koneksi pemanggil (tanpa COMMIT) atau transaksi baru. */
function run(db, fn) {
  return db ? fn(db) : withTransaction(fn);
}

async function lockExisting(conn, id) {
  const user = await users.lockById(conn, id);
  if (!user) throw userNotFound(id);
  return user;
}

// ---- Baca -------------------------------------------------------------------

/** @returns {Promise<object[]>} ManagedUser[] */
async function listUsers(db = pool) {
  return (await users.listAll(db)).map(toManagedUser);
}

// ---- Tulis ------------------------------------------------------------------

/**
 * @param {{ name: string, email: string, password: string, role: string }} input email sudah lowercase
 * @returns {Promise<object>} ManagedUser
 */
async function createUser({ name, email, password, role }, db) {
  // bcrypt di luar transaksi: tidak menahan kunci selama hashing.
  const passwordHash = await bcrypt.hash(password, BCRYPT_COST);
  return run(db, async (conn) => {
    if (await users.findByEmail(conn, email)) throw emailDuplicate(email);
    let id;
    try {
      id = await users.insert(conn, { name, email, passwordHash, role });
    } catch (err) {
      // Balapan dengan admin lain yang menambah email sama di sela pengecekan.
      if (err && err.code === 'ER_DUP_ENTRY') throw emailDuplicate(email);
      throw err;
    }
    return toManagedUser(await users.findById(conn, id));
  });
}

/**
 * @param {string} actorId admin yang mengubah (req.auth.userId)
 * @param {string} id pengguna yang diubah
 * @param {{ name?: string, role?: string, isActive?: boolean }} changes
 * @returns {Promise<object>} ManagedUser
 */
async function updateUser(actorId, id, changes, db) {
  return run(db, async (conn) => {
    const current = await lockExisting(conn, id);
    const next = {
      name: changes.name ?? current.name,
      role: changes.role ?? current.role,
      isActive: changes.isActive ?? Boolean(current.is_active),
    };

    if (String(current.id) === String(actorId)) {
      if (!next.isActive) throw selfLockout('isActive');
      if (current.role === Roles.ADMIN && next.role !== Roles.ADMIN) throw selfLockout('role');
    }

    await users.updateAccount(conn, current.id, next);
    if (current.is_active && !next.isActive) {
      await refreshTokens.revokeAllForUserExcept(conn, current.id, null);
    }
    return toManagedUser({ ...current, name: next.name, role: next.role, is_active: next.isActive ? 1 : 0 });
  });
}

/**
 * Reset kata sandi oleh admin; semua sesi pengguna itu di-revoke.
 * @returns {Promise<{ revokedSessions: number }>}
 */
async function resetPassword(id, newPassword, db) {
  const passwordHash = await bcrypt.hash(newPassword, BCRYPT_COST);
  return run(db, async (conn) => {
    const user = await lockExisting(conn, id);
    await users.updatePassword(conn, user.id, passwordHash);
    const revokedSessions = await refreshTokens.revokeAllForUserExcept(conn, user.id, null);
    return { revokedSessions };
  });
}

module.exports = { listUsers, createUser, updateUser, resetPassword, BCRYPT_COST };
