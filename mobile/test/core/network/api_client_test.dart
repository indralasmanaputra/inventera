import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/core/network/token_storage.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/sales/domain/sales_repository.dart';

const _base = 'http://api.test/api/v1';

http.Response _json(int status, Object body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

http.Response _error(int status, String code, [String message = 'galat', Map<String, Object?> extra = const {}]) =>
    _json(status, {
      'status': 'error',
      'error': {'code': code, 'message': message, ...extra},
    });

Map<String, Object?> _session(String access, String refresh) => {
  'accessToken': access,
  'refreshToken': refresh,
  'expiresIn': 900,
  'user': {'id': '1', 'name': 'Budi', 'email': 'budi@inventera.id', 'role': 'admin'},
};

void main() {
  late InMemoryTokenStorage storage;
  late List<http.Request> requests;
  late int expiredCalls;

  ApiClient client(Future<http.Response> Function(http.Request) handler) {
    final api = ApiClient(
      tokenStorage: storage,
      baseUrl: _base,
      httpClient: MockClient((request) {
        requests.add(request);
        return handler(request);
      }),
    );
    api.onSessionExpired = () => expiredCalls++;
    return api;
  }

  setUp(() {
    storage = InMemoryTokenStorage(const AuthTokens(accessToken: 'a1', refreshToken: 'r1'));
    requests = [];
    expiredCalls = 0;
  });

  test('menyisipkan Bearer token dan men-decode JSON', () async {
    final api = client((_) async => _json(200, {'ok': true}));

    final body = await api.get('/auth/me');

    expect(body, {'ok': true});
    expect(requests.single.url.toString(), '$_base/auth/me');
    expect(requests.single.headers['Authorization'], 'Bearer a1');
  });

  test('permintaan tanpa autentikasi tidak membawa Authorization', () async {
    final api = client((_) async => _json(200, {}));

    await api.post('/auth/login', body: {'email': 'x'}, authenticated: false);

    expect(requests.single.headers.containsKey('Authorization'), isFalse);
    expect(jsonDecode(requests.single.body), {'email': 'x'});
  });

  test('204 mengembalikan null', () async {
    final api = client((_) async => http.Response('', 204));
    expect(await api.post('/auth/logout', authenticated: false), isNull);
  });

  test('tanpa token tersimpan → SessionExpiredException tanpa permintaan', () async {
    storage.tokens = null;
    final api = client((_) async => _json(200, {}));

    await expectLater(api.get('/auth/me'), throwsA(isA<SessionExpiredException>()));
    expect(requests, isEmpty);
    expect(expiredCalls, 1);
  });

  test('401 AUTH_TOKEN_EXPIRED → refresh sekali lalu ulangi dengan token baru', () async {
    final api = client((request) async {
      if (request.url.path.endsWith('/auth/refresh')) {
        expect(jsonDecode(request.body), {'refreshToken': 'r1'});
        return _json(200, _session('a2', 'r2'));
      }
      return request.headers['Authorization'] == 'Bearer a2'
          ? _json(200, {'ok': true})
          : _error(401, ApiErrorCodes.tokenExpired);
    });

    expect(await api.get('/products'), {'ok': true});
    expect(requests.map((r) => r.url.path), ['/api/v1/products', '/api/v1/auth/refresh', '/api/v1/products']);
    expect(storage.tokens?.accessToken, 'a2');
    expect(storage.tokens?.refreshToken, 'r2');
    expect(expiredCalls, 0);
  });

  test('beberapa permintaan kedaluwarsa bersamaan hanya memicu satu refresh', () async {
    final api = client((request) async {
      if (request.url.path.endsWith('/auth/refresh')) return _json(200, _session('a2', 'r2'));
      return request.headers['Authorization'] == 'Bearer a2'
          ? _json(200, {'ok': true})
          : _error(401, ApiErrorCodes.tokenExpired);
    });

    await Future.wait([api.get('/a'), api.get('/b'), api.get('/c')]);

    expect(requests.where((r) => r.url.path.endsWith('/auth/refresh')), hasLength(1));
  });

  test('refresh gagal → token dihapus, sesi berakhir, SessionExpiredException', () async {
    final api = client((request) async {
      if (request.url.path.endsWith('/auth/refresh')) {
        return _error(401, ApiErrorCodes.refreshTokenInvalid, 'Sesi berakhir atau tidak valid.');
      }
      return _error(401, ApiErrorCodes.tokenExpired);
    });

    await expectLater(
      api.get('/products'),
      throwsA(isA<SessionExpiredException>().having((e) => e.message, 'message', 'Sesi berakhir atau tidak valid.')),
    );
    expect(storage.tokens, isNull);
    expect(await api.loadTokens(), isNull);
    expect(expiredCalls, 1);
  });

  test('401 selain kedaluwarsa tidak me-refresh dan mengakhiri sesi', () async {
    final api = client((_) async => _error(401, ApiErrorCodes.accountDisabled, 'Akun ini dinonaktifkan.'));

    await expectLater(
      api.get('/auth/me'),
      throwsA(isA<SessionExpiredException>().having((e) => e.code, 'code', ApiErrorCodes.accountDisabled)),
    );
    expect(requests, hasLength(1));
    expect(storage.tokens, isNull);
    expect(expiredCalls, 1);
  });

  test('refresh 5xx tidak menghapus token', () async {
    final api = client((request) async {
      if (request.url.path.endsWith('/auth/refresh')) return _error(503, 'DB_UNAVAILABLE');
      return _error(401, ApiErrorCodes.tokenExpired);
    });

    await expectLater(api.get('/products'), throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 503)));
    expect(storage.tokens?.refreshToken, 'r1');
    expect(expiredCalls, 0);
  });

  group('pemetaan galat', () {
    test('401 login dengan kredensial salah → ApiException berisi pesan server', () async {
      final api = client((_) async => _error(401, ApiErrorCodes.invalidCredentials, 'Email atau kata sandi salah.'));

      await expectLater(
        api.post('/auth/login', body: {}, authenticated: false),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', ApiErrorCodes.invalidCredentials)
              .having((e) => e.toString(), 'toString', 'Email atau kata sandi salah.'),
        ),
      );
      expect(expiredCalls, 0);
    });

    test('422 VALIDATION_ERROR membawa rincian field', () async {
      final api = client(
        (_) async => _json(422, {
          'status': 'error',
          'error': {
            'code': 'VALIDATION_ERROR',
            'message': 'Alamat email wajib diisi.',
            'details': [
              {'field': 'email', 'message': 'Alamat email wajib diisi.'},
            ],
          },
        }),
      );

      try {
        await api.post('/auth/login', body: {}, authenticated: false);
        fail('harus melempar');
      } on ApiException catch (e) {
        expect(e.statusCode, 422);
        expect(e.details.single.field, 'email');
      }
    });

    test('kode produk & penjualan dipetakan ke exception domain', () {
      expect(mapApiError(409, _body('SKU_DUPLICATE', {'sku': 'ABC'})), isA<DuplicateSkuException>());
      expect(
        mapApiError(409, _body('BARCODE_DUPLICATE', {'barcode': '8997012345612'})),
        isA<DuplicateBarcodeException>().having((e) => e.barcode, 'barcode', '8997012345612'),
      );
      expect(
        mapApiError(409, _body('STOCK_CONFLICT', {'currentStock': 12})),
        isA<StockConflictException>().having((e) => e.currentStock, 'currentStock', 12),
      );
      expect(
        mapApiError(409, _body('INSUFFICIENT_STOCK', {'available': 3})),
        isA<InsufficientStockException>().having((e) => e.available, 'available', 3),
      );
      expect(mapApiError(404, _body('PRODUCT_NOT_FOUND', {'id': '7'})), isA<InventoryItemNotFoundException>());
      expect(mapApiError(422, _body('EMPTY_CART')), isA<EmptyCartException>());
      expect(
        mapApiError(409, _body('SALE_ITEM_NOT_FOUND', {'itemId': '1', 'itemName': 'Kabel'})),
        isA<SaleItemNotFoundException>().having((e) => e.itemName, 'itemName', 'Kabel'),
      );
      expect(
        mapApiError(
          409,
          _body('SALE_INSUFFICIENT_STOCK', {'itemId': '1', 'itemName': 'Kabel', 'requested': 5, 'available': 2}),
        ),
        isA<SaleInsufficientStockException>().having((e) => e.requested, 'requested', 5),
      );
    });

    test('body bukan JSON tetap menghasilkan ApiException', () {
      expect(mapApiError(502, null), isA<ApiException>().having((e) => e.code, 'code', 'HTTP_502'));
    });
  });

  test('galat jaringan → NetworkException', () async {
    final api = client((_) async => throw http.ClientException('XMLHttpRequest error.'));

    await expectLater(api.get('/auth/me'), throwsA(isA<NetworkException>()));
    expect(storage.tokens, isNotNull);
  });

  test('query: parameter dikodekan dan nilai kosong tidak dikirim', () async {
    final api = client((_) async => _json(200, {'items': []}));

    await api.get('/products', query: {'q': 'kabel lan', 'category': '', 'status': 'low'});

    final url = requests.single.url;
    expect(url.path, '/api/v1/products');
    expect(url.queryParameters, {'q': 'kabel lan', 'status': 'low'});
  });

  test('multipart: field file, Bearer, dan diulang setelah refresh', () async {
    final bytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);
    final api = client((request) async {
      if (request.url.path.endsWith('/auth/refresh')) return _json(200, _session('a2', 'r2'));
      if (request.headers['Authorization'] != 'Bearer a2') return _error(401, ApiErrorCodes.tokenExpired);
      return _json(200, {'item': 'ok'});
    });

    final body = await api.sendMultipart('PUT', '/products/7/photo', field: 'photo', bytes: bytes, filename: 'p.png');

    expect(body, {'item': 'ok'});
    final uploads = requests.where((r) => r.url.path == '/api/v1/products/7/photo').toList();
    expect(uploads, hasLength(2)); // percobaan pertama (kedaluwarsa) + ulangan
    final last = uploads.last;
    expect(last.method, 'PUT');
    expect(last.headers['content-type'], startsWith('multipart/form-data'));
    expect(latin1.decode(last.bodyBytes), contains('name="photo"; filename="p.png"'));
  });

  test('persist: false menyimpan token di memori saja', () async {
    final api = client((_) async => _json(200, {}));

    await api.saveTokens(const AuthTokens(accessToken: 'm1', refreshToken: 'm2'), persist: false);

    expect(storage.tokens, isNull);
    expect((await api.loadTokens())?.accessToken, 'm1');
    await api.get('/x');
    expect(requests.single.headers['Authorization'], 'Bearer m1');
  });
}

Map<String, Object?> _body(String code, [Map<String, Object?> extra = const {}]) => {
  'status': 'error',
  'error': {'code': code, 'message': code, ...extra},
};
