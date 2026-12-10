'use strict';

/**
 * Entry point: memuat konfigurasi, memeriksa koneksi database, lalu
 * menjalankan server HTTP.
 *
 * Bila database belum dapat dihubungi saat start, server TETAP berjalan dan
 * mencatat penyebabnya dengan jelas; GET /api/v1/health akan membalas 503
 * sampai database tersedia (pool mencoba ulang pada setiap request).
 */
let config;
let passwordIsPlaceholder;
try {
  ({ config, passwordIsPlaceholder } = require('./src/config/env'));
} catch (err) {
  console.error(`[config] ${err.message}`);
  process.exit(1);
}

const app = require('./src/app');
const { ping, describeDbError, closePool } = require('./src/config/database');

async function checkDatabase() {
  if (passwordIsPlaceholder) {
    console.warn('[db] DB_PASSWORD masih kosong/placeholder (GANTI_SENDIRI). Isi password asli di backend/.env.');
  }
  try {
    await ping();
    console.log(`[db] Terhubung ke MySQL ${config.db.host}:${config.db.port}/${config.db.name} sebagai ${config.db.user}.`);
  } catch (err) {
    console.error(`[db] GAGAL terhubung: ${describeDbError(err)}`);
    console.error('[db] Server tetap berjalan; /api/v1/health membalas 503 sampai database tersedia.');
  }
}

async function main() {
  await checkDatabase();

  const server = app.listen(config.port, () => {
    console.log(`[server] Inventera API berjalan di http://localhost:${config.port} (${config.nodeEnv})`);
    console.log(`[server] Health check: http://localhost:${config.port}/api/v1/health`);
  });

  server.on('error', (err) => {
    if (err.code === 'EADDRINUSE') {
      console.error(`[server] Port ${config.port} sudah dipakai. Ubah PORT di backend/.env atau hentikan proses lain.`);
    } else {
      console.error('[server] Gagal menjalankan server:', err);
    }
    process.exit(1);
  });

  let shuttingDown = false;
  async function shutdown(signal) {
    if (shuttingDown) return;
    shuttingDown = true;
    console.log(`[server] ${signal} diterima, menutup server...`);
    server.close(async () => {
      try {
        await closePool();
      } catch (err) {
        console.error('[db] Gagal menutup pool:', err.message);
      }
      process.exit(0);
    });
    // Jangan menggantung bila ada koneksi yang tidak kunjung selesai.
    setTimeout(() => process.exit(1), 10_000).unref();
  }

  process.on('SIGINT', () => shutdown('SIGINT'));
  process.on('SIGTERM', () => shutdown('SIGTERM'));
}

process.on('unhandledRejection', (reason) => {
  console.error('[process] Unhandled promise rejection:', reason);
});

main();
