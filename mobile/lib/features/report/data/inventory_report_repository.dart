import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../inventory/domain/inventory_item.dart';
import '../../inventory/domain/stock_movement.dart';
import '../domain/report_summary.dart';

/// Laporan yang dihitung langsung dari [InventoryRepository] — sumber data
/// yang sama dengan Inventaris dan Beranda.
///
/// - Stok masuk: barang ditambahkan + stok masuk (sama seperti grafik Beranda).
/// - Stok keluar: pergerakan keluar; penghapusan barang tidak dihitung.
/// - Nilai inventaris: Σ stok × harga beli.
/// - Tren nilai: ESTIMASI per akhir minggu. Stok tiap barang yang masih ada
///   direkonstruksi mundur (stok sekarang − pergerakan setelah titik waktu),
///   dibatasi minimal 0, lalu dikalikan harga beli saat ini.
///
/// Rentang "Pilih Tanggal" ([fetchSummaryForRange]) hanya memengaruhi total
/// masuk/keluar; nilai inventaris & trennya selalu kondisi sekarang, sama
/// seperti pada periode tetap.
class InventoryReportRepository implements CustomRangeReportRepository {
  const InventoryReportRepository({required this.inventory, this.clock = DateTime.now, this.trendWeeks = 4});

  final InventoryRepository inventory;
  final DateTime Function() clock;

  /// Banyaknya titik mingguan pada grafik nilai inventaris.
  final int trendWeeks;

  @override
  Listenable get changes => inventory.changes;

  @override
  Future<ReportSummary> fetchSummary(ReportPeriod period) {
    final now = clock();
    return _summarize(period: period, start: period.startFrom(now), end: now, now: now);
  }

  @override
  Future<ReportSummary> fetchSummaryForRange(ReportDateRange range) => _summarize(
    // `period` tidak dipakai saat [customRange] ada; diisi nilai bawaan halaman.
    period: ReportPeriod.last30Days,
    customRange: range,
    start: range.startBound,
    end: range.endBound,
    now: clock(),
  );

  Future<ReportSummary> _summarize({
    required ReportPeriod period,
    required DateTime start,
    required DateTime end,
    required DateTime now,
    ReportDateRange? customRange,
  }) async {
    final items = await inventory.fetchItems();
    final movements = await inventory.fetchMovements();

    var inQty = 0, inCount = 0, outQty = 0, outCount = 0;
    for (final m in movements) {
      if (m.time.isBefore(start) || m.time.isAfter(end)) continue;
      if (m.isIncoming) {
        inQty += m.quantity;
        inCount++;
      } else if (m.type == StockMovementType.outbound) {
        outQty += m.quantity;
        outCount++;
      }
    }

    return ReportSummary(
      isDemo: inventory.isDemo,
      period: period,
      customRange: customRange,
      start: start,
      end: end,
      inbound: MovementTotal(quantity: inQty, transactionCount: inCount),
      outbound: MovementTotal(quantity: outQty, transactionCount: outCount),
      inventoryValue: _valueOf(items, const {}),
      valueTrend: [
        for (var w = trendWeeks - 1; w >= 0; w--) _estimateAt(now.subtract(Duration(days: 7 * w)), items, movements),
      ],
      lowStockItems: items.where((i) => i.status != StockStatus.available).toList()..sort(_byUrgency),
    );
  }

  /// Estimasi nilai pada [time] berdasarkan rekonstruksi stok.
  static InventoryValuePoint _estimateAt(DateTime time, List<InventoryItem> items, List<StockMovement> movements) {
    final netAfter = <String, int>{};
    for (final m in movements) {
      if (m.time.isAfter(time)) netAfter[m.itemId] = (netAfter[m.itemId] ?? 0) + _signed(m);
    }
    return InventoryValuePoint(time: time, value: _valueOf(items, netAfter));
  }

  /// Σ max(0, stok − perubahan setelahnya) × harga beli.
  static int _valueOf(List<InventoryItem> items, Map<String, int> netAfter) =>
      items.fold(0, (sum, i) => sum + math.max(0, i.stock - (netAfter[i.id] ?? 0)) * i.purchasePrice);

  /// Pengaruh pergerakan terhadap stok fisik.
  static int _signed(StockMovement m) => switch (m.type) {
    StockMovementType.created || StockMovementType.inbound => m.quantity,
    StockMovementType.outbound || StockMovementType.removed => -m.quantity,
  };

  /// Habis lebih dulu, lalu rasio stok/batas minimum terkecil, lalu nama.
  static int _byUrgency(InventoryItem a, InventoryItem b) {
    final byStatus = (b.status == StockStatus.out ? 1 : 0) - (a.status == StockStatus.out ? 1 : 0);
    if (byStatus != 0) return byStatus;
    double ratio(InventoryItem i) => i.minStock <= 0 ? 0 : i.stock / i.minStock;
    final byRatio = ratio(a).compareTo(ratio(b));
    return byRatio != 0 ? byRatio : a.name.compareTo(b.name);
  }
}
