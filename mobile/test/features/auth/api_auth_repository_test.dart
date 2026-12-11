import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/core/network/token_storage.dart';
import 'package:mobile/features/auth/data/api_auth_repository.dart';
import 'package:mobile/features/auth/domain/auth_repository.dart';

http.Response _json(int status, Object body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

const _user = {'id': 7, 'name': 'Budi Santoso', 'email': 'budi@inventera.id', 'role': 'staff'};

Map<String, Object?> _session(String access, String refresh) => {
  'accessToken': access,
  'refreshToken': refresh,
  'expiresIn': 900,
  'user': _user,
};

void main() {
  late InMemoryTokenStorage storage;
  late List<http.Request> requests;

  ApiAuthRepository repo(Future<http.Response> Function(http.Request) handler) => ApiAuthRepository(
    client: ApiClient(
      tokenStorage: storage,
      baseUrl: 'http://api.test/api/v1',
      httpClient: MockClient((request) {
        requests.add(request);
        return handler(request);
      }),
    ),
  );

  setUp(() {
    storage = InMemoryTokenStorage();
    requests = [];
  });

  test('bukan mode demo dan belum masuk saat dibuat', () {
    final auth = repo((_) async => _json(200, {}));
    expect(auth, isA<SessionAuthRepository>());
    expect(auth.isDemo, isFalse);
    expect(auth.isSignedIn, isFalse);
    expect(auth.currentUser, isNull);
  });

  test('signIn mengirim kredensial, menyimpan token, mengisi pengguna, dan memberi sinyal', () async {
    final auth = repo((_) async => _json(200, _session('a1', 'r1')));
    var notified = 0;
    auth.changes.addListener(() => notified++);

    final user = await auth.signIn(email: ' budi@inventera.id ', password: 'rahasia123', rememberMe: true);

    final request = requests.single;
    expect(request.url.path, '/api/v1/auth/login');
    expect(request.headers.containsKey('Authorization'), isFalse);
    expect(jsonDecode(request.body), {'email': 'budi@inventera.id', 'password': 'rahasia123', 'rememberMe': true});
    expect(storage.tokens?.accessToken, 'a1');
    expect(user.id, '7');
    expect(user.name, 'Budi Santoso');
    expect(user.role, 'Staf Gudang');
    expect(auth.isSignedIn, isTrue);
    expect(notified, 1);
  });

  test('signIn tanpa "Ingat saya" tidak menyimpan token ke penyimpanan', () async {
    final auth = repo((_) async => _json(200, _session('a1', 'r1')));

    await auth.signIn(email: 'budi@inventera.id', password: 'rahasia123');

    expect(storage.tokens, isNull);
    expect(auth.isSignedIn, isTrue);
  });

  test('signIn gagal melempar galat server dan tetap belum masuk', () async {
    final auth = repo(
      (_) async => _json(401, {
        'status': 'error',
        'error': {'code': 'AUTH_INVALID_CREDENTIALS', 'message': 'Email atau kata sandi salah.'},
      }),
    );

    await expectLater(
      auth.signIn(email: 'budi@inventera.id', password: 'salah12345'),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Email atau kata sandi salah.')),
    );
    expect(auth.isSignedIn, isFalse);
    expect(storage.tokens, isNull);
  });

  group('restoreSession', () {
    test('tanpa token → null tanpa permintaan', () async {
      final auth = repo((_) async => _json(200, {'user': _user}));
      expect(await auth.restoreSession(), isNull);
      expect(requests, isEmpty);
    });

    test('token tersimpan → /auth/me mengisi pengguna', () async {
      storage.tokens = const AuthTokens(accessToken: 'a1', refreshToken: 'r1');
      final auth = repo((_) async => _json(200, {'user': _user}));

      final user = await auth.restoreSession();

      expect(requests.single.url.path, '/api/v1/auth/me');
      expect(requests.single.headers['Authorization'], 'Bearer a1');
      expect(user?.email, 'budi@inventera.id');
      expect(auth.isSignedIn, isTrue);
    });

    test('refresh token ditolak → null dan token dihapus', () async {
      storage.tokens = const AuthTokens(accessToken: 'a1', refreshToken: 'r1');
      final auth = repo(
        (request) async => request.url.path.endsWith('/auth/refresh')
            ? _json(401, {
                'status': 'error',
                'error': {'code': 'AUTH_REFRESH_TOKEN_INVALID', 'message': 'Sesi berakhir.'},
              })
            : _json(401, {
                'status': 'error',
                'error': {'code': 'AUTH_TOKEN_EXPIRED', 'message': 'Token akses kedaluwarsa.'},
              }),
      );

      expect(await auth.restoreSession(), isNull);
      expect(storage.tokens, isNull);
      expect(auth.isSignedIn, isFalse);
    });

    test('server tidak terjangkau → null tetapi token tetap disimpan', () async {
      storage.tokens = const AuthTokens(accessToken: 'a1', refreshToken: 'r1');
      final auth = repo((_) async => throw http.ClientException('offline'));

      expect(await auth.restoreSession(), isNull);
      expect(storage.tokens, isNotNull);
    });
  });

  test('refresh memperbarui token dan pengguna', () async {
    storage.tokens = const AuthTokens(accessToken: 'a1', refreshToken: 'r1');
    final auth = repo((_) async => _json(200, _session('a2', 'r2')));

    final user = await auth.refresh();

    expect(requests.single.url.path, '/api/v1/auth/refresh');
    expect(jsonDecode(requests.single.body), {'refreshToken': 'r1'});
    expect(storage.tokens?.refreshToken, 'r2');
    expect(user.name, 'Budi Santoso');
  });

  test('sesi berakhir paksa di klien mengosongkan pengguna dan memberi sinyal', () async {
    final auth = repo(
      (request) async => request.url.path.endsWith('/auth/login')
          ? _json(200, _session('a1', 'r1'))
          : _json(401, {
              'status': 'error',
              'error': {'code': 'AUTH_TOKEN_INVALID', 'message': 'Token akses tidak valid.'},
            }),
    );
    await auth.signIn(email: 'budi@inventera.id', password: 'rahasia123', rememberMe: true);
    var notified = 0;
    auth.changes.addListener(() => notified++);

    await expectLater(auth.me(), throwsA(isA<SessionExpiredException>()));

    expect(auth.isSignedIn, isFalse);
    expect(notified, 1);
  });

  group('signOut', () {
    test('me-revoke refresh token lalu menghapus sesi', () async {
      final auth = repo(
        (request) async =>
            request.url.path.endsWith('/auth/login') ? _json(200, _session('a1', 'r1')) : http.Response('', 204),
      );
      await auth.signIn(email: 'budi@inventera.id', password: 'rahasia123', rememberMe: true);

      await auth.signOut();

      expect(requests.last.url.path, '/api/v1/auth/logout');
      expect(jsonDecode(requests.last.body), {'refreshToken': 'r1'});
      expect(storage.tokens, isNull);
      expect(auth.currentUser, isNull);
    });

    test('tetap berhasil walau server tidak terjangkau', () async {
      storage.tokens = const AuthTokens(accessToken: 'a1', refreshToken: 'r1');
      final auth = repo((_) async => throw http.ClientException('offline'));

      await auth.signOut();

      expect(storage.tokens, isNull);
    });
  });

  test('parseUser: role tak dikenal ditampilkan apa adanya, tanpa role → null', () {
    expect(ApiAuthRepository.parseUser({..._user, 'role': 'admin'}).role, 'Admin');
    expect(ApiAuthRepository.parseUser({..._user, 'role': 'auditor'}).role, 'auditor');
    expect(ApiAuthRepository.parseUser({'id': '1', 'name': 'A', 'email': 'a@b.co'}).role, isNull);
    expect(() => ApiAuthRepository.parseUser({'id': '1'}), throwsA(isA<InvalidResponseException>()));
  });
}
