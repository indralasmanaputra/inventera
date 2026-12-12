-- ============================================================================
-- INVENTERA — Migrasi 002: foto profil pengguna
-- ============================================================================
-- Menambah kolom users.photo_path (path relatif file foto, mis.
-- "users/<uuid>.jpg"; BUKAN BLOB). Dibutuhkan oleh:
--   PUT/DELETE /api/v1/auth/me/photo dan field `photoUrl` pada user.
--
-- Jalankan SEKALI secara manual pada database yang sudah ada, mis.:
--   mysql -u <user> -p inventera_db < backend/database/migrations/002_add_user_photo.sql
-- Instalasi baru tidak perlu file ini: schema.sql sudah memuat kolomnya.
--
-- Tidak menghapus/mengubah data. Bila kolom sudah ada, MySQL membalas
-- "Duplicate column name 'photo_path'" dan tidak ada yang berubah.
-- ============================================================================

USE inventera_db;

ALTER TABLE users
  ADD COLUMN photo_path VARCHAR(255) NULL DEFAULT NULL
    COMMENT 'Path relatif file foto profil; BUKAN BLOB'
    AFTER is_active;
