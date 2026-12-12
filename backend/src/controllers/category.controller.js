'use strict';

/**
 * Handler HTTP kelola kategori (khusus admin; daftar kategori tetap di
 * product.controller). Express 5 meneruskan galat async ke error handler.
 *
 * Bentuk respons:
 *   tambah → 201 { category } + header Location
 *   ubah   → { category }
 *   hapus  → 204 tanpa body
 */
const service = require('../services/category.service');
const { validateCategoryInput } = require('../validators/category.validator');
const { parseId } = require('../utils/validation');
const HttpError = require('../utils/httpError');
const ErrorCodes = require('../constants/errorCodes');

/** Id di URL yang bukan angka positif diperlakukan sebagai kategori yang tidak ada. */
function categoryIdParam(req) {
  const id = parseId(req.params.id);
  if (!id) {
    throw new HttpError(404, ErrorCodes.CATEGORY_NOT_FOUND, 'Kategori tidak ditemukan.', undefined, {
      id: String(req.params.id),
    });
  }
  return id;
}

/** POST /categories → 201 */
async function createCategory(req, res) {
  const { name } = validateCategoryInput(req.body);
  const category = await service.createCategory(name);
  res.status(201).location(`${req.baseUrl}/${category.id}`).json({ category });
}

/** PUT /categories/:id */
async function renameCategory(req, res) {
  const id = categoryIdParam(req);
  const { name } = validateCategoryInput(req.body);
  res.json({ category: await service.renameCategory(id, name) });
}

/** DELETE /categories/:id → 204 */
async function deleteCategory(req, res) {
  await service.deleteCategory(categoryIdParam(req));
  res.status(204).end();
}

module.exports = { createCategory, renameCategory, deleteCategory };
