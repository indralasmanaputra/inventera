'use strict';

/**
 * Handler HTTP auth. Express 5 meneruskan galat async ke error handler,
 * jadi tidak perlu try/catch di sini.
 */
const authService = require('../services/auth.service');
const accountService = require('../services/account.service');
const { validateLogin, validateRefreshToken, validateChangePassword } = require('../validators/auth.validator');
const { validateProductPhoto } = require('../validators/photo.validator');

/** Respons berisi token tidak boleh disimpan cache (proxy/browser). */
function noStore(res) {
  res.set('Cache-Control', 'no-store');
  res.set('Pragma', 'no-cache');
}

/** POST /api/v1/auth/login → { accessToken, refreshToken, expiresIn, user } */
async function login(req, res) {
  const input = validateLogin(req.body);
  const session = await authService.login(input);
  noStore(res);
  res.json(session);
}

/** POST /api/v1/auth/refresh → { accessToken, refreshToken, expiresIn, user } */
async function refresh(req, res) {
  const refreshToken = validateRefreshToken(req.body);
  const session = await authService.refresh(refreshToken);
  noStore(res);
  res.json(session);
}

/** POST /api/v1/auth/logout → 204 */
async function logout(req, res) {
  const refreshToken = validateRefreshToken(req.body);
  await authService.logout(refreshToken);
  res.status(204).end();
}

/** GET /api/v1/auth/me → { user } */
async function me(req, res) {
  const user = await authService.getCurrentUser(req.auth.userId);
  res.json({ user });
}

/**
 * PUT /api/v1/auth/password → 204
 * Kata sandi lama salah → 401 AUTH_WRONG_PASSWORD (sesi TIDAK berakhir).
 * Refresh token lain milik user di-revoke; `refreshToken` di body dipertahankan.
 */
async function changePassword(req, res) {
  const input = validateChangePassword(req.body);
  await accountService.changePassword(req.auth.userId, input);
  res.status(204).end();
}

/** PUT /api/v1/auth/me/photo (multipart, field "photo") → { user } berisi photoUrl */
async function replacePhoto(req, res) {
  // Aturan foto (PNG/JPEG, ≤ 5 MB, dicek dari isi file) sama dengan foto produk.
  const photo = validateProductPhoto(req.file);
  res.json({ user: await accountService.replaceUserPhoto(req.auth.userId, photo) });
}

/** DELETE /api/v1/auth/me/photo → { user } dengan photoUrl null */
async function removePhoto(req, res) {
  res.json({ user: await accountService.removeUserPhoto(req.auth.userId) });
}

module.exports = { login, refresh, logout, me, changePassword, replacePhoto, removePhoto };
