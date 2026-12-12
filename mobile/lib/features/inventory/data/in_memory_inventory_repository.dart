import 'package:flutter/foundation.dart';

import '../domain/inventory_item.dart';
import '../domain/stock_movement.dart';
import 'demo_inventory_items.dart';

/// Repository inventaris di memori — berisi DATA DEMO dari [demoInventoryItems].
///
/// Satu instance hidup selama aplikasi berjalan (dibuat oleh router) dan
/// dipakai bersama oleh Inventaris dan Beranda. Tidak ada penyimpanan
/// permanen, API, atau database; data hilang saat aplikasi ditutup.
class InMemoryInventoryRepository extends ChangeNotifier implements InventoryRepository, StockMovementFeed {
  InMemoryInventoryRepository({
    List<InventoryItem> seed = demoInventoryItems,
    List<StockMovement> Function(DateTime now)? movementSeed = buildDemoMovements,
    DateTime Function() clock = DateTime.now,
  }) : _clock = clock,
       _items = List.of(seed),
       _movements = movementSeed == null ? [] : List.of(movementSeed(clock()));

  final DateTime Function() _clock;
  final List<InventoryItem> _items;
  final List<StockMovement> _movements;
  int _nextId = 1;

  @override
  bool get isDemo => true;

  @override
  Listenable get changes => this;

  String _newId(String prefix) => '$prefix-${_clock().microsecondsSinceEpoch}-${_nextId++}';

  int _indexOf(String id) {
    final index = _items.indexWhere((i) => i.id == id);
    if (index < 0) throw InventoryItemNotFoundException(id);
    return index;
  }

  void _ensureUniqueSku(String sku, {String? exceptId}) {
    final key = sku.trim().toLowerCase();
    if (_items.any((i) => i.id != exceptId && i.sku.toLowerCase() == key)) throw DuplicateSkuException(sku);
  }

  /// [item] = keadaan barang setelah pergerakan (penghapusan → stok akhir 0).
  void _record(InventoryItem item, StockMovementType type, int quantity, String? note) {
    _movements.add(
      StockMovement(
        id: _newId('mv'),
        itemId: item.id,
        itemName: item.name,
        unit: item.unit,
        type: type,
        quantity: quantity,
        time: _clock(),
        note: (note == null || note.trim().isEmpty) ? null : note.trim(),
        stockAfter: type == StockMovementType.removed ? 0 : item.stock,
      ),
    );
  }

  /// Foto akhir (bytes unggahan, path aset) setelah menerapkan [change] pada
  /// foto [previous] (`null` untuk barang baru).
  ///
  /// Bytes disimpan sebagai salinan yang tidak bisa diubah, sehingga data di
  /// repository tidak ikut berubah bila pemanggil mengubah array aslinya.
  static (Uint8List?, String?) _resolvePhoto(PhotoChange change, InventoryItem? previous) => switch (change) {
    KeepPhoto() => (previous?.photoBytes, previous?.imagePath),
    ReplacePhoto(:final bytes) => (Uint8List.fromList(bytes).asUnmodifiableView(), null),
    RemovePhoto() => (null, null),
  };

  InventoryItem _build(String id, InventoryItemInput input, {Uint8List? photoBytes, String? imagePath}) =>
      InventoryItem(
        id: id,
        name: input.name,
        sku: input.sku,
        category: input.category,
        stock: input.stock,
        unit: input.unit,
        minStock: input.minStock,
        unitPrice: input.unitPrice,
        purchasePrice: input.purchasePrice,
        barcode: input.barcode,
        description: input.description,
        imagePath: imagePath,
        photoBytes: photoBytes,
      );

  /// Salinan yang tidak bisa diubah agar data sumber aman.
  @override
  Future<List<InventoryItem>> fetchItems() async => List.unmodifiable(_items);

  @override
  Future<InventoryItem?> fetchItem(String id) async {
    for (final item in _items) {
      if (item.id == id) return item;
    }
    return null;
  }

  @override
  Future<InventoryItem> create(InventoryItemInput input) async {
    _ensureUniqueSku(input.sku);
    final (photoBytes, imagePath) = _resolvePhoto(input.photo, null);
    final item = _build(_newId('item'), input, photoBytes: photoBytes, imagePath: imagePath);
    _items.add(item);
    _record(item, StockMovementType.created, item.stock, 'Stok awal');
    notifyListeners();
    return item;
  }

  @override
  Future<InventoryItem> update(String id, InventoryItemInput input) async {
    final index = _indexOf(id);
    _ensureUniqueSku(input.sku, exceptId: id);
    final previous = _items[index];
    final (photoBytes, imagePath) = _resolvePhoto(input.photo, previous);
    final item = _build(id, input, photoBytes: photoBytes, imagePath: imagePath);
    _items[index] = item;
    final diff = item.stock - previous.stock;
    if (diff != 0) {
      _record(
        item,
        diff > 0 ? StockMovementType.inbound : StockMovementType.outbound,
        diff.abs(),
        'Koreksi stok saat ubah data',
      );
    }
    notifyListeners();
    return item;
  }

  @override
  Future<void> delete(String id) async {
    final index = _indexOf(id);
    final item = _items.removeAt(index);
    // Riwayat lama tetap disimpan; penghapusan dicatat sebagai pergerakan baru.
    _record(item, StockMovementType.removed, item.stock, 'Barang dihapus');
    notifyListeners();
  }

  @override
  Future<InventoryItem> adjustStock(
    String id, {
    required StockAdjustment type,
    required int quantity,
    String? note,
  }) async {
    if (quantity <= 0) throw ArgumentError.value(quantity, 'quantity', 'harus lebih dari 0');
    final index = _indexOf(id);
    final current = _items[index];
    if (type == StockAdjustment.outbound && quantity > current.stock) {
      throw InsufficientStockException(current.stock);
    }
    final item = current.copyWith(
      stock: type == StockAdjustment.inbound ? current.stock + quantity : current.stock - quantity,
    );
    _items[index] = item;
    _record(
      item,
      type == StockAdjustment.inbound ? StockMovementType.inbound : StockMovementType.outbound,
      quantity,
      note,
    );
    notifyListeners();
    return item;
  }

  @override
  Future<List<StockMovement>> fetchMovements({String? itemId}) async {
    final list = [
      for (final m in _movements)
        if (itemId == null || m.itemId == itemId) m,
    ];
    // Stabil: urutan pencatatan dipakai bila waktunya sama.
    final order = {for (var i = 0; i < _movements.length; i++) _movements[i].id: i};
    list.sort((a, b) {
      final byTime = b.time.compareTo(a.time);
      return byTime != 0 ? byTime : order[b.id]!.compareTo(order[a.id]!);
    });
    return List.unmodifiable(list);
  }

  /// Cursor = posisi (offset) di riwayat terurut.
  @override
  Future<StockMovementPage> fetchMovementPage({String? cursor, int limit = 30}) async =>
      pageOf(await fetchMovements(), cursor: cursor, limit: limit);
}

/// Memotong [all] (terbaru lebih dulu) menjadi satu halaman dengan cursor offset.
/// Cursor tidak valid dianggap halaman pertama.
StockMovementPage pageOf(List<StockMovement> all, {String? cursor, required int limit}) {
  final start = (int.tryParse(cursor ?? '') ?? 0).clamp(0, all.length);
  final end = (start + (limit < 1 ? 1 : limit)).clamp(0, all.length);
  return StockMovementPage(
    items: List.unmodifiable(all.sublist(start, end)),
    nextCursor: end < all.length ? '$end' : null,
  );
}
