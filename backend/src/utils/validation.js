'use strict';

/**
 * Helper validasi bersama untuk semua validator.
 */
const HttpError = require('./httpError');
const ErrorCodes = require('../constants/errorCodes');

/** Body JSON berupa objek; selain itu dianggap kosong. */
function asObject(body) {
  return body !== null && typeof body === 'object' && !Array.isArray(body) ? body : {};
}

/** Melempar 422 VALIDATION_ERROR; pesan utama = pesan galat pertama. */
function failValidation(details) {
  throw new HttpError(422, ErrorCodes.VALIDATION_ERROR, details[0].message, details);
}

/** Id BIGINT UNSIGNED positif dalam bentuk string desimal; `null` bila tidak valid. */
function parseId(value) {
  const text = typeof value === 'number' && Number.isSafeInteger(value) ? String(value) : value;
  if (typeof text !== 'string' || !/^[1-9][0-9]{0,18}$/.test(text)) return null;
  return text;
}

/** Nilai query string tunggal (Express mengubah `?a=1&a=2` menjadi array). */
function queryString(value) {
  if (value === undefined) return undefined;
  if (typeof value !== 'string') return null; // array/objek → tidak valid
  return value;
}

/** Bilangan bulat JSON (bukan string) dalam [min, max]. */
function isIntegerInRange(value, min, max) {
  return typeof value === 'number' && Number.isSafeInteger(value) && value >= min && value <= max;
}

/** Teks opsional: undefined/null/'' (setelah trim) → null. */
function optionalText(value) {
  if (value === undefined || value === null) return { ok: true, value: null };
  if (typeof value !== 'string') return { ok: false };
  const trimmed = value.trim();
  return { ok: true, value: trimmed === '' ? null : trimmed };
}

module.exports = { asObject, failValidation, parseId, queryString, isIntegerInRange, optionalText };
