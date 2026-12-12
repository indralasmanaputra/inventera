-- ============================================================================
-- INVENTERA — Schema database MySQL
-- ============================================================================
-- Target      : MySQL 8.0.19+ (CHECK ditegakkan sejak 8.0.16; seed.sql memakai
--               alias baris `AS new` yang butuh 8.0.19).
-- Prasyarat   : database `inventera_db` SUDAH dibuat manual dengan
--               CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci.
-- Engine      : InnoDB, utf8mb4 / utf8mb4_unicode_ci di SEMUA tabel.
-- Waktu       : Semua TIMESTAMP disimpan & dibaca dalam UTC. Backend wajib
--               memakai koneksi UTC (mysql2: `timezone: 'Z'`); konversi ke
--               WIB (Asia/Jakarta, +07:00) dilakukan di backend/aplikasi.
--
-- !!! PERINGATAN !!!
-- File ini dapat dijalankan ulang, tetapi DROP TABLE di bawah MENGHAPUS SEMUA
-- DATA. Jangan jalankan di database yang sudah berisi data produksi.
--
-- Enum yang nilainya identik dengan enum Dart:
--   stock_movements.type  ↔ StockMovementType {created, inbound, outbound, removed}
-- ============================================================================

USE inventera_db;

SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET time_zone = '+00:00';

-- ----------------------------------------------------------------------------
-- Hapus tabel lama — urutan anak → induk agar foreign key dihormati.
-- ----------------------------------------------------------------------------
DROP TABLE IF EXISTS refresh_tokens;
DROP TABLE IF EXISTS sale_items;
DROP TABLE IF EXISTS stock_movements;
DROP TABLE IF EXISTS sales;
DROP TABLE IF EXISTS sale_number_counters;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS categories;
DROP TABLE IF EXISTS users;

-- ============================================================================
-- 1. users — akun pengguna (AuthUser).
--    Tidak di-soft delete: dinonaktifkan lewat is_active karena dirujuk sales.
--    Email disimpan lowercase oleh API; collation _ci membuat UNIQUE tidak
--    membedakan huruf besar/kecil.
-- ============================================================================
CREATE TABLE users (
  id             BIGINT UNSIGNED  NOT NULL AUTO_INCREMENT,
  name           VARCHAR(100)     NOT NULL,
  email          VARCHAR(254)     NOT NULL,
  password_hash  VARCHAR(255)     NOT NULL COMMENT 'bcrypt ($2b$, cost 12)',
  role           ENUM('admin','staff') NOT NULL DEFAULT 'staff',
  is_active      TINYINT(1)       NOT NULL DEFAULT 1,
  photo_path     VARCHAR(255)     NULL DEFAULT NULL COMMENT 'Path relatif file foto profil; BUKAN BLOB (migrasi 002)',
  last_login_at  TIMESTAMP(3)     NULL DEFAULT NULL,
  created_at     TIMESTAMP(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at     TIMESTAMP(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),

  PRIMARY KEY (id),
  UNIQUE KEY uq_users_email (email),

  CONSTRAINT chk_users_name      CHECK (CHAR_LENGTH(TRIM(name)) >= 1),
  CONSTRAINT chk_users_email     CHECK (email LIKE '%_@_%._%'),
  CONSTRAINT chk_users_is_active CHECK (is_active IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Akun pengguna aplikasi';

-- ============================================================================
-- 2. categories — tabel referensi kategori barang.
--    Menggantikan daftar kategori yang di-hardcode di form Flutter.
-- ============================================================================
CREATE TABLE categories (
  id          INT UNSIGNED  NOT NULL AUTO_INCREMENT,
  name        VARCHAR(50)   NOT NULL,
  created_at  TIMESTAMP(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at  TIMESTAMP(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),

  PRIMARY KEY (id),
  UNIQUE KEY uq_categories_name (name),

  CONSTRAINT chk_categories_name CHECK (CHAR_LENGTH(TRIM(name)) >= 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Kategori barang (referensi)';

-- ============================================================================
-- 3. products — barang inventaris (InventoryItem).
--    - selling_price  ↔ InventoryItem.unitPrice (harga jual).
--    - Soft delete lewat deleted_at; produk TIDAK PERNAH di-hard delete agar
--      stock_movements & sale_items tetap valid.
--    - sku_active / barcode_active: bernilai NULL untuk produk terhapus,
--      sehingga UNIQUE hanya berlaku di antara produk aktif dan SKU/barcode
--      produk terhapus boleh dipakai ulang (sama seperti perilaku Dart).
--    - REGEXP_LIKE(..., 'c') = pencocokan case-sensitive (collation tabel _ci).
-- ============================================================================
CREATE TABLE products (
  id              BIGINT UNSIGNED  NOT NULL AUTO_INCREMENT,
  category_id     INT UNSIGNED     NOT NULL,
  name            VARCHAR(80)      NOT NULL,
  sku             VARCHAR(32)      NOT NULL COMMENT 'Selalu UPPERCASE',
  barcode         VARCHAR(14)      NULL DEFAULT NULL COMMENT '8–14 digit; VARCHAR agar nol di depan tetap ada',
  unit            VARCHAR(20)      NOT NULL,
  stock           INT UNSIGNED     NOT NULL DEFAULT 0,
  min_stock       INT UNSIGNED     NOT NULL DEFAULT 0,
  purchase_price  BIGINT UNSIGNED  NOT NULL COMMENT 'Harga beli (Rupiah)',
  selling_price   BIGINT UNSIGNED  NOT NULL COMMENT 'Harga jual (Rupiah) = Dart unitPrice',
  description     VARCHAR(500)     NULL DEFAULT NULL,
  photo_path      VARCHAR(255)     NULL DEFAULT NULL COMMENT 'Path/URL relatif file foto; BUKAN BLOB',
  created_by      BIGINT UNSIGNED  NULL DEFAULT NULL,
  updated_by      BIGINT UNSIGNED  NULL DEFAULT NULL,
  created_at      TIMESTAMP(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at      TIMESTAMP(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  deleted_at      TIMESTAMP(3)     NULL DEFAULT NULL,

  sku_active      VARCHAR(32)  GENERATED ALWAYS AS (IF(deleted_at IS NULL, sku, NULL)) STORED,
  barcode_active  VARCHAR(14)  GENERATED ALWAYS AS (IF(deleted_at IS NULL, barcode, NULL)) STORED,

  PRIMARY KEY (id),
  UNIQUE KEY uq_products_sku_active (sku_active),
  UNIQUE KEY uq_products_barcode_active (barcode_active),
  -- Diawali category_id agar sekaligus melayani foreign key.
  KEY idx_products_category_active (category_id, deleted_at),
  KEY idx_products_active_name (deleted_at, name),
  KEY idx_products_created_by (created_by),
  KEY idx_products_updated_by (updated_by),

  CONSTRAINT fk_products_category
    FOREIGN KEY (category_id) REFERENCES categories (id)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_products_created_by
    FOREIGN KEY (created_by) REFERENCES users (id)
    ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT fk_products_updated_by
    FOREIGN KEY (updated_by) REFERENCES users (id)
    ON DELETE SET NULL ON UPDATE CASCADE,

  CONSTRAINT chk_products_name           CHECK (CHAR_LENGTH(TRIM(name)) BETWEEN 3 AND 80),
  CONSTRAINT chk_products_sku            CHECK (REGEXP_LIKE(sku, '^[A-Z0-9-]{3,32}$', 'c')),
  CONSTRAINT chk_products_barcode        CHECK (barcode IS NULL OR REGEXP_LIKE(barcode, '^[0-9]{8,14}$', 'c')),
  CONSTRAINT chk_products_unit           CHECK (CHAR_LENGTH(TRIM(unit)) >= 1),
  CONSTRAINT chk_products_stock          CHECK (stock <= 999999),
  CONSTRAINT chk_products_min_stock      CHECK (min_stock <= 999999),
  CONSTRAINT chk_products_purchase_price CHECK (purchase_price <= 999999999999),
  CONSTRAINT chk_products_selling_price  CHECK (selling_price <= 999999999999)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Barang inventaris (soft delete)';

-- ============================================================================
-- 4. sales — transaksi penjualan (Sale). Immutable: tanpa updated/deleted_at.
--    - number        : TRX-YYYYMMDD-NNNN (urutan reset per business_date).
--    - business_date : tanggal WIB transaksi; dasar penomoran & pengelompokan.
--    - total         : snapshot Σ sale_items.subtotal, diisi API dalam
--                      transaksi checkout yang sama.
--    - idempotency_key: mencegah checkout ganda saat request diulang.
--    Dibuat sebelum stock_movements karena dirujuk olehnya.
-- ============================================================================
CREATE TABLE sales (
  id               BIGINT UNSIGNED  NOT NULL AUTO_INCREMENT,
  number           VARCHAR(20)      NOT NULL,
  business_date    DATE             NOT NULL COMMENT 'Tanggal transaksi dalam WIB',
  user_id          BIGINT UNSIGNED  NOT NULL COMMENT 'Kasir',
  total            BIGINT UNSIGNED  NOT NULL,
  total_quantity   INT UNSIGNED     NOT NULL,
  note             VARCHAR(255)     NULL DEFAULT NULL,
  idempotency_key  CHAR(36)         NULL DEFAULT NULL,
  sold_at          TIMESTAMP(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  created_at       TIMESTAMP(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

  PRIMARY KEY (id),
  UNIQUE KEY uq_sales_number (number),
  UNIQUE KEY uq_sales_idempotency_key (idempotency_key),
  KEY idx_sales_sold_at (sold_at, id),
  KEY idx_sales_user (user_id),

  CONSTRAINT fk_sales_user
    FOREIGN KEY (user_id) REFERENCES users (id)
    ON DELETE RESTRICT ON UPDATE CASCADE,

  CONSTRAINT chk_sales_number         CHECK (REGEXP_LIKE(number, '^TRX-[0-9]{8}-[0-9]{4,}$', 'c')),
  CONSTRAINT chk_sales_total_quantity CHECK (total_quantity >= 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Transaksi penjualan (immutable)';

-- ============================================================================
-- 5. stock_movements — riwayat pergerakan stok (StockMovement). Append-only.
--    - type identik dengan enum Dart StockMovementType.
--    - quantity boleh 0 hanya untuk `created` (stok awal 0) dan `removed`
--      (barang stok 0 dihapus) — perilaku aktual repository Dart.
--    - product_name & unit adalah SNAPSHOT saat pergerakan terjadi.
--    - sale_id terisi untuk pergerakan `outbound` hasil checkout.
--    - Invariant (dijaga API dalam transaksi yang sama):
--      products.stock = Σ(created,inbound) − Σ(outbound,removed).
-- ============================================================================
CREATE TABLE stock_movements (
  id            BIGINT UNSIGNED  NOT NULL AUTO_INCREMENT,
  product_id    BIGINT UNSIGNED  NOT NULL,
  sale_id       BIGINT UNSIGNED  NULL DEFAULT NULL,
  user_id       BIGINT UNSIGNED  NULL DEFAULT NULL,
  type          ENUM('created','inbound','outbound','removed') NOT NULL,
  quantity      INT UNSIGNED     NOT NULL,
  stock_after   INT UNSIGNED     NOT NULL COMMENT 'Stok barang setelah pergerakan',
  product_name  VARCHAR(80)      NOT NULL COMMENT 'Snapshot nama barang',
  unit          VARCHAR(20)      NOT NULL COMMENT 'Snapshot satuan',
  note          VARCHAR(255)     NULL DEFAULT NULL,
  occurred_at   TIMESTAMP(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

  PRIMARY KEY (id),
  -- Diawali product_id agar sekaligus melayani foreign key.
  KEY idx_stock_movements_product_time (product_id, occurred_at, id),
  KEY idx_stock_movements_time (occurred_at, id),
  KEY idx_stock_movements_sale (sale_id),
  KEY idx_stock_movements_user (user_id),

  CONSTRAINT fk_stock_movements_product
    FOREIGN KEY (product_id) REFERENCES products (id)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_stock_movements_sale
    FOREIGN KEY (sale_id) REFERENCES sales (id)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_stock_movements_user
    FOREIGN KEY (user_id) REFERENCES users (id)
    ON DELETE SET NULL ON UPDATE CASCADE,

  CONSTRAINT chk_stock_movements_quantity      CHECK (quantity > 0 OR type IN ('created','removed')),
  CONSTRAINT chk_stock_movements_quantity_max  CHECK (quantity <= 999999),
  CONSTRAINT chk_stock_movements_stock_after   CHECK (stock_after <= 999999)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Riwayat pergerakan stok (append-only)';

-- ============================================================================
-- 6. sale_items — baris transaksi (SaleLine). Seluruh data barang SNAPSHOT,
--    sehingga riwayat tetap utuh walau produk diubah atau dihapus.
--    - purchase_price: snapshot harga beli (HPP) untuk laporan laba.
--    - subtotal      : kolom generated = unit_price × quantity.
--    - UNIQUE (sale_id, product_id): satu baris per barang (Cart menggabung).
-- ============================================================================
CREATE TABLE sale_items (
  id              BIGINT UNSIGNED  NOT NULL AUTO_INCREMENT,
  sale_id         BIGINT UNSIGNED  NOT NULL,
  product_id      BIGINT UNSIGNED  NOT NULL,
  product_name    VARCHAR(80)      NOT NULL COMMENT 'Snapshot',
  sku             VARCHAR(32)      NOT NULL COMMENT 'Snapshot',
  unit            VARCHAR(20)      NOT NULL COMMENT 'Snapshot',
  unit_price      BIGINT UNSIGNED  NOT NULL COMMENT 'Snapshot harga jual',
  purchase_price  BIGINT UNSIGNED  NOT NULL COMMENT 'Snapshot harga beli (HPP)',
  quantity        INT UNSIGNED     NOT NULL,
  subtotal        BIGINT UNSIGNED  GENERATED ALWAYS AS (unit_price * quantity) STORED,

  PRIMARY KEY (id),
  -- Diawali sale_id agar sekaligus melayani foreign key.
  UNIQUE KEY uq_sale_items_sale_product (sale_id, product_id),
  KEY idx_sale_items_product (product_id),

  CONSTRAINT fk_sale_items_sale
    FOREIGN KEY (sale_id) REFERENCES sales (id)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_sale_items_product
    FOREIGN KEY (product_id) REFERENCES products (id)
    ON DELETE RESTRICT ON UPDATE CASCADE,

  CONSTRAINT chk_sale_items_quantity       CHECK (quantity BETWEEN 1 AND 999999),
  CONSTRAINT chk_sale_items_unit_price     CHECK (unit_price <= 999999999999),
  CONSTRAINT chk_sale_items_purchase_price CHECK (purchase_price <= 999999999999)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Baris transaksi penjualan (snapshot)';

-- ============================================================================
-- 7. sale_number_counters — urutan nomor transaksi per tanggal WIB.
--    Dipakai di DALAM transaksi checkout:
--      INSERT INTO sale_number_counters (business_date, last_seq) VALUES (?, 1)
--        ON DUPLICATE KEY UPDATE last_seq = last_seq + 1;
--      SELECT last_seq FROM sale_number_counters WHERE business_date = ?;
--    Baris terkunci sampai COMMIT; ROLLBACK ikut mengembalikan counter,
--    sehingga tidak ada nomor yang terlewat.
-- ============================================================================
CREATE TABLE sale_number_counters (
  business_date  DATE          NOT NULL,
  last_seq       INT UNSIGNED  NOT NULL,

  PRIMARY KEY (business_date),

  CONSTRAINT chk_sale_number_counters_seq CHECK (last_seq >= 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Counter nomor transaksi harian';

-- ============================================================================
-- 8. refresh_tokens — sesi login ("Ingat saya" & logout).
--    Token mentah TIDAK disimpan; hanya SHA-256 hex (64 karakter).
--    Dirotasi setiap dipakai; logout mengisi revoked_at.
-- ============================================================================
CREATE TABLE refresh_tokens (
  id          BIGINT UNSIGNED  NOT NULL AUTO_INCREMENT,
  user_id     BIGINT UNSIGNED  NOT NULL,
  token_hash  CHAR(64)         NOT NULL COMMENT 'SHA-256 hex dari refresh token',
  expires_at  TIMESTAMP(3)     NOT NULL,
  revoked_at  TIMESTAMP(3)     NULL DEFAULT NULL,
  created_at  TIMESTAMP(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

  PRIMARY KEY (id),
  UNIQUE KEY uq_refresh_tokens_token_hash (token_hash),
  KEY idx_refresh_tokens_user (user_id),

  CONSTRAINT fk_refresh_tokens_user
    FOREIGN KEY (user_id) REFERENCES users (id)
    ON DELETE CASCADE ON UPDATE CASCADE,

  CONSTRAINT chk_refresh_tokens_hash CHECK (REGEXP_LIKE(token_hash, '^[0-9a-f]{64}$', 'c'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Refresh token (hash) untuk sesi login';
