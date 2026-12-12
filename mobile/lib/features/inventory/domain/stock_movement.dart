/// Catatan pergerakan stok.
///
/// Disimpan terpisah dari barang dan menyimpan salinan nama/satuan barang,
/// sehingga riwayat tetap utuh walaupun barangnya sudah dihapus.
library;

import 'package:flutter/foundation.dart';

enum StockMovementType {
  /// Barang baru ditambahkan (jumlah = stok awal).
  created,

  /// Stok masuk.
  inbound,

  /// Stok keluar.
  outbound,

  /// Barang dihapus dari inventaris (jumlah = sisa stok saat dihapus).
  removed,
}

class StockMovement {
  const StockMovement({
    required this.id,
    required this.itemId,
    required this.itemName,
    required this.unit,
    required this.type,
    required this.quantity,
    required this.time,
    this.note,
    this.stockAfter,
  });

  final String id;
  final String itemId;

  /// Nama barang saat pergerakan terjadi.
  final String itemName;
  final String unit;
  final StockMovementType type;

  /// Selalu positif; arah ditentukan oleh [type].
  final int quantity;
  final DateTime time;
  final String? note;

  /// Stok barang setelah pergerakan ini; `null` bila tidak diketahui
  /// (mis. riwayat contoh mode demo).
  final int? stockAfter;

  /// Pergerakan yang menambah stok fisik (untuk grafik "Masuk").
  bool get isIncoming => type == StockMovementType.created || type == StockMovementType.inbound;
}

/// Satu halaman riwayat pergerakan (terbaru lebih dulu).
class StockMovementPage {
  const StockMovementPage({required this.items, this.nextCursor});

  final List<StockMovement> items;

  /// Penanda halaman berikutnya; `null` = sudah halaman terakhir.
  final String? nextCursor;

  bool get hasMore => nextCursor != null;
}

/// Riwayat pergerakan stok semua barang, diambil per halaman.
abstract interface class StockMovementFeed {
  /// Memberi sinyal setiap kali riwayat berubah.
  Listenable get changes;

  /// Halaman berikutnya setelah [cursor] (`null` = halaman pertama), maksimal [limit] baris.
  Future<StockMovementPage> fetchMovementPage({String? cursor, int limit});
}
