/// Galat dari backend Inventera dan pemetaannya ke exception Dart.
///
/// Backend selalu membalas galat sebagai
/// `{ status: "error", error: { code, message, details?, ...extra } }`.
/// Aplikasi mencocokkan `code` (kontrak stabil di `backend/src/constants/errorCodes.js`);
/// `message` sudah berbahasa Indonesia dan aman ditampilkan.
library;

import '../../features/auth/domain/auth_repository.dart';
import '../../features/category/domain/category.dart';
import '../../features/inventory/domain/inventory_item.dart';
import '../../features/sales/domain/sales_repository.dart';
import '../../features/user/domain/managed_user.dart';

/// Kode galat API yang dipakai langsung oleh aplikasi.
abstract final class ApiErrorCodes {
  static const String validation = 'VALIDATION_ERROR';
  static const String invalidCredentials = 'AUTH_INVALID_CREDENTIALS';
  static const String accountDisabled = 'AUTH_ACCOUNT_DISABLED';
  static const String tooManyAttempts = 'AUTH_TOO_MANY_ATTEMPTS';
  static const String tokenMissing = 'AUTH_TOKEN_MISSING';
  static const String tokenInvalid = 'AUTH_TOKEN_INVALID';
  static const String tokenExpired = 'AUTH_TOKEN_EXPIRED';
  static const String refreshTokenInvalid = 'AUTH_REFRESH_TOKEN_INVALID';

  /// 401 yang BUKAN sesi berakhir: kata sandi lama salah saat ganti kata sandi.
  static const String wrongPassword = 'AUTH_WRONG_PASSWORD';

  static const String productNotFound = 'PRODUCT_NOT_FOUND';
  static const String skuDuplicate = 'SKU_DUPLICATE';
  static const String barcodeDuplicate = 'BARCODE_DUPLICATE';
  static const String insufficientStock = 'INSUFFICIENT_STOCK';
  static const String stockConflict = 'STOCK_CONFLICT';
  static const String emptyCart = 'EMPTY_CART';
  static const String saleItemNotFound = 'SALE_ITEM_NOT_FOUND';
  static const String saleInsufficientStock = 'SALE_INSUFFICIENT_STOCK';
  static const String saleNotFound = 'SALE_NOT_FOUND';
  static const String categoryNotFound = 'CATEGORY_NOT_FOUND';
  static const String categoryDuplicate = 'CATEGORY_DUPLICATE';
  static const String categoryInUse = 'CATEGORY_IN_USE';
  static const String userNotFound = 'USER_NOT_FOUND';
  static const String emailDuplicate = 'EMAIL_DUPLICATE';
  static const String userSelfLockout = 'USER_SELF_LOCKOUT';
}

/// Galat yang dikirim server (respons non-2xx).
class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
    this.details = const [],
    this.data = const {},
  });

  final int statusCode;
  final String code;

  /// Pesan dari server, siap ditampilkan.
  final String message;

  /// Rincian validasi `[{ field, message }]` (422 VALIDATION_ERROR).
  final List<ApiFieldError> details;

  /// Objek `error` mentah, termasuk data pendukung (mis. `available`).
  final Map<String, dynamic> data;

  @override
  String toString() => message;
}

/// Satu rincian galat validasi.
class ApiFieldError {
  const ApiFieldError({required this.field, required this.message});
  final String field;
  final String message;
}

/// Sesi tidak dapat dipulihkan (refresh token tidak valid/kedaluwarsa, akun
/// nonaktif, atau token akses ditolak). Token lokal sudah dihapus; pengguna
/// perlu masuk kembali.
class SessionExpiredException extends ApiException {
  const SessionExpiredException({
    super.statusCode = 401,
    super.code = ApiErrorCodes.refreshTokenInvalid,
    super.message = 'Sesi berakhir. Silakan masuk kembali.',
  });
}

/// Server tidak dapat dihubungi (offline, salah alamat, CORS, atau timeout).
class NetworkException implements Exception {
  const NetworkException([this.message = 'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.']);
  final String message;
  @override
  String toString() => message;
}

/// Respons server tidak sesuai format yang diharapkan.
class InvalidResponseException implements Exception {
  const InvalidResponseException([this.message = 'Respons server tidak dikenali.']);
  final String message;
  @override
  String toString() => message;
}

/// Membangun exception dari respons galat server.
///
/// Kode yang punya padanan exception domain (lihat errorCodes.js) dipetakan
/// ke exception tersebut agar UI yang sudah ada menanganinya tanpa perubahan;
/// selainnya menjadi [ApiException].
Exception mapApiError(int statusCode, Object? body) {
  final error = body is Map<String, dynamic> && body['error'] is Map<String, dynamic>
      ? body['error'] as Map<String, dynamic>
      : const <String, dynamic>{};
  final code = error['code'] is String ? error['code'] as String : 'HTTP_$statusCode';
  final message = error['message'] is String
      ? error['message'] as String
      : 'Terjadi kesalahan pada server ($statusCode).';

  String str(String key) => error[key]?.toString() ?? '';
  int integer(String key) => error[key] is num ? (error[key] as num).toInt() : 0;

  switch (code) {
    case ApiErrorCodes.wrongPassword:
      return WrongPasswordException(message);
    case ApiErrorCodes.skuDuplicate:
      return DuplicateSkuException(str('sku'));
    case ApiErrorCodes.barcodeDuplicate:
      return DuplicateBarcodeException(str('barcode'));
    case ApiErrorCodes.productNotFound:
      return InventoryItemNotFoundException(str('id'));
    case ApiErrorCodes.insufficientStock:
      return InsufficientStockException(integer('available'));
    case ApiErrorCodes.stockConflict:
      return StockConflictException(integer('currentStock'));
    case ApiErrorCodes.emptyCart:
      return const EmptyCartException();
    case ApiErrorCodes.saleItemNotFound:
      // Server mengirim itemName null bila produknya tidak pernah ada.
      final name = str('itemName');
      return SaleItemNotFoundException(itemId: str('itemId'), itemName: name.isEmpty ? 'Barang' : name);
    case ApiErrorCodes.saleInsufficientStock:
      return SaleInsufficientStockException(
        itemId: str('itemId'),
        itemName: str('itemName'),
        requested: integer('requested'),
        available: integer('available'),
      );
    case ApiErrorCodes.categoryNotFound:
      return CategoryNotFoundException(str('id'));
    case ApiErrorCodes.categoryDuplicate:
      return DuplicateCategoryException(str('name'));
    case ApiErrorCodes.categoryInUse:
      return CategoryInUseException(
        message: error['message'] is String ? message : null,
        productCount: integer('productCount'),
        deletedProductCount: integer('deletedProductCount'),
      );
    case ApiErrorCodes.userNotFound:
      return UserNotFoundException(str('id'));
    case ApiErrorCodes.emailDuplicate:
      return DuplicateEmailException(str('email'));
    case ApiErrorCodes.userSelfLockout:
      return SelfLockoutException(message: error['message'] is String ? message : null, field: str('field'));
  }

  final rawDetails = error['details'];
  final details = rawDetails is List
      ? [
          for (final d in rawDetails)
            if (d is Map && d['message'] is String)
              ApiFieldError(field: d['field']?.toString() ?? '', message: d['message'] as String),
        ]
      : const <ApiFieldError>[];

  return ApiException(statusCode: statusCode, code: code, message: message, details: details, data: error);
}
