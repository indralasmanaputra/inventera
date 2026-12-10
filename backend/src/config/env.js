'use strict';

/**
 * Memuat dan memvalidasi konfigurasi dari `backend/.env`.
 *
 * Path .env di-resolve relatif ke folder backend, sehingga server tetap
 * membaca file yang benar walaupun dijalankan dari folder lain.
 */
const path = require('node:path');
const dotenv = require('dotenv');

dotenv.config({ path: path.resolve(__dirname, '..', '..', '.env'), quiet: true });

const PASSWORD_PLACEHOLDER = 'GANTI_SENDIRI';
const JWT_SECRET_PLACEHOLDER = 'GANTI_DENGAN_SECRET_ACAK_MIN_32_KARAKTER';
const JWT_SECRET_MIN_LENGTH = 32;

function required(name) {
  const value = process.env[name];
  if (value === undefined || value.trim() === '') {
    throw new Error(`Variabel lingkungan ${name} wajib diisi di backend/.env (lihat .env.example).`);
  }
  return value.trim();
}

function integer(name, fallback, { min = 1, max = Number.MAX_SAFE_INTEGER } = {}) {
  const raw = process.env[name];
  if (raw === undefined || raw.trim() === '') return fallback;
  const value = Number(raw);
  if (!Number.isInteger(value) || value < min || value > max) {
    throw new Error(`Variabel lingkungan ${name} harus bilangan bulat ${min}–${max} (sekarang: "${raw}").`);
  }
  return value;
}

function boolean(name, fallback) {
  const raw = process.env[name];
  if (raw === undefined || raw.trim() === '') return fallback;
  const value = raw.trim().toLowerCase();
  if (value === 'true' || value === '1') return true;
  if (value === 'false' || value === '0') return false;
  throw new Error(`Variabel lingkungan ${name} harus true/false (sekarang: "${raw}").`);
}

/**
 * Secret penandatangan JWT (HS256). Wajib acak & panjang: siapa pun yang
 * mengetahuinya dapat membuat token untuk user mana pun.
 */
function jwtSecret() {
  const value = process.env.JWT_SECRET;
  const howTo =
    'Buat dengan: node -e "console.log(require(\'crypto\').randomBytes(48).toString(\'base64url\'))"';
  if (value === undefined || value.trim() === '' || value.trim() === JWT_SECRET_PLACEHOLDER) {
    throw new Error(`JWT_SECRET wajib diisi di backend/.env dengan string acak. ${howTo}`);
  }
  if (value.length < JWT_SECRET_MIN_LENGTH) {
    throw new Error(`JWT_SECRET minimal ${JWT_SECRET_MIN_LENGTH} karakter (sekarang ${value.length}). ${howTo}`);
  }
  return value;
}

/** `*` → semua origin; selain itu daftar dipisah koma. */
function corsOrigin() {
  const raw = (process.env.CORS_ORIGIN || '*').trim();
  if (raw === '*') return '*';
  return raw
    .split(',')
    .map((o) => o.trim())
    .filter(Boolean);
}

const nodeEnv = (process.env.NODE_ENV || 'development').trim();
const port = integer('PORT', 3000, { max: 65535 });
const BACKEND_ROOT = path.resolve(__dirname, '..', '..');

/**
 * URL publik server tanpa garis miring di akhir — dasar `photoUrl` yang
 * dibuka Flutter dengan Image.network. Harus alamat yang DAPAT DIJANGKAU
 * perangkat: emulator Android memakai http://10.0.2.2:<port>, HP fisik
 * memakai IP LAN komputer, mis. http://192.168.1.10:<port>.
 */
function publicBaseUrl() {
  const raw = (process.env.PUBLIC_BASE_URL || '').trim();
  if (raw === '') return `http://localhost:${port}`;
  let url;
  try {
    url = new URL(raw);
  } catch {
    url = null;
  }
  if (!url || !['http:', 'https:'].includes(url.protocol) || url.search || url.hash) {
    throw new Error(`PUBLIC_BASE_URL harus URL http(s) tanpa query, mis. http://192.168.1.10:${port} (sekarang: "${raw}").`);
  }
  return raw.replace(/\/+$/, '');
}

/** Folder akar upload; relatif terhadap folder backend bila bukan path absolut. */
function uploadsDir() {
  const raw = (process.env.UPLOADS_DIR || '').trim();
  return raw === '' ? path.join(BACKEND_ROOT, 'uploads') : path.resolve(BACKEND_ROOT, raw);
}

const config = Object.freeze({
  nodeEnv,
  isProduction: nodeEnv === 'production',
  port,
  publicBaseUrl: publicBaseUrl(),
  uploadsDir: uploadsDir(),
  corsOrigin: corsOrigin(),
  // Jumlah proxy tepercaya di depan server (0 = akses langsung). Penting agar
  // rate limit memakai IP klien asli, bukan IP proxy/load balancer.
  trustProxy: integer('TRUST_PROXY', 0, { min: 0, max: 10 }),
  auth: Object.freeze({
    jwtSecret: jwtSecret(),
    accessTokenTtlSeconds: integer('JWT_ACCESS_TTL_MINUTES', 15, { max: 1440 }) * 60,
    refreshTokenTtlSeconds: integer('REFRESH_TOKEN_TTL_DAYS', 1, { max: 365 }) * 86_400,
    refreshTokenRememberTtlSeconds: integer('REFRESH_TOKEN_REMEMBER_TTL_DAYS', 30, { max: 365 }) * 86_400,
    loginRateLimit: Object.freeze({
      windowMs: integer('LOGIN_RATE_LIMIT_WINDOW_MINUTES', 15, { max: 1440 }) * 60_000,
      maxFailedAttempts: integer('LOGIN_RATE_LIMIT_MAX', 10, { max: 1000 }),
    }),
  }),
  db: Object.freeze({
    host: required('DB_HOST'),
    port: integer('DB_PORT', 3306, { max: 65535 }),
    name: required('DB_NAME'),
    user: required('DB_USER'),
    // Tidak di-trim: spasi bisa jadi bagian password.
    password: process.env.DB_PASSWORD ?? '',
    connectionLimit: integer('DB_CONNECTION_LIMIT', 10, { max: 100 }),
    // MySQL 8 (caching_sha2_password) tanpa TLS butuh RSA public key server.
    // Mengambilnya otomatis rentan MITM di jaringan, jadi bawaannya false;
    // aman diaktifkan bila MySQL berjalan di mesin yang sama (127.0.0.1).
    allowPublicKeyRetrieval: boolean('DB_ALLOW_PUBLIC_KEY_RETRIEVAL', false),
  }),
});

const passwordIsPlaceholder = config.db.password === '' || config.db.password === PASSWORD_PLACEHOLDER;

module.exports = { config, passwordIsPlaceholder };
