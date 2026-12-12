'use strict';

/**
 * Uji HTTP /api/v1/auth/password & /api/v1/auth/me/photo untuk otorisasi &
 * validasi. Semua kasus di sini ditolak sebelum menyentuh database.
 */
const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');

const app = require('../src/app');
const { closePool } = require('../src/config/database');
const { signAccessToken } = require('../src/services/token.service');

let server;
let baseUrl;
const token = signAccessToken({ id: 2, role: 'staff' });

before(async () => {
  server = app.listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}/api/v1/auth`;
});

after(async () => {
  await new Promise((resolve) => server.close(resolve));
  await closePool();
});

async function call(method, path, { auth = true, json, form } = {}) {
  const headers = {};
  if (auth) headers.Authorization = `Bearer ${token}`;
  let body;
  if (json !== undefined) {
    headers['Content-Type'] = 'application/json';
    body = JSON.stringify(json);
  } else if (form) {
    body = form;
  }
  const res = await fetch(`${baseUrl}${path}`, { method, headers, body });
  const text = await res.text();
  return { status: res.status, json: text ? JSON.parse(text) : null };
}

describe('PUT /auth/password', () => {
  it('tanpa token → 401 AUTH_TOKEN_MISSING', async () => {
    const res = await call('PUT', '/password', { auth: false, json: { currentPassword: 'a', newPassword: 'b' } });
    assert.equal(res.status, 401);
    assert.equal(res.json.error.code, 'AUTH_TOKEN_MISSING');
  });

  it('body kosong → 422 dengan details per field', async () => {
    const res = await call('PUT', '/password', { json: {} });
    assert.equal(res.status, 422);
    assert.equal(res.json.error.code, 'VALIDATION_ERROR');
    assert.deepEqual(
      res.json.error.details.map((d) => d.field),
      ['currentPassword', 'newPassword'],
    );
  });

  it('kata sandi baru < 8 karakter → 422', async () => {
    const res = await call('PUT', '/password', { json: { currentPassword: 'lama12345', newPassword: 'pendek' } });
    assert.equal(res.status, 422);
    assert.equal(res.json.error.message, 'Kata sandi baru minimal 8 karakter.');
  });
});

describe('PUT/DELETE /auth/me/photo', () => {
  it('tanpa token → 401', async () => {
    assert.equal((await call('PUT', '/me/photo', { auth: false })).status, 401);
    assert.equal((await call('DELETE', '/me/photo', { auth: false })).status, 401);
  });

  it('tanpa file → 422 PHOTO_REQUIRED', async () => {
    const form = new FormData();
    form.append('catatan', 'tanpa foto');
    const res = await call('PUT', '/me/photo', { form });
    assert.equal(res.status, 422);
    assert.equal(res.json.error.code, 'PHOTO_REQUIRED');
  });

  it('file bukan PNG/JPEG → 415 PHOTO_UNSUPPORTED_FORMAT', async () => {
    const form = new FormData();
    form.append('photo', new Blob(['bukan gambar'], { type: 'image/png' }), 'palsu.png');
    const res = await call('PUT', '/me/photo', { form });
    assert.equal(res.status, 415);
    assert.equal(res.json.error.code, 'PHOTO_UNSUPPORTED_FORMAT');
  });
});
