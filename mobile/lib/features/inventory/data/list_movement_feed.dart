import 'package:flutter/foundation.dart';

import '../domain/inventory_item.dart';
import '../domain/stock_movement.dart';
import 'in_memory_inventory_repository.dart';

/// [StockMovementFeed] untuk repository yang tidak mendukung paging:
/// mengambil seluruh riwayat lewat [InventoryRepository.fetchMovements] lalu
/// memotongnya per halaman (cursor offset).
class ListMovementFeed implements StockMovementFeed {
  const ListMovementFeed(this.repository);

  final InventoryRepository repository;

  /// Feed bawaan untuk [repository]: paging aslinya bila ada, selain itu adapter ini.
  static StockMovementFeed of(InventoryRepository repository) =>
      repository is StockMovementFeed ? repository as StockMovementFeed : ListMovementFeed(repository);

  @override
  Listenable get changes => repository.changes;

  @override
  Future<StockMovementPage> fetchMovementPage({String? cursor, int limit = 30}) async =>
      pageOf(await repository.fetchMovements(), cursor: cursor, limit: limit);
}
