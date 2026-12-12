import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/core/network/token_storage.dart';
import 'package:mobile/features/category/data/api_category_repository.dart';
import 'package:mobile/features/category/domain/category.dart';

http.Response _json(int status, Object? body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

http.Response _error(int status, String code, [Map<String, Object?> extra = const {}]) => _json(status, {
  'status': 'error',
  'error': {'code': code, 'message': 'galat $code', ...extra},
});

void main() {
  late List<http.Request> requests;
  late Future<http.Response> Function(http.Request) handler;
  late ApiCategoryRepository repo;
  late int notified;
  late int onChangedCalls;

  setUp(() {
    requests = [];
    notified = 0;
    onChangedCalls = 0;
    handler = (_) async => _json(200, {});
    repo = ApiCategoryRepository(
      client: ApiClient(
        tokenStorage: InMemoryTokenStorage(const AuthTokens(accessToken: 'a1', refreshToken: 'r1')),
        baseUrl: 'http://api.test/api/v1',
        httpClient: MockClient((request) {
          requests.add(request);
          return handler(request);
        }),
      ),
      onChanged: () => onChangedCalls++,
    )..changes.addListener(() => notified++);
  });

  Map<String, dynamic> lastBody() => jsonDecode(requests.last.body) as Map<String, dynamic>;

  test('fetchCategories memetakan items ke ProductCategory (id string) dengan Bearer', () async {
    handler = (_) async => _json(200, {
      'items': [
        {'id': '1', 'name': 'Perlengkapan'},
        {'id': 2, 'name': 'Perangkat'},
      ],
    });

    final categories = await repo.fetchCategories();

    expect(requests.single.method, 'GET');
    expect(requests.single.url.toString(), 'http://api.test/api/v1/categories');
    expect(requests.single.headers['Authorization'], 'Bearer a1');
    expect(categories, const [
      ProductCategory(id: '1', name: 'Perlengkapan'),
      ProductCategory(id: '2', name: 'Perangkat'),
    ]);
    expect(notified, 0);
  });

  test('create: POST {name} di-trim → kategori baru, memberi sinyal perubahan', () async {
    handler = (_) async => _json(201, {
      'category': {'id': '9', 'name': 'Elektronik'},
    });

    final created = await repo.create('  Elektronik ');

    expect(requests.single.method, 'POST');
    expect(requests.single.url.path, '/api/v1/categories');
    expect(lastBody(), {'name': 'Elektronik'});
    expect(created, const ProductCategory(id: '9', name: 'Elektronik'));
    expect(notified, 1);
    expect(onChangedCalls, 1);
  });

  test('rename: PUT /categories/:id', () async {
    handler = (_) async => _json(200, {
      'category': {'id': '3', 'name': 'Aksesori Kantor'},
    });

    final renamed = await repo.rename('3', 'Aksesori Kantor');

    expect(requests.single.method, 'PUT');
    expect(requests.single.url.path, '/api/v1/categories/3');
    expect(lastBody(), {'name': 'Aksesori Kantor'});
    expect(renamed.name, 'Aksesori Kantor');
    expect(notified, 1);
    expect(onChangedCalls, 1);
  });

  test('delete: DELETE /categories/:id (204)', () async {
    handler = (_) async => http.Response('', 204);

    await repo.delete('4');

    expect(requests.single.method, 'DELETE');
    expect(requests.single.url.path, '/api/v1/categories/4');
    expect(notified, 1);
    expect(onChangedCalls, 1);
  });

  group('galat server → exception Dart (tanpa sinyal perubahan)', () {
    test('409 CATEGORY_DUPLICATE → DuplicateCategoryException', () async {
      handler = (_) async => _error(409, 'CATEGORY_DUPLICATE', {'name': 'gudang'});
      await expectLater(
        repo.create('gudang'),
        throwsA(
          isA<DuplicateCategoryException>()
              .having((e) => e.name, 'name', 'gudang')
              .having((e) => e.toString(), 'pesan', 'Kategori "gudang" sudah ada.'),
        ),
      );
      expect(notified, 0);
      expect(onChangedCalls, 0);
    });

    test('409 CATEGORY_IN_USE → CategoryInUseException dengan pesan & jumlah dari server', () async {
      handler = (_) async =>
          _error(409, 'CATEGORY_IN_USE', {'id': '3', 'productCount': 4, 'deletedProductCount': 1});
      await expectLater(
        repo.delete('3'),
        throwsA(
          isA<CategoryInUseException>()
              .having((e) => e.productCount, 'productCount', 4)
              .having((e) => e.deletedProductCount, 'deletedProductCount', 1)
              .having((e) => e.toString(), 'pesan', 'galat CATEGORY_IN_USE'),
        ),
      );
      expect(notified, 0);
    });

    test('CategoryInUseException tanpa pesan server memakai pesan bawaan', () {
      expect(const CategoryInUseException(productCount: 2).toString(), contains('masih dipakai 2 barang'));
      expect(const CategoryInUseException().toString(), contains('barang yang sudah dihapus'));
    });

    test('404 CATEGORY_NOT_FOUND → CategoryNotFoundException', () async {
      handler = (_) async => _error(404, 'CATEGORY_NOT_FOUND', {'id': '77'});
      await expectLater(
        repo.rename('77', 'Apa Saja'),
        throwsA(isA<CategoryNotFoundException>().having((e) => e.id, 'id', '77')),
      );
    });

    test('403 FORBIDDEN (staf) → ApiException dengan pesan server', () async {
      handler = (_) async => _error(403, 'FORBIDDEN');
      await expectLater(
        repo.create('Elektronik'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
      );
    });

    test('jaringan putus → NetworkException', () async {
      handler = (_) async => throw http.ClientException('offline');
      await expectLater(repo.fetchCategories(), throwsA(isA<NetworkException>()));
      await expectLater(repo.delete('1'), throwsA(isA<NetworkException>()));
      expect(notified, 0);
    });

    test('respons tidak sesuai format → InvalidResponseException', () async {
      handler = (_) async => _json(200, {'items': 'bukan list'});
      await expectLater(repo.fetchCategories(), throwsA(isA<InvalidResponseException>()));
      handler = (_) async => _json(201, {'category': {'id': '1'}});
      await expectLater(repo.create('X'), throwsA(isA<InvalidResponseException>()));
    });
  });

  group('CategoryValidator (sama dengan backend)', () {
    test('wajib diisi', () {
      expect(CategoryValidator.validateName(''), 'Nama kategori wajib diisi.');
      expect(CategoryValidator.validateName('   '), 'Nama kategori wajib diisi.');
    });

    test('maksimal 50 karakter setelah trim', () {
      expect(CategoryValidator.validateName(' ${'a' * 50} '), isNull);
      expect(CategoryValidator.validateName('a' * 51), 'Nama kategori maksimal 50 karakter.');
      expect(CategoryValidator.validateName('📦' * 50), isNull);
    });
  });
}
