'use strict';

/**
 * Kelola kategori (khusus admin): tambah, ganti nama, hapus.
 *
 * - Nama unik tanpa membedakan huruf besar/kecil (collation _ci). Ganti nama
 *   yang hanya mengubah huruf besar/kecil kategori itu sendiri diizinkan.
 * - Kategori yang masih dirujuk produk — termasuk produk soft-delete, karena
 *   foreign key `fk_products_category` tetap berlaku — tidak bisa dihapus.
 * - Baris kategori dikunci (FOR UPDATE) sebelum diubah/dihapus, sehingga
 *   produk baru tidak bisa memakai kategori yang sedang dihapus. Galat MySQL
 *   tetap dipetakan untuk berjaga-jaga terhadap balapan yang tersisa.
 *
 * Setiap fungsi menerima [db] opsional: bila diberikan (koneksi transaksi),
 * pemanggil yang mengatur COMMIT/ROLLBACK — dipakai pengujian ke MySQL asli.
 */
const { withTransaction } = require('../config/database');
const categories = require('../repositories/category.repository');
const { toCategory } = require('../mappers/product.mapper');
const HttpError = require('../utils/httpError');
const ErrorCodes = require('../constants/errorCodes');

// ---- Galat ------------------------------------------------------------------

function categoryNotFound(id) {
  return new HttpError(404, ErrorCodes.CATEGORY_NOT_FOUND, 'Kategori tidak ditemukan.', undefined, { id: String(id) });
}

function categoryDuplicate(name) {
  return new HttpError(409, ErrorCodes.CATEGORY_DUPLICATE, `Kategori "${name}" sudah ada.`, undefined, { name });
}

function categoryInUse(category, { active, total }) {
  const message =
    active > 0
      ? `Kategori "${category.name}" masih dipakai ${active} barang. Pindahkan barang tersebut ke kategori lain sebelum menghapus.`
      : `Kategori "${category.name}" masih tercatat pada barang yang sudah dihapus, sehingga tidak dapat dihapus agar riwayat tetap utuh.`;
  return new HttpError(409, ErrorCodes.CATEGORY_IN_USE, message, undefined, {
    id: String(category.id),
    productCount: active,
    deletedProductCount: total - active,
  });
}

/** Koneksi pemanggil (tanpa COMMIT) atau transaksi baru. */
function run(db, fn) {
  return db ? fn(db) : withTransaction(fn);
}

// ---- Tulis ------------------------------------------------------------------

/** @returns {Promise<{ id: string, name: string }>} */
async function createCategory(name, db) {
  return run(db, async (conn) => {
    if (await categories.findByName(conn, name)) throw categoryDuplicate(name);
    try {
      const id = await categories.insert(conn, name);
      return toCategory({ id, name });
    } catch (err) {
      if (err && err.code === 'ER_DUP_ENTRY') throw categoryDuplicate(name);
      throw err;
    }
  });
}

/** @returns {Promise<{ id: string, name: string }>} */
async function renameCategory(id, name, db) {
  return run(db, async (conn) => {
    const current = await categories.lockById(conn, id);
    if (!current) throw categoryNotFound(id);
    if (current.name === name) return toCategory(current);
    if (await categories.findByNameExcept(conn, name, current.id)) throw categoryDuplicate(name);
    try {
      await categories.rename(conn, current.id, name);
    } catch (err) {
      if (err && err.code === 'ER_DUP_ENTRY') throw categoryDuplicate(name);
      throw err;
    }
    return toCategory({ id: current.id, name });
  });
}

async function deleteCategory(id, db) {
  return run(db, async (conn) => {
    const current = await categories.lockById(conn, id);
    if (!current) throw categoryNotFound(id);
    const usage = await categories.countProducts(conn, current.id);
    if (usage.total > 0) throw categoryInUse(current, usage);
    try {
      await categories.remove(conn, current.id);
    } catch (err) {
      // ER_ROW_IS_REFERENCED_2: ada produk baru yang merujuk di sela pengecekan.
      if (err && (err.code === 'ER_ROW_IS_REFERENCED_2' || err.code === 'ER_ROW_IS_REFERENCED')) {
        throw categoryInUse(current, await categories.countProducts(conn, current.id));
      }
      throw err;
    }
  });
}

module.exports = { createCategory, renameCategory, deleteCategory };
