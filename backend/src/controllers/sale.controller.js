'use strict';

/**
 * Handler HTTP penjualan.
 *
 *   GET  /sales      → { items: [Sale], nextCursor }
 *   GET  /sales/:id  → { sale }
 *   POST /sales      → 201 { sale }  (transaksi baru)
 *                      200 { sale }  + header Idempotency-Replayed: true
 *                                    (Idempotency-Key yang sama dikirim ulang)
 */
const service = require('../services/sale.service');
const { validateCheckout, validateIdempotencyKey, validateSaleListQuery } = require('../validators/sale.validator');
const { parseId } = require('../utils/validation');
const HttpError = require('../utils/httpError');
const ErrorCodes = require('../constants/errorCodes');

async function listSales(req, res) {
  res.json(await service.listSales(validateSaleListQuery(req.query)));
}

async function getSale(req, res) {
  const id = parseId(req.params.id);
  if (!id) {
    throw new HttpError(404, ErrorCodes.SALE_NOT_FOUND, 'Transaksi tidak ditemukan.', undefined, {
      id: String(req.params.id),
    });
  }
  res.json({ sale: await service.getSale(id) });
}

async function checkout(req, res) {
  const idempotencyKey = validateIdempotencyKey(req.get('Idempotency-Key'));
  const input = validateCheckout(req.body);
  const { sale, replayed } = await service.checkout(input, idempotencyKey, req.auth.userId);

  res.set('Cache-Control', 'no-store');
  res.location(`${req.baseUrl}/${sale.id}`);
  if (replayed) {
    res.set('Idempotency-Replayed', 'true');
    return res.status(200).json({ sale });
  }
  return res.status(201).json({ sale });
}

module.exports = { listSales, getSale, checkout };
