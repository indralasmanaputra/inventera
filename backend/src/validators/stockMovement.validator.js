'use strict';

/** Validasi query GET /stock-movements. */
const { asObject, failValidation, parseId, queryString } = require('../utils/validation');
const { parseRangePage } = require('./page.validator');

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

  const page = parseRangePage(query, details);

  if (details.length > 0) failValidation(details);
  return { productId, ...page };
}

module.exports = { validateMovementQuery };
