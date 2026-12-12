/// Model ringkasan Beranda dan kontrak sumber datanya.
///
/// UI hanya bergantung pada [DashboardRepository]; saat backend siap, cukup
/// sediakan implementasi berbasis API tanpa mengubah widget.
library;

import 'package:flutter/foundation.dart';

import '../../inventory/domain/stock_movement.dart';

/// Jenis aktivitas stok yang ditampilkan di "Aktivitas Terbaru".
enum StockActivityType {
  /// Barang masuk gudang.
  inbound,

  /// Barang keluar gudang.
  outbound,

  /// Barang baru ditambahkan ke inventaris.
  newItem,

  /// Barang dihapus dari inventaris.
  removed,
}

class StockActivity {
  const StockActivity({
    required this.itemName,
    required this.type,
    required this.quantity,
    required this.unit,
    required this.time,
    this.note,
    this.stockAfter,
  });

  /// Aktivitas untuk satu catatan pergerakan stok.
  factory StockActivity.fromMovement(StockMovement m) => StockActivity(
    itemName: m.itemName,
    type: switch (m.type) {
      StockMovementType.created => StockActivityType.newItem,
      StockMovementType.inbound => StockActivityType.inbound,
      StockMovementType.outbound => StockActivityType.outbound,
      StockMovementType.removed => StockActivityType.removed,
    },
    quantity: m.quantity,
    unit: m.unit,
    time: m.time,
    note: m.note,
    stockAfter: m.stockAfter,
  );

  final String itemName;
  final StockActivityType type;

  /// Jumlah positif; tanda (+/−) ditentukan oleh [type].
  final int quantity;
  final String unit;
  final DateTime time;

  /// Catatan pergerakan (mis. "Restok supplier"); `null` bila kosong.
  final String? note;

  /// Stok setelah aktivitas; `null` bila tidak diketahui.
  final int? stockAfter;
}

/// Pergerakan stok satu hari untuk grafik "Statistik Stok".
class DailyStockMovement {
  const DailyStockMovement({required this.date, required this.inbound, required this.outbound});

  final DateTime date;
  final int inbound;
  final int outbound;
}

class DashboardSummary {
  const DashboardSummary({
    required this.isDemo,
    required this.userName,
    required this.unreadNotificationCount,
    required this.totalItems,
    required this.newItemsThisMonth,
    required this.categoryCount,
    required this.activeCategoryCount,
    required this.lowStockCount,
    required this.assetValue,
    required this.assetValueUpdatedAt,
    required this.weeklyMovements,
    required this.recentActivities,
  });

  /// `true` bila data berasal dari contoh lokal, bukan server.
  final bool isDemo;
  final String userName;

  /// Menentukan titik merah pada tombol notifikasi.
  final int unreadNotificationCount;
  final int totalItems;

  /// Jumlah barang yang ditambahkan sejak awal bulan ini.
  final int newItemsThisMonth;
  final int categoryCount;
  final int activeCategoryCount;
  final int lowStockCount;

  /// Nilai aset dalam Rupiah.
  final int assetValue;
  final DateTime assetValueUpdatedAt;

  /// Tujuh hari terakhir, urut dari terlama ke hari ini.
  final List<DailyStockMovement> weeklyMovements;
  final List<StockActivity> recentActivities;
}

abstract interface class DashboardRepository {
  /// Memberi sinyal saat data sumber berubah sehingga ringkasan perlu dimuat ulang.
  Listenable get changes;

  Future<DashboardSummary> fetchSummary();
}
