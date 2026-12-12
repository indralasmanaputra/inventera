'use strict';

/**
 * Query tabel `sales`, `sale_items`, dan `sale_number_counters`.
 * [db]: pool atau koneksi transaksi. Transaksi bersifat immutable — tidak
 * ada UPDATE/DELETE di sini.
 */

const SALE_COLUMNS =
  'id, number, business_date, user_id, total, total_quantity, note, idempotency_key, sold_at';
const ITEM_COLUMNS = 'id, sale_id, product_id, product_name, sku, unit, unit_price, quantity, subtotal';

/** Selisih WIB (Asia/Jakarta) terhadap UTC. Indonesia tidak memakai DST. */
const WIB_OFFSET_HOURS = 7;

/**
 * Jam database untuk satu checkout: waktu UTC dan tanggal bisnis WIB yang
 * dihitung dari NILAI YANG SAMA (satu statement), sehingga sold_at dan
 * nomor transaksi tidak pernah berbeda hari di sekitar tengah malam.
 *
 * @returns {Promise<{ now: Date, businessDate: string, ymd: string }>}
 *   businessDate 'YYYY-MM-DD', ymd 'YYYYMMDD'
 */
async function currentClock(conn) {
  const [rows] = await conn.query(
    `SELECT CURRENT_TIMESTAMP(3) AS now,
            DATE_FORMAT(CURRENT_TIMESTAMP(3) + INTERVAL ${WIB_OFFSET_HOURS} HOUR, '%Y-%m-%d') AS business_date,
            DATE_FORMAT(CURRENT_TIMESTAMP(3) + INTERVAL ${WIB_OFFSET_HOURS} HOUR, '%Y%m%d') AS ymd`,
  );
  return { now: rows[0].now, businessDate: rows[0].business_date, ymd: rows[0].ymd };
}

/**
 * Urutan transaksi berikutnya pada [businessDate] (mulai 1 per hari).
 * Upsert mengunci baris counter sampai COMMIT; ROLLBACK ikut mengembalikan
 * counter, sehingga tidak ada nomor yang terlewat.
 */
async function nextSequence(conn, businessDate) {
  await conn.execute(
    `INSERT INTO sale_number_counters (business_date, last_seq) VALUES (?, 1)
     ON DUPLICATE KEY UPDATE last_seq = last_seq + 1`,
    [businessDate],
  );
  const [rows] = await conn.execute('SELECT last_seq FROM sale_number_counters WHERE business_date = ?', [
    businessDate,
  ]);
  return rows[0].last_seq;
}

/** @returns {Promise<number>} id transaksi baru */
async function insertSale(conn, s) {
  const [result] = await conn.execute(
    `INSERT INTO sales
       (number, business_date, user_id, total, total_quantity, note, idempotency_key, sold_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
    [s.number, s.businessDate, s.userId, s.total, s.totalQuantity, s.note, s.idempotencyKey, s.soldAt],
  );
  return result.insertId;
}

/** Satu INSERT multi-baris; urutan baris = urutan keranjang. */
async function insertItems(conn, saleId, lines) {
  const placeholders = lines.map(() => '(?, ?, ?, ?, ?, ?, ?, ?)').join(', ');
  const params = lines.flatMap((l) => [
    saleId,
    l.productId,
    l.productName,
    l.sku,
    l.unit,
    l.unitPrice,
    l.purchasePrice,
    l.quantity,
  ]);
  await conn.execute(
    `INSERT INTO sale_items
       (sale_id, product_id, product_name, sku, unit, unit_price, purchase_price, quantity)
     VALUES ${placeholders}`,
    params,
  );
}

async function findById(db, id) {
  const [rows] = await db.execute(`SELECT ${SALE_COLUMNS} FROM sales WHERE id = ? LIMIT 1`, [id]);
  return rows[0] ?? null;
}

async function findByIdempotencyKey(db, key) {
  const [rows] = await db.execute(`SELECT ${SALE_COLUMNS} FROM sales WHERE idempotency_key = ? LIMIT 1`, [key]);
  return rows[0] ?? null;
}

/**
 * Baris barang untuk beberapa transaksi sekaligus, urut sesuai urutan keranjang.
 *
 * Kolom sale_items tetap snapshot. Tambahan `photo_path` = foto produk SAAT
 * INI (LEFT JOIN): NULL bila produk tanpa foto atau sudah dihapus
 * (soft-delete juga mengosongkan photo_path).
 */
async function findItemsForSales(db, saleIds) {
  if (saleIds.length === 0) return [];
  const placeholders = saleIds.map(() => '?').join(', ');
  const columns = ITEM_COLUMNS.split(', ')
    .map((c) => `si.${c}`)
    .join(', ');
  const [rows] = await db.execute(
    `SELECT ${columns}, p.photo_path
       FROM sale_items si
       LEFT JOIN products p ON p.id = si.product_id AND p.deleted_at IS NULL
      WHERE si.sale_id IN (${placeholders})
      ORDER BY si.sale_id, si.id`,
    saleIds,
  );
  return rows;
}

/**
 * Riwayat transaksi terbaru lebih dulu (sold_at DESC, id DESC), keyset pagination.
 * @param {{ from: Date|null, to: Date|null, limit: number,
 *   cursor: { time: Date, id: string } | null }} q  limit tervalidasi 1–201.
 */
async function list(db, { from, to, limit, cursor }) {
  const where = [];
  const params = [];
  if (from) {
    where.push('sold_at >= ?');
    params.push(from);
  }
  if (to) {
    where.push('sold_at <= ?');
    params.push(to);
  }
  if (cursor) {
    where.push('(sold_at < ? OR (sold_at = ? AND id < ?))');
    params.push(cursor.time, cursor.time, cursor.id);
  }
  // LIMIT disisipkan langsung (bilangan bulat tervalidasi), lihat stockMovement.repository.
  const safeLimit = Number.isSafeInteger(limit) && limit > 0 ? limit : 50;
  const [rows] = await db.execute(
    `SELECT ${SALE_COLUMNS} FROM sales
      ${where.length ? `WHERE ${where.join(' AND ')}` : ''}
      ORDER BY sold_at DESC, id DESC
      LIMIT ${safeLimit}`,
    params,
  );
  return rows;
}

module.exports = {
  WIB_OFFSET_HOURS,
  currentClock,
  nextSequence,
  insertSale,
  insertItems,
  findById,
  findByIdempotencyKey,
  findItemsForSales,
  list,
};
