'use strict';

/**
 * Uji kelola kategori ke MySQL ASLI (backend/.env). Setiap tes berjalan di
 * dalam transaksi yang SELALU di-ROLLBACK, jadi data tidak berubah.
 * Dilewati (skip) bila database tidak dapat dihubungi.
 */
const { describe, it, before, after, beforeEach, afterEach } = require('node:test');
const assert = require('node:assert/strict');

const { pool, closePool } = require('../src/config/database');
const service = require('../src/services/category.service');
const categories = require('../src/repositories/category.repository');

let dbError = null;
let conn = null;

before(async () => {
  try {
    await pool.query('SELECT 1 FROM categories LIMIT 1');
  } catch (err) {
    dbError = err;
  }
});

after(async () => {
  await closePool();
});

/** Galat HttpError dari [promise] (gagal bila tidak ada galat). */
async function rejection(promise) {
  try {
    await promise;
  } catch (err) {
    return err;
  }
  assert.fail('seharusnya gagal');
}

/** Produk uji minimal yang merujuk [categoryId]; [deleted] → soft-delete. */
async function insertProduct(categoryId, { sku, deleted = false }) {
  await conn.execute(
    `INSERT INTO products (category_id, name, sku, unit, purchase_price, selling_price, deleted_at)
     VALUES (?, 'Barang Uji Kategori', ?, 'pcs', 1000, 2000, ${deleted ? 'CURRENT_TIMESTAMP(3)' : 'NULL'})`,
    [categoryId, sku],
  );
}

describe('category.service (MySQL, ROLLBACK)', () => {
  beforeEach(async (t) => {
    if (dbError) return t.skip(`MySQL tidak tersedia: ${dbError.code || dbError.message}`);
    conn = await pool.getConnection();
    await conn.beginTransaction();
  });

  afterEach(async () => {
    if (!conn) return;
    try {
      await conn.rollback();
    } finally {
      conn.release();
      conn = null;
    }
  });

  it('tambah kategori → id string & nama', async (t) => {
    if (!conn) return t.skip();
    const created = await service.createCategory('Uji Kategori Baru', conn);
    assert.match(created.id, /^[1-9][0-9]*$/);
    assert.equal(created.name, 'Uji Kategori Baru');
    assert.deepEqual(await categories.findById(conn, created.id), { id: Number(created.id), name: 'Uji Kategori Baru' });
  });

  it('nama duplikat (beda huruf besar/kecil) → 409 CATEGORY_DUPLICATE', async (t) => {
    if (!conn) return t.skip();
    await service.createCategory('Uji Duplikat', conn);
    const err = await rejection(service.createCategory('uji DUPLIKAT', conn));
    assert.equal(err.status, 409);
    assert.equal(err.code, 'CATEGORY_DUPLICATE');
    assert.equal(err.extra.name, 'uji DUPLIKAT');
  });

  it('ganti nama; nama milik kategori lain → 409; ganti huruf besar/kecil sendiri boleh', async (t) => {
    if (!conn) return t.skip();
    const a = await service.createCategory('Uji Nama A', conn);
    await service.createCategory('Uji Nama B', conn);

    assert.deepEqual(await service.renameCategory(a.id, 'Uji Nama C', conn), { id: a.id, name: 'Uji Nama C' });
    assert.equal((await categories.findById(conn, a.id)).name, 'Uji Nama C');

    const err = await rejection(service.renameCategory(a.id, 'UJI NAMA B', conn));
    assert.equal(err.status, 409);
    assert.equal(err.code, 'CATEGORY_DUPLICATE');

    assert.equal((await service.renameCategory(a.id, 'uji nama c', conn)).name, 'uji nama c');
    // Nama sama persis → tanpa perubahan, tanpa galat.
    assert.equal((await service.renameCategory(a.id, 'uji nama c', conn)).name, 'uji nama c');
  });

  it('kategori tidak ada → 404 CATEGORY_NOT_FOUND (ubah & hapus)', async (t) => {
    if (!conn) return t.skip();
    for (const promise of [service.renameCategory('4294967295', 'Apa Saja', conn), service.deleteCategory('4294967295', conn)]) {
      const err = await rejection(promise);
      assert.equal(err.status, 404);
      assert.equal(err.code, 'CATEGORY_NOT_FOUND');
      assert.equal(err.extra.id, '4294967295');
    }
  });

  it('hapus kategori tanpa produk → terhapus', async (t) => {
    if (!conn) return t.skip();
    const created = await service.createCategory('Uji Hapus', conn);
    await service.deleteCategory(created.id, conn);
    assert.equal(await categories.findById(conn, created.id), null);
  });

  it('hapus kategori yang dipakai barang aktif → 409 CATEGORY_IN_USE, kategori tetap ada', async (t) => {
    if (!conn) return t.skip();
    const created = await service.createCategory('Uji Dipakai', conn);
    await insertProduct(created.id, { sku: 'UJI-KAT-001' });
    await insertProduct(created.id, { sku: 'UJI-KAT-002', deleted: true });

    const err = await rejection(service.deleteCategory(created.id, conn));
    assert.equal(err.status, 409);
    assert.equal(err.code, 'CATEGORY_IN_USE');
    assert.equal(err.extra.productCount, 1);
    assert.equal(err.extra.deletedProductCount, 1);
    assert.match(err.message, /masih dipakai 1 barang/);
    assert.notEqual(await categories.findById(conn, created.id), null);
  });

  it('hapus kategori yang hanya dirujuk barang terhapus → 409 (foreign key tidak dilanggar)', async (t) => {
    if (!conn) return t.skip();
    const created = await service.createCategory('Uji Riwayat', conn);
    await insertProduct(created.id, { sku: 'UJI-KAT-003', deleted: true });

    const err = await rejection(service.deleteCategory(created.id, conn));
    assert.equal(err.code, 'CATEGORY_IN_USE');
    assert.equal(err.extra.productCount, 0);
    assert.match(err.message, /barang yang sudah dihapus/);
  });

  it('ganti nama ikut tampil pada produk (JOIN, bukan salinan)', async (t) => {
    if (!conn) return t.skip();
    const created = await service.createCategory('Uji Join Lama', conn);
    await insertProduct(created.id, { sku: 'UJI-KAT-004' });
    await service.renameCategory(created.id, 'Uji Join Baru', conn);
    const [rows] = await conn.execute(
      `SELECT c.name FROM products p JOIN categories c ON c.id = p.category_id WHERE p.sku = 'UJI-KAT-004'`,
    );
    assert.equal(rows[0].name, 'Uji Join Baru');
  });
});
