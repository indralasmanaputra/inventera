'use strict';

/**
 * Uji HTTP /api/v1/users untuk otorisasi & validasi. Semua kasus di sini
 * ditolak sebelum menyentuh database, jadi tidak butuh MySQL.
 */
const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');

const app = require('../src/app');
const { closePool } = require('../src/config/database');
const { signAccessToken } = require('../src/services/token.service');

let server;
let baseUrl;
const adminToken = signAccessToken({ id: 1, role: 'admin' });
const staffToken = signAccessToken({ id: 2, role: 'staff' });

const ENDPOINTS = [
  ['GET', '', undefined],
  ['POST', '', { name: 'Budi', email: 'budi@gudang.co.id', password: 'rahasia123', role: 'staff' }],
  ['PUT', '/5', { isActive: false }],
  ['PUT', '/5/password', { newPassword: 'rahasia-baru' }],
];

before(async () => {
  server = app.listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}/api/v1/users`;
});

after(async () => {
  await new Promise((resolve) => server.close(resolve));
  await closePool();
});

async function call(method, path, { token, body } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  const res = await fetch(`${baseUrl}${path}`, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  return { status: res.status, json: text ? JSON.parse(text) : null };
}

describe('/api/v1/users — kelola pengguna', () => {
  it('tanpa token → 401 AUTH_TOKEN_MISSING di semua endpoint', async () => {
    for (const [method, path, body] of ENDPOINTS) {
      const res = await call(method, path, { body });
      assert.equal(res.status, 401, `${method} ${path}`);
      assert.equal(res.json.error.code, 'AUTH_TOKEN_MISSING');
    }
  });

  it('staff → 403 FORBIDDEN di semua endpoint (termasuk daftar)', async () => {
    for (const [method, path, body] of ENDPOINTS) {
      const res = await call(method, path, { token: staffToken, body });
      assert.equal(res.status, 403, `${method} ${path}`);
      assert.equal(res.json.error.code, 'FORBIDDEN');
    }
  });

  it('admin, tambah dengan kata sandi pendek & role salah → 422 dengan details', async () => {
    const res = await call('POST', '', {
      token: adminToken,
      body: { name: 'Budi', email: 'budi@gudang.co.id', password: 'pendek', role: 'owner' },
    });
    assert.equal(res.status, 422);
    assert.equal(res.json.error.code, 'VALIDATION_ERROR');
    assert.deepEqual(
      res.json.error.details.map((d) => d.field),
      ['password', 'role'],
    );
  });

  it('admin, ubah tanpa field → 422', async () => {
    const res = await call('PUT', '/5', { token: adminToken, body: {} });
    assert.equal(res.status, 422);
    assert.equal(res.json.error.details[0].field, 'body');
  });

  it('admin, reset kata sandi pendek → 422', async () => {
    const res = await call('PUT', '/5/password', { token: adminToken, body: { newPassword: '123' } });
    assert.equal(res.status, 422);
    assert.equal(res.json.error.details[0].field, 'newPassword');
  });

  it('admin, id URL tidak valid → 404 USER_NOT_FOUND', async () => {
    for (const path of ['/abc', '/0', '/abc/password']) {
      const body = path.endsWith('/password') ? { newPassword: 'rahasia-baru' } : { name: 'X' };
      const res = await call('PUT', path, { token: adminToken, body });
      assert.equal(res.status, 404, path);
      assert.equal(res.json.error.code, 'USER_NOT_FOUND');
      assert.equal(res.json.error.id, path.split('/')[1]);
    }
  });
});
