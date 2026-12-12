import 'package:flutter/foundation.dart';

import '../domain/inventory_filter.dart';

/// Permintaan "buka Inventaris dengan filter status stok X" dari halaman lain
/// (mis. lonceng Beranda → Perlu Restok).
///
/// Tab Inventaris hidup terus di shell, jadi filter tidak dikirim lewat URL
/// (ketukan kedua dengan URL yang sama tidak akan diterapkan ulang). Setiap
/// [request] memberi sinyal; [InventoryPage] mengambilnya dengan [take] —
/// juga saat halamannya baru dibuat (tab belum pernah dibuka).
class InventoryFilterRequest extends ChangeNotifier {
  StockFilter? _pending;

  /// Meminta Inventaris menampilkan barang dengan status [stock].
  void request(StockFilter stock) {
    _pending = stock;
    notifyListeners();
  }

  /// Permintaan yang belum diterapkan, lalu dikosongkan; `null` bila tidak ada.
  StockFilter? take() {
    final pending = _pending;
    _pending = null;
    return pending;
  }
}
