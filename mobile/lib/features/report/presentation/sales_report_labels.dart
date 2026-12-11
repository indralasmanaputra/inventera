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

  /// Keterangan kartu transaksi untuk [summary]: [periodCaption], atau
  /// `Rentang 10 hari` untuk rentang "Pilih Tanggal".
  static String captionFor(SalesReportSummary summary) {
    final range = summary.customRange;
    return range == null ? periodCaption(summary.period) : 'Rentang ${AppFormatters.number(range.dayCount)} hari';
  }

  /// Keterangan kartu omzet: `Rata-rata Rp 526.833 per transaksi`.
  static String averageCaption(SalesReportSummary summary) => summary.isEmpty
      ? 'Belum ada transaksi pada periode ini'
      : 'Rata-rata ${AppFormatters.rupiah(summary.averageTransactionValue)} per transaksi';

  /// Catatan jujur untuk "Barang Terjual".
  static const String mixedUnitsNote =
      'Barang terjual menjumlahkan semua satuan (pcs, unit, rol) tanpa konversi, '
      'jadi angkanya hanya gambaran kasar.';

  // ── Grafik Penjualan ──────────────────────────────────────────────────────

  /// Sama dengan label hari di Beranda; disalin agar Laporan tidak bergantung
  /// pada kode presentasi fitur lain.
  static const List<String> _weekdays = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

  /// Subjudul kartu grafik.
  static String chartSubtitle(SalesBucketUnit unit) =>
      unit == SalesBucketUnit.day ? 'Omzet per hari' : 'Omzet per bulan';

  /// Nama bucket: per hari `24 Nov 2026`, per bulan `Nov 2026`.
  static String bucketName(SalesBucket bucket, SalesBucketUnit unit) => unit == SalesBucketUnit.day
      ? AppFormatters.date(bucket.start)
      : '${AppFormatters.monthShort(bucket.start.month)} ${bucket.start.year}';

  /// Bucket dengan omzet tertinggi (yang terbaru bila sama); `null` bila semua 0.
  static SalesBucket? peakBucket(List<SalesBucket> buckets) {
    SalesBucket? peak;
    for (final b in buckets) {
      if (b.revenue > 0 && (peak == null || b.revenue >= peak.revenue)) peak = b;
    }
    return peak;
  }

  /// Teks di header grafik: `Tertinggi Rp 1,49 Jt · 24 Nov` (per bulan: `· Nov 2026`).
  static String peakCaption(List<SalesBucket> buckets, SalesBucketUnit unit) {
    final peak = peakBucket(buckets);
    if (peak == null) return 'Belum ada omzet pada periode ini';
    final when = unit == SalesBucketUnit.day
        ? '${peak.start.day} ${AppFormatters.monthShort(peak.start.month)}'
        : bucketName(peak, unit);
    return 'Tertinggi ${AppFormatters.rupiahCompact(peak.revenue)} · $when';
  }

  /// Label sumbu X; `null` = tanpa label (agar tidak bertumpuk).
  ///
  /// - Per bulan: `Jan`, `Feb`, …
  /// - 7 Hari ([ReportPeriod.last7Days]): nama hari `Sen` … `Min`.
  /// - Periode harian lain (30 Hari, Bulan Ini — termasuk tanggal 1–7 yang
  ///   hanya punya ≤ 7 bucket): tanggal; nama bulan ditulis pada label pertama
  ///   dan saat bulan berganti (`26 Okt`, `31`, `5 Nov`, `10`, …).
  ///
  /// Label ditampilkan tiap [step] bucket ditambah bucket terakhir; label
  /// berkala yang terlalu dekat (< [step]) dengan bucket terakhir dilewati.
  static List<String?> axisLabels(
    List<SalesBucket> buckets,
    SalesBucketUnit unit, {
    required ReportPeriod period,
    int step = 1,
  }) {
    final n = buckets.length;
    if (n == 0) return const [];
    final last = n - 1;
    final s = step < 1 ? 1 : step;
    bool shown(int i) => i == last || (i % s == 0 && last - i >= s);

    final labels = List<String?>.filled(n, null);
    int? previousMonth;
    for (var i = 0; i < n; i++) {
      if (!shown(i)) continue;
      final d = buckets[i].start;
      if (unit == SalesBucketUnit.month) {
        labels[i] = AppFormatters.monthShort(d.month);
      } else if (period == ReportPeriod.last7Days) {
        labels[i] = _weekdays[d.weekday - 1];
      } else {
        labels[i] = previousMonth == d.month ? '${d.day}' : '${d.day} ${AppFormatters.monthShort(d.month)}';
        previousMonth = d.month;
      }
    }
    return labels;
  }

  /// Ringkasan untuk pembaca layar (grafik tidak interaktif).
  ///
  /// Total memakai [SalesReportSummary.revenue]; tidak dihitung ulang.
  static String chartSemantics(SalesReportSummary summary) {
    final unit = summary.bucketUnit;
    final what = unit == SalesBucketUnit.day ? 'per hari' : 'per bulan';
    final caption = captionFor(summary);
    final period = '${caption[0].toLowerCase()}${caption.substring(1)}';
    final head = 'Grafik omzet $what, $period';
    // "Belum ada transaksi" hanya bila memang tidak ada transaksi. Harga jual
    // boleh Rp 0, jadi bisa ada transaksi tanpa omzet sama sekali.
    if (summary.isEmpty) return '$head: belum ada transaksi.';
    final peak = peakBucket(summary.buckets);
    if (peak == null) {
      return '$head: belum ada omzet, ${AppFormatters.number(summary.transactionCount)} transaksi '
          'bernilai ${AppFormatters.rupiah(0)}.';
    }
    final idle = summary.buckets.where((b) => b.transactionCount == 0).length;
    final idleName = unit == SalesBucketUnit.day ? 'hari' : 'bulan';
    return '$head: total ${AppFormatters.rupiah(summary.revenue)}, '
        'tertinggi ${AppFormatters.rupiah(peak.revenue)} pada ${bucketName(peak, unit)}, '
        '${AppFormatters.number(idle)} $idleName tanpa transaksi.';
  }
}
