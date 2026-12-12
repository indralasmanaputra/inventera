'use strict';

/** Uji unit validator kelola pengguna (tanpa database). */
const { describe, it } = require('node:test');
const assert = require('node:assert/strict');

const {
  validateCreateUser,
  validateUpdateUser,
  validateResetPassword,
  USER_NAME_MAX,
} = require('../src/validators/user.validator');

/** details galat validasi dari [fn] (gagal bila tidak ada galat). */
function detailsOf(fn) {
  try {
    fn();
  } catch (err) {
    assert.equal(err.status, 422);
    assert.equal(err.code, 'VALIDATION_ERROR');
    return err.details;
  }
  assert.fail('seharusnya gagal validasi');
}

const fields = (details) => details.map((d) => d.field);

describe('validateCreateUser', () => {
  it('menormalisasi nama (trim) & email (trim + lowercase); kata sandi apa adanya', () => {
    assert.deepEqual(
      validateCreateUser({ name: '  Budi Santoso ', email: '  Budi@Gudang.CO.id ', password: ' rahasia1 ', role: 'staff' }),
      { name: 'Budi Santoso', email: 'budi@gudang.co.id', password: ' rahasia1 ', role: 'staff' },
    );
  });

  it('semua field wajib → semua galat sekaligus', () => {
    assert.deepEqual(fields(detailsOf(() => validateCreateUser({}))), ['name', 'email', 'password', 'role']);
    assert.deepEqual(fields(detailsOf(() => validateCreateUser(null))), ['name', 'email', 'password', 'role']);
  });

  it('kata sandi minimal 8 karakter; hanya spasi = kosong', () => {
    const base = { name: 'A', email: 'a@b.co', role: 'staff' };
    assert.equal(detailsOf(() => validateCreateUser({ ...base, password: '1234567' }))[0].message, 'Kata sandi minimal 8 karakter.');
    assert.equal(detailsOf(() => validateCreateUser({ ...base, password: '        ' }))[0].message, 'Kata sandi wajib diisi.');
    assert.equal(validateCreateUser({ ...base, password: '12345678' }).password, '12345678');
  });

  it('email tidak valid, role di luar enum, nama terlalu panjang', () => {
    const details = detailsOf(() =>
      validateCreateUser({ name: 'x'.repeat(USER_NAME_MAX + 1), email: 'bukan-email', password: 'rahasia123', role: 'owner' }),
    );
    assert.deepEqual(fields(details), ['name', 'email', 'role']);
    assert.match(details[2].message, /admin, staff/);
  });
});

describe('validateUpdateUser', () => {
  it('hanya field yang dikirim', () => {
    assert.deepEqual(validateUpdateUser({ name: ' Nama Baru ' }), { name: 'Nama Baru' });
    assert.deepEqual(validateUpdateUser({ role: 'admin', isActive: false }), { role: 'admin', isActive: false });
  });

  it('body kosong → minimal satu field', () => {
    assert.deepEqual(fields(detailsOf(() => validateUpdateUser({}))), ['body']);
  });

  it('tipe salah → galat per field', () => {
    assert.deepEqual(fields(detailsOf(() => validateUpdateUser({ name: '  ', role: 'root', isActive: 'false' }))), [
      'name',
      'role',
      'isActive',
    ]);
  });
});

describe('validateResetPassword', () => {
  it('newPassword minimal 8 karakter', () => {
    assert.deepEqual(validateResetPassword({ newPassword: 'baru-rahasia' }), { newPassword: 'baru-rahasia' });
    assert.deepEqual(fields(detailsOf(() => validateResetPassword({ newPassword: 'pendek' }))), ['newPassword']);
    assert.deepEqual(fields(detailsOf(() => validateResetPassword({}))), ['newPassword']);
  });
});
