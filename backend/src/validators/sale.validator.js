'use strict';

/**
 * Validasi request penjualan.
 *
 * Checkout hanya menerima { items: [{ productId, quantity }], note? }.
 * Field lain (mis. unitPrice dari keranjang) DIABAIKAN: harga selalu diambil
 * dari database saat checkout.
 */
const HttpError = require('../utils/httpError');
const ErrorCodes = require('../constants/errorCodes');
const { asObject, failValidation, parseId, isIntegerInRange, optionalText } = require('../utils/validation');
const { parseRangePage } = require('./page.validator');

const MAX_LINES = 100;
const MAX_QUANTITY = 999_999;
const NOTE_MAX = 255;
// Disarankan UUID v4 (36 karakter); kolom sales.idempotency_key = CHAR(36).
const IDEMPOTENCY_KEY_PATTERN = /^[A-Za-z0-9_-]{8,36}$/;

/**
 * @returns {{ items: Array<{ productId: string, quantity: number }>, note: string|null }}
 *   items sudah digabung per productId, urut kemunculan pertama (= urutan
 *   baris transaksi, sama dengan urutan keranjang di Flutter).
 */
function validateCheckout(rawBody) {
  const body = asObject(rawBody);

  if (body.items !== undefined && !Array.isArray(body.items)) {
    failValidation([{ field: 'items', message: 'items harus berupa array.' }]);
  }
  const rawItems = body.items ?? [];
  if (rawItems.length === 0) {
    throw new HttpError(422, ErrorCodes.EMPTY_CART, 'Keranjang masih kosong.');
  }
  if (rawItems.length > MAX_LINES) {
    failValidation([{ field: 'items', message: `Maksimal ${MAX_LINES} baris barang per transaksi.` }]);
  }

  const details = [];
  const merged = new Map(); // productId → quantity (Map mempertahankan urutan sisip)
  rawItems.forEach((raw, index) => {
    const item = asObject(raw);
    const productId = parseId(item.productId);
    if (!productId) details.push({ field: `items[${index}].productId`, message: 'productId tidak valid.' });
    if (!isIntegerInRange(item.quantity, 1, MAX_QUANTITY)) {
      details.push({ field: `items[${index}].quantity`, message: 'Jumlah harus bilangan bulat 1–999.999.' });
    }
    if (productId && Number.isInteger(item.quantity)) {
      merged.set(productId, (merged.get(productId) ?? 0) + item.quantity);
    }
  });

  const note = optionalText(body.note);
  if (!note.ok || (note.value !== null && note.value.length > NOTE_MAX)) {
    details.push({ field: 'note', message: `Catatan maksimal ${NOTE_MAX} karakter.` });
  }

  if (details.length > 0) failValidation(details);

  return {
    items: [...merged].map(([productId, quantity]) => ({ productId, quantity })),
    note: note.value,
  };
}

/** Header Idempotency-Key (opsional). `null` bila tidak dikirim. */
function validateIdempotencyKey(rawHeader) {
  if (rawHeader === undefined || rawHeader === '') return null;
  const key = String(rawHeader).trim();
  if (!IDEMPOTENCY_KEY_PATTERN.test(key)) {
    failValidation([
      {
        field: 'Idempotency-Key',
        message: 'Idempotency-Key harus 8–36 karakter (huruf, angka, - atau _); disarankan UUID v4.',
      },
    ]);
  }
  return key;
}

/** Query GET /sales: from, to, limit, cursor. */
function validateSaleListQuery(rawQuery) {
  const details = [];
  const page = parseRangePage(asObject(rawQuery), details);
  if (details.length > 0) failValidation(details);
  return page;
}

module.exports = { validateCheckout, validateIdempotencyKey, validateSaleListQuery };
