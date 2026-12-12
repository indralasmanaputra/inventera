'use strict';

/**
 * Uji profil akun ke MySQL ASLI (backend/.env). Setiap tes memakai user uji
 * yang dibuat DI DALAM transaksi yang SELALU di-ROLLBACK, jadi data tidak
 * berubah. File foto yang dibuat tes dihapus lagi.
 *
 * Dilewati (skip) bila database tidak dapat dihubungi ATAU migrasi
 * database/migrations/002_add_user_photo.sql belum dijalankan.
 */
const fs = require('node:fs');
const { describe, it, before, after, beforeEach, afterEach } = require('node:test');
const assert = require('node:assert/strict');
const bcrypt = require('bcryptjs');

const { pool, closePool } = require('../src/config/database');
const service = require('../src/services/account.service');
const users = require('../src/repositories/user.repository');
const photoStorage = require('../src/services/photoStorage.service');
const tokens = require('../src/services/token.service');

const OLD_PASSWORD = 'lama-rahasia-1';
const NEW_PASSWORD = 'baru-rahasia-2';
// 1×1 PNG minimal yang lolos detectImageFormat.
const PNG = Buffer.from(
  '89504e470d0a1a0a0000000d4948445200000001000000010806000000' + '1f15c4890000000d49444154789c6300010000050001' + '0d0a2db40000000049454e44ae426082',
  'hex',
);

let skipReason = null;
let conn = null;
let userId = null;
const createdFiles = [];

before(async () => {
  try {
    const [rows] = await pool.query(
      `SELECT COUNT(*) AS n FROM information_schema.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'users' AND COLUMN_NAME = 'photo_path'`,
    );
    if (Number(rows[0].n) === 0) skipReason = 'kolom users.photo_path belum ada — jalankan migrasi 002 dulu';
  } catch (err) {
    skipReason = `MySQL tidak tersedia: ${err.code || err.message}`;
  }
});

after(async () => {
  await closePool();
});

async function rejection(promise) {
  try {
    await promise;
  } catch (err) {
    return err;
  }
  assert.fail('seharusnya gagal');
}

async function insertRefreshToken(raw) {
  await conn.execute(
    `INSERT INTO refresh_tokens (user_id, token_hash, expires_at)
     VALUES (?, ?, CURRENT_TIMESTAMP(3) + INTERVAL 1 DAY)`,
    [userId, tokens.hashRefreshToken(raw)],
  );
}

async function activeTokenHashes() {
  const [rows] = await conn.execute('SELECT token_hash FROM refresh_tokens WHERE user_id = ? AND revoked_at IS NULL', [
    userId,
  ]);
  return rows.map((r) => r.token_hash);
}

describe('account.service (MySQL, ROLLBACK)', () => {
  beforeEach(async (t) => {
    if (skipReason) return t.skip(skipReason);
    conn = await pool.getConnection();
    await conn.beginTransaction();
    const [result] = await conn.execute(
      `INSERT INTO users (name, email, password_hash, role) VALUES ('Uji Profil', 'uji.profil@inventera.test', ?, 'staff')`,
      [await bcrypt.hash(OLD_PASSWORD, 4)],
    );
    userId = String(result.insertId);
  });

  afterEach(async () => {
    for (const file of createdFiles.splice(0)) await photoStorage.deleteStoredPhoto(file);
    if (!conn) return;
    try {
      await conn.rollback();
    } finally {
      conn.release();
      conn = null;
    }
  });

  it('kata sandi lama salah → 401 AUTH_WRONG_PASSWORD, hash tidak berubah', async (t) => {
    if (!conn) return t.skip();
    const before = (await users.findById(conn, userId)).password_hash;
    const err = await rejection(
      service.changePassword(userId, { currentPassword: 'salah-total', newPassword: NEW_PASSWORD, refreshToken: null }, conn),
    );
    assert.equal(err.status, 401);
    assert.equal(err.code, 'AUTH_WRONG_PASSWORD');
    assert.equal((await users.findById(conn, userId)).password_hash, before);
  });

  it('ganti kata sandi: hash baru valid, sesi lain di-revoke, sesi saat ini dipertahankan', async (t) => {
    if (!conn) return t.skip();
    await insertRefreshToken('sesi-ini');
    await insertRefreshToken('sesi-hp-lain');
    await insertRefreshToken('sesi-laptop-lain');

    const result = await service.changePassword(
      userId,
      { currentPassword: OLD_PASSWORD, newPassword: NEW_PASSWORD, refreshToken: 'sesi-ini' },
      conn,
    );

    assert.deepEqual(result, { revokedSessions: 2 });
    const hash = (await users.findById(conn, userId)).password_hash;
    assert.equal(await bcrypt.compare(NEW_PASSWORD, hash), true);
    assert.equal(await bcrypt.compare(OLD_PASSWORD, hash), false);
    assert.deepEqual(await activeTokenHashes(), [tokens.hashRefreshToken('sesi-ini')]);
  });

  it('tanpa refreshToken → semua sesi di-revoke', async (t) => {
    if (!conn) return t.skip();
    await insertRefreshToken('sesi-a');
    const result = await service.changePassword(
      userId,
      { currentPassword: OLD_PASSWORD, newPassword: NEW_PASSWORD, refreshToken: null },
      conn,
    );
    assert.equal(result.revokedSessions, 1);
    assert.deepEqual(await activeTokenHashes(), []);
  });

  it('akun nonaktif → 401 AUTH_ACCOUNT_DISABLED', async (t) => {
    if (!conn) return t.skip();
    await conn.execute('UPDATE users SET is_active = 0 WHERE id = ?', [userId]);
    const err = await rejection(
      service.changePassword(userId, { currentPassword: OLD_PASSWORD, newPassword: NEW_PASSWORD, refreshToken: null }, conn),
    );
    assert.equal(err.code, 'AUTH_ACCOUNT_DISABLED');
  });

  it('ganti foto: file tersimpan di users/, photoUrl dikirim, foto lama dihapus saat diganti', async (t) => {
    if (!conn) return t.skip();
    const first = await service.replaceUserPhoto(userId, { buffer: PNG, format: 'png' }, conn);
    const firstPath = (await users.findById(conn, userId)).photo_path;
    createdFiles.push(firstPath);

    assert.match(firstPath, /^users\/[0-9a-f-]{36}\.png$/);
    assert.equal(first.id, userId);
    assert.ok(first.photoUrl.endsWith(`/media/${firstPath}`));
    assert.equal(fs.existsSync(photoStorage.storedPhotoPath(firstPath)), true);
    assert.equal('photo_path' in first, false);

    await service.replaceUserPhoto(userId, { buffer: PNG, format: 'png' }, conn);
    const secondPath = (await users.findById(conn, userId)).photo_path;
    createdFiles.push(secondPath);
    assert.notEqual(secondPath, firstPath);
    assert.equal(fs.existsSync(photoStorage.storedPhotoPath(firstPath)), false);
  });

  it('hapus foto: photo_path NULL, file dihapus, idempoten', async (t) => {
    if (!conn) return t.skip();
    await service.replaceUserPhoto(userId, { buffer: PNG, format: 'png' }, conn);
    const path = (await users.findById(conn, userId)).photo_path;
    createdFiles.push(path);

    const user = await service.removeUserPhoto(userId, conn);
    assert.equal(user.photoUrl, null);
    assert.equal((await users.findById(conn, userId)).photo_path, null);
    assert.equal(fs.existsSync(photoStorage.storedPhotoPath(path)), false);

    assert.equal((await service.removeUserPhoto(userId, conn)).photoUrl, null);
  });

  it('user tidak ada → 401 dan file foto baru tidak tertinggal', async (t) => {
    if (!conn) return t.skip();
    const before = fs.readdirSync(photoStorage.storedPhotoPath('users/00000000-0000-0000-0000-000000000000.png').replace(/[^\\/]+$/, ''));
    const err = await rejection(service.replaceUserPhoto('999999999999', { buffer: PNG, format: 'png' }, conn));
    assert.equal(err.code, 'AUTH_TOKEN_INVALID');
    const afterFiles = fs.readdirSync(photoStorage.storedPhotoPath('users/00000000-0000-0000-0000-000000000000.png').replace(/[^\\/]+$/, ''));
    assert.deepEqual(afterFiles.sort(), before.sort());
  });
});
