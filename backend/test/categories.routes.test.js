'use strict';

/**
 * Uji HTTP /api/v1/categories untuk otorisasi & validasi. Semua kasus di sini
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

before(async () => {
  server = app.listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}/api/v1/categories`;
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

describe('/api/v1/categories — kelola kategori', () => {
  it('tanpa token → 401 AUTH_TOKEN_MISSING', async () => {
    for (const [method, path] of [
      ['POST', ''],
      ['PUT', '/1'],
      ['DELETE', '/1'],
    ]) {
      const res = await call(method, path, { body: method === 'DELETE' ? undefined : { name: 'X' } });
      assert.equal(res.status, 401, `${method} ${path}`);
      assert.equal(res.json.error.code, 'AUTH_TOKEN_MISSING');
    }
  });

  it('staff → 403 FORBIDDEN (tambah, ubah, hapus)', async () => {
    for (const [method, path] of [
      ['POST', ''],
      ['PUT', '/1'],
      ['DELETE', '/1'],
    ]) {
      const res = await call(method, path, {
        token: staffToken,
        body: method === 'DELETE' ? undefined : { name: 'Elektronik' },
      });
      assert.equal(res.status, 403, `${method} ${path}`);
      assert.equal(res.json.status, 'error');
      assert.equal(res.json.error.code, 'FORBIDDEN');
    }
  });

  it('admin, nama kosong → 422 VALIDATION_ERROR dengan details', async () => {
    const res = await call('POST', '', { token: adminToken, body: { name: '   ' } });
    assert.equal(res.status, 422);
    assert.equal(res.json.error.code, 'VALIDATION_ERROR');
    assert.deepEqual(res.json.error.details, [{ field: 'name', message: 'Nama kategori wajib diisi.' }]);
  });

  it('admin, nama > 50 karakter → 422', async () => {
    const res = await call('POST', '', { token: adminToken, body: { name: 'x'.repeat(51) } });
    assert.equal(res.status, 422);
    assert.equal(res.json.error.message, 'Nama kategori maksimal 50 karakter.');
  });

  it('admin, id bukan angka → 404 CATEGORY_NOT_FOUND', async () => {
    for (const [method, body] of [
      ['PUT', { name: 'Elektronik' }],
      ['DELETE', undefined],
    ]) {
      const res = await call(method, '/abc', { token: adminToken, body });
      assert.equal(res.status, 404, method);
      assert.equal(res.json.error.code, 'CATEGORY_NOT_FOUND');
      assert.equal(res.json.error.id, 'abc');
    }
  });
});
