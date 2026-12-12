import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/core/network/token_storage.dart';
import 'package:mobile/features/user/data/api_user_repository.dart';
import 'package:mobile/features/user/domain/managed_user.dart';

http.Response _json(int status, Object? body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

http.Response _error(int status, String code, [Map<String, Object?> extra = const {}]) => _json(status, {
  'status': 'error',
  'error': {'code': code, 'message': 'galat $code', ...extra},
});

/// JSON seperti `user.mapper.js` → toManagedUser.
Map<String, Object?> _user({
  Object id = '5',
  String name = 'Budi Santoso',
  String role = 'staff',
  bool isActive = true,
  String? photoUrl,
}) => {'id': id, 'name': name, 'email': 'budi@gudang.co.id', 'role': role, 'isActive': isActive, 'photoUrl': photoUrl};

void main() {
  late List<http.Request> requests;
  late Future<http.Response> Function(http.Request) handler;
  late ApiUserRepository repo;
  late int notified;
  late InMemoryTokenStorage storage;

  setUp(() {
    requests = [];
    notified = 0;
    handler = (_) async => _json(200, {});
    storage = InMemoryTokenStorage(const AuthTokens(accessToken: 'a1', refreshToken: 'r1'));
    repo = ApiUserRepository(
      client: ApiClient(
        tokenStorage: storage,
        baseUrl: 'http://api.test/api/v1',
        httpClient: MockClient((request) {
          requests.add(request);
          return handler(request);
        }),
      ),
    )..changes.addListener(() => notified++);
  });

  Map<String, dynamic> lastBody() => jsonDecode(requests.last.body) as Map<String, dynamic>;

  test('fetchUsers memetakan items (id string, role enum, foto) dengan Bearer', () async {
    handler = (_) async => _json(200, {
      'items': [
        _user(id: 1, name: 'Admin', role: 'admin', photoUrl: 'http://api.test/media/users/a.jpg'),
        _user(isActive: false, photoUrl: ''),
      ],
    });

    final users = await repo.fetchUsers();

    expect(requests.single.method, 'GET');
    expect(requests.single.url.toString(), 'http://api.test/api/v1/users');
    expect(requests.single.headers['Authorization'], 'Bearer a1');
    expect(users, const [
      ManagedUser(
        id: '1',
        name: 'Admin',
        email: 'budi@gudang.co.id',
        role: UserRole.admin,
        isActive: true,
        photoUrl: 'http://api.test/media/users/a.jpg',
      ),
      ManagedUser(id: '5', name: 'Budi Santoso', email: 'budi@gudang.co.id', role: UserRole.staff, isActive: false),
    ]);
    expect(notified, 0);
  });

  test('respons rusak (role tak dikenal / isActive bukan bool / tanpa items) → InvalidResponseException', () async {
    for (final body in [
      {
        'items': [_user(role: 'owner')],
      },
      {
        'items': [
          {..._user(), 'isActive': 1},
        ],
      },
      {'users': []},
    ]) {
      handler = (_) async => _json(200, body);
      await expectLater(repo.fetchUsers(), throwsA(isA<InvalidResponseException>()), reason: '$body');
    }
  });

  test('create: POST body (nama di-trim, email lowercase, kata sandi apa adanya) → user + sinyal', () async {
    handler = (_) async => _json(201, {'user': _user()});

    final created = await repo.create(
      const NewUserInput(
        name: '  Budi Santoso ',
        email: ' Budi@Gudang.CO.id ',
        password: ' rahasia1 ',
        role: UserRole.staff,
      ),
    );

    expect(requests.single.method, 'POST');
    expect(requests.single.url.path, '/api/v1/users');
    expect(lastBody(), {
      'name': 'Budi Santoso',
      'email': 'budi@gudang.co.id',
      'password': ' rahasia1 ',
      'role': 'staff',
    });
    expect(created.id, '5');
    expect(notified, 1);
  });

  test('create: 409 EMAIL_DUPLICATE → DuplicateEmailException, tanpa sinyal', () async {
    handler = (_) async => _error(409, 'EMAIL_DUPLICATE', {'email': 'budi@gudang.co.id'});
    await expectLater(
      repo.create(
        const NewUserInput(name: 'B', email: 'budi@gudang.co.id', password: 'rahasia12', role: UserRole.staff),
      ),
      throwsA(isA<DuplicateEmailException>().having((e) => e.email, 'email', 'budi@gudang.co.id')),
    );
    expect(notified, 0);
  });

  test('update: hanya field yang diberikan dikirim', () async {
    handler = (_) async => _json(200, {'user': _user(isActive: false)});

    final updated = await repo.update('5', isActive: false);
    expect(requests.last.method, 'PUT');
    expect(requests.last.url.path, '/api/v1/users/5');
    expect(lastBody(), {'isActive': false});
    expect(updated.isActive, isFalse);

    await repo.update('5', name: ' Nama Baru ', role: UserRole.admin);
    expect(lastBody(), {'name': 'Nama Baru', 'role': 'admin'});
    expect(notified, 2);
  });

  test('update: 409 USER_SELF_LOCKOUT & 404 USER_NOT_FOUND → exception; sesi TIDAK diakhiri', () async {
    handler = (_) async => _error(409, 'USER_SELF_LOCKOUT', {'field': 'isActive'});
    await expectLater(repo.update('1', isActive: false), throwsA(isA<SelfLockoutException>()));

    handler = (_) async => _error(404, 'USER_NOT_FOUND', {'id': '77'});
    await expectLater(repo.update('77', name: 'X'), throwsA(isA<UserNotFoundException>()));

    expect(await storage.read(), isNotNull);
    expect(notified, 0);
  });

  test('resetPassword: PUT /users/:id/password, 204 tanpa body, tanpa sinyal', () async {
    handler = (_) async => http.Response('', 204);

    await repo.resetPassword('5', ' baru rahasia ');

    expect(requests.single.method, 'PUT');
    expect(requests.single.url.path, '/api/v1/users/5/password');
    expect(lastBody(), {'newPassword': ' baru rahasia '});
    expect(notified, 0);
  });

  test('staf (403 FORBIDDEN) → ApiException', () async {
    handler = (_) async => _error(403, 'FORBIDDEN');
    await expectLater(repo.fetchUsers(), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'FORBIDDEN')));
  });

  test('id di-encode di path', () async {
    handler = (_) async => _json(200, {'user': _user()});
    await repo.update('a/b', name: 'X');
    expect(requests.single.url.path, '/api/v1/users/a%2Fb');
  });
}
