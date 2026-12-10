'use strict';

/**
 * Validasi ULANG foto di server — tidak percaya nama file, ekstensi, maupun
 * Content-Type dari klien. Urutan & pesan sama dengan ProductPhotoValidator
 * di Flutter.
 */
const HttpError = require('../utils/httpError');
const ErrorCodes = require('../constants/errorCodes');
const { detectImageFormat, MAX_PHOTO_BYTES } = require('../utils/imageFormat');
const { PHOTO_FIELD } = require('../middleware/upload');

/**
 * @param {Express.Multer.File | undefined} file dari multer (memoryStorage)
 * @returns {{ buffer: Buffer, format: 'png'|'jpeg' }}
 */
function validateProductPhoto(file) {
  if (!file || !Buffer.isBuffer(file.buffer) || file.buffer.length === 0) {
    throw new HttpError(
      422,
      ErrorCodes.PHOTO_REQUIRED,
      `Kirim file foto pada field "${PHOTO_FIELD}" (multipart/form-data).`,
    );
  }
  const format = detectImageFormat(file.buffer);
  if (!format) {
    throw new HttpError(415, ErrorCodes.PHOTO_UNSUPPORTED_FORMAT, 'Format foto tidak didukung. Gunakan foto PNG atau JPG.');
  }
  // Batas juga ditegakkan multer; dicek ulang agar tidak bergantung pada konfigurasinya.
  if (file.buffer.length > MAX_PHOTO_BYTES) {
    throw new HttpError(413, ErrorCodes.PHOTO_TOO_LARGE, 'Ukuran foto melebihi 5 MB. Pilih foto yang lebih kecil.');
  }
  return { buffer: file.buffer, format };
}

module.exports = { validateProductPhoto };
