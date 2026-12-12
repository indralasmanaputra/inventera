'use strict';

/**
 * Validasi body tambah/ubah kategori: `{ name }`.
 * Aturan sama dengan CategoryValidator di Flutter.
 */
const { asObject, failValidation } = require('../utils/validation');

/** Sama dengan `categories.name VARCHAR(50)` (dihitung per karakter, bukan byte). */
const CATEGORY_NAME_MAX = 50;

/** @returns {{ name: string }} nama yang sudah di-trim */
function validateCategoryInput(rawBody) {
  const body = asObject(rawBody);
  if (typeof body.name !== 'string' || body.name.trim() === '') {
    failValidation([{ field: 'name', message: 'Nama kategori wajib diisi.' }]);
  }
  const name = body.name.trim();
  if ([...name].length > CATEGORY_NAME_MAX) {
    failValidation([{ field: 'name', message: `Nama kategori maksimal ${CATEGORY_NAME_MAX} karakter.` }]);
  }
  return { name };
}

module.exports = { validateCategoryInput, CATEGORY_NAME_MAX };
