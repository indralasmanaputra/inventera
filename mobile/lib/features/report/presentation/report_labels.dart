import 'package:intl/intl.dart';

import '../../../core/utils/formatters.dart';
import '../domain/report_summary.dart';

/// Teks turunan untuk Laporan (fungsi murni agar mudah diuji).
abstract final class ReportLabels {
  static final NumberFormat _percent = NumberFormat('#,##0.0', 'id_ID');

  /// Rentang periode untuk pil tanggal di header:
  /// Tahun Ini → `2026`, Bulan Ini → `Nov 2026`, 7/30 hari → `18–24 Nov`
  /// atau `26 Okt – 24 Nov` (tahun ditulis bila rentang melewati pergantian tahun).
  static String periodRange(ReportPeriod period, DateTime start, DateTime end) {
    String m(DateTime d) => AppFormatters.monthShort(d.month);
    return switch (period) {
      ReportPeriod.thisYear => '${end.year}',
      ReportPeriod.thisMonth => '${m(end)} ${end.year}',
      _ when start.year != end.year => '${AppFormatters.date(start)} – ${AppFormatters.date(end)}',
      _ when start.month != end.month => '${start.day} ${m(start)} – ${end.day} ${m(end)}',
      _ => '${start.day}–${end.day} ${m(end)}',
    };
  }

  /// Label chip rentang tanggal custom.
  static const String customChip = 'Pilih Tanggal';

  /// Rentang "Pilih Tanggal": `1 Des – 10 Des 2026`, satu hari `5 Des 2026`,
  /// lintas tahun `28 Des 2025 – 3 Jan 2026`.
  static String customRange(ReportDateRange range) {
    final start = range.start;
    final end = range.end;
    if (start == end) return AppFormatters.date(end);
    if (start.year != end.year) return '${AppFormatters.date(start)} – ${AppFormatters.date(end)}';
    return '${start.day} ${AppFormatters.monthShort(start.month)} – ${AppFormatters.date(end)}';
  }

  /// Label pil header: [customRange] bila ada, selain itu [periodRange].
  static String rangeOf({
    required ReportPeriod period,
    required DateTime start,
    required DateTime end,
    ReportDateRange? customRange,
  }) => customRange != null ? ReportLabels.customRange(customRange) : periodRange(period, start, end);

  /// `8.43` → `+8,4%`, `-11.03` → `-11,0%`, `0` → `0,0%`.
  static String percentChange(double percent) {
    final rounded = double.parse(percent.toStringAsFixed(1));
    final sign = rounded > 0 ? '+' : (rounded < 0 ? '-' : '');
    return '$sign${_percent.format(rounded.abs())}%';
  }

  /// `0` → `Mgg 1`
  static String week(int index) => 'Mgg ${index + 1}';

  /// `8` → `8 transaksi masuk`; 0 → `Belum ada transaksi`.
  static String transactions(int count, String direction) =>
      count == 0 ? 'Belum ada transaksi' : '${AppFormatters.number(count)} transaksi $direction';
}
