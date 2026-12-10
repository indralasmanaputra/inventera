'use strict';

/**
 * Galat yang aman ditampilkan ke klien. Error handler terpusat mengubahnya
 * menjadi { status: "error", error: { code, message, details? } }.
 */
class HttpError extends Error {
  /**
   * @param {number} status   Kode status HTTP (4xx/5xx).
   * @param {string} code     Kode galat dari constants/errorCodes.js.
   * @param {string} message  Pesan untuk pengguna (Bahasa Indonesia).
   * @param {Array<{field: string, message: string}>} [details]
   */
  constructor(status, code, message, details) {
    super(message);
    this.name = 'HttpError';
    this.status = status;
    this.code = code;
    if (details !== undefined) this.details = details;
  }
}

module.exports = HttpError;
