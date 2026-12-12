'use strict';

/**
 * Handler HTTP kelola pengguna (khusus admin; dibatasi di users.routes.js).
 * Express 5 meneruskan galat async ke error handler.
 *
 * Bentuk respons:
 *   daftar         → { items: [ManagedUser] }
 *   tambah         → 201 { user } + header Location
 *   ubah           → { user }
 *   reset password → 204 tanpa body
 */
const service = require('../services/user.service');
const { validateCreateUser, validateUpdateUser, validateResetPassword } = require('../validators/user.validator');
const { parseId } = require('../utils/validation');
const HttpError = require('../utils/httpError');
const ErrorCodes = require('../constants/errorCodes');

/** Id di URL yang bukan angka positif diperlakukan sebagai pengguna yang tidak ada. */
function userIdParam(req) {
  const id = parseId(req.params.id);
  if (!id) {
    throw new HttpError(404, ErrorCodes.USER_NOT_FOUND, 'Pengguna tidak ditemukan.', undefined, {
      id: String(req.params.id),
    });
  }
  return id;
}

/** GET /users */
async function listUsers(req, res) {
  res.json({ items: await service.listUsers() });
}

/** POST /users → 201 */
async function createUser(req, res) {
  const input = validateCreateUser(req.body);
  const user = await service.createUser(input);
  res.status(201).location(`${req.baseUrl}/${user.id}`).json({ user });
}

/** PUT /users/:id */
async function updateUser(req, res) {
  const id = userIdParam(req);
  const changes = validateUpdateUser(req.body);
  res.json({ user: await service.updateUser(req.auth.userId, id, changes) });
}

/** PUT /users/:id/password → 204 */
async function resetPassword(req, res) {
  const id = userIdParam(req);
  const { newPassword } = validateResetPassword(req.body);
  await service.resetPassword(id, newPassword);
  res.status(204).end();
}

module.exports = { listUsers, createUser, updateUser, resetPassword };
