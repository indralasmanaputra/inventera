import 'package:flutter/foundation.dart';

import '../../sales/domain/sale.dart';
import '../../sales/domain/sales_repository.dart';
import '../domain/report_summary.dart';
import '../domain/sales_report_summary.dart';

/// Laporan Penjualan yang dihitung langsung dari riwayat [SalesRepository].
///
/// - Periode: [ReportPeriod.startFrom] s.d. sekarang, sama dengan Laporan Stok
///   (transaksi tepat di awal periode dan tepat "sekarang" ikut dihitung).
/// - Omzet, harga, nama, SKU, dan satuan: dari snapshot transaksi, bukan dari
///   data inventaris saat ini.
/// - Grafik: per hari (7 Hari, 30 Hari, Bulan Ini) atau per bulan (Tahun Ini);
///   hari/bulan tanpa transaksi tetap ada dengan nilai 0.
/// - Tidak ada data contoh: riwayat kosong menghasilkan laporan bernilai nol.
/// - Rentang "Pilih Tanggal" ([fetchSummaryForRange]): 00.00 tanggal mulai s.d.
///   akhir hari tanggal sampai; grafik per hari sampai [maxDailyBucketDays]
///   hari, lebih panjang dari itu per bulan.
class SalesHistoryReportRepository implements CustomRangeSalesReportRepository {
  const SalesHistoryReportRepository({
    required this.sales,
    this.clock = DateTime.now,
    this.topProductLimit = 5,
    this.recentSaleLimit = 10,
  });

  final SalesRepository sales;
  final DateTime Function() clock;
  final int topProductLimit;
  final int recentSaleLimit;

  @override
  Listenable get changes => sales.changes;

  /// Rentang custom terpanjang yang grafiknya masih per hari (±2 bulan).
  static const int maxDailyBucketDays = 62;

  @override
  Future<SalesReportSummary> fetchSummary(ReportPeriod period) {
    final now = clock();
    return _summarize(
      period: period,
      start: period.startFrom(now),
      end: now,
      unit: period == ReportPeriod.thisYear ? SalesBucketUnit.month : SalesBucketUnit.day,
    );
  }

  @override
  Future<SalesReportSummary> fetchSummaryForRange(ReportDateRange range) => _summarize(
    // `period` tidak dipakai saat [customRange] ada; diisi nilai bawaan halaman.
    period: ReportPeriod.last30Days,
    customRange: range,
    start: range.startBound,
    end: range.endBound,
    unit: range.dayCount <= maxDailyBucketDays ? SalesBucketUnit.day : SalesBucketUnit.month,
  );

  Future<SalesReportSummary> _summarize({
    required ReportPeriod period,
    required DateTime start,
    required DateTime end,
    required SalesBucketUnit unit,
    ReportDateRange? customRange,
  }) async {
    final all = await sales.fetchSales();

    // Terbaru lebih dulu. List.sort tidak stabil, jadi urutan dari repository
    // (yang sudah terbaru lebih dulu) dipakai sebagai penentu bila waktunya sama.
    final order = {for (var i = 0; i < all.length; i++) all[i].id: i};
    final inPeriod =
        [
          for (final s in all)
            if (!s.time.isBefore(start) && !s.time.isAfter(end)) s,
        ]..sort((a, b) {
          final byTime = b.time.compareTo(a.time);
          return byTime != 0 ? byTime : order[a.id]!.compareTo(order[b.id]!);
        });

    return SalesReportSummary(
      isDemo: sales.isDemo,
      period: period,
      customRange: customRange,
      start: start,
      end: end,
      revenue: inPeriod.fold(0, (sum, s) => sum + s.total),
      transactionCount: inPeriod.length,
      itemsSold: inPeriod.fold(0, (sum, s) => sum + s.totalQuantity),
      bucketUnit: unit,
      buckets: _buckets(inPeriod, start, end, unit),
      topProducts: _topProducts(inPeriod),
      recentSales: List.unmodifiable(inPeriod.take(recentSaleLimit)),
    );
  }

  /// Semua hari/bulan dari [start] s.d. [end], terlama lebih dulu.
  static List<SalesBucket> _buckets(List<Sale> sales, DateTime start, DateTime end, SalesBucketUnit unit) {
    // Konstruktor tanggal (bukan `add(Duration)`) agar tetap pukul 00.00 lintas
    // bulan; bulan ke-13 otomatis menjadi Januari tahun berikutnya.
    final starts = <DateTime>[];
    if (unit == SalesBucketUnit.month) {
      final last = DateTime(end.year, end.month);
      for (var m = DateTime(start.year, start.month); !m.isAfter(last); m = DateTime(m.year, m.month + 1)) {
        starts.add(m);
      }
    } else {
      final lastDay = DateTime(end.year, end.month, end.day);
      final firstDay = DateTime(start.year, start.month, start.day);
      for (var d = firstDay; !d.isAfter(lastDay); d = DateTime(d.year, d.month, d.day + 1)) {
        starts.add(d);
      }
    }

    DateTime keyOf(DateTime t) =>
        unit == SalesBucketUnit.month ? DateTime(t.year, t.month) : DateTime(t.year, t.month, t.day);
    final index = {for (var i = 0; i < starts.length; i++) starts[i]: i};
    final revenue = List.filled(starts.length, 0);
    final count = List.filled(starts.length, 0);
    final quantity = List.filled(starts.length, 0);
    for (final s in sales) {
      final i = index[keyOf(s.time)];
      if (i == null) continue;
      revenue[i] += s.total;
      count[i]++;
      quantity[i] += s.totalQuantity;
    }
    return List.unmodifiable([
      for (var i = 0; i < starts.length; i++)
        SalesBucket(start: starts[i], revenue: revenue[i], transactionCount: count[i], quantity: quantity[i]),
    ]);
  }

  /// Dikelompokkan per itemId; [newestFirst] menentukan snapshot nama/SKU/satuan.
  List<TopProduct> _topProducts(List<Sale> newestFirst) {
    final snapshot = <String, SaleLine>{};
    final quantity = <String, int>{};
    final revenue = <String, int>{};
    for (final sale in newestFirst) {
      for (final line in sale.lines) {
        snapshot.putIfAbsent(line.itemId, () => line);
        quantity[line.itemId] = (quantity[line.itemId] ?? 0) + line.quantity;
        revenue[line.itemId] = (revenue[line.itemId] ?? 0) + line.subtotal;
      }
    }
    final products = [
      for (final MapEntry(key: id, value: line) in snapshot.entries)
        TopProduct(
          itemId: id,
          itemName: line.itemName,
          sku: line.sku,
          unit: line.unit,
          quantity: quantity[id]!,
          revenue: revenue[id]!,
        ),
    ]..sort(_bySales);
    return List.unmodifiable(products.take(topProductLimit));
  }

  /// Jumlah terbesar, lalu omzet terbesar, lalu nama A–Z (lalu itemId agar pasti).
  static int _bySales(TopProduct a, TopProduct b) {
    final byQuantity = b.quantity.compareTo(a.quantity);
    if (byQuantity != 0) return byQuantity;
    final byRevenue = b.revenue.compareTo(a.revenue);
    if (byRevenue != 0) return byRevenue;
    final byName = a.itemName.toLowerCase().compareTo(b.itemName.toLowerCase());
    return byName != 0 ? byName : a.itemId.compareTo(b.itemId);
  }
}
