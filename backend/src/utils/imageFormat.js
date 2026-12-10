'use strict';

/**
 * Deteksi format foto dari ISI bytes (struktur berkas), bukan nama file,
 * ekstensi, atau Content-Type kiriman klien — identik dengan
 * ProductPhotoValidator di Flutter
 * (mobile/lib/features/inventory/domain/product_photo_validator.dart):
 *
 * - PNG : tanda tangan 8 byte, lalu chunk `IHDR` dengan lebar & tinggi > 0.
 * - JPEG: diawali penanda SOI `FF D8 FF` dan diakhiri penanda EOI `FF D9`.
 */

/** 5 MB — sama dengan ProductPhotoValidator.maxBytes. */
const MAX_PHOTO_BYTES = 5 * 1024 * 1024;

const PNG_SIGNATURE = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);

function isPng(b) {
  // Tanda tangan (8) + panjang chunk (4) + tipe "IHDR" (4) + lebar (4) + tinggi (4).
  if (b.length < 24) return false;
  if (!b.subarray(0, 8).equals(PNG_SIGNATURE)) return false;
  if (b.toString('latin1', 12, 16) !== 'IHDR') return false;
  return b.readUInt32BE(16) > 0 && b.readUInt32BE(20) > 0;
}

function isJpeg(b) {
  if (b.length < 4) return false;
  const soi = b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff;
  const eoi = b[b.length - 2] === 0xff && b[b.length - 1] === 0xd9;
  return soi && eoi;
}

/** @returns {'png' | 'jpeg' | null} */
function detectImageFormat(buffer) {
  if (!Buffer.isBuffer(buffer)) return null;
  if (isPng(buffer)) return 'png';
  if (isJpeg(buffer)) return 'jpeg';
  return null;
}

module.exports = { detectImageFormat, MAX_PHOTO_BYTES };
