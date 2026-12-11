/// Model Laporan Penjualan dan kontrak sumber datanya.
///
/// UI hanya bergantung pada [SalesReportRepository]; saat backend siap, cukup
/// sediakan implementasi berbasis API tanpa mengubah widget. Periode memakai
/// [ReportPeriod] yang sama dengan Laporan Stok.
library;

import 'package:flutter/foundation.dart';

import '../../sales/domain/sale.dart';
import 'report_summary.dart';

/// Satuan waktu satu batang grafik penjualan.
enum SalesBucketUnit {
  /// Per hari — 7 Hari, 30 Hari, dan Bulan Ini.
  day,

  /// Per bulan — Tahun Ini.
  month,
}

/// Total penjualan dalam satu hari atau satu bulan.
class SalesBucket {
  const SalesBucket({
    required this.start,
    required this.revenue,
    required this.transactionCount,
    required this.quantity,
  });

  /// Awal bucket pukul 00.00: tanggal (per hari) atau tanggal 1 (per bulan).
  final DateTime start;

  /// Omzet (Rupiah).
  final int revenue;

  final int transactionCount;

  /// Barang terjual (semua satuan dijumlahkan).
  final int quantity;
}

/// Satu produk di daftar produk terlaris.
///
/// Nama, SKU, dan satuan diambil dari snapshot transaksi TERBARU yang memuat
/// produk ini, sehingga tetap tersedia walau barang diubah atau dihapus.
class TopProduct {
  const TopProduct({
    required this.itemId,
    required this.itemName,
    required this.sku,
    required this.unit,
    required this.quantity,
    required this.revenue,
  });

  final String itemId;
  final String itemName;
  final String sku;
  final String unit;

  /// Jumlah terjual dalam satuan [unit].
  final int quantity;

  /// Σ subtotal produk ini (Rupiah).
  final int revenue;
}

class SalesReportSummary {
  const SalesReportSummary({
    required this.isDemo,
    required this.period,
    required this.start,
    required this.end,
    required this.revenue,
    required this.transactionCount,
    required this.itemsSold,
    required this.bucketUnit,
    required this.buckets,
    required this.topProducts,
    required this.recentSales,
    this.customRange,
  });

  /// `true` bila data berasal dari penyimpanan lokal, bukan server.
  final bool isDemo;

  /// Periode tetap. Diabaikan bila [customRange] ada.
  final ReportPeriod period;

  /// Rentang "Pilih Tanggal"; `null` = memakai [period].
  final ReportDateRange? customRange;

  /// Awal periode (pukul 00.00), dari [ReportPeriod.startFrom] atau [customRange].
  final DateTime start;

  /// Akhir periode = waktu laporan dibuat, atau akhir hari [ReportDateRange.end].
  final DateTime end;

  /// Total omzet: Σ total transaksi dalam periode (Rupiah, dari snapshot).
  final int revenue;

  final int transactionCount;

  /// Total barang terjual. Satuan berbeda (pcs, unit, rol) DIJUMLAHKAN begitu
  /// saja — sama seperti total "unit" di Laporan Stok — jadi ini angka kasar.
  final int itemsSold;

  final SalesBucketUnit bucketUnit;

  /// Semua hari/bulan dalam periode, terlama lebih dulu, termasuk yang nol.
  final List<SalesBucket> buckets;

  /// Paling banyak terjual lebih dulu (jumlah, lalu omzet, lalu nama).
  /// Perbandingan jumlah tidak memperhitungkan perbedaan satuan.
  final List<TopProduct> topProducts;

  /// Transaksi terbaru dalam periode, terbaru lebih dulu.
  final List<Sale> recentSales;

  /// Rata-rata nilai transaksi (Rupiah, dibulatkan); 0 bila belum ada transaksi.
  int get averageTransactionValue => transactionCount == 0 ? 0 : (revenue / transactionCount).round();

  /// Tidak ada transaksi dalam periode.
  bool get isEmpty => transactionCount == 0;
}

abstract interface class SalesReportRepository {
  /// Memberi sinyal saat transaksi baru tersimpan sehingga laporan perlu dimuat ulang.
  Listenable get changes;

  Future<SalesReportSummary> fetchSummary(ReportPeriod period);
}

/// Kemampuan opsional: Laporan Penjualan untuk rentang tanggal pilihan pengguna
/// (lihat [CustomRangeReportRepository]).
abstract interface class CustomRangeSalesReportRepository implements SalesReportRepository {
  Future<SalesReportSummary> fetchSummaryForRange(ReportDateRange range);
}
