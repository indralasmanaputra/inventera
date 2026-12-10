'use strict';

/**
 * Cursor pagination (keyset) untuk daftar yang diurutkan
 * `waktu DESC, id DESC`. Cursor bersifat opaque bagi klien: base64url dari
 * [epochMillis, id].
 */

/** @param {{ time: Date, id: number|string }} position */
function encodeCursor({ time, id }) {
  return Buffer.from(JSON.stringify([time.getTime(), String(id)]), 'utf8').toString('base64url');
}

/** @returns {{ time: Date, id: string } | null} `null` bila cursor tidak valid. */
function decodeCursor(cursor) {
  if (typeof cursor !== 'string' || cursor.length === 0 || cursor.length > 200) return null;
  try {
    const value = JSON.parse(Buffer.from(cursor, 'base64url').toString('utf8'));
    if (!Array.isArray(value) || value.length !== 2) return null;
    const [millis, id] = value;
    if (!Number.isSafeInteger(millis) || typeof id !== 'string' || !/^[1-9][0-9]{0,18}$/.test(id)) return null;
    return { time: new Date(millis), id };
  } catch {
    return null;
  }
}

module.exports = { encodeCursor, decodeCursor };
