import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../domain/inventory_filter.dart';
import '../domain/inventory_item.dart';
import '../domain/stock_movement.dart';

/// Inventaris dari backend Inventera (`/products`, `/categories`,
/// `/stock-movements`).
///
/// Galat server sudah dipetakan [ApiClient] ke exception domain
/// ([DuplicateSkuException], [DuplicateBarcodeException],
/// [InsufficientStockException], [StockConflictException],
/// [InventoryItemNotFoundException]). Setiap penulisan yang berhasil memberi
/// sinyal [changes] agar Inventaris, Detail, Beranda, dan Laporan memuat ulang.
class ApiInventoryRepository extends ChangeNotifier
    implements InventoryRepository, InventoryCatalog, StockMovementFeed {
  ApiInventoryRepository({required this.client});

  final ApiClient client;

  /// Batas aman jumlah halaman riwayat yang diambil sekaligus (× [movementPageSize]).
  static const int maxMovementPages = 50;
  static const int movementPageSize = 200;

  @override
  bool get isDemo => false;

  @override
  Listenable get changes => this;

  /// Memberi sinyal [changes] untuk perubahan stok yang terjadi di luar
  /// repository ini, mis. checkout lewat `POST /sales`.
  void markChanged() => notifyListeners();

  // ------------------------------------------------------------------- Baca

  /// [query] diteruskan ke server (`q`, `category`, `status`, `sort`);
  /// bawaan = semua barang dalam urutan tercatat.
  @override
  Future<List<InventoryItem>> fetchItems({InventoryQuery query = const InventoryQuery()}) async {
    final json = await client.get('/products', query: queryParameters(query));
    return [for (final item in _list(json, 'items')) parseItem(item)];
  }

  /// Parameter URL untuk [query]; kriteria bawaan tidak dikirim.
  static Map<String, String> queryParameters(InventoryQuery query) => {
    'q': query.text.trim(),
    'category': query.category ?? '',
    'status': query.stock == StockFilter.all ? '' : query.stock.name,
    'sort': query.sort == InventorySort.recorded ? '' : query.sort.name,
  };

  @override
  Future<InventoryItem?> fetchItem(String id) async {
    try {
      return parseItem(_map(await client.get(_product(id)))['item']);
    } on InventoryItemNotFoundException {
      return null;
    }
  }

  @override
  Future<List<String>> fetchCategories() async {
    final json = await client.get('/categories');
    return [
      for (final c in _list(json, 'items'))
        if (c is Map && c['name'] is String) c['name'] as String,
    ];
  }

  @override
  Future<InventoryItem?> findByCode(String code) async {
    try {
      return parseItem(_map(await client.get('/products/lookup', query: {'code': code.trim()}))['item']);
    } on InventoryItemNotFoundException {
      return null;
    }
  }

  /// Seluruh riwayat (terbaru lebih dulu), diambil per halaman cursor.
  @override
  Future<List<StockMovement>> fetchMovements({String? itemId}) async {
    final result = <StockMovement>[];
    String? cursor;
    for (var page = 0; page < maxMovementPages; page++) {
      final json = _map(
        await client.get(
          '/stock-movements',
          query: {'productId': itemId ?? '', 'limit': '$movementPageSize', 'cursor': cursor ?? ''},
        ),
      );
      result.addAll(_list(json, 'items').map(parseMovement));
      cursor = json['nextCursor'] is String ? json['nextCursor'] as String : null;
      if (cursor == null) break;
    }
    return List.unmodifiable(result);
  }

  /// Satu halaman `GET /stock-movements` (semua barang); [limit] dibatasi 1–[movementPageSize].
  @override
  Future<StockMovementPage> fetchMovementPage({String? cursor, int limit = 30}) async {
    final json = _map(
      await client.get(
        '/stock-movements',
        query: {'limit': '${limit.clamp(1, movementPageSize)}', 'cursor': cursor ?? ''},
      ),
    );
    final next = json['nextCursor'];
    return StockMovementPage(
      items: List.unmodifiable(_list(json, 'items').map(parseMovement)),
      nextCursor: next is String && next.isNotEmpty ? next : null,
    );
  }

  // ------------------------------------------------------------------ Tulis

  @override
  Future<InventoryItem> create(InventoryItemInput input) async {
    final created = parseItem(_map(await client.post('/products', body: _body(input)))['item']);
    notifyListeners();
    return _applyPhoto(created, input.photo);
  }

  @override
  Future<InventoryItem> update(String id, InventoryItemInput input) async {
    // Tanpa expectedStock dari form, stok saat ini dipakai (perlindungan lost update berkurang).
    final expected = input.expectedStock ?? (await fetchItem(id))?.stock;
    if (expected == null) throw InventoryItemNotFoundException(id);
    final updated = parseItem(
      _map(await client.put(_product(id), body: {..._body(input), 'expectedStock': expected}))['item'],
    );
    notifyListeners();
    return _applyPhoto(updated, input.photo);
  }

  @override
  Future<void> delete(String id) async {
    await client.delete(_product(id));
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
    final trimmed = note?.trim();
    final json = await client.post(
      '${_product(id)}/stock-adjustments',
      body: {'type': type.name, 'quantity': quantity, 'note': (trimmed == null || trimmed.isEmpty) ? null : trimmed},
    );
    final item = parseItem(_map(json)['item']);
    notifyListeners();
    return item;
  }

  /// Menerapkan perubahan foto setelah data barang tersimpan.
  Future<InventoryItem> _applyPhoto(InventoryItem item, PhotoChange change) async {
    try {
      final json = switch (change) {
        KeepPhoto() => null,
        ReplacePhoto(:final bytes) => await client.sendMultipart(
          'PUT',
          '${_product(item.id)}/photo',
          field: 'photo',
          bytes: bytes,
          filename: _isPng(bytes) ? 'photo.png' : 'photo.jpg',
        ),
        // Barang tanpa foto tidak perlu dihapus fotonya (server juga idempoten).
        RemovePhoto() => item.photoUrl == null ? null : await client.delete('${_product(item.id)}/photo'),
      };
      if (json == null) return item;
      final withPhoto = parseItem(_map(json)['item']);
      notifyListeners();
      return withPhoto;
    } on SessionExpiredException {
      rethrow;
    } catch (e) {
      throw PhotoSaveFailedException(item, e.toString());
    }
  }

  // ------------------------------------------------------------------ JSON

  /// JSON InventoryItem dari server (lihat backend `product.mapper.js`).
  static InventoryItem parseItem(Object? json) {
    final map = _map(json);
    String text(String key) => map[key] is String ? map[key] as String : throw const InvalidResponseException();
    int integer(String key) => map[key] is num ? (map[key] as num).toInt() : throw const InvalidResponseException();
    String? optional(String key) => map[key] is String && (map[key] as String).isNotEmpty ? map[key] as String : null;

    return InventoryItem(
      id: map['id']?.toString() ?? (throw const InvalidResponseException()),
      name: text('name'),
      sku: text('sku'),
      category: text('category'),
      stock: integer('stock'),
      unit: text('unit'),
      minStock: integer('minStock'),
      unitPrice: integer('unitPrice'),
      purchasePrice: integer('purchasePrice'),
      barcode: optional('barcode'),
      description: optional('description'),
      photoUrl: optional('photoUrl'),
    );
  }

  /// JSON StockMovement dari server (lihat backend `stockMovement.mapper.js`).
  static StockMovement parseMovement(Object? json) {
    final map = _map(json);
    final type = StockMovementType.values.asNameMap()[map['type']];
    final time = map['time'] is String ? DateTime.tryParse(map['time'] as String) : null;
    final quantity = map['quantity'];
    if (type == null || time == null || quantity is! num || map['itemName'] is! String) {
      throw const InvalidResponseException();
    }
    final note = map['note'];
    final stockAfter = map['stockAfter'];
    return StockMovement(
      id: map['id'].toString(),
      itemId: map['itemId'].toString(),
      itemName: map['itemName'] as String,
      unit: map['unit']?.toString() ?? '',
      type: type,
      quantity: quantity.toInt(),
      time: time.toLocal(),
      note: note is String && note.isNotEmpty ? note : null,
      stockAfter: stockAfter is num ? stockAfter.toInt() : null,
    );
  }

  static Map<String, Object?> _body(InventoryItemInput input) {
    String? blank(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
    return {
      'name': input.name,
      'sku': input.sku,
      'barcode': blank(input.barcode),
      'category': input.category,
      'unit': input.unit,
      'stock': input.stock,
      'minStock': input.minStock,
      'purchasePrice': input.purchasePrice,
      'unitPrice': input.unitPrice,
      'description': blank(input.description),
    };
  }

  static String _product(String id) => '/products/${Uri.encodeComponent(id)}';

  static bool _isPng(Uint8List bytes) =>
      bytes.length >= 4 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47;

  static Map<String, dynamic> _map(Object? json) =>
      json is Map<String, dynamic> ? json : throw const InvalidResponseException();

  static List<Object?> _list(Object? json, String key) {
    final list = _map(json)[key];
    return list is List ? list : throw const InvalidResponseException();
  }
}
