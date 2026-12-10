'use strict';

/**
 * Logika produk & stok.
 *
 * INVARIANT (dijaga setiap operasi tulis, selalu di dalam SATU transaksi):
 *   products.stock = Σ quantity(created, inbound) − Σ quantity(outbound, removed)
 * Setiap perubahan stok mencatat movement dengan stock_after = stok baru.
 * Laporan tren nilai inventaris merekonstruksi stok masa lalu dari
 * movements, jadi invariant ini wajib.
 *
 * Baris produk dikunci (SELECT … FOR UPDATE) sebelum diubah, sehingga
 * perubahan bersamaan (mis. dua penyesuaian stok) diantrikan, bukan saling
 * menimpa.
 */
const { pool, withTransaction } = require('../config/database');
const products = require('../repositories/product.repository');
const categories = require('../repositories/category.repository');
const movements = require('../repositories/stockMovement.repository');
const { toInventoryItem, toCategory } = require('../mappers/product.mapper');
const { toStockMovement } = require('../mappers/stockMovement.mapper');
const { encodeCursor } = require('../utils/cursor');
const photoStorage = require('./photoStorage.service');
const { failValidation } = require('../utils/validation');
const HttpError = require('../utils/httpError');
const ErrorCodes = require('../constants/errorCodes');
const { MAX_QUANTITY } = require('../validators/product.validator');

// Catatan movement — sama dengan catatan repository Dart.
const NOTE_INITIAL = 'Stok awal';
const NOTE_CORRECTION = 'Koreksi stok saat ubah data';
const NOTE_REMOVED = 'Barang dihapus';

// ---- Galat ------------------------------------------------------------------

function productNotFound(id) {
  return new HttpError(404, ErrorCodes.PRODUCT_NOT_FOUND, 'Barang tidak ditemukan.', undefined, { id: String(id) });
}

/** Galat UNIQUE MySQL → 409 SKU_DUPLICATE / BARCODE_DUPLICATE; galat lain diteruskan. */
function rethrowDuplicate(err, input) {
  if (err && err.code === 'ER_DUP_ENTRY') {
    const message = String(err.sqlMessage || err.message);
    if (message.includes('uq_products_sku_active')) {
      throw new HttpError(409, ErrorCodes.SKU_DUPLICATE, `SKU ${input.sku} sudah digunakan barang lain.`, undefined, {
        sku: input.sku,
      });
    }
    if (message.includes('uq_products_barcode_active')) {
      throw new HttpError(
        409,
        ErrorCodes.BARCODE_DUPLICATE,
        `Barcode ${input.barcode} sudah digunakan barang lain.`,
        undefined,
        { barcode: input.barcode },
      );
    }
  }
  throw err;
}

/** Kategori dari id (diutamakan) atau nama; tidak ada → 422 VALIDATION_ERROR. */
async function resolveCategory(db, { categoryId, categoryName }) {
  const category = categoryId ? await categories.findById(db, categoryId) : await categories.findByName(db, categoryName);
  if (!category) {
    failValidation([{ field: categoryId ? 'categoryId' : 'category', message: 'Kategori tidak ditemukan.' }]);
  }
  return category;
}

// ---- Baca -------------------------------------------------------------------

async function listCategories() {
  return (await categories.list(pool)).map(toCategory);
}

async function listProducts(filters) {
  return (await products.list(pool, filters)).map(toInventoryItem);
}

async function getProduct(id) {
  const row = await products.findActiveById(pool, id);
  if (!row) throw productNotFound(id);
  return toInventoryItem(row);
}

/** @returns {Promise<{ item: object, matchedBy: 'barcode'|'sku' }>} */
async function lookupProduct(code) {
  const row = await products.findActiveByCode(pool, code);
  if (!row) {
    throw new HttpError(404, ErrorCodes.PRODUCT_NOT_FOUND, `Tidak ada barang dengan barcode/SKU ${code}.`, undefined, {
      code,
    });
  }
  return { item: toInventoryItem(row), matchedBy: row.matched_by };
}

/** @returns {Promise<{ items: object[], nextCursor: string|null }>} */
async function listMovements(query) {
  // Ambil satu baris ekstra untuk mengetahui apakah masih ada halaman berikutnya.
  const rows = await movements.list(pool, { ...query, limit: query.limit + 1 });
  const hasMore = rows.length > query.limit;
  const page = hasMore ? rows.slice(0, query.limit) : rows;
  const last = page[page.length - 1];
  return {
    items: page.map(toStockMovement),
    nextCursor: hasMore ? encodeCursor({ time: last.occurred_at, id: last.id }) : null,
  };
}

// ---- Tulis ------------------------------------------------------------------

/** Tambah barang + movement `created` (qty = stok awal). */
async function createProduct(input, userId) {
  let id;
  try {
    id = await withTransaction(async (conn) => {
      const category = await resolveCategory(conn, input);
      const newId = await products.insert(conn, { ...input, categoryId: category.id, userId });
      await movements.insert(conn, {
        productId: newId,
        userId,
        type: 'created',
        quantity: input.stock,
        stockAfter: input.stock,
        productName: input.name,
        unit: input.unit,
        note: NOTE_INITIAL,
      });
      return newId;
    });
  } catch (err) {
    rethrowDuplicate(err, input);
  }
  return getProduct(id);
}

/**
 * Ubah barang. `expectedStock` harus sama dengan stok saat ini; bila tidak,
 * stok sudah diubah pihak lain sejak form dibuka → 409 STOCK_CONFLICT
 * (mencegah lost update). Selisih stok dicatat sebagai movement koreksi.
 */
async function updateProduct(id, input, userId) {
  try {
    await withTransaction(async (conn) => {
      const current = await products.lockActiveById(conn, id);
      if (!current) throw productNotFound(id);

      if (current.stock !== input.expectedStock) {
        throw new HttpError(
          409,
          ErrorCodes.STOCK_CONFLICT,
          `Stok barang sudah berubah menjadi ${current.stock} sejak form dibuka. Muat ulang data lalu coba lagi.`,
          undefined,
          { currentStock: current.stock },
        );
      }

      const category = await resolveCategory(conn, input);
      await products.update(conn, id, { ...input, categoryId: category.id, userId });

      const diff = input.stock - current.stock;
      if (diff !== 0) {
        await movements.insert(conn, {
          productId: id,
          userId,
          type: diff > 0 ? 'inbound' : 'outbound',
          quantity: Math.abs(diff),
          stockAfter: input.stock,
          productName: input.name,
          unit: input.unit,
          note: NOTE_CORRECTION,
        });
      }
    });
  } catch (err) {
    rethrowDuplicate(err, input);
  }
  return getProduct(id);
}

/**
 * Soft delete: sisa stok dicatat sebagai movement `removed`, stok dinolkan,
 * deleted_at diisi, foto dilepas. Riwayat & transaksi lama tetap utuh.
 * File foto dihapus SETELAH COMMIT (bila transaksi gagal, foto tetap ada).
 */
async function deleteProduct(id, userId) {
  const oldPhotoPath = await withTransaction(async (conn) => {
    const current = await products.lockActiveById(conn, id);
    if (!current) throw productNotFound(id);

    await movements.insert(conn, {
      productId: id,
      userId,
      type: 'removed',
      quantity: current.stock,
      stockAfter: 0,
      productName: current.name,
      unit: current.unit,
      note: NOTE_REMOVED,
    });
    await products.softDelete(conn, id, userId);
    return current.photo_path;
  });
  await photoStorage.deleteStoredPhoto(oldPhotoPath);
}

/**
 * Mengganti foto (PhotoChange.replace di Flutter).
 *
 * Urutan menjaga database tidak pernah menunjuk file yang tidak ada:
 *   1. tulis file baru ke disk;
 *   2. transaksi: kunci produk, set photo_path baru;
 *   3. COMMIT berhasil → hapus file lama;
 *      gagal (mis. produk tidak ada) → hapus file baru, galat diteruskan.
 *
 * @param {{ buffer: Buffer, format: 'png'|'jpeg' }} photo sudah divalidasi
 */
async function replaceProductPhoto(id, { buffer, format }, userId) {
  const newPath = await photoStorage.saveProductPhoto(buffer, format);
  let oldPath;
  try {
    oldPath = await withTransaction(async (conn) => {
      const current = await products.lockActiveById(conn, id);
      if (!current) throw productNotFound(id);
      await products.setPhotoPath(conn, id, newPath, userId);
      return current.photo_path;
    });
  } catch (err) {
    await photoStorage.deleteStoredPhoto(newPath);
    throw err;
  }
  await photoStorage.deleteStoredPhoto(oldPath);
  return getProduct(id);
}

/** Menghapus foto (PhotoChange.remove di Flutter). Idempoten: tanpa foto → tetap 200. */
async function removeProductPhoto(id, userId) {
  const oldPath = await withTransaction(async (conn) => {
    const current = await products.lockActiveById(conn, id);
    if (!current) throw productNotFound(id);
    if (current.photo_path) await products.setPhotoPath(conn, id, null, userId);
    return current.photo_path;
  });
  await photoStorage.deleteStoredPhoto(oldPath);
  return getProduct(id);
}

/**
 * Penyesuaian stok masuk/keluar.
 * @returns {Promise<{ item: object, movement: object }>}
 */
async function adjustStock(id, { type, quantity, note }, userId) {
  return withTransaction(async (conn) => {
    const current = await products.lockActiveById(conn, id);
    if (!current) throw productNotFound(id);

    if (type === 'outbound' && quantity > current.stock) {
      throw new HttpError(
        409,
        ErrorCodes.INSUFFICIENT_STOCK,
        `Stok tidak mencukupi (tersedia ${current.stock}).`,
        undefined,
        { available: current.stock },
      );
    }

    const newStock = type === 'inbound' ? current.stock + quantity : current.stock - quantity;
    if (newStock > MAX_QUANTITY) {
      failValidation([
        {
          field: 'quantity',
          message: `Stok akan menjadi ${newStock}, melebihi batas maksimum 999.999.`,
        },
      ]);
    }

    await products.setStock(conn, id, newStock, userId);
    const movementId = await movements.insert(conn, {
      productId: id,
      userId,
      type,
      quantity,
      stockAfter: newStock,
      productName: current.name,
      unit: current.unit,
      note,
    });

    const [item, movement] = await Promise.all([
      products.findActiveById(conn, id),
      movements.findById(conn, movementId),
    ]);
    return { item: toInventoryItem(item), movement: toStockMovement(movement) };
  });
}

module.exports = {
  listCategories,
  listProducts,
  getProduct,
  lookupProduct,
  listMovements,
  createProduct,
  updateProduct,
  deleteProduct,
  replaceProductPhoto,
  removeProductPhoto,
  adjustStock,
};
