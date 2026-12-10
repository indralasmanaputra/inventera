'use strict';

/**
 * Query tabel `products`. [db]: pool atau koneksi transaksi.
 *
 * Fungsi baca hanya mengembalikan produk AKTIF (deleted_at IS NULL).
 * Produk terhapus tetap ada di database untuk riwayat, tetapi bagi API
 * dianggap tidak ada (404).
 */

const SELECT_ITEM = `
  SELECT p.id, p.category_id, c.name AS category_name, p.name, p.sku, p.barcode,
         p.unit, p.stock, p.min_stock, p.purchase_price, p.selling_price,
         p.description, p.photo_path
    FROM products p
    JOIN categories c ON c.id = p.category_id`;

/** Escape karakter wildcard LIKE (`\`, `%`, `_`). */
function likeContains(word) {
  return `%${word.replace(/[\\%_]/g, (ch) => `\\${ch}`)}%`;
}

const STATUS_CONDITIONS = {
  all: null,
  // Sama dengan getter `status` InventoryItem di Dart:
  // out: stock ≤ 0 · low: stock ≤ minStock · available: selain itu.
  available: 'p.stock > p.min_stock',
  low: 'p.stock > 0 AND p.stock <= p.min_stock',
  out: 'p.stock = 0',
  needsRestock: 'p.stock <= p.min_stock',
};

const SORT_ORDERS = {
  recorded: 'p.id ASC', // urutan tercatat (sama dengan urutan repository Dart)
  nameAsc: 'p.name ASC, p.id ASC',
  nameDesc: 'p.name DESC, p.id ASC',
  stockAsc: 'p.stock ASC, p.id ASC',
  stockDesc: 'p.stock DESC, p.id ASC',
};

async function findActiveById(db, id) {
  const [rows] = await db.execute(`${SELECT_ITEM} WHERE p.id = ? AND p.deleted_at IS NULL LIMIT 1`, [id]);
  return rows[0] ?? null;
}

/**
 * Mengunci baris produk aktif (FOR UPDATE) — wajib di dalam transaksi.
 * Hanya tabel products yang dikunci (tanpa JOIN) agar kategori tidak ikut terkunci.
 */
async function lockActiveById(conn, id) {
  const [rows] = await conn.execute(
    'SELECT id, name, unit, stock, photo_path FROM products WHERE id = ? AND deleted_at IS NULL LIMIT 1 FOR UPDATE',
    [id],
  );
  return rows[0] ?? null;
}

/**
 * @param {{ words: string[], categoryName: string|null, categoryId: string|null,
 *   status: keyof STATUS_CONDITIONS, sort: keyof SORT_ORDERS }} filters
 */
async function list(db, { words, categoryName, categoryId, status, sort }) {
  const where = ['p.deleted_at IS NULL'];
  const params = [];

  // Setiap kata harus muncul di nama, SKU, kategori, atau barcode.
  for (const word of words) {
    where.push('(p.name LIKE ? OR p.sku LIKE ? OR c.name LIKE ? OR p.barcode LIKE ?)');
    const pattern = likeContains(word);
    params.push(pattern, pattern, pattern, pattern);
  }
  if (categoryId) {
    where.push('p.category_id = ?');
    params.push(categoryId);
  } else if (categoryName) {
    where.push('c.name = ?');
    params.push(categoryName);
  }
  if (STATUS_CONDITIONS[status]) where.push(STATUS_CONDITIONS[status]);

  const [rows] = await db.execute(
    `${SELECT_ITEM} WHERE ${where.join(' AND ')} ORDER BY ${SORT_ORDERS[sort]}`,
    params,
  );
  return rows;
}

/**
 * Mencari produk aktif berdasarkan barcode ATAU SKU (untuk pemindai).
 * Bila kode cocok dengan barcode satu produk dan SKU produk lain, barcode
 * diutamakan.
 *
 * @returns {Promise<null | (object & { matched_by: 'barcode'|'sku' })>}
 */
async function findActiveByCode(db, code) {
  const [rows] = await db.execute(
    `SELECT matched.*, IF(matched.barcode = ?, 'barcode', 'sku') AS matched_by
       FROM (${SELECT_ITEM} WHERE p.deleted_at IS NULL AND (p.barcode = ? OR p.sku = ?)) AS matched
      ORDER BY (matched.barcode = ?) DESC, matched.id ASC
      LIMIT 1`,
    [code, code, code, code],
  );
  return rows[0] ?? null;
}

/** @returns {Promise<number>} id produk baru */
async function insert(conn, data) {
  const [result] = await conn.execute(
    `INSERT INTO products
       (category_id, name, sku, barcode, unit, stock, min_stock, purchase_price, selling_price,
        description, created_by, updated_by)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    [
      data.categoryId,
      data.name,
      data.sku,
      data.barcode,
      data.unit,
      data.stock,
      data.minStock,
      data.purchasePrice,
      data.unitPrice,
      data.description,
      data.userId,
      data.userId,
    ],
  );
  return result.insertId;
}

async function update(conn, id, data) {
  await conn.execute(
    `UPDATE products
        SET category_id = ?, name = ?, sku = ?, barcode = ?, unit = ?, stock = ?, min_stock = ?,
            purchase_price = ?, selling_price = ?, description = ?, updated_by = ?
      WHERE id = ? AND deleted_at IS NULL`,
    [
      data.categoryId,
      data.name,
      data.sku,
      data.barcode,
      data.unit,
      data.stock,
      data.minStock,
      data.purchasePrice,
      data.unitPrice,
      data.description,
      data.userId,
      id,
    ],
  );
}

async function setStock(conn, id, stock, userId) {
  await conn.execute('UPDATE products SET stock = ?, updated_by = ? WHERE id = ? AND deleted_at IS NULL', [
    stock,
    userId,
    id,
  ]);
}

/**
 * Soft delete: stok dinolkan (sisa stok dicatat sebagai movement `removed`)
 * dan foto dilepas (file-nya dihapus service setelah COMMIT).
 */
async function softDelete(conn, id, userId) {
  await conn.execute(
    `UPDATE products
        SET stock = 0, photo_path = NULL, deleted_at = CURRENT_TIMESTAMP(3), updated_by = ?
      WHERE id = ? AND deleted_at IS NULL`,
    [userId, id],
  );
}

/** [photoPath] path relatif foto, atau null untuk menghapus foto. */
async function setPhotoPath(conn, id, photoPath, userId) {
  await conn.execute('UPDATE products SET photo_path = ?, updated_by = ? WHERE id = ? AND deleted_at IS NULL', [
    photoPath,
    userId,
    id,
  ]);
}

/**
 * Mengunci SEMUA produk keranjang dalam satu query, urut id naik — urutan
 * kunci yang sama di setiap checkout mencegah deadlock antar-checkout.
 * Produk terhapus ikut diambil (deleted_at) agar namanya bisa dilaporkan.
 *
 * @param {string[]} ids sudah unik
 */
async function lockForSale(conn, ids) {
  const placeholders = ids.map(() => '?').join(', ');
  const [rows] = await conn.execute(
    `SELECT id, name, sku, unit, stock, selling_price, purchase_price, deleted_at
       FROM products
      WHERE id IN (${placeholders})
      ORDER BY id
        FOR UPDATE`,
    ids,
  );
  return rows;
}

/**
 * Mengurangi stok hanya bila masih cukup (pertahanan lapis kedua di samping
 * kunci FOR UPDATE dan CHECK). @returns {Promise<boolean>} `true` bila 1 baris berubah.
 */
async function decrementStock(conn, id, quantity, userId) {
  const [result] = await conn.execute(
    `UPDATE products
        SET stock = stock - ?, updated_by = ?
      WHERE id = ? AND deleted_at IS NULL AND stock >= ?`,
    [quantity, userId, id, quantity],
  );
  return result.affectedRows === 1;
}

module.exports = {
  findActiveById,
  lockActiveById,
  list,
  findActiveByCode,
  insert,
  update,
  setStock,
  softDelete,
  setPhotoPath,
  lockForSale,
  decrementStock,
};
