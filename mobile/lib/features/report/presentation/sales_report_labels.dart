import '../../../core/utils/formatters.dart';
import '../domain/report_summary.dart';
import '../domain/sales_report_summary.dart';

/// Teks turunan untuk Laporan Penjualan (fungsi murni agar mudah diuji).
///
/// Rentang tanggal di header memakai `ReportLabels.periodRange` yang sama
/// dengan Laporan Stok.
abstract final class SalesReportLabels {
  /// Keterangan kartu transaksi: `30 hari terakhir`, `Bulan ini`, …
  ///
  /// Sengaja ringkas: caption kartu hanya satu baris dan di HP sempit
  /// (320–390 px) isi kartu hanya selebar ±106–141 px.
  static String periodCaption(ReportPeriod period) => switch (period) {
    ReportPeriod.last30Days => '30 hari terakhir',
    ReportPeriod.last7Days => '7 hari terakhir',
    ReportPeriod.thisMonth => 'Bulan ini',
    ReportPeriod.thisYear => 'Tahun ini',
  };

  /// Keterangan kartu omzet: `Rata-rata Rp 526.833 per transaksi`.
  static String averageCaption(SalesReportSummary summary) => summary.isEmpty
      ? 'Belum ada transaksi pada periode ini'
      : 'Rata-rata ${AppFormatters.rupiah(summary.averageTransactionValue)} per transaksi';

  /// Catatan jujur untuk "Barang Terjual".
  static const String mixedUnitsNote =
      'Barang terjual menjumlahkan semua satuan (pcs, unit, rol) tanpa konversi, '
      'jadi angkanya hanya gambaran kasar.';
}
