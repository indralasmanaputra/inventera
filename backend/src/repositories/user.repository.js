'use strict';

/**
 * Query tabel `users`. Setiap fungsi menerima [db]: pool atau koneksi
 * transaksi, sehingga bisa dipakai di dalam maupun di luar transaksi.
 *
 * Kolom photo_path ditambahkan oleh database/migrations/002_add_user_photo.sql.
 */

const COLUMNS = 'id, name, email, password_hash, role, is_active, photo_path';

/** Email harus sudah dinormalisasi (trim + lowercase). */
async function findByEmail(db, email) {
  const [rows] = await db.execute(`SELECT ${COLUMNS} FROM users WHERE email = ? LIMIT 1`, [email]);
  return rows[0] ?? null;
}

async function findById(db, id) {
  const [rows] = await db.execute(`SELECT ${COLUMNS} FROM users WHERE id = ? LIMIT 1`, [id]);
  return rows[0] ?? null;
}

/** Seperti [findById], tetapi mengunci baris (SELECT … FOR UPDATE) sampai transaksi selesai. */
async function lockById(db, id) {
  const [rows] = await db.execute(`SELECT ${COLUMNS} FROM users WHERE id = ? LIMIT 1 FOR UPDATE`, [id]);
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

/** [passwordHash]: hash bcrypt yang sudah dibuat. */
async function updatePassword(db, id, passwordHash) {
  await db.execute('UPDATE users SET password_hash = ? WHERE id = ?', [passwordHash, id]);
}

/** [photoPath]: path relatif dari photoStorage, atau `null` untuk menghapus. */
async function setPhotoPath(db, id, photoPath) {
  await db.execute('UPDATE users SET photo_path = ? WHERE id = ?', [photoPath, id]);
}

module.exports = { findByEmail, findById, lockById, touchLastLogin, updatePassword, setPhotoPath };
