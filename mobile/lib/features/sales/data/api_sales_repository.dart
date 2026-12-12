import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../domain/cart.dart';
import '../domain/sale.dart';
import '../domain/sales_repository.dart';

/// Penjualan lewat backend Inventera (`/sales`).
///
/// Checkout bersifat atomic di server (satu transaksi database: validasi
/// semua barang, simpan transaksi, kurangi stok, catat pergerakan). Harga
/// selalu diambil server dari data terbaru; keranjang hanya mengirim
/// `productId` + `quantity`.
///
/// **Idempotency-Key**: setiap checkout baru memakai UUID v4 baru. Bila
/// checkout gagal dengan hasil yang tidak pasti (jaringan putus, timeout,
/// 5xx) lalu keranjang yang SAMA dikirim lagi, key yang sama dipakai ulang
/// sehingga server mengembalikan transaksi yang mungkin sudah tersimpan,
/// bukan mencatatnya dua kali. Keberhasilan atau penolakan pasti (4xx)
/// melupakan key tersebut.
class ApiSalesRepository extends ChangeNotifier implements SalesRepository {
  ApiSalesRepository({required this.client, this.onStockChanged, String Function()? keyGenerator})
    : _newKey = keyGenerator ?? uuidV4;

  final ApiClient client;

  /// Dipanggil setelah checkout tersimpan: stok di server sudah berkurang,
  /// jadi Inventaris/Beranda/Penjualan perlu memuat ulang.
  final VoidCallback? onStockChanged;

  final String Function() _newKey;

  /// Key & isi checkout terakhir yang hasilnya belum pasti.
  String? _pendingKey;
  String? _pendingFingerprint;

  /// Batas aman jumlah halaman riwayat yang diambil sekaligus (× [pageSize]).
  static const int maxPages = 50;
  static const int pageSize = 200;

  @override
  bool get isDemo => false;

  @override
  Listenable get changes => this;

  /// Seluruh riwayat (terbaru lebih dulu), diambil per halaman cursor.
  @override
  Future<List<Sale>> fetchSales() async {
    final result = <Sale>[];
    String? cursor;
    for (var page = 0; page < maxPages; page++) {
      final json = _map(await client.get('/sales', query: {'limit': '$pageSize', 'cursor': cursor ?? ''}));
      final items = json['items'];
      if (items is! List) throw const InvalidResponseException();
      result.addAll(items.map(parseSale));
      cursor = json['nextCursor'] is String ? json['nextCursor'] as String : null;
      if (cursor == null) break;
    }
    return List.unmodifiable(result);
  }

  @override
  Future<Sale?> fetchSale(String id) async {
    try {
      return parseSale(_map(await client.get('/sales/${Uri.encodeComponent(id)}'))['sale']);
    } on ApiException catch (e) {
      if (e.code == ApiErrorCodes.saleNotFound) return null;
      rethrow;
    }
  }

  @override
  Future<Sale> checkout(Cart cart, {String? note}) async {
    if (cart.isEmpty) throw const EmptyCartException();

    final trimmed = note?.trim();
    final body = <String, Object?>{
      'items': [
        for (final line in cart.lines) {'productId': line.item.id, 'quantity': line.quantity},
      ],
      if (trimmed != null && trimmed.isNotEmpty) 'note': trimmed,
    };
    final fingerprint = jsonEncode(body);
    final key = (_pendingKey != null && _pendingFingerprint == fingerprint) ? _pendingKey! : _newKey();
    _pendingKey = key;
    _pendingFingerprint = fingerprint;

    final Object? json;
    try {
      json = await client.send('POST', '/sales', body: body, headers: {'Idempotency-Key': key});
    } catch (e) {
      if (!_isUncertain(e)) _forgetPending();
      rethrow;
    }
    _forgetPending();

    final sale = parseSale(_map(json)['sale']);
    notifyListeners();
    onStockChanged?.call();
    return sale;
  }

  /// Hasil checkout tidak pasti: transaksi mungkin sudah tersimpan di server.
  static bool _isUncertain(Object error) =>
      error is NetworkException ||
      error is InvalidResponseException ||
      (error is ApiException && error is! SessionExpiredException && error.statusCode >= 500);

  void _forgetPending() {
    _pendingKey = null;
    _pendingFingerprint = null;
  }

  // ------------------------------------------------------------------ JSON

  /// JSON Sale dari server (lihat backend `sale.mapper.js`).
  static Sale parseSale(Object? json) {
    final map = _map(json);
    final time = map['time'] is String ? DateTime.tryParse(map['time'] as String) : null;
    final rawLines = map['lines'];
    if (map['id'] == null || map['number'] is! String || time == null || rawLines is! List || rawLines.isEmpty) {
      throw const InvalidResponseException();
    }
    final note = map['note'];
    return Sale(
      id: map['id'].toString(),
      number: map['number'] as String,
      time: time.toLocal(),
      lines: [for (final line in rawLines) parseLine(line)],
      note: note is String && note.isNotEmpty ? note : null,
    );
  }

  static SaleLine parseLine(Object? json) {
    final map = _map(json);
    String text(String key) => map[key] is String ? map[key] as String : throw const InvalidResponseException();
    int integer(String key) => map[key] is num ? (map[key] as num).toInt() : throw const InvalidResponseException();
    final photoUrl = map['photoUrl'];
    return SaleLine(
      itemId: map['itemId']?.toString() ?? (throw const InvalidResponseException()),
      itemName: text('itemName'),
      sku: text('sku'),
      unit: text('unit'),
      unitPrice: integer('unitPrice'),
      quantity: integer('quantity'),
      // Foto barang saat ini; null bila tanpa foto/dihapus (opsional, server lama tidak mengirimnya).
      photoUrl: photoUrl is String && photoUrl.isNotEmpty ? photoUrl : null,
    );
  }

  static Map<String, dynamic> _map(Object? json) =>
      json is Map<String, dynamic> ? json : throw const InvalidResponseException();

  static final Random _random = Random.secure();

  /// UUID versi 4 acak, mis. `3f2b8c1e-9a4d-4f6e-b2c1-0d9e8f7a6b5c`.
  static String uuidV4() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // versi 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // varian RFC 4122
    final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')].join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
