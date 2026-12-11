import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/core/network/token_storage.dart';
import 'package:mobile/features/inventory/data/api_inventory_repository.dart';
import 'package:mobile/features/inventory/domain/inventory_filter.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/inventory/domain/stock_movement.dart';

http.Response _json(int status, Object? body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

http.Response _error(int status, String code, [Map<String, Object?> extra = const {}]) => _json(status, {
  'status': 'error',
  'error': {'code': code, 'message': 'galat $code', ...extra},
});

/// JSON produk seperti `product.mapper.js`.
Map<String, Object?> _product({String id = '7', int stock = 12, String? photoUrl, String? barcode = '8997012345612'}) =>
    {
      'id': id,
      'name': 'Kabel LAN Cat6 305m',
      'sku': 'KBL-C6-305',
      'categoryId': '2',
      'category': 'Perangkat',
      'stock': stock,
      'unit': 'rol',
      'minStock': 5,
      'unitPrice': 1450000,
      'purchasePrice': 1100000,
      'barcode': barcode,
      'description': null,
      'photoUrl': photoUrl,
      'status': 'available',
    };

Map<String, Object?> _movement(String id, {String type = 'inbound', String time = '2026-12-01T02:00:00.000Z'}) => {
  'id': id,
  'itemId': '7',
  'itemName': 'Kabel LAN Cat6 305m',
  'unit': 'rol',
  'type': type,
  'quantity': 3,
  'stockAfter': 15,
  'time': time,
  'note': '',
  'saleId': null,
  'userId': '1',
};

const _input = InventoryItemInput(
  name: 'Kabel LAN Cat6 305m',
  sku: 'KBL-C6-305',
  category: 'Perangkat',
  unit: 'rol',
  stock: 12,
  minStock: 5,
  purchasePrice: 1100000,
  unitPrice: 1450000,
  barcode: '',
  description: '  ',
);

void main() {
  late List<http.Request> requests;
  late Future<http.Response> Function(http.Request) handler;
  late ApiInventoryRepository repo;
  late int notified;

  setUp(() {
    requests = [];
    notified = 0;
    handler = (_) async => _json(200, {});
    repo = ApiInventoryRepository(
      client: ApiClient(
        tokenStorage: InMemoryTokenStorage(const AuthTokens(accessToken: 'a1', refreshToken: 'r1')),
        baseUrl: 'http://api.test/api/v1',
        httpClient: MockClient((request) {
          requests.add(request);
          return handler(request);
        }),
      ),
    )..changes.addListener(() => notified++);
  });

  Map<String, dynamic> lastBody() => jsonDecode(requests.last.body) as Map<String, dynamic>;

  test('bukan mode demo dan mendukung katalog', () {
    expect(repo.isDemo, isFalse);
    expect(repo, isA<InventoryCatalog>());
  });

  group('baca', () {
    test('fetchItems memetakan JSON ke InventoryItem dengan Bearer', () async {
      handler = (_) async => _json(200, {
        'items': [_product(photoUrl: 'http://api.test/media/products/a.jpg')],
      });

      final items = await repo.fetchItems();

      expect(requests.single.url.toString(), 'http://api.test/api/v1/products');
      expect(requests.single.headers['Authorization'], 'Bearer a1');
      final item = items.single;
      expect(item.id, '7');
      expect(item.category, 'Perangkat');
      expect(item.stock, 12);
      expect(item.unitPrice, 1450000);
      expect(item.purchasePrice, 1100000);
      expect(item.barcode, '8997012345612');
      expect(item.description, isNull);
      expect(item.photoUrl, 'http://api.test/media/products/a.jpg');
      expect(item.imagePath, isNull);
      expect(item.status, StockStatus.available);
    });

    test('fetchItems meneruskan q, category, status, sort', () async {
      handler = (_) async => _json(200, {'items': []});

      await repo.fetchItems(
        query: const InventoryQuery(
          text: ' kabel ',
          category: 'Perangkat',
          stock: StockFilter.needsRestock,
          sort: InventorySort.stockAsc,
        ),
      );

      expect(requests.single.url.queryParameters, {
        'q': 'kabel',
        'category': 'Perangkat',
        'status': 'needsRestock',
        'sort': 'stockAsc',
      });
    });

    test('fetchItem: 404 PRODUCT_NOT_FOUND → null', () async {
      handler = (_) async => _error(404, 'PRODUCT_NOT_FOUND', {'id': '99'});
      expect(await repo.fetchItem('99'), isNull);
      expect(requests.single.url.path, '/api/v1/products/99');
    });

    test('fetchItem: galat jaringan diteruskan', () async {
      handler = (_) async => throw http.ClientException('offline');
      await expectLater(repo.fetchItem('7'), throwsA(isA<NetworkException>()));
    });

    test('fetchCategories mengambil nama dari GET /categories', () async {
      handler = (_) async => _json(200, {
        'items': [
          {'id': '1', 'name': 'Perlengkapan'},
          {'id': '2', 'name': 'Perangkat'},
        ],
      });
      expect(await repo.fetchCategories(), ['Perlengkapan', 'Perangkat']);
      expect(requests.single.url.path, '/api/v1/categories');
    });

    test('findByCode memakai lookup; tidak ditemukan → null', () async {
      handler = (_) async => _json(200, {'item': _product(), 'matchedBy': 'barcode'});
      expect((await repo.findByCode(' 8997012345612 '))?.id, '7');
      expect(requests.single.url.path, '/api/v1/products/lookup');
      expect(requests.single.url.queryParameters, {'code': '8997012345612'});

      // errorHandler backend tidak mengizinkan `extra.code` menimpa kode galat.
      handler = (_) async => _error(404, 'PRODUCT_NOT_FOUND');
      expect(await repo.findByCode('XYZ'), isNull);
    });

    test('fetchMovements mengikuti cursor sampai habis', () async {
      handler = (request) async => request.url.queryParameters['cursor'] == null
          ? _json(200, {
              'items': [_movement('2', time: '2026-12-02T03:00:00.000Z')],
              'nextCursor': 'c1',
            })
          : _json(200, {
              'items': [_movement('1', type: 'created')],
              'nextCursor': null,
            });

      final movements = await repo.fetchMovements(itemId: '7');

      expect(requests, hasLength(2));
      expect(requests.first.url.queryParameters, {'productId': '7', 'limit': '200'});
      expect(requests.last.url.queryParameters, {'productId': '7', 'limit': '200', 'cursor': 'c1'});
      expect(movements.map((m) => m.id), ['2', '1']);
      expect(movements.first.type, StockMovementType.inbound);
      expect(movements.last.type, StockMovementType.created);
      expect(movements.first.time, DateTime.utc(2026, 12, 2, 3).toLocal());
      expect(movements.first.note, isNull);
    });

    test('fetchMovements tanpa itemId tidak mengirim productId', () async {
      handler = (_) async => _json(200, {'items': [], 'nextCursor': null});
      await repo.fetchMovements();
      expect(requests.single.url.queryParameters, {'limit': '200'});
    });
  });

  group('tulis', () {
    test('create mengirim body JSON, mengosongkan teks kosong, dan memberi sinyal', () async {
      handler = (_) async => _json(201, {'item': _product()});

      final item = await repo.create(_input);

      expect(requests.single.method, 'POST');
      expect(requests.single.url.path, '/api/v1/products');
      expect(lastBody(), {
        'name': 'Kabel LAN Cat6 305m',
        'sku': 'KBL-C6-305',
        'barcode': null,
        'category': 'Perangkat',
        'unit': 'rol',
        'stock': 12,
        'minStock': 5,
        'purchasePrice': 1100000,
        'unitPrice': 1450000,
        'description': null,
      });
      expect(item.id, '7');
      expect(notified, 1);
    });

    test('create dengan foto baru → POST lalu PUT multipart /photo', () async {
      handler = (request) async => request.url.path.endsWith('/photo')
          ? _json(200, {'item': _product(photoUrl: 'http://api.test/media/products/b.png')})
          : _json(201, {'item': _product()});
      final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 9, 9]);

      final item = await repo.create(
        InventoryItemInput(
          name: _input.name,
          sku: _input.sku,
          category: _input.category,
          unit: _input.unit,
          stock: 12,
          minStock: 5,
          purchasePrice: 1,
          unitPrice: 2,
          photo: PhotoChange.replace(png),
        ),
      );

      expect(requests.map((r) => '${r.method} ${r.url.path}'), [
        'POST /api/v1/products',
        'PUT /api/v1/products/7/photo',
      ]);
      expect(requests.last.headers['content-type'], startsWith('multipart/form-data'));
      expect(latin1.decode(requests.last.bodyBytes), contains('name="photo"; filename="photo.png"'));
      expect(item.photoUrl, 'http://api.test/media/products/b.png');
    });

    test('foto gagal diunggah setelah barang tersimpan → PhotoSaveFailedException berisi barang', () async {
      handler = (request) async =>
          request.url.path.endsWith('/photo') ? _error(413, 'PHOTO_TOO_LARGE') : _json(201, {'item': _product()});

      await expectLater(
        repo.create(
          InventoryItemInput(
            name: _input.name,
            sku: _input.sku,
            category: _input.category,
            unit: _input.unit,
            stock: 1,
            minStock: 0,
            purchasePrice: 1,
            unitPrice: 2,
            photo: PhotoChange.replace(Uint8List.fromList([0xFF, 0xD8, 0xFF])),
          ),
        ),
        throwsA(isA<PhotoSaveFailedException>().having((e) => e.item.id, 'item.id', '7')),
      );
      expect(notified, 1); // barang baru tetap memicu muat ulang
    });

    test('update mengirim expectedStock dari input', () async {
      handler = (_) async => _json(200, {'item': _product(stock: 20)});

      final item = await repo.update(
        '7',
        const InventoryItemInput(
          name: 'Kabel LAN Cat6 305m',
          sku: 'KBL-C6-305',
          category: 'Perangkat',
          unit: 'rol',
          stock: 20,
          minStock: 5,
          purchasePrice: 1100000,
          unitPrice: 1450000,
          expectedStock: 12,
        ),
      );

      expect(requests.single.method, 'PUT');
      expect(requests.single.url.path, '/api/v1/products/7');
      expect(lastBody()['expectedStock'], 12);
      expect(lastBody()['stock'], 20);
      expect(item.stock, 20);
      expect(notified, 1);
    });

    test('update tanpa expectedStock memakai stok server saat ini', () async {
      handler = (request) async =>
          request.method == 'GET' ? _json(200, {'item': _product(stock: 9)}) : _json(200, {'item': _product()});

      await repo.update('7', _input);

      expect(requests.map((r) => r.method), ['GET', 'PUT']);
      expect(lastBody()['expectedStock'], 9);
    });

    test('update dengan hapus foto → DELETE /photo bila barang punya foto', () async {
      handler = (request) async => request.method == 'DELETE'
          ? _json(200, {'item': _product()})
          : _json(200, {'item': _product(photoUrl: 'http://api.test/media/products/a.jpg')});

      final item = await repo.update(
        '7',
        const InventoryItemInput(
          name: 'Kabel LAN Cat6 305m',
          sku: 'KBL-C6-305',
          category: 'Perangkat',
          unit: 'rol',
          stock: 12,
          minStock: 5,
          purchasePrice: 1,
          unitPrice: 2,
          expectedStock: 12,
          photo: PhotoChange.remove(),
        ),
      );

      expect(requests.map((r) => '${r.method} ${r.url.path}'), [
        'PUT /api/v1/products/7',
        'DELETE /api/v1/products/7/photo',
      ]);
      expect(item.photoUrl, isNull);
    });

    test('hapus foto pada barang tanpa foto tidak memanggil server', () async {
      handler = (_) async => _json(200, {'item': _product()});

      await repo.update(
        '7',
        const InventoryItemInput(
          name: 'Kabel LAN Cat6 305m',
          sku: 'KBL-C6-305',
          category: 'Perangkat',
          unit: 'rol',
          stock: 12,
          minStock: 5,
          purchasePrice: 1,
          unitPrice: 2,
          expectedStock: 12,
          photo: PhotoChange.remove(),
        ),
      );

      expect(requests, hasLength(1));
    });

    test('delete → DELETE /products/:id dan memberi sinyal', () async {
      handler = (_) async => http.Response('', 204);
      await repo.delete('7');
      expect(requests.single.method, 'DELETE');
      expect(requests.single.url.path, '/api/v1/products/7');
      expect(notified, 1);
    });

    test('adjustStock mengirim jenis, jumlah, dan catatan', () async {
      handler = (_) async => _json(200, {'item': _product(stock: 15), 'movement': _movement('5')});

      final item = await repo.adjustStock('7', type: StockAdjustment.inbound, quantity: 3, note: '  Restok  ');

      expect(requests.single.url.path, '/api/v1/products/7/stock-adjustments');
      expect(lastBody(), {'type': 'inbound', 'quantity': 3, 'note': 'Restok'});
      expect(item.stock, 15);
      expect(notified, 1);
    });

    test('adjustStock catatan kosong dikirim null', () async {
      handler = (_) async => _json(200, {'item': _product(), 'movement': _movement('5')});
      await repo.adjustStock('7', type: StockAdjustment.outbound, quantity: 1, note: '   ');
      expect(lastBody()['note'], isNull);
    });
  });

  group('galat server → exception domain', () {
    Future<void> expectCreateThrows(http.Response response, Matcher matcher) async {
      handler = (_) async => response;
      await expectLater(repo.create(_input), throwsA(matcher));
      expect(notified, 0);
    }

    test(
      'SKU_DUPLICATE',
      () => expectCreateThrows(_error(409, 'SKU_DUPLICATE', {'sku': 'KBL-C6-305'}), isA<DuplicateSkuException>()),
    );

    test(
      'BARCODE_DUPLICATE',
      () => expectCreateThrows(
        _error(409, 'BARCODE_DUPLICATE', {'barcode': '8997012345612'}),
        isA<DuplicateBarcodeException>(),
      ),
    );

    test('STOCK_CONFLICT saat ubah', () async {
      handler = (_) async => _error(409, 'STOCK_CONFLICT', {'currentStock': 4});
      await expectLater(
        repo.update(
          '7',
          const InventoryItemInput(
            name: 'Kabel LAN Cat6 305m',
            sku: 'KBL-C6-305',
            category: 'Perangkat',
            unit: 'rol',
            stock: 20,
            minStock: 5,
            purchasePrice: 1,
            unitPrice: 2,
            expectedStock: 12,
          ),
        ),
        throwsA(isA<StockConflictException>().having((e) => e.currentStock, 'currentStock', 4)),
      );
      expect(requests.single.method, 'PUT');
    });

    test('INSUFFICIENT_STOCK saat stok keluar', () async {
      handler = (_) async => _error(409, 'INSUFFICIENT_STOCK', {'available': 2});
      await expectLater(
        repo.adjustStock('7', type: StockAdjustment.outbound, quantity: 5),
        throwsA(isA<InsufficientStockException>().having((e) => e.available, 'available', 2)),
      );
    });

    test('PRODUCT_NOT_FOUND saat hapus', () async {
      handler = (_) async => _error(404, 'PRODUCT_NOT_FOUND', {'id': '7'});
      await expectLater(repo.delete('7'), throwsA(isA<InventoryItemNotFoundException>()));
    });

    test('FORBIDDEN (bukan admin) saat hapus → ApiException 403', () async {
      handler = (_) async => _error(403, 'FORBIDDEN');
      await expectLater(repo.delete('7'), throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)));
    });
  });

  test('JSON tidak lengkap → InvalidResponseException', () {
    expect(() => ApiInventoryRepository.parseItem({'id': '1'}), throwsA(isA<InvalidResponseException>()));
    expect(
      () => ApiInventoryRepository.parseMovement({'id': '1', 'type': 'aneh'}),
      throwsA(isA<InvalidResponseException>()),
    );
  });
}
