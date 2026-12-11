import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/core/network/token_storage.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/sales/data/api_sales_repository.dart';
import 'package:mobile/features/sales/domain/cart.dart';
import 'package:mobile/features/sales/domain/sales_repository.dart';

http.Response _json(int status, Object? body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

http.Response _error(int status, String code, [Map<String, Object?> extra = const {}]) => _json(status, {
  'status': 'error',
  'error': {'code': code, 'message': 'galat $code', ...extra},
});

InventoryItem _item(String id, {int stock = 10, int price = 1000}) => InventoryItem(
  id: id,
  name: 'Barang $id',
  sku: 'SKU-$id',
  category: 'Perangkat',
  stock: stock,
  unit: 'pcs',
  minStock: 1,
  unitPrice: price,
  purchasePrice: 500,
);

/// JSON Sale seperti `sale.mapper.js`.
Map<String, Object?> _sale({String id = '41', String number = 'TRX-20261211-0001', String? note}) => {
  'id': id,
  'number': number,
  'time': '2026-12-11T03:15:00.000Z',
  'lines': [
    {
      'itemId': '7',
      'itemName': 'Barang 7',
      'sku': 'SKU-7',
      'unit': 'pcs',
      'unitPrice': 1500,
      'quantity': 2,
      'subtotal': 3000,
    },
    {
      'itemId': '9',
      'itemName': 'Barang 9',
      'sku': 'SKU-9',
      'unit': 'pcs',
      'unitPrice': 1000,
      'quantity': 1,
      'subtotal': 1000,
    },
  ],
  'note': note,
  'total': 4000,
  'totalQuantity': 3,
};

final _cart = const Cart().add(_item('7'), quantity: 2).add(_item('9'));

void main() {
  late List<http.Request> requests;
  late Future<http.Response> Function(http.Request) handler;
  late ApiSalesRepository repo;
  late int notified;
  late int stockChanged;
  late int keysIssued;

  setUp(() {
    requests = [];
    notified = 0;
    stockChanged = 0;
    keysIssued = 0;
    handler = (_) async => _json(201, {'sale': _sale()});
    repo = ApiSalesRepository(
      client: ApiClient(
        tokenStorage: InMemoryTokenStorage(const AuthTokens(accessToken: 'a1', refreshToken: 'r1')),
        baseUrl: 'http://api.test/api/v1',
        httpClient: MockClient((request) {
          requests.add(request);
          return handler(request);
        }),
      ),
      onStockChanged: () => stockChanged++,
      keyGenerator: () => 'key-${++keysIssued}',
    )..changes.addListener(() => notified++);
  });

  String? keyOf(http.Request r) => r.headers['Idempotency-Key'];

  test('bukan mode demo', () => expect(repo.isDemo, isFalse));

  group('checkout', () {
    test('POST /sales berisi productId + quantity, catatan, Idempotency-Key, dan Bearer', () async {
      final sale = await repo.checkout(_cart, note: '  Pelanggan tetap  ');

      final request = requests.single;
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/sales');
      expect(request.headers['Authorization'], 'Bearer a1');
      expect(keyOf(request), 'key-1');
      expect(jsonDecode(request.body), {
        'items': [
          {'productId': '7', 'quantity': 2},
          {'productId': '9', 'quantity': 1},
        ],
        'note': 'Pelanggan tetap',
      });
      expect(sale.id, '41');
      expect(sale.number, 'TRX-20261211-0001');
      expect(sale.time, DateTime.utc(2026, 12, 11, 3, 15).toLocal());
      expect(sale.lines.first.unitPrice, 1500); // harga dari server, bukan keranjang
      expect(sale.total, 4000);
      expect(sale.totalQuantity, 3);
      expect(notified, 1);
      expect(stockChanged, 1);
    });

    test('catatan kosong tidak dikirim', () async {
      await repo.checkout(_cart, note: '   ');
      expect((jsonDecode(requests.single.body) as Map).containsKey('note'), isFalse);
    });

    test('keranjang kosong ditolak tanpa permintaan', () async {
      await expectLater(repo.checkout(const Cart()), throwsA(isA<EmptyCartException>()));
      expect(requests, isEmpty);
    });

    test('setiap checkout berhasil memakai key BARU', () async {
      await repo.checkout(_cart);
      await repo.checkout(_cart);
      expect(requests.map(keyOf), ['key-1', 'key-2']);
    });

    test('jaringan putus → kirim ulang keranjang SAMA memakai key yang sama (replay 200)', () async {
      handler = (_) async => throw http.ClientException('koneksi putus');
      await expectLater(repo.checkout(_cart), throwsA(isA<NetworkException>()));
      expect(stockChanged, 0);

      // Server ternyata sudah menyimpan transaksi: kirim ulang dikembalikan sebagai replay.
      handler = (_) async => http.Response(
        jsonEncode({'sale': _sale()}),
        200,
        headers: {'content-type': 'application/json', 'idempotency-replayed': 'true'},
      );
      final sale = await repo.checkout(_cart);

      expect(requests.map(keyOf), ['key-1', 'key-1']);
      expect(sale.id, '41');
      expect(stockChanged, 1);

      // Setelah berhasil, checkout berikutnya memakai key baru.
      handler = (_) async => _json(201, {'sale': _sale(id: '42')});
      await repo.checkout(_cart);
      expect(keyOf(requests.last), 'key-2');
    });

    test('5xx juga dianggap belum pasti → key dipakai ulang', () async {
      handler = (_) async => _error(503, 'DB_UNAVAILABLE');
      await expectLater(repo.checkout(_cart), throwsA(isA<ApiException>()));
      handler = (_) async => _json(201, {'sale': _sale()});
      await repo.checkout(_cart);
      expect(requests.map(keyOf), ['key-1', 'key-1']);
    });

    test('keranjang berubah setelah gagal → key baru (bukan retry)', () async {
      handler = (_) async => throw http.ClientException('koneksi putus');
      await expectLater(repo.checkout(_cart), throwsA(isA<NetworkException>()));

      handler = (_) async => _json(201, {'sale': _sale()});
      await repo.checkout(_cart.setQuantity('7', 1));
      expect(requests.map(keyOf), ['key-1', 'key-2']);
    });

    test('catatan berubah setelah gagal → key baru', () async {
      handler = (_) async => throw http.ClientException('koneksi putus');
      await expectLater(repo.checkout(_cart, note: 'A'), throwsA(isA<NetworkException>()));

      handler = (_) async => _json(201, {'sale': _sale()});
      await repo.checkout(_cart, note: 'B');
      expect(requests.map(keyOf), ['key-1', 'key-2']);
    });

    test('penolakan pasti (4xx) melupakan key', () async {
      handler = (_) async => _error(409, 'SALE_INSUFFICIENT_STOCK', {
        'itemId': '7',
        'itemName': 'Barang 7',
        'requested': 2,
        'available': 1,
      });
      await expectLater(
        repo.checkout(_cart),
        throwsA(
          isA<SaleInsufficientStockException>()
              .having((e) => e.itemName, 'itemName', 'Barang 7')
              .having((e) => e.requested, 'requested', 2)
              .having((e) => e.available, 'available', 1),
        ),
      );
      expect(notified, 0);
      expect(stockChanged, 0);

      handler = (_) async => _json(201, {'sale': _sale()});
      await repo.checkout(_cart);
      expect(requests.map(keyOf), ['key-1', 'key-2']);
    });

    test('SALE_ITEM_NOT_FOUND → SaleItemNotFoundException (nama kosong → "Barang")', () async {
      handler = (_) async => _error(409, 'SALE_ITEM_NOT_FOUND', {'itemId': '9', 'itemName': 'Barang 9'});
      await expectLater(
        repo.checkout(_cart),
        throwsA(isA<SaleItemNotFoundException>().having((e) => e.itemId, 'itemId', '9')),
      );

      handler = (_) async => _error(409, 'SALE_ITEM_NOT_FOUND', {'itemId': '99', 'itemName': null});
      await expectLater(
        repo.checkout(_cart),
        throwsA(isA<SaleItemNotFoundException>().having((e) => e.itemName, 'itemName', 'Barang')),
      );
    });

    test('EMPTY_CART dari server → EmptyCartException', () async {
      handler = (_) async => _error(422, 'EMPTY_CART');
      await expectLater(repo.checkout(_cart), throwsA(isA<EmptyCartException>()));
    });
  });

  group('riwayat', () {
    test('fetchSales mengikuti cursor sampai habis, terbaru lebih dulu', () async {
      handler = (request) async => request.url.queryParameters['cursor'] == null
          ? _json(200, {
              'items': [_sale(id: '42', number: 'TRX-20261211-0002')],
              'nextCursor': 'c1',
            })
          : _json(200, {
              'items': [_sale(id: '41')],
              'nextCursor': null,
            });

      final sales = await repo.fetchSales();

      expect(requests.first.url.path, '/api/v1/sales');
      expect(requests.first.url.queryParameters, {'limit': '200'});
      expect(requests.last.url.queryParameters, {'limit': '200', 'cursor': 'c1'});
      expect(sales.map((s) => s.id), ['42', '41']);
      expect(sales.first.note, isNull);
    });

    test('fetchSale → GET /sales/:id; SALE_NOT_FOUND → null', () async {
      handler = (_) async => _json(200, {'sale': _sale(note: 'Tunai')});
      final sale = await repo.fetchSale('41');
      expect(requests.single.url.path, '/api/v1/sales/41');
      expect(sale?.note, 'Tunai');
      expect(sale?.lines, hasLength(2));

      handler = (_) async => _error(404, 'SALE_NOT_FOUND', {'id': '99'});
      expect(await repo.fetchSale('99'), isNull);
    });

    test('galat lain saat fetchSale diteruskan', () async {
      handler = (_) async => throw http.ClientException('offline');
      await expectLater(repo.fetchSale('41'), throwsA(isA<NetworkException>()));
    });
  });

  test('JSON tidak lengkap → InvalidResponseException', () {
    expect(() => ApiSalesRepository.parseSale({'id': '1'}), throwsA(isA<InvalidResponseException>()));
    expect(() => ApiSalesRepository.parseLine({'itemId': '1'}), throwsA(isA<InvalidResponseException>()));
  });

  test('uuidV4 menghasilkan UUID versi 4 yang unik', () {
    final pattern = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
    final keys = {for (var i = 0; i < 100; i++) ApiSalesRepository.uuidV4()};
    expect(keys, hasLength(100));
    expect(keys.every(pattern.hasMatch), isTrue);
    // Lolos validasi backend: 8–36 karakter huruf/angka/-/_.
    expect(keys.every(RegExp(r'^[A-Za-z0-9_-]{8,36}$').hasMatch), isTrue);
  });
}
