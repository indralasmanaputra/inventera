'use strict';

/**
 * Baris produk (+ category_name) → JSON InventoryItem untuk Flutter.
 *
 * Nama field identik dengan model Dart `InventoryItem`:
 *   unitPrice = selling_price (harga jual) · minStock = min_stock.
 * Tambahan (diabaikan Dart bila belum dipakai):
 *   categoryId — id kategori (string) · status — available|low|out
 *   photoUrl   — URL absolut foto untuk Image.network, atau null.
 * Semua id dikirim sebagai STRING.
 */
const { publicPhotoUrl } = require('../services/photoStorage.service');

/** Sama dengan getter `InventoryItem.status` di Dart. */
function stockStatus(stock, minStock) {
  if (stock <= 0) return 'out';
  if (stock <= minStock) return 'low';
  return 'available';
}

function toInventoryItem(row) {
  return {
    id: String(row.id),
    name: row.name,
    sku: row.sku,
    categoryId: String(row.category_id),
    category: row.category_name,
    stock: row.stock,
    unit: row.unit,
    minStock: row.min_stock,
    unitPrice: row.selling_price,
    purchasePrice: row.purchase_price,
    barcode: row.barcode,
    description: row.description,
    photoUrl: publicPhotoUrl(row.photo_path),
    status: stockStatus(row.stock, row.min_stock),
  };
}

function toCategory(row) {
  return { id: String(row.id), name: row.name };
}

module.exports = { toInventoryItem, toCategory, stockStatus };
