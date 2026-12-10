'use strict';

/**
 * Baris stock_movements → JSON StockMovement untuk Flutter.
 *
 * Nama field identik dengan model Dart `StockMovement`:
 *   { id, itemId, itemName, unit, type, quantity, time, note }
 * - type : created | inbound | outbound | removed (sama dengan enum Dart).
 * - time : ISO 8601 UTC (…Z); Flutter memanggil `.toLocal()`.
 * Tambahan: stockAfter (stok setelah pergerakan), saleId (bila dari
 * penjualan), userId (pelaku). Semua id dikirim sebagai STRING.
 */
function toStockMovement(row) {
  return {
    id: String(row.id),
    itemId: String(row.product_id),
    itemName: row.product_name,
    unit: row.unit,
    type: row.type,
    quantity: row.quantity,
    stockAfter: row.stock_after,
    time: row.occurred_at.toISOString(),
    note: row.note,
    saleId: row.sale_id === null ? null : String(row.sale_id),
    userId: row.user_id === null ? null : String(row.user_id),
  };
}

module.exports = { toStockMovement };
