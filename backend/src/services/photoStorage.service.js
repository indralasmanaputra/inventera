'use strict';

/**
 * Penyimpanan file foto produk di disk (BUKAN BLOB di database).
 *
 * - Lokasi : <UPLOADS_DIR>/products/<uuid>.png|jpg (bawaan backend/uploads).
 * - Database hanya menyimpan path relatif, mis. "products/<uuid>.jpg".
 * - Nama acak (UUID v4) tidak bisa ditebak dan tidak pernah dipakai ulang,
 *   sehingga file aman di-cache selamanya oleh Flutter/CDN.
 * - URL publik: <PUBLIC_BASE_URL>/media/<path relatif>.
 */
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');

const { config } = require('../config/env');

const PRODUCT_DIR = 'products';
const MEDIA_ROUTE = '/media';
const EXTENSIONS = Object.freeze({ png: 'png', jpeg: 'jpg' });
// Hanya path yang dibuat oleh modul ini yang boleh dibaca/dihapus.
const STORED_PATH_PATTERN = /^products\/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(png|jpg)$/;

// Pastikan folder ada saat server start (folder bisa saja belum dibuat).
fs.mkdirSync(path.join(config.uploadsDir, PRODUCT_DIR), { recursive: true });

/** Path absolut yang dijamin berada di dalam folder upload. */
function absolutePath(relativePath) {
  if (!STORED_PATH_PATTERN.test(relativePath)) {
    throw new Error(`Path foto tidak valid: ${relativePath}`);
  }
  return path.join(config.uploadsDir, ...relativePath.split('/'));
}

/**
 * Menyimpan foto ke disk dengan nama acak.
 * @param {Buffer} buffer bytes yang SUDAH divalidasi
 * @param {'png'|'jpeg'} format
 * @returns {Promise<string>} path relatif untuk kolom products.photo_path
 */
async function saveProductPhoto(buffer, format) {
  const relativePath = `${PRODUCT_DIR}/${crypto.randomUUID()}.${EXTENSIONS[format]}`;
  // 'wx': gagal bila file sudah ada (tidak pernah menimpa file lain).
  await fs.promises.writeFile(absolutePath(relativePath), buffer, { flag: 'wx' });
  return relativePath;
}

/**
 * Menghapus file foto. Best-effort: file yang sudah tidak ada diabaikan,
 * galat lain hanya dicatat — data di database sudah benar, file yatim
 * paling buruk hanya memakan ruang disk.
 */
async function deleteStoredPhoto(relativePath) {
  if (!relativePath) return;
  try {
    await fs.promises.unlink(absolutePath(relativePath));
  } catch (err) {
    if (err.code !== 'ENOENT') console.error(`[upload] Gagal menghapus foto ${relativePath}:`, err.message);
  }
}

/** URL yang langsung bisa dipakai Image.network; `null` bila tidak ada foto. */
function publicPhotoUrl(relativePath) {
  return relativePath ? `${config.publicBaseUrl}${MEDIA_ROUTE}/${relativePath}` : null;
}

module.exports = { MEDIA_ROUTE, saveProductPhoto, deleteStoredPhoto, publicPhotoUrl };
