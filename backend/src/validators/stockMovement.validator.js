'use strict';

/** Validasi query GET /stock-movements. */
const { asObject, failValidation, parseId, queryString } = require('../utils/validation');
const { decodeCursor } = require('../utils/cursor');

const LIMIT_DEFAULT = 50;
const LIMIT_MAX = 200;
// ISO 8601: tanggal saja (UTC 00.00) atau tanggal + jam dengan zona (Z / ±hh:mm).
const ISO_PATTERN = /^\d{4}-\d{2}-\d{2}(T\d{2}:\d{2}(:\d{2}(\.\d{1,3})?)?(Z|[+-]\d{2}:\d{2}))?$/;

function parseDate(value, field, details) {
  const raw = queryString(value);
  if (raw === undefined || raw === '') return null;
  const date = typeof raw === 'string' && ISO_PATTERN.test(raw) ? new Date(raw) : null;
  if (!date || Number.isNaN(date.getTime())) {
    details.push({
      field,
      message: `${field} harus tanggal ISO 8601, mis. 2026-12-01 atau 2026-12-01T00:00:00+07:00.`,
    });
    return null;
  }
  return date;
}

/**
 * @returns {{ productId: string|null, from: Date|null, to: Date|null, limit: number,
 *   cursor: { time: Date, id: string } | null }}
 */
function validateMovementQuery(rawQuery) {
  const query = asObject(rawQuery);
  const details = [];

  const rawProductId = queryString(query.productId);
  const productId = rawProductId === undefined || rawProductId === '' ? null : parseId(rawProductId);
  if (rawProductId === null || (rawProductId && productId === null)) {
    details.push({ field: 'productId', message: 'productId tidak valid.' });
  }

  const from = parseDate(query.from, 'from', details);
  const to = parseDate(query.to, 'to', details);
  if (from && to && from > to) details.push({ field: 'from', message: 'from tidak boleh setelah to.' });

  let limit = LIMIT_DEFAULT;
  const rawLimit = queryString(query.limit);
  if (rawLimit !== undefined && rawLimit !== '') {
    limit = typeof rawLimit === 'string' && /^[0-9]{1,4}$/.test(rawLimit) ? Number(rawLimit) : NaN;
    if (!(limit >= 1 && limit <= LIMIT_MAX)) {
      details.push({ field: 'limit', message: `limit harus 1–${LIMIT_MAX}.` });
    }
  }

  let cursor = null;
  const rawCursor = queryString(query.cursor);
  if (rawCursor !== undefined && rawCursor !== '') {
    cursor = decodeCursor(rawCursor);
    if (!cursor) details.push({ field: 'cursor', message: 'cursor tidak valid.' });
  }

  if (details.length > 0) failValidation(details);
  return { productId, from, to, limit, cursor };
}

module.exports = { validateMovementQuery };
