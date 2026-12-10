'use strict';

/**
 * Galat yang aman ditampilkan ke klien. Error handler terpusat mengubahnya
 * menjadi { status: "error", error: { code, message, details?, ...extra } }.
 *
 * [extra] berisi data pendukung yang dibutuhkan klien untuk menangani galat,
 * mis. `{ available: 5 }` pada INSUFFICIENT_STOCK — field-nya digabung
 * langsung ke objek `error`.
 */
class HttpError extends Error {
  /**
   * @param {number} status   Kode status HTTP (4xx/5xx).
   * @param {string} code     Kode galat dari constants/errorCodes.js.
   * @param {string} message  Pesan untuk pengguna (Bahasa Indonesia).
   * @param {Array<{field: string, message: string}>} [details]
   * @param {Record<string, unknown>} [extra]
   */
  constructor(status, code, message, details, extra) {
    super(message);
    this.name = 'HttpError';
    this.status = status;
    this.code = code;
    if (details !== undefined) this.details = details;
    if (extra !== undefined) this.extra = extra;
  }
}

module.exports = HttpError;
