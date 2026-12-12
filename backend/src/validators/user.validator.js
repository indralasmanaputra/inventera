'use strict';

/**
 * Validasi body kelola pengguna (khusus admin). Aturan email & kata sandi
 * sama dengan auth.validator.js; aturan yang sama ada di UserValidator Flutter.
 */
const { asObject, failValidation } = require('../utils/validation');
const { ALL_ROLES } = require('../constants/roles');
const { EMAIL_PATTERN, EMAIL_MAX, PASSWORD_MIN, PASSWORD_MAX } = require('./auth.validator');

/** Sama dengan `users.name VARCHAR(100)` (dihitung per karakter). */
const USER_NAME_MAX = 100;

const ROLE_MESSAGE = `Role harus salah satu dari: ${ALL_ROLES.join(', ')}.`;

function checkName(value, details) {
  if (typeof value !== 'string' || value.trim() === '') {
    details.push({ field: 'name', message: 'Nama wajib diisi.' });
    return null;
  }
  const name = value.trim();
  if ([...name].length > USER_NAME_MAX) {
    details.push({ field: 'name', message: `Nama maksimal ${USER_NAME_MAX} karakter.` });
  }
  return name;
}

function checkRole(value, details) {
  if (!ALL_ROLES.includes(value)) {
    details.push({ field: 'role', message: ROLE_MESSAGE });
    return null;
  }
  return value;
}

/** Kata sandi TIDAK di-trim (spasi bagian dari kata sandi), sama seperti login. */
function checkPassword(value, field, details) {
  if (typeof value !== 'string' || value.trim() === '') {
    details.push({ field, message: 'Kata sandi wajib diisi.' });
  } else if (value.length < PASSWORD_MIN) {
    details.push({ field, message: `Kata sandi minimal ${PASSWORD_MIN} karakter.` });
  } else if (value.length > PASSWORD_MAX) {
    details.push({ field, message: `Kata sandi maksimal ${PASSWORD_MAX} karakter.` });
  }
  return value;
}

/**
 * Body POST /users: `{ name, email, password, role }`.
 * Email di-trim & lowercase (sama dengan login).
 *
 * @returns {{ name: string, email: string, password: string, role: 'admin'|'staff' }}
 */
function validateCreateUser(rawBody) {
  const body = asObject(rawBody);
  const details = [];

  const name = checkName(body.name, details);

  let email = '';
  if (typeof body.email !== 'string' || body.email.trim() === '') {
    details.push({ field: 'email', message: 'Alamat email wajib diisi.' });
  } else {
    email = body.email.trim().toLowerCase();
    if (email.length > EMAIL_MAX || !EMAIL_PATTERN.test(email)) {
      details.push({ field: 'email', message: 'Format alamat email tidak valid.' });
    }
  }

  const password = checkPassword(body.password, 'password', details);
  const role = checkRole(body.role, details);

  if (details.length > 0) failValidation(details);
  return { name, email, password, role };
}

/**
 * Body PUT /users/:id: `{ name?, role?, isActive? }` — minimal satu field.
 * Field yang tidak dikirim (undefined) tidak diubah.
 *
 * @returns {{ name?: string, role?: 'admin'|'staff', isActive?: boolean }}
 */
function validateUpdateUser(rawBody) {
  const body = asObject(rawBody);
  const details = [];
  const result = {};

  if (body.name !== undefined) result.name = checkName(body.name, details);
  if (body.role !== undefined) result.role = checkRole(body.role, details);
  if (body.isActive !== undefined) {
    if (typeof body.isActive !== 'boolean') {
      details.push({ field: 'isActive', message: 'isActive harus bernilai true atau false.' });
    } else {
      result.isActive = body.isActive;
    }
  }

  if (details.length === 0 && Object.keys(result).length === 0) {
    details.push({ field: 'body', message: 'Kirim minimal satu dari: name, role, isActive.' });
  }
  if (details.length > 0) failValidation(details);
  return result;
}

/** Body PUT /users/:id/password: `{ newPassword }`. @returns {{ newPassword: string }} */
function validateResetPassword(rawBody) {
  const body = asObject(rawBody);
  const details = [];
  const newPassword = checkPassword(body.newPassword, 'newPassword', details);
  if (details.length > 0) failValidation(details);
  return { newPassword };
}

module.exports = { validateCreateUser, validateUpdateUser, validateResetPassword, USER_NAME_MAX };
