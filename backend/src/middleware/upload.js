'use strict';

/**
 * Penerima upload foto produk (multer, multipart/form-data, field "photo").
 *
 * File ditampung di MEMORI (maks. 5 MB) agar isinya bisa divalidasi
 * (magic bytes) SEBELUM ada yang ditulis ke disk — file palsu tidak pernah
 * menyentuh folder uploads.
 */
const multer = require('multer');

const HttpError = require('../utils/httpError');
const ErrorCodes = require('../constants/errorCodes');
const { MAX_PHOTO_BYTES } = require('../utils/imageFormat');

const PHOTO_FIELD = 'photo';

const upload = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: MAX_PHOTO_BYTES,
    files: 1,
    fields: 10,
    parts: 12,
  },
});

const receiveSinglePhoto = upload.single(PHOTO_FIELD);

/** Galat multer/busboy → HttpError dengan kode galat API. */
function toHttpError(err) {
  if (err instanceof multer.MulterError) {
    switch (err.code) {
      case 'LIMIT_FILE_SIZE':
        return new HttpError(413, ErrorCodes.PHOTO_TOO_LARGE, 'Ukuran foto melebihi 5 MB. Pilih foto yang lebih kecil.');
      case 'LIMIT_UNEXPECTED_FILE':
      case 'LIMIT_FILE_COUNT':
        return new HttpError(
          422,
          ErrorCodes.VALIDATION_ERROR,
          `Kirim tepat satu file pada field "${PHOTO_FIELD}".`,
          [{ field: PHOTO_FIELD, message: `Kirim tepat satu file pada field "${PHOTO_FIELD}".` }],
        );
      default:
        return new HttpError(400, ErrorCodes.INVALID_MULTIPART, 'Form upload tidak valid.');
    }
  }
  if (err && err.status) return err;
  // Galat parser busboy (mis. "Unexpected end of form", boundary rusak).
  return new HttpError(400, ErrorCodes.INVALID_MULTIPART, 'Form multipart tidak valid atau terpotong.');
}

/** Mengisi `req.file` (buffer di memori) bila ada file pada field "photo". */
function productPhotoUpload(req, res, next) {
  receiveSinglePhoto(req, res, (err) => (err ? next(toHttpError(err)) : next()));
}

module.exports = { productPhotoUpload, PHOTO_FIELD };
