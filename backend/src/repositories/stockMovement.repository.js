'use strict';

/**
 * Query tabel `stock_movements` (append-only: tidak ada UPDATE/DELETE).
 * [db]: pool atau koneksi transaksi.
 */

const COLUMNS =
  'id, product_id, sale_id, user_id, type, quantity, stock_after, product_name, unit, note, occurred_at';

/**
 * @param {{ productId: number|string, saleId?: number|string|null, userId: string|null,
 *   type: 'created'|'inbound'|'outbound'|'removed', quantity: number, stockAfter: number,
 *   productName: string, unit: string, note: string|null }} m
 * @returns {Promise<number>} id movement baru
 */
async function insert(conn, m) {
  const [result] = await conn.execute(
    `INSERT INTO stock_movements
       (product_id, sale_id, user_id, type, quantity, stock_after, product_name, unit, note)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    [m.productId, m.saleId ?? null, m.userId, m.type, m.quantity, m.stockAfter, m.productName, m.unit, m.note],
  );
  return result.insertId;
}

async function findById(db, id) {
  const [rows] = await db.execute(`SELECT ${COLUMNS} FROM stock_movements WHERE id = ? LIMIT 1`, [id]);
  return rows[0] ?? null;
}

/**
 * Riwayat terbaru lebih dulu (occurred_at DESC, id DESC). Keyset pagination:
 * [cursor] = posisi baris terakhir halaman sebelumnya.
 *
 * @param {{ productId: string|null, from: Date|null, to: Date|null, limit: number,
 *   cursor: { time: Date, id: string } | null }} q
 *   limit sudah divalidasi sebagai bilangan bulat 1–200.
 */
async function list(db, { productId, from, to, limit, cursor }) {
  const where = [];
  const params = [];
  if (productId) {
    where.push('product_id = ?');
    params.push(productId);
  }
  if (from) {
    where.push('occurred_at >= ?');
    params.push(from);
  }
  if (to) {
    where.push('occurred_at <= ?');
    params.push(to);
  }
  if (cursor) {
    where.push('(occurred_at < ? OR (occurred_at = ? AND id < ?))');
    params.push(cursor.time, cursor.time, cursor.id);
  }

  // LIMIT disisipkan langsung (bilangan bulat tervalidasi): placeholder LIMIT
  // pada prepared statement bermasalah di sebagian versi MySQL 8.
  const safeLimit = Number.isSafeInteger(limit) && limit > 0 ? limit : 50;
  const [rows] = await db.execute(
    `SELECT ${COLUMNS} FROM stock_movements
      ${where.length ? `WHERE ${where.join(' AND ')}` : ''}
      ORDER BY occurred_at DESC, id DESC
      LIMIT ${safeLimit}`,
    params,
  );
  return rows;
}

module.exports = { insert, findById, list };
