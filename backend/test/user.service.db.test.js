'use strict';

/**
 * Uji kelola pengguna ke MySQL ASLI (backend/.env). Setiap tes berjalan di
 * dalam transaksi yang SELALU di-ROLLBACK, jadi data tidak berubah.
 * Dilewati (skip) bila database tidak dapat dihubungi.
 */
const { describe, it, before, after, beforeEach, afterEach } = require('node:test');
const assert = require('node:assert/strict');
const bcrypt = require('bcryptjs');

const { pool, closePool } = require('../src/config/database');
const service = require('../src/services/user.service');
const users = require('../src/repositories/user.repository');
const refreshTokens = require('../src/repositories/refreshToken.repository');
const tokens = require('../src/services/token.service');

const PASSWORD = 'rahasia-awal-1';
const MISSING_ID = '18446744073709551';

let dbError = null;
let conn = null;

before(async () => {
  try {
    await pool.query('SELECT 1 FROM users LIMIT 1');
  } catch (err) {
    dbError = err;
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

/** Email unik per tes agar tidak bentrok dengan data asli. */
const uniqueEmail = (tag) => `uji.${tag}.${Date.now()}.${Math.floor(Math.random() * 1e6)}@inventera.test`;

async function createUser(tag, role = 'staff') {
  return service.createUser({ name: `Uji ${tag}`, email: uniqueEmail(tag), password: PASSWORD, role }, conn);
}

/** Refresh token aktif (belum di-revoke) milik [userId]. */
async function activeSessions(userId) {
  const [rows] = await conn.execute(
    'SELECT COUNT(*) AS n FROM refresh_tokens WHERE user_id = ? AND revoked_at IS NULL',
    [userId],
  );
  return Number(rows[0].n);
}

async function addSession(userId) {
  await refreshTokens.insert(conn, {
    userId,
    tokenHash: tokens.hashRefreshToken(`uji-${userId}-${Math.random()}`),
    ttlSeconds: 3600,
  });
}

describe('user.service (MySQL, ROLLBACK)', () => {
  beforeEach(async (t) => {
    if (dbError) return t.skip(`MySQL tidak tersedia: ${dbError.code || dbError.message}`);
    conn = await pool.getConnection();
    await conn.beginTransaction();
  });

  afterEach(async () => {
    if (!conn) return;
    try {
      await conn.rollback();
    } finally {
      conn.release();
      conn = null;
    }
  });

  it('tambah pengguna → ManagedUser tanpa hash; kata sandi tersimpan sebagai bcrypt', async (t) => {
    if (!conn) return t.skip();
    const created = await createUser('tambah');
    assert.match(created.id, /^[1-9][0-9]*$/);
    assert.equal(created.role, 'staff');
    assert.equal(created.isActive, true);
    assert.equal(created.photoUrl, null);
    assert.deepEqual(Object.keys(created).sort(), ['email', 'id', 'isActive', 'name', 'photoUrl', 'role']);

    const row = await users.findById(conn, created.id);
    assert.match(row.password_hash, /^\$2[aby]\$12\$/);
    assert.equal(await bcrypt.compare(PASSWORD, row.password_hash), true);
  });

  it('daftar memuat pengguna baru; yang aktif lebih dulu', async (t) => {
    if (!conn) return t.skip();
    const a = await createUser('daftar-a');
    const b = await createUser('daftar-b');
    await service.updateUser('0', b.id, { isActive: false }, conn);

    const list = await service.listUsers(conn);
    const ids = list.map((u) => u.id);
    assert.ok(ids.includes(a.id) && ids.includes(b.id));
    const firstInactive = list.findIndex((u) => !u.isActive);
    assert.ok(list.slice(firstInactive).every((u) => !u.isActive), 'aktif dulu, lalu nonaktif');
  });

  it('email duplikat (beda huruf besar/kecil) → 409 EMAIL_DUPLICATE', async (t) => {
    if (!conn) return t.skip();
    const created = await createUser('duplikat');
    const err = await rejection(
      service.createUser({ name: 'Lain', email: created.email, password: PASSWORD, role: 'staff' }, conn),
    );
    assert.equal(err.status, 409);
    assert.equal(err.code, 'EMAIL_DUPLICATE');
    assert.equal(err.extra.email, created.email);

    // Collation _ci: huruf besar di DB juga dianggap sama (berjaga-jaga data lama).
    await conn.execute('UPDATE users SET email = UPPER(email) WHERE id = ?', [created.id]);
    const err2 = await rejection(
      service.createUser({ name: 'Lain', email: created.email, password: PASSWORD, role: 'staff' }, conn),
    );
    assert.equal(err2.code, 'EMAIL_DUPLICATE');
  });

  it('ubah nama & role; field yang tidak dikirim tetap', async (t) => {
    if (!conn) return t.skip();
    const created = await createUser('ubah');
    const updated = await service.updateUser('0', created.id, { name: 'Nama Baru', role: 'admin' }, conn);
    assert.deepEqual(
      { name: updated.name, role: updated.role, isActive: updated.isActive, email: updated.email },
      { name: 'Nama Baru', role: 'admin', isActive: true, email: created.email },
    );
    const row = await users.findById(conn, created.id);
    assert.equal(row.name, 'Nama Baru');
    assert.equal(row.role, 'admin');
  });

  it('pengguna tidak ada → 404 USER_NOT_FOUND (ubah & reset)', async (t) => {
    if (!conn) return t.skip();
    for (const promise of [
      service.updateUser('0', MISSING_ID, { name: 'X' }, conn),
      service.resetPassword(MISSING_ID, 'rahasia-baru-1', conn),
    ]) {
      const err = await rejection(promise);
      assert.equal(err.status, 404);
      assert.equal(err.code, 'USER_NOT_FOUND');
      assert.equal(err.extra.id, MISSING_ID);
    }
  });

  it('admin tidak bisa menonaktifkan / menurunkan role dirinya; ubah nama sendiri boleh', async (t) => {
    if (!conn) return t.skip();
    const admin = await createUser('admin-sendiri', 'admin');

    const off = await rejection(service.updateUser(admin.id, admin.id, { isActive: false }, conn));
    assert.equal(off.status, 409);
    assert.equal(off.code, 'USER_SELF_LOCKOUT');
    assert.equal(off.extra.field, 'isActive');

    const demote = await rejection(service.updateUser(admin.id, admin.id, { role: 'staff' }, conn));
    assert.equal(demote.code, 'USER_SELF_LOCKOUT');
    assert.equal(demote.extra.field, 'role');

    const row = await users.findById(conn, admin.id);
    assert.equal(row.role, 'admin');
    assert.equal(row.is_active, 1);

    assert.equal((await service.updateUser(admin.id, admin.id, { name: 'Admin Baru', role: 'admin' }, conn)).name, 'Admin Baru');
  });

  it('admin boleh menonaktifkan admin lain; sesi pengguna itu di-revoke', async (t) => {
    if (!conn) return t.skip();
    const actor = await createUser('aktor', 'admin');
    const other = await createUser('admin-lain', 'admin');
    await addSession(other.id);
    await addSession(other.id);
    assert.equal(await activeSessions(other.id), 2);

    const updated = await service.updateUser(actor.id, other.id, { isActive: false }, conn);
    assert.equal(updated.isActive, false);
    assert.equal(await activeSessions(other.id), 0);

    // Aktifkan lagi → tidak ada efek samping pada sesi.
    assert.equal((await service.updateUser(actor.id, other.id, { isActive: true }, conn)).isActive, true);
  });

  it('reset kata sandi → hash baru & semua sesi pengguna itu di-revoke', async (t) => {
    if (!conn) return t.skip();
    const created = await createUser('reset');
    await addSession(created.id);

    const result = await service.resetPassword(created.id, 'kata-sandi-baru', conn);
    assert.deepEqual(result, { revokedSessions: 1 });
    assert.equal(await activeSessions(created.id), 0);
    const row = await users.findById(conn, created.id);
    assert.equal(await bcrypt.compare('kata-sandi-baru', row.password_hash), true);
    assert.equal(await bcrypt.compare(PASSWORD, row.password_hash), false);
  });
});
