import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/core/network/token_storage.dart';
import 'package:mobile/features/inventory/data/api_inventory_repository.dart';
import 'package:mobile/features/inventory/data/in_memory_inventory_repository.dart';
import 'package:mobile/features/inventory/data/list_movement_feed.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/inventory/domain/stock_movement.dart';

http.Response _json(int status, Object? body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

/// JSON pergerakan seperti `stockMovement.mapper.js`.
Map<String, Object?> _movement(String id, {Object? stockAfter = 15, Object? note = 'Restok supplier'}) => {
  'id': id,
  'itemId': '7',
  'itemName': 'Kabel LAN Cat6 305m',
  'unit': 'rol',
  'type': 'inbound',
  'quantity': 3,
  'stockAfter': stockAfter,
  'time': '2026-12-01T02:00:00.000Z',
  'note': note,
  'saleId': null,
  'userId': '1',
};

StockMovement _m(String id) => StockMovement(
  id: id,
  itemId: 'i$id',
  itemName: 'Barang $id',
  unit: 'pcs',
  type: StockMovementType.inbound,
  quantity: 1,
  time: DateTime(2026, 11, 24),
);

/// Repository tanpa paging (hanya kontrak dasar).
class _PlainInventory implements InventoryRepository {
  _PlainInventory(this.movements);

  final List<StockMovement> movements;
  final ValueNotifier<int> _changes = ValueNotifier(0);
  int fetchCount = 0;

  @override
  Listenable get changes => _changes;

  @override
  Future<List<StockMovement>> fetchMovements({String? itemId}) async {
    fetchCount++;
    return movements;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

void main() {
  group('ApiInventoryRepository.fetchMovementPage', () {
    late List<http.Request> requests;
    late Future<http.Response> Function(http.Request) handler;
    late ApiInventoryRepository repo;

    setUp(() {
      requests = [];
      handler = (_) async => _json(200, {'items': [], 'nextCursor': null});
      repo = ApiInventoryRepository(
        client: ApiClient(
          tokenStorage: InMemoryTokenStorage(const AuthTokens(accessToken: 'a1', refreshToken: 'r1')),
          baseUrl: 'http://api.test/api/v1',
          httpClient: MockClient((request) {
            requests.add(request);
            return handler(request);
          }),
        ),
      );
    });

    test('halaman pertama: satu permintaan, tanpa cursor & productId, membawa nextCursor', () async {
      handler = (_) async => _json(200, {
        'items': [_movement('9'), _movement('8')],
        'nextCursor': 'c1',
      });

      final page = await repo.fetchMovementPage(limit: 30);

      expect(requests, hasLength(1));
      expect(requests.single.url.path, '/api/v1/stock-movements');
      expect(requests.single.url.queryParameters, {'limit': '30'});
      expect(page.items.map((m) => m.id), ['9', '8']);
      expect(page.nextCursor, 'c1');
      expect(page.hasMore, isTrue);
    });

    test('halaman berikutnya mengirim cursor; nextCursor null → halaman terakhir', () async {
      handler = (_) async => _json(200, {
        'items': [_movement('7')],
        'nextCursor': null,
      });

      final page = await repo.fetchMovementPage(cursor: 'c1', limit: 30);

      expect(requests.single.url.queryParameters, {'limit': '30', 'cursor': 'c1'});
      expect(page.hasMore, isFalse);
    });

    test('limit dibatasi 1–200 (batas server)', () async {
      await repo.fetchMovementPage(limit: 999);
      await repo.fetchMovementPage(limit: 0);
      expect(requests.map((r) => r.url.queryParameters['limit']), ['200', '1']);
    });

    test('stockAfter & catatan dibaca; null/kosong → null', () async {
      handler = (_) async => _json(200, {
        'items': [_movement('2'), _movement('1', stockAfter: null, note: '')],
        'nextCursor': null,
      });

      final page = await repo.fetchMovementPage();

      expect(page.items.first.stockAfter, 15);
      expect(page.items.first.note, 'Restok supplier');
      expect(page.items.last.stockAfter, isNull);
      expect(page.items.last.note, isNull);
    });

    test('respons rusak → InvalidResponseException', () async {
      handler = (_) async => _json(200, {
        'items': [
          {'id': '1'},
        ],
      });
      await expectLater(repo.fetchMovementPage(), throwsA(isA<InvalidResponseException>()));
    });
  });

  group('InMemoryInventoryRepository (mode demo)', () {
    DateTime now() => DateTime(2026, 11, 24, 9);

    test('fetchMovementPage memotong riwayat terurut dengan cursor offset', () async {
      final repo = InMemoryInventoryRepository(clock: now);
      final all = await repo.fetchMovements();
      expect(all.length, greaterThan(3));

      final first = await repo.fetchMovementPage(limit: 2);
      expect(first.items.map((m) => m.id), all.take(2).map((m) => m.id));
      expect(first.nextCursor, '2');

      final ids = [...first.items.map((m) => m.id)];
      String? cursor = first.nextCursor;
      while (cursor != null) {
        final page = await repo.fetchMovementPage(cursor: cursor, limit: 2);
        ids.addAll(page.items.map((m) => m.id));
        cursor = page.nextCursor;
      }
      expect(ids, all.map((m) => m.id));
    });

    test('pergerakan baru mencatat stok akhir (hapus → 0)', () async {
      final repo = InMemoryInventoryRepository(seed: const [], movementSeed: null, clock: now);
      final item = await repo.create(
        const InventoryItemInput(
          name: 'Kertas Struk',
          sku: 'KRT-80',
          category: 'Perlengkapan',
          unit: 'rol',
          stock: 10,
          minStock: 2,
          purchasePrice: 5000,
          unitPrice: 8000,
        ),
      );
      await repo.adjustStock(item.id, type: StockAdjustment.outbound, quantity: 3);
      await repo.adjustStock(item.id, type: StockAdjustment.inbound, quantity: 5);
      await repo.delete(item.id);

      final page = await repo.fetchMovementPage(limit: 10);
      expect(page.items.map((m) => (m.type, m.stockAfter)), [
        (StockMovementType.removed, 0),
        (StockMovementType.inbound, 12),
        (StockMovementType.outbound, 7),
        (StockMovementType.created, 10),
      ]);
    });
  });

  group('ListMovementFeed (repository tanpa paging)', () {
    test('of() memakai paging asli bila tersedia', () {
      final repo = InMemoryInventoryRepository();
      expect(identical(ListMovementFeed.of(repo), repo), isTrue);
      expect(ListMovementFeed.of(_PlainInventory(const [])), isA<ListMovementFeed>());
    });

    test('memotong fetchMovements per halaman dan meneruskan changes', () async {
      final plain = _PlainInventory([for (var i = 5; i >= 1; i--) _m('$i')]);
      final feed = ListMovementFeed.of(plain);

      final p1 = await feed.fetchMovementPage(limit: 2);
      final p2 = await feed.fetchMovementPage(cursor: p1.nextCursor, limit: 2);
      final p3 = await feed.fetchMovementPage(cursor: p2.nextCursor, limit: 2);

      expect([p1, p2, p3].map((p) => p.items.map((m) => m.id).join(',')), ['5,4', '3,2', '1']);
      expect(p3.hasMore, isFalse);
      expect(identical(feed.changes, plain.changes), isTrue);
    });

    test('cursor tidak valid → halaman pertama', () async {
      final feed = ListMovementFeed(_PlainInventory([_m('1')]));
      final page = await feed.fetchMovementPage(cursor: 'zzz', limit: 5);
      expect(page.items.single.id, '1');
    });
  });
}
