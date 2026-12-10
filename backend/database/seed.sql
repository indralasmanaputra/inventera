-- ============================================================================
-- INVENTERA — Data awal (seed)
-- ============================================================================
-- Jalankan SETELAH schema.sql. Aman dijalankan ulang:
--   - Kategori yang sudah ada tidak diduplikasi.
--   - User admin yang sudah ada TIDAK ditimpa (password yang sudah diganti
--     tetap aman).
-- Butuh MySQL 8.0.19+ (alias baris `AS new` pada ON DUPLICATE KEY UPDATE).
-- ============================================================================

USE inventera_db;

SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';

-- ----------------------------------------------------------------------------
-- Kategori default — sama dengan _defaultCategories di form Flutter
-- (mobile/lib/features/inventory/presentation/item_form_page.dart).
-- ----------------------------------------------------------------------------
INSERT INTO categories (name) VALUES
  ('Perlengkapan'),
  ('Perangkat'),
  ('Aksesori'),
  ('Gudang'),
  ('Kemasan')
AS new
ON DUPLICATE KEY UPDATE name = new.name;

-- ----------------------------------------------------------------------------
-- User admin CONTOH.
--
-- !!! GANTI SEGERA SETELAH LOGIN PERTAMA / SEBELUM DIPAKAI SUNGGUHAN !!!
--   Email    : admin@inventera.local
--   Password : Inventera#2026   (sementara)
--
-- password_hash = bcrypt cost 12 dari password di atas (prefix $2b$, kompatibel
-- dengan paket Node `bcrypt` & `bcryptjs`). Untuk mengganti, buat hash baru
-- (mis. `await bcrypt.hash('passwordBaru', 12)`) lalu UPDATE kolom
-- password_hash — jangan pernah menyimpan password mentah.
-- ----------------------------------------------------------------------------
INSERT INTO users (name, email, password_hash, role, is_active) VALUES
  ('Administrator',
   'admin@inventera.local',
   '$2b$12$E5vgr8HFpwNF.O40w4F2zupF5kGAzrACHHA1X2zQiRrLGXzn92XSq',
   'admin',
   1)
AS new
ON DUPLICATE KEY UPDATE email = users.email; -- no-op: data yang ada dibiarkan
