'use strict';

/**
 * Handler HTTP auth. Express 5 meneruskan galat async ke error handler,
 * jadi tidak perlu try/catch di sini.
 */
const authService = require('../services/auth.service');
const { validateLogin, validateRefreshToken } = require('../validators/auth.validator');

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

module.exports = { login, refresh, logout, me };
