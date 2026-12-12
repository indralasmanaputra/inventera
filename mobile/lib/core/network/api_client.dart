import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'api_exception.dart';
import 'token_storage.dart';

/// Klien HTTP terpusat untuk backend Inventera.
///
/// - Alamat dasar dari [ApiConfig.baseUrl] (`--dart-define=API_BASE_URL`).
/// - Permintaan `authenticated` (bawaan) otomatis membawa
///   `Authorization: Bearer <accessToken>`.
/// - 401 `AUTH_TOKEN_EXPIRED` → `/auth/refresh` SEKALI (dibagi bila beberapa
///   permintaan kedaluwarsa bersamaan), lalu permintaan diulang.
/// - Refresh gagal atau 401 lain → token dihapus, [onSessionExpired]
///   dipanggil, dan [SessionExpiredException] dilempar. Pengecualian:
///   401 `AUTH_WRONG_PASSWORD` (kata sandi lama salah) bukan sesi berakhir —
///   token tetap, dilempar sebagai `WrongPasswordException`.
/// - Galat server dipetakan oleh [mapApiError]; galat jaringan menjadi
///   [NetworkException].
class ApiClient {
  ApiClient({
    required TokenStorage tokenStorage,
    String baseUrl = ApiConfig.baseUrl,
    http.Client? httpClient,
    this.timeout = ApiConfig.timeout,
  }) : _storage = tokenStorage,
       _baseUrl = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl,
       _http = httpClient ?? http.Client();

  final TokenStorage _storage;
  final String _baseUrl;
  final http.Client _http;

  /// Batas waktu satu permintaan.
  final Duration timeout;

  /// Dipanggil setelah sesi berakhir paksa (token sudah dihapus).
  VoidCallback? onSessionExpired;

  AuthTokens? _tokens;
  bool _loaded = false;

  /// `false` → token hanya di memori (login tanpa "Ingat saya").
  bool _persist = true;

  Future<AuthTokens>? _refreshing;

  static const String refreshPath = '/auth/refresh';

  // ---------------------------------------------------------------- Token

  /// Token sesi saat ini; dibaca dari penyimpanan pada panggilan pertama.
  Future<AuthTokens?> loadTokens() async {
    if (!_loaded) {
      _tokens = await _storage.read();
      _loaded = true;
    }
    return _tokens;
  }

  /// Menyimpan token baru. Bila [persist] `false`, token hanya hidup selama
  /// aplikasi terbuka dan sisa token lama di penyimpanan dihapus.
  Future<void> saveTokens(AuthTokens tokens, {bool persist = true}) async {
    _tokens = tokens;
    _loaded = true;
    _persist = persist;
    if (persist) {
      await _storage.write(tokens);
    } else {
      await _storage.clear();
    }
  }

  Future<void> clearTokens() async {
    _tokens = null;
    _loaded = true;
    await _storage.clear();
  }

  // ------------------------------------------------------------- Permintaan

  /// [query]: parameter URL; nilai kosong tidak dikirim.
  Future<dynamic> get(String path, {Map<String, String>? query, bool authenticated = true}) =>
      send('GET', path, query: query, authenticated: authenticated);

  Future<dynamic> post(String path, {Object? body, bool authenticated = true}) =>
      send('POST', path, body: body, authenticated: authenticated);

  Future<dynamic> put(String path, {Object? body, bool authenticated = true}) =>
      send('PUT', path, body: body, authenticated: authenticated);

  Future<dynamic> patch(String path, {Object? body, bool authenticated = true}) =>
      send('PATCH', path, body: body, authenticated: authenticated);

  Future<dynamic> delete(String path, {Object? body, bool authenticated = true}) =>
      send('DELETE', path, body: body, authenticated: authenticated);

  /// Mengirim permintaan JSON dan mengembalikan body yang sudah di-decode
  /// (`null` untuk 204/body kosong).
  Future<dynamic> send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    bool authenticated = true,
    Map<String, String> headers = const {},
  }) {
    final uri = _uri(path, query);
    return _execute((accessToken) {
      final request = http.Request(method, uri)
        ..headers.addAll(_headers(accessToken, json: body != null, extra: headers));
      if (body != null) request.body = jsonEncode(body);
      return request;
    }, authenticated: authenticated);
  }

  /// Mengunggah satu file sebagai `multipart/form-data` pada [field]
  /// (mis. `PUT /products/:id/photo`, field `photo`). Jenis file diperiksa
  /// server dari isinya, jadi [filename] cukup sebagai petunjuk.
  Future<dynamic> sendMultipart(
    String method,
    String path, {
    required String field,
    required Uint8List bytes,
    required String filename,
    bool authenticated = true,
  }) {
    final uri = _uri(path, null);
    // Permintaan dibuat ulang setiap percobaan (stream multipart hanya bisa dikirim sekali).
    return _execute(
      (accessToken) => http.MultipartRequest(method, uri)
        ..headers.addAll(_headers(accessToken, json: false))
        ..files.add(http.MultipartFile.fromBytes(field, bytes, filename: filename)),
      authenticated: authenticated,
    );
  }

  Future<dynamic> _execute(http.BaseRequest Function(String? accessToken) build, {required bool authenticated}) async {
    if (!authenticated) return _decode(await _raw(build(null)));

    final tokens = await loadTokens();
    if (tokens == null) throw await _expire(const SessionExpiredException());

    var response = await _raw(build(tokens.accessToken));
    if (response.statusCode == 401 && _errorCode(response) == ApiErrorCodes.tokenExpired) {
      final fresh = await _refreshFor(tokens);
      response = await _raw(build(fresh.accessToken));
    }
    if (response.statusCode == 401) {
      final error = mapApiError(401, _tryJson(response));
      if (_errorCode(response) == ApiErrorCodes.wrongPassword) throw error;
      final message = error is ApiException ? error.message : const SessionExpiredException().message;
      final code = error is ApiException ? error.code : ApiErrorCodes.tokenInvalid;
      throw await _expire(SessionExpiredException(code: code, message: message));
    }
    return _decode(response);
  }

  /// Memanggil `/auth/refresh` dan mengembalikan sesi baru
  /// `{ accessToken, refreshToken, expiresIn, user }`.
  Future<Map<String, dynamic>> refreshSession() async {
    final tokens = await loadTokens();
    if (tokens == null) throw await _expire(const SessionExpiredException());
    return _doRefresh(tokens.refreshToken);
  }

  /// Menutup koneksi HTTP. Panggil saat aplikasi dibuang.
  void close() => _http.close();

  // ---------------------------------------------------------------- Internal

  /// Token baru untuk mengulang permintaan yang memakai [used].
  Future<AuthTokens> _refreshFor(AuthTokens used) async {
    // Permintaan lain sudah memperbarui token sejak permintaan ini dikirim.
    final current = _tokens;
    if (current != null && current.accessToken != used.accessToken) return current;

    return _refreshing ??= () async {
      try {
        await _doRefresh(used.refreshToken);
        return _tokens!;
      } finally {
        _refreshing = null;
      }
    }();
  }

  Future<Map<String, dynamic>> _doRefresh(String refreshToken) async {
    final request = http.Request('POST', _uri(refreshPath, null))
      ..headers.addAll(_headers(null, json: true))
      ..body = jsonEncode({'refreshToken': refreshToken});
    final response = await _raw(request);
    if (response.statusCode >= 400 && response.statusCode < 500) {
      final error = mapApiError(response.statusCode, _tryJson(response));
      throw await _expire(
        SessionExpiredException(
          code: error is ApiException ? error.code : ApiErrorCodes.refreshTokenInvalid,
          message: error is ApiException ? error.message : const SessionExpiredException().message,
        ),
      );
    }
    final json = _decode(response);
    final session = json is Map<String, dynamic> ? json : null;
    final access = session?['accessToken'];
    final refresh = session?['refreshToken'];
    if (access is! String || refresh is! String) throw const InvalidResponseException();
    await saveTokens(
      AuthTokens(accessToken: access, refreshToken: refresh),
      persist: _persist,
    );
    return session!;
  }

  Future<SessionExpiredException> _expire(SessionExpiredException error) async {
    await clearTokens();
    onSessionExpired?.call();
    return error;
  }

  Uri _uri(String path, Map<String, String>? query) {
    final uri = Uri.parse('$_baseUrl$path');
    final params = {
      for (final MapEntry(:key, :value) in (query ?? const <String, String>{}).entries)
        if (value.isNotEmpty) key: value,
    };
    return params.isEmpty ? uri : uri.replace(queryParameters: params);
  }

  static Map<String, String> _headers(
    String? accessToken, {
    required bool json,
    Map<String, String> extra = const {},
  }) => {
    'Accept': 'application/json',
    if (json) 'Content-Type': 'application/json; charset=utf-8',
    if (accessToken != null) 'Authorization': 'Bearer $accessToken',
    ...extra,
  };

  Future<http.Response> _raw(http.BaseRequest request) async {
    try {
      final streamed = await _http.send(request).timeout(timeout);
      return await http.Response.fromStream(streamed).timeout(timeout);
    } on TimeoutException {
      throw const NetworkException('Server tidak merespons. Coba lagi.');
    } on http.ClientException {
      throw const NetworkException();
    }
  }

  dynamic _decode(http.Response response) {
    final ok = response.statusCode >= 200 && response.statusCode < 300;
    if (!ok) throw mapApiError(response.statusCode, _tryJson(response));
    if (response.statusCode == 204 || response.bodyBytes.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const InvalidResponseException();
    }
  }

  static Object? _tryJson(http.Response response) {
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  static String? _errorCode(http.Response response) {
    final json = _tryJson(response);
    if (json is Map && json['error'] is Map) {
      final code = (json['error'] as Map)['code'];
      return code is String ? code : null;
    }
    return null;
  }
}
