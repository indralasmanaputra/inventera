'use strict';

/**
 * Penjualan & checkout — mengikuti rancangan database bagian G.
 *
 * Checkout berjalan dalam SATU transaksi:
 *   1. Idempotency-Key sudah dipakai → kembalikan transaksi yang sama.
 *   2. Item digabung per produk; produk dikunci urut id naik.
 *   3. SELECT … FOR UPDATE semua produk keranjang.
 *   4. SEMUA barang divalidasi sebelum apa pun diubah.
 *   5. Tanggal bisnis WIB + nomor TRX-YYYYMMDD-NNNN dari sale_number_counters.
 *   6. INSERT sales + sale_items (snapshot nama, SKU, satuan, harga jual, HPP).
 *   7. UPDATE stok bersyarat (stock >= qty), cek affectedRows = 1.
 *   8. INSERT stock_movements outbound (sale_id, "Penjualan <nomor>", stock_after).
 * COMMIT — galat apa pun → ROLLBACK (stok, transaksi, movement, dan counter
 * kembali seperti semula).
 *
 * Urutan kunci selalu: produk (id naik) → counter tanggal. Operasi produk
 * lain hanya mengunci satu produk, jadi tidak ada siklus kunci. Deadlock
 * yang tetap terjadi (mis. akibat gap lock) dicoba ulang otomatis.
 */
const { pool, withTransaction } = require('../config/database');
const products = require('../repositories/product.repository');
const sales = require('../repositories/sale.repository');
const movements = require('../repositories/stockMovement.repository');
const { toSale } = require('../mappers/sale.mapper');
const { encodeCursor } = require('../utils/cursor');
const HttpError = require('../utils/httpError');
const ErrorCodes = require('../constants/errorCodes');

const MAX_ATTEMPTS = 3;
const DEADLOCK_CODES = new Set(['ER_LOCK_DEADLOCK']);

// ---- Baca -------------------------------------------------------------------

/** Transaksi + barisnya, atau `null`. */
async function loadSale(db, saleRow) {
  if (!saleRow) return null;
  const items = await sales.findItemsForSales(db, [saleRow.id]);
  return toSale(saleRow, items);
}

async function getSale(id) {
  const sale = await loadSale(pool, await sales.findById(pool, id));
  if (!sale) {
    throw new HttpError(404, ErrorCodes.SALE_NOT_FOUND, 'Transaksi tidak ditemukan.', undefined, { id: String(id) });
  }
  return sale;
}

/** @returns {Promise<{ items: object[], nextCursor: string|null }>} */
async function listSales(query) {
  const rows = await sales.list(pool, { ...query, limit: query.limit + 1 });
  const hasMore = rows.length > query.limit;
  const page = hasMore ? rows.slice(0, query.limit) : rows;

  // Semua baris barang untuk satu halaman diambil dengan satu query.
  const itemsBySale = new Map(page.map((s) => [String(s.id), []]));
  for (const item of await sales.findItemsForSales(pool, page.map((s) => s.id))) {
    itemsBySale.get(String(item.sale_id)).push(item);
  }

  const last = page[page.length - 1];
  return {
    items: page.map((s) => toSale(s, itemsBySale.get(String(s.id)))),
    nextCursor: hasMore ? encodeCursor({ time: last.sold_at, id: last.id }) : null,
  };
}

// ---- Idempotensi ------------------------------------------------------------

/**
 * Transaksi yang sudah tersimpan dengan [key]:
 * - tidak ada → null;
 * - ada dan isi request sama (user, barang+jumlah, catatan) → transaksi itu;
 * - ada tetapi isinya berbeda → 409 IDEMPOTENCY_KEY_CONFLICT.
 */
async function findReplay(db, key, { items, note }, userId) {
  const saleRow = await sales.findByIdempotencyKey(db, key);
  if (!saleRow) return null;

  const sale = await loadSale(db, saleRow);
  const stored = new Map(sale.lines.map((l) => [l.itemId, l.quantity]));
  const sameRequest =
    String(saleRow.user_id) === String(userId) &&
    (saleRow.note ?? null) === (note ?? null) &&
    stored.size === items.length &&
    items.every((i) => stored.get(i.productId) === i.quantity);

  if (!sameRequest) {
    throw new HttpError(
      409,
      ErrorCodes.IDEMPOTENCY_KEY_CONFLICT,
      'Idempotency-Key ini sudah dipakai untuk transaksi lain. Gunakan key baru untuk checkout baru.',
    );
  }
  return sale;
}

// ---- Checkout ---------------------------------------------------------------

/**
 * @param {{ items: Array<{ productId: string, quantity: number }>, note: string|null }} input
 *   sudah divalidasi & digabung (urut kemunculan pertama).
 * @param {string|null} idempotencyKey
 * @param {string} userId
 * @returns {Promise<{ sale: object, replayed: boolean }>}
 */
async function checkout(input, idempotencyKey, userId) {
  for (let attempt = 1; ; attempt++) {
    try {
      return await withTransaction((conn) => checkoutInTransaction(conn, input, idempotencyKey, userId));
    } catch (err) {
      // Request kembar yang berjalan bersamaan: yang kalah gagal (UNIQUE
      // idempotency_key, deadlock, atau stok sudah terpakai oleh kembarannya).
      // Bila kembarannya sudah tersimpan, kembalikan hasilnya.
      if (idempotencyKey) {
        const existing = await findReplay(pool, idempotencyKey, input, userId);
        if (existing) return { sale: existing, replayed: true };
      }
      if (DEADLOCK_CODES.has(err && err.code) && attempt < MAX_ATTEMPTS) continue;
      throw err;
    }
  }
}

async function checkoutInTransaction(conn, { items, note }, idempotencyKey, userId) {
  // 1. Idempotensi
  if (idempotencyKey) {
    const existing = await findReplay(conn, idempotencyKey, { items, note }, userId);
    if (existing) return { sale: existing, replayed: true };
  }

  // 2–3. Kunci semua produk, urut id naik
  const ids = items.map((i) => i.productId).sort((a, b) => (BigInt(a) < BigInt(b) ? -1 : BigInt(a) > BigInt(b) ? 1 : 0));
  const locked = new Map((await products.lockForSale(conn, ids)).map((row) => [String(row.id), row]));

  // 4. Validasi SEMUA barang (urut keranjang) sebelum mengubah apa pun
  for (const { productId, quantity } of items) {
    const row = locked.get(productId);
    if (!row || row.deleted_at !== null) {
      const itemName = row ? row.name : null;
      throw new HttpError(
        409,
        ErrorCodes.SALE_ITEM_NOT_FOUND,
        itemName ? `${itemName} sudah tidak ada di inventaris.` : 'Barang sudah tidak ada di inventaris.',
        undefined,
        { itemId: productId, itemName },
      );
    }
    if (quantity > row.stock) {
      throw new HttpError(
        409,
        ErrorCodes.SALE_INSUFFICIENT_STOCK,
        `Stok ${row.name} tidak mencukupi (diminta ${quantity}, tersedia ${row.stock}).`,
        undefined,
        { itemId: productId, itemName: row.name, requested: quantity, available: row.stock },
      );
    }
  }

  // Snapshot baris dari data TERBARU yang sedang dikunci (harga klien diabaikan).
  const lines = items.map(({ productId, quantity }) => {
    const row = locked.get(productId);
    return {
      productId,
      productName: row.name,
      sku: row.sku,
      unit: row.unit,
      unitPrice: row.selling_price,
      purchasePrice: row.purchase_price,
      quantity,
      stockBefore: row.stock,
    };
  });
  const total = lines.reduce((sum, l) => sum + l.unitPrice * l.quantity, 0);
  const totalQuantity = lines.reduce((sum, l) => sum + l.quantity, 0);
  if (!Number.isSafeInteger(total)) {
    throw new HttpError(422, ErrorCodes.SALE_TOTAL_TOO_LARGE, 'Total transaksi melampaui batas yang dapat diproses.');
  }

  // 5. Tanggal bisnis WIB & nomor transaksi
  const clock = await sales.currentClock(conn);
  const sequence = await sales.nextSequence(conn, clock.businessDate);
  const number = `TRX-${clock.ymd}-${String(sequence).padStart(4, '0')}`;

  // 6. Transaksi + baris (snapshot)
  const saleId = await sales.insertSale(conn, {
    number,
    businessDate: clock.businessDate,
    userId,
    total,
    totalQuantity,
    note,
    idempotencyKey,
    soldAt: clock.now,
  });
  await sales.insertItems(conn, saleId, lines);

  // 7–8. Kurangi stok & catat movement, urut id naik (sama dengan urutan kunci)
  const movementNote = `Penjualan ${number}`;
  for (const productId of ids) {
    const line = lines.find((l) => l.productId === productId);
    const decremented = await products.decrementStock(conn, productId, line.quantity, userId);
    if (!decremented) {
      // Tidak seharusnya terjadi (baris terkunci & sudah divalidasi) —
      // gagalkan seluruh transaksi daripada menyimpan data tidak konsisten.
      throw new Error(`Pengurangan stok produk ${productId} gagal saat checkout ${number}.`);
    }
    await movements.insert(conn, {
      productId,
      saleId,
      userId,
      type: 'outbound',
      quantity: line.quantity,
      stockAfter: line.stockBefore - line.quantity,
      productName: line.productName,
      unit: line.unit,
      note: movementNote,
    });
  }

  return { sale: await loadSale(conn, await sales.findById(conn, saleId)), replayed: false };
}

module.exports = { checkout, getSale, listSales };
