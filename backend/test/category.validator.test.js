'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');

const { validateCategoryInput, CATEGORY_NAME_MAX } = require('../src/validators/category.validator');

/** Menjalankan validator dan mengembalikan HttpError yang dilempar. */
function fails(body) {
  try {
    validateCategoryInput(body);
  } catch (err) {
    return err;
  }
  assert.fail('validasi seharusnya gagal');
}

test('nama di-trim', () => {
  assert.deepEqual(validateCategoryInput({ name: '  Elektronik  ' }), { name: 'Elektronik' });
});

test('nama wajib diisi (kosong, spasi, tidak ada, bukan string)', () => {
  for (const body of [{ name: '' }, { name: '   ' }, {}, { name: 12 }, { name: null }, null, ['x'], 'Elektronik']) {
    const err = fails(body);
    assert.equal(err.status, 422);
    assert.equal(err.code, 'VALIDATION_ERROR');
    assert.equal(err.message, 'Nama kategori wajib diisi.');
    assert.deepEqual(err.details, [{ field: 'name', message: 'Nama kategori wajib diisi.' }]);
  }
});

test(`nama maksimal ${CATEGORY_NAME_MAX} karakter (setelah trim)`, () => {
  assert.equal(validateCategoryInput({ name: 'a'.repeat(CATEGORY_NAME_MAX) }).name.length, CATEGORY_NAME_MAX);
  assert.equal(validateCategoryInput({ name: ` ${'a'.repeat(CATEGORY_NAME_MAX)} ` }).name.length, CATEGORY_NAME_MAX);

  const err = fails({ name: 'a'.repeat(CATEGORY_NAME_MAX + 1) });
  assert.equal(err.status, 422);
  assert.equal(err.message, `Nama kategori maksimal ${CATEGORY_NAME_MAX} karakter.`);
});

test('panjang dihitung per karakter, bukan unit UTF-16 (emoji = 1 karakter, seperti VARCHAR MySQL)', () => {
  assert.doesNotThrow(() => validateCategoryInput({ name: '📦'.repeat(CATEGORY_NAME_MAX) }));
  assert.equal(fails({ name: '📦'.repeat(CATEGORY_NAME_MAX + 1) }).status, 422);
});
