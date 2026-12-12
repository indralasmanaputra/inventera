'use strict';

const { publicPhotoUrl } = require('../services/photoStorage.service');

/**
 * Baris sales + sale_items → JSON Sale untuk Flutter.
 *
 * Field identik dengan model Dart:
 *   Sale     { id, number, time, lines, note, total, totalQuantity }
 *   SaleLine { itemId, itemName, sku, unit, unitPrice, quantity, subtotal, photoUrl }
 * - Semua id STRING; time ISO 8601 UTC (Flutter memanggil `.toLocal()`).
 * - Isi baris adalah SNAPSHOT saat transaksi — tidak berubah walau barang
 *   kemudian diubah/dihapus — KECUALI photoUrl: foto produk saat ini
 *   (null bila produk tanpa foto atau sudah dihapus).
 * - purchase_price (HPP) sengaja tidak dikirim: tidak ada di model Dart dan
 *   hanya dibutuhkan laporan laba.
 */
function toSaleLine(row) {
  return {
    itemId: String(row.product_id),
    itemName: row.product_name,
    sku: row.sku,
    unit: row.unit,
    unitPrice: row.unit_price,
    quantity: row.quantity,
    subtotal: row.subtotal,
    photoUrl: publicPhotoUrl(row.photo_path),
  };
}

function toSale(saleRow, itemRows) {
  return {
    id: String(saleRow.id),
    number: saleRow.number,
    time: saleRow.sold_at.toISOString(),
    lines: itemRows.map(toSaleLine),
    note: saleRow.note,
    total: saleRow.total,
    totalQuantity: saleRow.total_quantity,
  };
}

module.exports = { toSale, toSaleLine };
