'use strict';

/**
 * Satuan barang yang diizinkan — sama dengan `_defaultUnits` di form Flutter
 * (mobile/lib/features/inventory/presentation/item_form_page.dart).
 * Satuan disimpan sebagai VARCHAR(20) (bukan tabel), divalidasi di sini.
 */
const UNITS = Object.freeze(['unit', 'pcs', 'rol', 'botol', 'dus', 'pak', 'kg']);

module.exports = { UNITS };
