'use strict';

/**
 * Validasi request produk & stok. Aturan dan pesan mengikuti
 * InventoryValidator / ManualCodeValidator di Flutter, sehingga galat server
 * sama dengan galat yang sudah dikenal pengguna.
 */
const { UNITS } = require('../constants/units');
const {
  asObject,
  failValidation,
  parseId,
  queryString,
  isIntegerInRange,
  optionalText,
} = require('../utils/validation');

const NAME_MIN = 3;
const NAME_MAX = 80;
const SKU_MIN = 3;
const SKU_MAX = 32;
const DESCRIPTION_MAX = 500;
const NOTE_MAX = 120; // sama dengan bottom sheet "Sesuaikan Stok"
const MAX_QUANTITY = 999_999;
const MAX_PRICE = 999_999_999_999;
const SEARCH_MAX = 100;
const CATEGORY_NAME_MAX = 50;

const SKU_PATTERN = /^[A-Za-z0-9-]+$/;
const BARCODE_PATTERN = /^[0-9]{8,14}$/;
const CODE_PATTERN = /^[A-Z0-9-]+$/;

const STATUSES = ['all', 'available', 'low', 'out', 'needsRestock'];
const SORTS = ['recorded', 'nameAsc', 'nameDesc', 'stockAsc', 'stockDesc'];
const ADJUSTMENT_TYPES = ['inbound', 'outbound'];

function validatePrice(value, field, requiredMessage, details) {
  if (value === undefined || value === null || value === '') {
    details.push({ field, message: requiredMessage });
  } else if (!isIntegerInRange(value, 0, MAX_PRICE)) {
    details.push({ field, message: 'Harga harus berupa angka bulat tanpa titik atau koma.' });
  }
}

/**
 * Body InventoryItemInput (tambah/ubah barang).
 *
 * Kategori boleh dikirim sebagai `categoryId` (disarankan) atau `category`
 * (nama, seperti model Dart saat ini); `categoryId` diutamakan.
 *
 * @param {unknown} rawBody
 * @param {{ requireExpectedStock?: boolean }} [options]
 */
function validateProductInput(rawBody, { requireExpectedStock = false } = {}) {
  const body = asObject(rawBody);
  const details = [];

  // Nama
  let name = '';
  if (typeof body.name !== 'string' || body.name.trim() === '') {
    details.push({ field: 'name', message: 'Nama barang wajib diisi.' });
  } else {
    name = body.name.trim();
    if (name.length < NAME_MIN || name.length > NAME_MAX) {
      details.push({ field: 'name', message: `Nama barang harus ${NAME_MIN}–${NAME_MAX} karakter.` });
    }
  }

  // SKU — disimpan UPPERCASE
  let sku = '';
  if (typeof body.sku !== 'string' || body.sku.trim() === '') {
    details.push({ field: 'sku', message: 'Kode SKU wajib diisi.' });
  } else {
    sku = body.sku.trim();
    if (!SKU_PATTERN.test(sku)) {
      details.push({ field: 'sku', message: 'Kode SKU hanya boleh berisi huruf, angka, dan tanda hubung (-).' });
    } else if (sku.length < SKU_MIN || sku.length > SKU_MAX) {
      details.push({ field: 'sku', message: `Kode SKU harus ${SKU_MIN}–${SKU_MAX} karakter.` });
    }
    sku = sku.toUpperCase();
  }

  // Barcode (opsional)
  const barcode = optionalText(body.barcode);
  if (!barcode.ok || (barcode.value !== null && !BARCODE_PATTERN.test(barcode.value))) {
    details.push({ field: 'barcode', message: 'Barcode harus berupa 8–14 digit angka.' });
  }

  // Kategori
  let categoryId = null;
  let categoryName = null;
  if (body.categoryId !== undefined && body.categoryId !== null) {
    categoryId = parseId(body.categoryId);
    if (categoryId === null) details.push({ field: 'categoryId', message: 'Kategori tidak valid.' });
  } else if (typeof body.category === 'string' && body.category.trim() !== '') {
    categoryName = body.category.trim();
    if (categoryName.length > CATEGORY_NAME_MAX) details.push({ field: 'category', message: 'Kategori tidak valid.' });
  } else {
    details.push({ field: 'category', message: 'Pilih kategori barang.' });
  }

  // Satuan
  let unit = '';
  if (typeof body.unit !== 'string' || body.unit.trim() === '') {
    details.push({ field: 'unit', message: 'Pilih satuan barang.' });
  } else {
    unit = body.unit.trim().toLowerCase();
    if (!UNITS.includes(unit)) {
      details.push({ field: 'unit', message: `Satuan tidak dikenal. Pilihan: ${UNITS.join(', ')}.` });
    }
  }

  // Stok & batas minimum
  if (!isIntegerInRange(body.stock, 0, MAX_QUANTITY)) {
    details.push({ field: 'stock', message: 'Stok harus antara 0 dan 999.999.' });
  }
  if (!isIntegerInRange(body.minStock, 0, MAX_QUANTITY)) {
    details.push({ field: 'minStock', message: 'Batas minimum harus antara 0 dan 999.999.' });
  }

  // Harga (unitPrice = harga jual, sama dengan model Dart)
  validatePrice(body.purchasePrice, 'purchasePrice', 'Harga beli wajib diisi.', details);
  validatePrice(body.unitPrice, 'unitPrice', 'Harga jual wajib diisi.', details);

  // Deskripsi (opsional)
  const description = optionalText(body.description);
  if (!description.ok || (description.value !== null && description.value.length > DESCRIPTION_MAX)) {
    details.push({ field: 'description', message: `Deskripsi maksimal ${DESCRIPTION_MAX} karakter.` });
  }

  // expectedStock — pencegah lost update saat ubah barang
  let expectedStock;
  if (requireExpectedStock) {
    if (!isIntegerInRange(body.expectedStock, 0, MAX_QUANTITY)) {
      details.push({
        field: 'expectedStock',
        message: 'expectedStock wajib diisi dengan stok barang saat form dibuka (0–999.999).',
      });
    } else {
      expectedStock = body.expectedStock;
    }
  }

  if (details.length > 0) failValidation(details);

  const input = {
    name,
    sku,
    barcode: barcode.value,
    categoryId,
    categoryName,
    unit,
    stock: body.stock,
    minStock: body.minStock,
    purchasePrice: body.purchasePrice,
    unitPrice: body.unitPrice,
    description: description.value,
  };
  if (requireExpectedStock) input.expectedStock = expectedStock;
  return input;
}

/** Query GET /products: q, category | categoryId, status, sort. */
function validateListQuery(rawQuery) {
  const query = asObject(rawQuery);
  const details = [];

  const q = queryString(query.q);
  if (q === null || (q !== undefined && q.length > SEARCH_MAX)) {
    details.push({ field: 'q', message: `Kata kunci pencarian maksimal ${SEARCH_MAX} karakter.` });
  }

  const category = queryString(query.category);
  if (category === null || (category !== undefined && category.length > CATEGORY_NAME_MAX)) {
    details.push({ field: 'category', message: 'Kategori tidak valid.' });
  }

  const rawCategoryId = queryString(query.categoryId);
  const categoryId = rawCategoryId === undefined || rawCategoryId === '' ? null : parseId(rawCategoryId);
  if (rawCategoryId === null || (rawCategoryId && categoryId === null)) {
    details.push({ field: 'categoryId', message: 'Kategori tidak valid.' });
  }

  const status = queryString(query.status) || 'all';
  if (!STATUSES.includes(status)) {
    details.push({ field: 'status', message: `status harus salah satu dari: ${STATUSES.join(', ')}.` });
  }

  const sort = queryString(query.sort) || 'recorded';
  if (!SORTS.includes(sort)) {
    details.push({ field: 'sort', message: `sort harus salah satu dari: ${SORTS.join(', ')}.` });
  }

  if (details.length > 0) failValidation(details);

  // Dipecah per kata: SETIAP kata harus ditemukan (sama dengan InventoryFilter Dart).
  const words = (q || '')
    .trim()
    .toLowerCase()
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 10);

  return {
    words,
    categoryName: category && category.trim() !== '' ? category.trim() : null,
    categoryId,
    status,
    sort,
  };
}

/** Query GET /products/lookup?code= — barcode atau SKU (sama dengan ManualCodeValidator). */
function validateLookupCode(rawQuery) {
  const raw = queryString(asObject(rawQuery).code);
  const code = typeof raw === 'string' ? raw.trim().toUpperCase() : '';
  if (code === '') failValidation([{ field: 'code', message: 'Masukkan nomor barcode atau SKU.' }]);
  if (!CODE_PATTERN.test(code)) {
    failValidation([{ field: 'code', message: 'Kode hanya boleh berisi huruf, angka, dan tanda hubung (-).' }]);
  }
  if (code.length < 3 || code.length > 32) failValidation([{ field: 'code', message: 'Kode harus 3–32 karakter.' }]);
  return code;
}

/** Body POST /products/:id/stock-adjustments. */
function validateAdjustment(rawBody) {
  const body = asObject(rawBody);
  const details = [];

  if (!ADJUSTMENT_TYPES.includes(body.type)) {
    details.push({ field: 'type', message: 'Jenis penyesuaian harus inbound atau outbound.' });
  }
  if (!isIntegerInRange(body.quantity, 1, MAX_QUANTITY)) {
    details.push({ field: 'quantity', message: 'Jumlah harus bilangan bulat 1–999.999.' });
  }
  const note = optionalText(body.note);
  if (!note.ok || (note.value !== null && note.value.length > NOTE_MAX)) {
    details.push({ field: 'note', message: `Catatan maksimal ${NOTE_MAX} karakter.` });
  }

  if (details.length > 0) failValidation(details);
  return { type: body.type, quantity: body.quantity, note: note.value };
}

module.exports = {
  validateProductInput,
  validateListQuery,
  validateLookupCode,
  validateAdjustment,
  MAX_QUANTITY,
};
