'use strict';

/**
 * Query tabel `refresh_tokens`. Hanya hash SHA-256 yang disimpan/dicari.
 *
 * Semua perhitungan waktu memakai jam database (CURRENT_TIMESTAMP(3)) agar
 * hanya ada satu sumber waktu, tidak bergantung pada jam server Node.
 */

async function insert(db, { userId, tokenHash, ttlSeconds }) {
  await db.execute(
    `INSERT INTO refresh_tokens (user_id, token_hash, expires_at)
     VALUES (?, ?, CURRENT_TIMESTAMP(3) + INTERVAL ? SECOND)`,
    [userId, tokenHash, ttlSeconds],
  );
}

/**
 * Mengunci baris token (FOR UPDATE) — wajib di dalam transaksi. Dua request
 * refresh bersamaan dengan token yang sama diantrikan: yang kedua melihat
 * token sudah di-revoke.
 *
 * @returns {Promise<null | { id: number, user_id: number, is_revoked: number,
 *   is_expired: number, ttl_seconds: number }>}
 */
async function findByHashForUpdate(conn, tokenHash) {
  const [rows] = await conn.execute(
    `SELECT id,
            user_id,
            revoked_at IS NOT NULL                     AS is_revoked,
            expires_at <= CURRENT_TIMESTAMP(3)         AS is_expired,
            TIMESTAMPDIFF(SECOND, created_at, expires_at) AS ttl_seconds
       FROM refresh_tokens
      WHERE token_hash = ?
      LIMIT 1
        FOR UPDATE`,
    [tokenHash],
  );
  return rows[0] ?? null;
}

async function revokeById(db, id) {
  await db.execute(
    'UPDATE refresh_tokens SET revoked_at = CURRENT_TIMESTAMP(3) WHERE id = ? AND revoked_at IS NULL',
    [id],
  );
}

/** @returns {Promise<boolean>} `true` bila ada token aktif yang di-revoke. */
async function revokeByHash(db, tokenHash) {
  const [result] = await db.execute(
    'UPDATE refresh_tokens SET revoked_at = CURRENT_TIMESTAMP(3) WHERE token_hash = ? AND revoked_at IS NULL',
    [tokenHash],
  );
  return result.affectedRows > 0;
}

module.exports = { insert, findByHashForUpdate, revokeById, revokeByHash };
