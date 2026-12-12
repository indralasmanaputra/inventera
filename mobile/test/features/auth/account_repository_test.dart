import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/core/network/token_storage.dart';
import 'package:mobile/features/auth/data/api_auth_repository.dart';
import 'package:mobile/features/auth/domain/auth_repository.dart';
import 'package:mobile/features/auth/domain/password_change_validator.dart';

http.Response _json(int status, Object? body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

http.Response _error(int status, String code, [String? message]) => _json(status, {
  'status': 'error',
  'error': {'code': code, 'message': message ?? 'galat $code'},
});

Map<String, Object?> _user({String? photoUrl}) => {
  'id': '7',
  'name': 'Budi Santoso',
  'email': 'budi@inventera.id',
  'role': 'staff',
  'photoUrl': photoUrl,
};

final _png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3]);

void main() {
  late InMemoryTokenStorage storage;
  late List<http.Request> requests;
  late Future<http.Response> Function(http.Request) handler;
  late ApiAuthRepository auth;
  late int notified;
  late int expiredCalls;

  setUp(() async {
    storage = InMemoryTokenStorage(const AuthTokens(accessToken: 'a1', refreshToken: 'r1'));
    requests = [];
    handler = (_) async => _json(200, {'user': _user()});
    final client = ApiClient(
      tokenStorage: storage,
      baseUrl: 'http://api.test/api/v1',
      httpClient: MockClient((request) {
        requests.add(request);
        return handler(request);
      }),
    );
    auth = ApiAuthRepository(client: client);
    // Pantau sesi berakhir paksa (dipasang ApiAuthRepository).
    final original = client.onSessionExpired;
    expiredCalls = 0;
    client.onSessionExpired = () {
      expiredCalls++;
      original?.call();
    };
    await auth.me(); // masuk
    requests.clear();
    notified = 0;
    auth.changes.addListener(() => notified++);
  });

  test('ApiAuthRepository adalah AccountRepository; photoUrl dibaca dari server', () {
    expect(auth, isA<AccountRepository>());
    expect(auth.currentUser?.photoUrl, isNull);
    expect(ApiAuthRepository.parseUser(_user(photoUrl: 'http://api.test/media/users/a.jpg')).photoUrl,
        'http://api.test/media/users/a.jpg');
    expect(ApiAuthRepository.parseUser(_user(photoUrl: '')).photoUrl, isNull);
  });

  group('ganti kata sandi', () {
    test('PUT /auth/password dengan refresh token sesi ini (sesi lain di-logout server)', () async {
      handler = (_) async => http.Response('', 204);

      await auth.changePassword(currentPassword: 'lama12345', newPassword: 'baru12345');

      final request = requests.single;
      expect(request.method, 'PUT');
      expect(request.url.path, '/api/v1/auth/password');
      expect(request.headers['Authorization'], 'Bearer a1');
      expect(jsonDecode(request.body), {
        'currentPassword': 'lama12345',
        'newPassword': 'baru12345',
        'refreshToken': 'r1',
      });
      expect(auth.isSignedIn, isTrue);
    });

    test('401 AUTH_WRONG_PASSWORD → WrongPasswordException; sesi & token TETAP', () async {
      handler = (_) async => _error(401, 'AUTH_WRONG_PASSWORD', 'Kata sandi lama salah.');

      await expectLater(
        auth.changePassword(currentPassword: 'salah123', newPassword: 'baru12345'),
        throwsA(isA<WrongPasswordException>().having((e) => e.message, 'message', 'Kata sandi lama salah.')),
      );

      expect(storage.tokens?.accessToken, 'a1');
      expect(expiredCalls, 0);
      expect(auth.isSignedIn, isTrue);
      expect(notified, 0);
    });

    test('401 lain tetap mengakhiri sesi (perilaku lama tidak berubah)', () async {
      handler = (_) async => _error(401, 'AUTH_ACCOUNT_DISABLED');

      await expectLater(
        auth.changePassword(currentPassword: 'lama12345', newPassword: 'baru12345'),
        throwsA(isA<SessionExpiredException>()),
      );
      expect(storage.tokens, isNull);
      expect(expiredCalls, 1);
      expect(auth.isSignedIn, isFalse);
    });

    test('jaringan putus → NetworkException', () async {
      handler = (_) async => throw http.ClientException('offline');
      await expectLater(
        auth.changePassword(currentPassword: 'lama12345', newPassword: 'baru12345'),
        throwsA(isA<NetworkException>()),
      );
      expect(auth.isSignedIn, isTrue);
    });
  });

  group('foto profil', () {
    test('updatePhoto: multipart PUT /auth/me/photo field "photo" → currentUser diperbarui', () async {
      handler = (_) async => _json(200, {'user': _user(photoUrl: 'http://api.test/media/users/b.png')});

      final user = await auth.updatePhoto(_png);

      final request = requests.single;
      expect(request.method, 'PUT');
      expect(request.url.path, '/api/v1/auth/me/photo');
      expect(request.headers['content-type'], startsWith('multipart/form-data'));
      expect(latin1.decode(request.bodyBytes), contains('name="photo"; filename="photo.png"'));
      expect(user.photoUrl, 'http://api.test/media/users/b.png');
      expect(auth.currentUser?.photoUrl, 'http://api.test/media/users/b.png');
      expect(notified, 1);
    });

    test('removePhoto: DELETE /auth/me/photo → photoUrl null', () async {
      handler = (_) async => _json(200, {'user': _user()});

      final user = await auth.removePhoto();

      expect(requests.single.method, 'DELETE');
      expect(requests.single.url.path, '/api/v1/auth/me/photo');
      expect(user.photoUrl, isNull);
    });

    test('galat foto dari server → ApiException dengan pesan; profil tidak berubah', () async {
      handler = (_) async => _error(415, 'PHOTO_UNSUPPORTED_FORMAT', 'Format foto tidak didukung.');
      await expectLater(
        auth.updatePhoto(_png),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Format foto tidak didukung.')),
      );
      expect(notified, 0);
    });

    test('jaringan putus saat unggah → NetworkException', () async {
      handler = (_) async => throw http.ClientException('offline');
      await expectLater(auth.updatePhoto(_png), throwsA(isA<NetworkException>()));
    });
  });

  group('PasswordChangeValidator', () {
    Map<String, String> validate(String current, String next, String confirm) =>
        PasswordChangeValidator.validate(current: current, newPassword: next, confirm: confirm);

    test('valid', () => expect(validate('lama12345', 'baru12345', 'baru12345'), isEmpty));

    test('semua kolom wajib', () {
      expect(validate('', ' ', ''), {
        'current': PasswordChangeValidator.currentRequired,
        'new': PasswordChangeValidator.newRequired,
        'confirm': PasswordChangeValidator.confirmRequired,
      });
    });

    test('baru minimal 8, berbeda dari lama, konfirmasi sama', () {
      expect(validate('lama12345', 'pendek', 'pendek')['new'], PasswordChangeValidator.newTooShort);
      expect(validate('sama12345', 'sama12345', 'sama12345')['new'], PasswordChangeValidator.sameAsCurrent);
      expect(validate('lama12345', 'baru12345', 'baru1234X')['confirm'], PasswordChangeValidator.confirmMismatch);
    });
  });
}
