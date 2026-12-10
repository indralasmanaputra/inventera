'use strict';

/**
 * Handler HTTP kategori, produk, dan riwayat stok.
 * Express 5 meneruskan galat async ke error handler (tanpa try/catch).
 *
 * Bentuk respons:
 *   daftar  → { items: [...] }           (stock-movements: + nextCursor)
 *   satuan  → { item: {...} }            (lookup: + matchedBy)
 *   adjust  → { item: {...}, movement: {...} }
 *   delete  → 204 tanpa body
 */
const service = require('../services/product.service');
const {
  validateProductInput,
  validateListQuery,
  validateLookupCode,
  validateAdjustment,
} = require('../validators/product.validator');
const { validateMovementQuery } = require('../validators/stockMovement.validator');
const { validateProductPhoto } = require('../validators/photo.validator');
const { parseId } = require('../utils/validation');
const HttpError = require('../utils/httpError');
const ErrorCodes = require('../constants/errorCodes');

/** Id di URL yang bukan angka positif diperlakukan sebagai barang yang tidak ada. */
function productIdParam(req) {
  const id = parseId(req.params.id);
  if (!id) {
    throw new HttpError(404, ErrorCodes.PRODUCT_NOT_FOUND, 'Barang tidak ditemukan.', undefined, {
      id: String(req.params.id),
    });
  }
  return id;
}

/** GET /categories */
async function listCategories(req, res) {
  res.json({ items: await service.listCategories() });
}

/** GET /products?q=&category=&categoryId=&status=&sort= */
async function listProducts(req, res) {
  const filters = validateListQuery(req.query);
  res.json({ items: await service.listProducts(filters) });
}

/** GET /products/lookup?code= */
async function lookupProduct(req, res) {
  const code = validateLookupCode(req.query);
  res.json(await service.lookupProduct(code));
}

/** GET /products/:id */
async function getProduct(req, res) {
  res.json({ item: await service.getProduct(productIdParam(req)) });
}

/** POST /products → 201 */
async function createProduct(req, res) {
  const input = validateProductInput(req.body);
  const item = await service.createProduct(input, req.auth.userId);
  res.status(201).location(`${req.baseUrl}/${item.id}`).json({ item });
}

/** PUT /products/:id (body wajib berisi expectedStock) */
async function updateProduct(req, res) {
  const id = productIdParam(req);
  const input = validateProductInput(req.body, { requireExpectedStock: true });
  res.json({ item: await service.updateProduct(id, input, req.auth.userId) });
}

/** DELETE /products/:id → 204 (khusus admin) */
async function deleteProduct(req, res) {
  await service.deleteProduct(productIdParam(req), req.auth.userId);
  res.status(204).end();
}

/** PUT /products/:id/photo (multipart, field "photo") → { item } berisi photoUrl */
async function replacePhoto(req, res) {
  const id = productIdParam(req);
  const photo = validateProductPhoto(req.file);
  res.json({ item: await service.replaceProductPhoto(id, photo, req.auth.userId) });
}

/** DELETE /products/:id/photo → { item } dengan photoUrl null */
async function removePhoto(req, res) {
  res.json({ item: await service.removeProductPhoto(productIdParam(req), req.auth.userId) });
}

/** POST /products/:id/stock-adjustments */
async function adjustStock(req, res) {
  const id = productIdParam(req);
  const input = validateAdjustment(req.body);
  res.json(await service.adjustStock(id, input, req.auth.userId));
}

/** GET /stock-movements?productId=&from=&to=&limit=&cursor= */
async function listMovements(req, res) {
  const query = validateMovementQuery(req.query);
  res.json(await service.listMovements(query));
}

module.exports = {
  listCategories,
  listProducts,
  lookupProduct,
  getProduct,
  createProduct,
  updateProduct,
  deleteProduct,
  replacePhoto,
  removePhoto,
  adjustStock,
  listMovements,
};
