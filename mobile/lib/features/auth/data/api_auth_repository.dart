import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/token_storage.dart';
import '../domain/auth_repository.dart';

/// Autentikasi lewat backend Inventera (`/auth/login`, `/auth/me`,
/// `/auth/refresh`, `/auth/logout`).
///
/// Token disimpan oleh [ApiClient]; repository ini hanya memegang profil
/// pengguna dan memberi tahu pendengar (router) saat sesi berubah, termasuk
/// saat [ApiClient] mengakhiri sesi karena refresh gagal.
class ApiAuthRepository extends ChangeNotifier implements SessionAuthRepository, AccountRepository {
  ApiAuthRepository({required this.client}) {
    client.onSessionExpired = _onSessionExpired;
  }

  /// Klien yang sama dipakai repository Api* lain (produk, penjualan) nanti.
  final ApiClient client;
  AuthUser? _user;

  /// Label peran untuk tampilan; server mengirim nilai mesin.
  static const Map<String, String> roleLabels = {'admin': 'Admin', 'staff': 'Staf Gudang'};

  @override
  bool get isDemo => false;

  @override
  AuthUser? get currentUser => _user;

  @override
  bool get isSignedIn => _user != null;

  @override
  Listenable get changes => this;

  @override
  Future<AuthUser> signIn({required String email, required String password, bool rememberMe = false}) async {
    final json = await client.post(
      '/auth/login',
      body: {'email': email.trim(), 'password': password, 'rememberMe': rememberMe},
      authenticated: false,
    );
    final session = _asMap(json);
    final access = session['accessToken'];
    final refresh = session['refreshToken'];
    if (access is! String || refresh is! String) throw const InvalidResponseException();

    final user = parseUser(session['user']);
    await client.saveTokens(AuthTokens(accessToken: access, refreshToken: refresh), persist: rememberMe);
    _setUser(user);
    return user;
  }

  @override
  Future<AuthUser?> restoreSession() async {
    if (await client.loadTokens() == null) return null;
    try {
      return await me();
    } on SessionExpiredException {
      return null; // token sudah dihapus oleh ApiClient
    } on NetworkException {
      return null; // token tetap disimpan; dicoba lagi saat aplikasi dibuka berikutnya
    } on ApiException {
      return null; // mis. 503 DB_UNAVAILABLE
    } on InvalidResponseException {
      return null;
    }
  }

  /// `GET /auth/me` — profil pengguna pemilik token.
  Future<AuthUser> me() async {
    final user = parseUser(_asMap(await client.get('/auth/me'))['user']);
    _setUser(user);
    return user;
  }

  /// `POST /auth/refresh` — memperbarui token (rotasi) dan profil.
  Future<AuthUser> refresh() async {
    final user = parseUser((await client.refreshSession())['user']);
    _setUser(user);
    return user;
  }

  /// Revoke refresh token di server (sebisanya), lalu hapus sesi lokal.
  /// Keluar tetap berhasil walau server tidak dapat dihubungi.
  @override
  Future<void> signOut() async {
    final tokens = await client.loadTokens();
    if (tokens != null) {
      try {
        await client.post('/auth/logout', body: {'refreshToken': tokens.refreshToken}, authenticated: false);
      } catch (_) {
        // Token akan kedaluwarsa sendiri di server.
      }
    }
    await client.clearTokens();
    _setUser(null);
  }

  // ---------------------------------------------------------------- Profil

  /// `PUT /auth/password`. Refresh token sesi ini dikirim agar server hanya
  /// me-logout sesi LAIN. Kata sandi lama salah → [WrongPasswordException]
  /// (token tetap; lihat [ApiClient]).
  @override
  Future<void> changePassword({required String currentPassword, required String newPassword}) async {
    final tokens = await client.loadTokens();
    await client.put(
      '/auth/password',
      body: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
        'refreshToken': ?tokens?.refreshToken,
      },
    );
  }

  /// `PUT /auth/me/photo` (multipart, field `photo`) → profil dengan photoUrl baru.
  @override
  Future<AuthUser> updatePhoto(Uint8List bytes) async {
    final isPng = bytes.length >= 4 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47;
    final json = await client.sendMultipart(
      'PUT',
      '/auth/me/photo',
      field: 'photo',
      bytes: bytes,
      filename: isPng ? 'photo.png' : 'photo.jpg',
    );
    return _applyUser(json);
  }

  /// `DELETE /auth/me/photo` → profil dengan photoUrl `null`.
  @override
  Future<AuthUser> removePhoto() async => _applyUser(await client.delete('/auth/me/photo'));

  AuthUser _applyUser(Object? json) {
    final user = parseUser(_asMap(json)['user']);
    _setUser(user);
    return user;
  }

  /// JSON AuthUser `{ id, name, email, role, photoUrl }` dari server.
  static AuthUser parseUser(Object? json) {
    final map = _asMap(json);
    final id = map['id'];
    final name = map['name'];
    final email = map['email'];
    if (id == null || name is! String || email is! String) throw const InvalidResponseException();
    final role = map['role'];
    return AuthUser(
      id: id.toString(),
      name: name,
      email: email,
      role: role is String ? (roleLabels[role] ?? role) : null,
      isAdmin: role == 'admin',
      photoUrl: map['photoUrl'] is String && (map['photoUrl'] as String).isNotEmpty ? map['photoUrl'] as String : null,
    );
  }

  static Map<String, dynamic> _asMap(Object? json) =>
      json is Map<String, dynamic> ? json : throw const InvalidResponseException();

  void _onSessionExpired() => _setUser(null);

  void _setUser(AuthUser? user) {
    if (identical(user, _user)) return;
    _user = user;
    notifyListeners();
  }
}
