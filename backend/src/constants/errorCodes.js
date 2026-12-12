'use strict';

/**
 * Kode galat API — dikirim di `error.code` pada setiap respons galat:
 *   { status: "error", error: { code, message, details? } }
 *
 * Nilainya stabil dan menjadi kontrak dengan Flutter: aplikasi mencocokkan
 * `code` (bukan `message`, yang hanya untuk ditampilkan/log).
 */
const ErrorCodes = Object.freeze({
  // Umum
  VALIDATION_ERROR: 'VALIDATION_ERROR', // 422 — details: [{ field, message }]
  INVALID_JSON: 'INVALID_JSON', // 400
  PAYLOAD_TOO_LARGE: 'PAYLOAD_TOO_LARGE', // 413
  NOT_FOUND: 'NOT_FOUND', // 404 — endpoint tidak ada
  FORBIDDEN: 'FORBIDDEN', // 403 — role tidak diizinkan
  INTERNAL_ERROR: 'INTERNAL_ERROR', // 500
  DB_UNAVAILABLE: 'DB_UNAVAILABLE', // 503 — database tidak dapat dihubungi

  // Autentikasi
  AUTH_INVALID_CREDENTIALS: 'AUTH_INVALID_CREDENTIALS', // 401 — email/kata sandi salah
  AUTH_ACCOUNT_DISABLED: 'AUTH_ACCOUNT_DISABLED', // 401 — users.is_active = 0
  AUTH_TOO_MANY_ATTEMPTS: 'AUTH_TOO_MANY_ATTEMPTS', // 429 — rate limit login
  AUTH_TOKEN_MISSING: 'AUTH_TOKEN_MISSING', // 401 — tanpa header Authorization: Bearer
  AUTH_TOKEN_INVALID: 'AUTH_TOKEN_INVALID', // 401 — access token rusak/tanda tangan salah/user hilang
  AUTH_TOKEN_EXPIRED: 'AUTH_TOKEN_EXPIRED', // 401 — access token kedaluwarsa → panggil /auth/refresh
  AUTH_REFRESH_TOKEN_INVALID: 'AUTH_REFRESH_TOKEN_INVALID', // 401 — refresh token tidak ada/kedaluwarsa/di-revoke → login ulang
  // 401 — (WrongPasswordException) kata sandi lama salah saat ganti kata sandi.
  // BUKAN sesi berakhir: klien tidak boleh menghapus token karena kode ini.
  AUTH_WRONG_PASSWORD: 'AUTH_WRONG_PASSWORD',

  // Produk & stok (padanan exception Dart di kurung)
  PRODUCT_NOT_FOUND: 'PRODUCT_NOT_FOUND', // 404 — (InventoryItemNotFoundException) error.id
  SKU_DUPLICATE: 'SKU_DUPLICATE', // 409 — (DuplicateSkuException) error.sku
  BARCODE_DUPLICATE: 'BARCODE_DUPLICATE', // 409 — error.barcode
  INSUFFICIENT_STOCK: 'INSUFFICIENT_STOCK', // 409 — (InsufficientStockException) error.available
  STOCK_CONFLICT: 'STOCK_CONFLICT', // 409 — expectedStock ≠ stok sekarang; error.currentStock

  // Kategori (padanan exception Dart di kurung) — tulis khusus admin
  CATEGORY_NOT_FOUND: 'CATEGORY_NOT_FOUND', // 404 — (CategoryNotFoundException) error.id
  CATEGORY_DUPLICATE: 'CATEGORY_DUPLICATE', // 409 — (DuplicateCategoryException) error.name; nama sama tanpa beda huruf besar/kecil
  CATEGORY_IN_USE: 'CATEGORY_IN_USE', // 409 — (CategoryInUseException) error.productCount (aktif), error.deletedProductCount

  // Pengguna (padanan exception Dart di kurung) — kelola pengguna khusus admin
  USER_NOT_FOUND: 'USER_NOT_FOUND', // 404 — (UserNotFoundException) error.id
  EMAIL_DUPLICATE: 'EMAIL_DUPLICATE', // 409 — (DuplicateEmailException) error.email; tanpa membedakan huruf besar/kecil
  // 409 — (SelfLockoutException) admin menonaktifkan/menurunkan role akunnya sendiri; error.field = 'isActive' | 'role'
  USER_SELF_LOCKOUT: 'USER_SELF_LOCKOUT',

  // Penjualan (padanan exception Dart di kurung)
  EMPTY_CART: 'EMPTY_CART', // 422 — (EmptyCartException)
  SALE_ITEM_NOT_FOUND: 'SALE_ITEM_NOT_FOUND', // 409 — (SaleItemNotFoundException) error.itemId, error.itemName
  SALE_INSUFFICIENT_STOCK: 'SALE_INSUFFICIENT_STOCK', // 409 — (SaleInsufficientStockException) error.itemId, itemName, requested, available
  SALE_NOT_FOUND: 'SALE_NOT_FOUND', // 404 — error.id
  SALE_TOTAL_TOO_LARGE: 'SALE_TOTAL_TOO_LARGE', // 422 — total melampaui batas angka aman
  IDEMPOTENCY_KEY_CONFLICT: 'IDEMPOTENCY_KEY_CONFLICT', // 409 — Idempotency-Key dipakai ulang untuk isi keranjang berbeda

  // Foto produk
  PHOTO_REQUIRED: 'PHOTO_REQUIRED', // 422 — tidak ada file pada field "photo" (multipart/form-data)
  PHOTO_TOO_LARGE: 'PHOTO_TOO_LARGE', // 413 — lebih dari 5 MB
  PHOTO_UNSUPPORTED_FORMAT: 'PHOTO_UNSUPPORTED_FORMAT', // 415 — bukan PNG/JPEG (dicek dari isi file)
  INVALID_MULTIPART: 'INVALID_MULTIPART', // 400 — form multipart rusak/tidak sesuai
});

module.exports = ErrorCodes;
