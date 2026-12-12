'use strict';

/** Query tabel `categories`. [db]: pool atau koneksi transaksi. */

/** Urut id = urutan seed (sama dengan urutan dropdown kategori di Flutter). */
async function list(db) {
  const [rows] = await db.execute('SELECT id, name FROM categories ORDER BY id');
  return rows;
}

async function findById(db, id) {
  const [rows] = await db.execute('SELECT id, name FROM categories WHERE id = ? LIMIT 1', [id]);
  return rows[0] ?? null;
}

/** Seperti [findById], tetapi mengunci baris (SELECT … FOR UPDATE) sampai transaksi selesai. */
async function lockById(db, id) {
  const [rows] = await db.execute('SELECT id, name FROM categories WHERE id = ? LIMIT 1 FOR UPDATE', [id]);
  return rows[0] ?? null;
}

/** Collation _ci: pencocokan nama tidak membedakan huruf besar/kecil. */
async function findByName(db, name) {
  const [rows] = await db.execute('SELECT id, name FROM categories WHERE name = ? LIMIT 1', [name]);
  return rows[0] ?? null;
}

/** Kategori lain (bukan [exceptId]) dengan nama yang sama (case-insensitive). */
async function findByNameExcept(db, name, exceptId) {
  const [rows] = await db.execute('SELECT id, name FROM categories WHERE name = ? AND id <> ? LIMIT 1', [
    name,
    exceptId,
  ]);
  return rows[0] ?? null;
}

/** @returns {Promise<number|string>} id kategori baru */
async function insert(db, name) {
  const [result] = await db.execute('INSERT INTO categories (name) VALUES (?)', [name]);
  return result.insertId;
}

async function rename(db, id, name) {
  await db.execute('UPDATE categories SET name = ? WHERE id = ?', [name, id]);
}

/** @returns {Promise<boolean>} `true` bila ada baris yang terhapus */
async function remove(db, id) {
  const [result] = await db.execute('DELETE FROM categories WHERE id = ?', [id]);
  return result.affectedRows > 0;
}

/**
 * Jumlah produk yang merujuk kategori. `total` termasuk produk soft-delete,
 * yang tetap terikat foreign key `fk_products_category` (ON DELETE RESTRICT).
 *
 * @returns {Promise<{ active: number, total: number }>}
 */
async function countProducts(db, id) {
  const [rows] = await db.execute(
    `SELECT COUNT(*) AS total, COALESCE(SUM(deleted_at IS NULL), 0) AS active
       FROM products WHERE category_id = ?`,
    [id],
  );
  return { active: Number(rows[0].active), total: Number(rows[0].total) };
}

module.exports = { list, findById, lockById, findByName, findByNameExcept, insert, rename, remove, countProducts };
