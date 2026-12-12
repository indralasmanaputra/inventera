'use strict';

/** Uji unit mapper transaksi (tanpa database). */
const { describe, it } = require('node:test');
const assert = require('node:assert/strict');

const { toSale, toSaleLine } = require('../src/mappers/sale.mapper');
const { publicPhotoUrl } = require('../src/services/photoStorage.service');

function itemRow(overrides = {}) {
  return {
    id: 11,
    sale_id: 5,
    product_id: 7,
    product_name: 'Kabel LAN Cat6 305m',
    sku: 'KBL-C6-305',
    unit: 'rol',
    unit_price: 1450000,
    quantity: 2,
    subtotal: 2900000,
    photo_path: 'products/abc.jpg',
    ...overrides,
  };
}

describe('sale.mapper', () => {
  it('toSaleLine: snapshot + photoUrl dari publicPhotoUrl', () => {
    assert.deepEqual(toSaleLine(itemRow()), {
      itemId: '7',
      itemName: 'Kabel LAN Cat6 305m',
      sku: 'KBL-C6-305',
      unit: 'rol',
      unitPrice: 1450000,
      quantity: 2,
      subtotal: 2900000,
      photoUrl: publicPhotoUrl('products/abc.jpg'),
    });
    assert.match(toSaleLine(itemRow()).photoUrl, /\/products\/abc\.jpg$/);
  });

  it('toSaleLine: produk tanpa foto / sudah dihapus (photo_path NULL) → photoUrl null', () => {
    assert.equal(toSaleLine(itemRow({ photo_path: null })).photoUrl, null);
    // Baris tanpa kolom photo_path sama sekali juga aman.
    const { photo_path: _ignored, ...withoutPhoto } = itemRow();
    assert.equal(toSaleLine(withoutPhoto).photoUrl, null);
  });

  it('toSale: setiap baris membawa photoUrl masing-masing', () => {
    const sale = toSale(
      {
        id: 5,
        number: 'PJ-20261201-0001',
        sold_at: new Date('2026-12-01T02:00:00.000Z'),
        note: null,
        total: 2950000,
        total_quantity: 3,
      },
      [itemRow(), itemRow({ id: 12, product_id: 8, photo_path: null, unit_price: 50000, quantity: 1, subtotal: 50000 })],
    );
    assert.equal(sale.id, '5');
    assert.equal(sale.time, '2026-12-01T02:00:00.000Z');
    assert.deepEqual(
      sale.lines.map((l) => [l.itemId, l.photoUrl === null]),
      [
        ['7', false],
        ['8', true],
      ],
    );
  });
});
