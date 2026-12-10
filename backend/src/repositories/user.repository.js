'use strict';

/**
 * Query tabel `users`. Setiap fungsi menerima [db]: pool atau koneksi
 * transaksi, sehingga bisa dipakai di dalam maupun di luar transaksi.
 */

const COLUMNS = 'id, name, email, password_hash, role, is_active';

/** Email harus sudah dinormalisasi (trim + lowercase). */
async function findByEmail(db, email) {
  const [rows] = await db.execute(`SELECT ${COLUMNS} FROM users WHERE email = ? LIMIT 1`, [email]);
  return rows[0] ?? null;
}

async function findById(db, id) {
  const [rows] = await db.execute(`SELECT ${COLUMNS} FROM users WHERE id = ? LIMIT 1`, [id]);
  return rows[0] ?? null;
}

/**
 * Mencatat waktu login. `updated_at = updated_at` mencegah ON UPDATE
 * mengubah updated_at — login bukan perubahan data profil.
 */
async function touchLastLogin(db, id) {
  await db.execute(
    'UPDATE users SET last_login_at = CURRENT_TIMESTAMP(3), updated_at = updated_at WHERE id = ?',
    [id],
  );
}

module.exports = { findByEmail, findById, touchLastLogin };
