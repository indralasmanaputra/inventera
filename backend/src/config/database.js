'use strict';

/**
 * Connection pool MySQL (mysql2/promise).
 *
 * - timezone 'Z'      : DATETIME/TIMESTAMP dibaca & dikirim sebagai UTC.
 * - time_zone sesi    : setiap koneksi baru di-SET ke '+00:00' agar
 *                       CURRENT_TIMESTAMP, NOW(), DATE() di SQL juga UTC.
 * - utf8mb4_unicode_ci: sama dengan collation semua tabel (schema.sql).
 * - supportBigNumbers : BIGINT tetap `number` selama aman (≤ 2^53), dan
 *                       otomatis jadi string bila melebihinya — tidak ada
 *                       angka yang diam-diam kehilangan presisi.
 */
const mysql = require('mysql2/promise');
const { config } = require('./env');

const pool = mysql.createPool({
  host: config.db.host,
  port: config.db.port,
  user: config.db.user,
  password: config.db.password,
  database: config.db.name,
  charset: 'utf8mb4_unicode_ci',
  timezone: 'Z',
  connectionLimit: config.db.connectionLimit,
  waitForConnections: true,
  queueLimit: 0,
  connectTimeout: 10_000,
  enableKeepAlive: true,
  keepAliveInitialDelay: 10_000,
  allowPublicKeyRetrieval: config.db.allowPublicKeyRetrieval,
  supportBigNumbers: true,
  bigNumberStrings: false,
  dateStrings: false,
});

// Event ini mengirim koneksi inti (API callback), bukan versi promise.
// Perintah diantrikan berurutan per koneksi, jadi SET ini selalu selesai
// sebelum query pertama dari aplikasi pada koneksi tersebut.
pool.on('connection', (connection) => {
  connection.query("SET time_zone = '+00:00'", (err) => {
    if (err) console.error('[db] Gagal mengatur time_zone sesi ke UTC:', err.message);
  });
});

/** Menjalankan `SELECT 1`; melempar galat bila database tidak dapat dihubungi. */
async function ping() {
  await pool.query('SELECT 1');
}

/** Pesan galat koneksi yang mudah dipahami, berdasarkan kode galat mysql2. */
function describeDbError(err) {
  const target = `${config.db.user}@${config.db.host}:${config.db.port}/${config.db.name}`;
  switch (err && err.code) {
    case 'ECONNREFUSED':
      return `MySQL tidak dapat dihubungi di ${config.db.host}:${config.db.port}. Pastikan server MySQL berjalan dan DB_HOST/DB_PORT benar.`;
    case 'ENOTFOUND':
    case 'EAI_AGAIN':
      return `Host database "${config.db.host}" tidak ditemukan. Periksa DB_HOST.`;
    case 'ETIMEDOUT':
      return `Koneksi ke ${config.db.host}:${config.db.port} timeout. Periksa jaringan/firewall dan DB_HOST/DB_PORT.`;
    case 'ER_ACCESS_DENIED_ERROR':
      return `Akses ditolak untuk user "${config.db.user}". Periksa DB_USER dan DB_PASSWORD di backend/.env.`;
    case 'ER_BAD_DB_ERROR':
      return `Database "${config.db.name}" belum ada. Buat database lalu jalankan database/schema.sql.`;
    case 'ER_DBACCESS_DENIED_ERROR':
      return `User "${config.db.user}" tidak punya hak akses ke database "${config.db.name}". Berikan GRANT yang sesuai.`;
    case 'PUBLIC_KEY_RETRIEVAL_NOT_ALLOWED':
      return (
        `User "${config.db.user}" memakai caching_sha2_password dan koneksi tanpa TLS butuh RSA public key server. ` +
        'Bila MySQL berjalan di komputer yang sama (127.0.0.1), set DB_ALLOW_PUBLIC_KEY_RETRIEVAL=true di backend/.env. ' +
        'Untuk server jarak jauh, gunakan koneksi TLS.'
      );
    case 'PROTOCOL_CONNECTION_LOST':
      return `Koneksi ke database terputus (${target}).`;
    default:
      return `Gagal terhubung ke database (${target}): ${err && err.message ? err.message : String(err)}`;
  }
}

/**
 * Menjalankan [fn] di dalam satu transaksi pada satu koneksi.
 * COMMIT bila [fn] selesai; ROLLBACK lalu galat diteruskan bila [fn] gagal.
 *
 * @template T
 * @param {(conn: import('mysql2/promise').PoolConnection) => Promise<T>} fn
 * @returns {Promise<T>}
 */
async function withTransaction(fn) {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const result = await fn(conn);
    await conn.commit();
    return result;
  } catch (err) {
    try {
      await conn.rollback();
    } catch (rollbackErr) {
      console.error('[db] ROLLBACK gagal:', rollbackErr.message);
    }
    throw err;
  } finally {
    conn.release();
  }
}

/** Kode galat mysql2 yang berarti database sedang tidak dapat dipakai. */
const UNAVAILABLE_CODES = new Set([
  'ECONNREFUSED',
  'ENOTFOUND',
  'EAI_AGAIN',
  'ETIMEDOUT',
  'ECONNRESET',
  'PROTOCOL_CONNECTION_LOST',
  'ER_ACCESS_DENIED_ERROR',
  'ER_BAD_DB_ERROR',
  'ER_DBACCESS_DENIED_ERROR',
  'PUBLIC_KEY_RETRIEVAL_NOT_ALLOWED',
  'ER_CON_COUNT_ERROR',
]);

/** `true` bila [err] adalah galat koneksi database (bukan galat query). */
function isDbUnavailableError(err) {
  return Boolean(err && UNAVAILABLE_CODES.has(err.code));
}

/** Menutup semua koneksi pool (dipakai saat shutdown). */
async function closePool() {
  await pool.end();
}

module.exports = { pool, ping, withTransaction, describeDbError, isDbUnavailableError, closePool };
