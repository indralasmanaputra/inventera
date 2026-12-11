import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Pasangan token sesi dari `/auth/login` atau `/auth/refresh`.
class AuthTokens {
  const AuthTokens({required this.accessToken, required this.refreshToken});

  final String accessToken;
  final String refreshToken;
}

/// Penyimpanan token sesi. Hanya token yang disimpan — profil pengguna
/// selalu diambil ulang dari `/auth/me`.
abstract interface class TokenStorage {
  /// `null` bila belum ada sesi tersimpan (atau penyimpanan tidak tersedia).
  Future<AuthTokens?> read();

  Future<void> write(AuthTokens tokens);

  Future<void> clear();
}

/// Token di Keychain (iOS), Keystore (Android), atau penyimpanan terenkripsi
/// WebCrypto (web; butuh konteks aman: https atau localhost).
class SecureTokenStorage implements TokenStorage {
  const SecureTokenStorage([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  static const String _accessKey = 'inventera.accessToken';
  static const String _refreshKey = 'inventera.refreshToken';

  @override
  Future<AuthTokens?> read() async {
    try {
      final access = await _storage.read(key: _accessKey);
      final refresh = await _storage.read(key: _refreshKey);
      if (access == null || refresh == null || access.isEmpty || refresh.isEmpty) return null;
      return AuthTokens(accessToken: access, refreshToken: refresh);
    } catch (_) {
      // Penyimpanan rusak/tidak tersedia (mis. kunci berubah) → anggap belum masuk.
      return null;
    }
  }

  @override
  Future<void> write(AuthTokens tokens) async {
    await _storage.write(key: _accessKey, value: tokens.accessToken);
    await _storage.write(key: _refreshKey, value: tokens.refreshToken);
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: _accessKey);
      await _storage.delete(key: _refreshKey);
    } catch (_) {
      // Tidak ada yang bisa dihapus; sesi tetap dianggap berakhir.
    }
  }
}

/// Token hanya di memori — untuk pengujian.
class InMemoryTokenStorage implements TokenStorage {
  InMemoryTokenStorage([this.tokens]);

  AuthTokens? tokens;

  @override
  Future<AuthTokens?> read() async => tokens;

  @override
  Future<void> write(AuthTokens tokens) async => this.tokens = tokens;

  @override
  Future<void> clear() async => tokens = null;
}
