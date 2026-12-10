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

/** Collation _ci: pencocokan nama tidak membedakan huruf besar/kecil. */
async function findByName(db, name) {
  const [rows] = await db.execute('SELECT id, name FROM categories WHERE name = ? LIMIT 1', [name]);
  return rows[0] ?? null;
}

module.exports = { list, findById, findByName };
