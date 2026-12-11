/// Model Laporan Stok dan kontrak sumber datanya.
///
/// UI hanya bergantung pada [ReportRepository]; saat backend siap, cukup
/// sediakan implementasi berbasis API tanpa mengubah widget.
library;

import 'package:flutter/foundation.dart';

import '../../inventory/domain/inventory_item.dart';
import 'report_date_range.dart';

export 'report_date_range.dart';

/// Periode laporan, urut sesuai pil di referensi (30 Hari terpilih bawaan).
enum ReportPeriod {
  /// 30 hari kalender terakhir, termasuk hari ini.
  last30Days('30 Hari'),

  /// 7 hari kalender terakhir, termasuk hari ini.
  last7Days('7 Hari'),

  /// Sejak tanggal 1 bulan berjalan.
  thisMonth('Bulan Ini'),

  /// Sejak 1 Januari tahun berjalan.
  thisYear('Tahun Ini');

  const ReportPeriod(this.label);

  final String label;

  /// Awal periode (pukul 00.00) relatif terhadap [now]; akhir periode = [now].
  DateTime startFrom(DateTime now) => switch (this) {
    // Konstruktor tanggal (bukan `subtract`) agar tetap pukul 00.00 lintas bulan.
    ReportPeriod.last30Days => DateTime(now.year, now.month, now.day - 29),
    ReportPeriod.last7Days => DateTime(now.year, now.month, now.day - 6),
    ReportPeriod.thisMonth => DateTime(now.year, now.month),
    ReportPeriod.thisYear => DateTime(now.year),
  };
}

/// Total pergerakan satu arah (masuk atau keluar) dalam periode.
class MovementTotal {
  const MovementTotal({required this.quantity, required this.transactionCount});

  /// Jumlah barang, selalu positif (semua satuan dijumlahkan).
  final int quantity;

  /// Banyaknya catatan pergerakan.
  final int transactionCount;
}

/// Nilai inventaris pada satu titik waktu.
class InventoryValuePoint {
  const InventoryValuePoint({required this.time, required this.value});

  final DateTime time;

  /// Rupiah. Titik sebelum "sekarang" adalah **estimasi** (lihat
  /// [ReportSummary.valueTrend]).
  final int value;
}

class ReportSummary {
  const ReportSummary({
    required this.isDemo,
    required this.period,
    required this.start,
    required this.end,
    required this.inbound,
    required this.outbound,
    required this.inventoryValue,
    required this.valueTrend,
    required this.lowStockItems,
    this.customRange,
  });

  /// `true` bila data berasal dari contoh lokal, bukan server.
  final bool isDemo;

  /// Periode tetap. Diabaikan bila [customRange] ada.
  final ReportPeriod period;

  /// Rentang "Pilih Tanggal"; `null` = memakai [period].
  final ReportDateRange? customRange;
  final DateTime start;
  final DateTime end;

  /// Barang ditambahkan + stok masuk dalam periode.
  final MovementTotal inbound;

  /// Stok keluar dalam periode.
  final MovementTotal outbound;

  /// Nilai inventaris saat ini: Σ stok × harga beli (bukan estimasi).
  final int inventoryValue;

  /// Nilai di akhir tiap minggu, terlama lebih dulu; titik terakhir = sekarang.
  ///
  /// Titik sebelumnya adalah ESTIMASI: stok direkonstruksi mundur dari riwayat
  /// pergerakan, lalu dikalikan harga beli SAAT INI. Perubahan harga dan barang
  /// yang sudah dihapus tidak tercermin, jadi ini bukan nilai historis akuntansi.
  final List<InventoryValuePoint> valueTrend;

  /// Barang menipis atau habis, paling mendesak lebih dulu.
  final List<InventoryItem> lowStockItems;

  /// Perubahan (%) dari titik pertama ke terakhir [valueTrend], mis. `-11.03`.
  /// `null` bila tidak dapat dihitung (kurang dari dua titik atau nilai awal 0).
  double? get valueChangePercent {
    if (valueTrend.length < 2) return null;
    final first = valueTrend.first.value;
    if (first == 0) return null;
    return (valueTrend.last.value - first) / first * 100;
  }
}

abstract interface class ReportRepository {
  /// Memberi sinyal saat data sumber berubah sehingga laporan perlu dimuat ulang.
  Listenable get changes;

  Future<ReportSummary> fetchSummary(ReportPeriod period);
}

/// Kemampuan opsional: laporan untuk rentang tanggal pilihan pengguna.
///
/// Terpisah dari [ReportRepository] agar implementasi lain (mis. palsu di
/// pengujian) tetap valid; halaman hanya menampilkan "Pilih Tanggal" bila
/// repository-nya mendukung.
abstract interface class CustomRangeReportRepository implements ReportRepository {
  Future<ReportSummary> fetchSummaryForRange(ReportDateRange range);
}
