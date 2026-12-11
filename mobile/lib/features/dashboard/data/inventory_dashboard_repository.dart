import 'package:flutter/foundation.dart';

import '../../inventory/domain/inventory_item.dart';
import '../../inventory/domain/stock_movement.dart';
import '../domain/dashboard_summary.dart';

/// Ringkasan Beranda yang dihitung langsung dari [InventoryRepository] —
/// sumber data yang sama dengan halaman Inventaris.
///
/// - Total barang & kategori: dari daftar barang.
/// - Stok menipis: barang berstatus menipis **atau** habis (perlu restok).
/// - Nilai aset: Σ stok × harga beli.
/// - Barang baru bulan ini, grafik 7 hari, dan aktivitas: dari riwayat stok.
class InventoryDashboardRepository implements DashboardRepository {
  const InventoryDashboardRepository({
    required this.inventory,
    this.userName = 'Pengguna Demo',
    this.currentUserName,
    this.clock = DateTime.now,
    this.activityLimit = 3,
  });

  final InventoryRepository inventory;

  /// Nama sapaan bila [currentUserName] tidak ada atau mengembalikan `null`.
  final String userName;

  /// Nama pengguna yang sedang masuk, dibaca setiap ringkasan dimuat.
  final String? Function()? currentUserName;
  final DateTime Function() clock;
  final int activityLimit;

  @override
  Listenable get changes => inventory.changes;

  @override
  Future<DashboardSummary> fetchSummary() async {
    final now = clock();
    final today = DateTime(now.year, now.month, now.day);
    final monthStart = DateTime(now.year, now.month);
    final items = await inventory.fetchItems();
    final movements = await inventory.fetchMovements(); // terbaru lebih dulu

    final categories = items.map((i) => i.category).toSet();
    final needRestock = items.where((i) => i.status != StockStatus.available).length;

    return DashboardSummary(
      isDemo: inventory.isDemo,
      userName: currentUserName?.call() ?? userName,
      unreadNotificationCount: needRestock,
      totalItems: items.length,
      newItemsThisMonth: movements
          .where((m) => m.type == StockMovementType.created && !m.time.isBefore(monthStart))
          .map((m) => m.itemId)
          .toSet()
          .length,
      categoryCount: categories.length,
      activeCategoryCount: categories.length,
      lowStockCount: needRestock,
      assetValue: items.fold(0, (sum, i) => sum + i.stock * i.purchasePrice),
      assetValueUpdatedAt: movements.isEmpty ? now : movements.first.time,
      weeklyMovements: [for (var d = 6; d >= 0; d--) _day(today.subtract(Duration(days: d)), movements)],
      recentActivities: [
        for (final m in movements.take(activityLimit))
          StockActivity(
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
          ),
      ],
    );
  }

  static DailyStockMovement _day(DateTime date, List<StockMovement> movements) {
    final next = date.add(const Duration(days: 1));
    var inbound = 0;
    var outbound = 0;
    for (final m in movements) {
      if (m.time.isBefore(date) || !m.time.isBefore(next)) continue;
      if (m.isIncoming) inbound += m.quantity;
      if (m.type == StockMovementType.outbound) outbound += m.quantity;
    }
    return DailyStockMovement(date: date, inbound: inbound, outbound: outbound);
  }
}
