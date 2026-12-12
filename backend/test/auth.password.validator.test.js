'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');

const { validateChangePassword, PASSWORD_MIN } = require('../src/validators/auth.validator');

function fails(body) {
  try {
    validateChangePassword(body);
  } catch (err) {
    return err;
  }
  assert.fail('validasi seharusnya gagal');
}

test('body valid: kata sandi tidak di-trim, refreshToken opsional', () => {
  assert.deepEqual(validateChangePassword({ currentPassword: ' lama123 ', newPassword: ' baru12345 ' }), {
    currentPassword: ' lama123 ',
    newPassword: ' baru12345 ',
    refreshToken: null,
  });
  assert.equal(
    validateChangePassword({ currentPassword: 'lama', newPassword: 'barubaru', refreshToken: ' rt ' }).refreshToken,
    'rt',
  );
});

test('kata sandi lama & baru wajib diisi (semua galat dikumpulkan)', () => {
  const err = fails({ currentPassword: '   ', newPassword: 42 });
  assert.equal(err.status, 422);
  assert.equal(err.code, 'VALIDATION_ERROR');
  assert.deepEqual(err.details, [
    { field: 'currentPassword', message: 'Kata sandi lama wajib diisi.' },
    { field: 'newPassword', message: 'Kata sandi baru wajib diisi.' },
  ]);
  assert.equal(fails(null).details.length, 2);
});

test(`kata sandi baru minimal ${PASSWORD_MIN} karakter (sama dengan LoginValidator)`, () => {
  const err = fails({ currentPassword: 'lama12345', newPassword: 'a'.repeat(PASSWORD_MIN - 1) });
  assert.equal(err.message, `Kata sandi baru minimal ${PASSWORD_MIN} karakter.`);
  assert.doesNotThrow(() => validateChangePassword({ currentPassword: 'x', newPassword: 'a'.repeat(PASSWORD_MIN) }));
});

test('kata sandi baru harus berbeda dari yang lama', () => {
  const err = fails({ currentPassword: 'rahasia123', newPassword: 'rahasia123' });
  assert.equal(err.message, 'Kata sandi baru harus berbeda dari kata sandi lama.');
});

test('kata sandi terlalu panjang & refreshToken bukan string ditolak', () => {
  assert.equal(fails({ currentPassword: 'x', newPassword: 'a'.repeat(1025) }).details[0].field, 'newPassword');
  assert.equal(fails({ currentPassword: 'x', newPassword: 'barubaru', refreshToken: 5 }).details[0].field, 'refreshToken');
});
