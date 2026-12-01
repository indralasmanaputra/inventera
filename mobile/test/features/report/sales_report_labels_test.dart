import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/report/domain/report_summary.dart';
import 'package:mobile/features/report/domain/sales_report_summary.dart';
import 'package:mobile/features/report/presentation/sales_report_labels.dart';

SalesReportSummary _summary({required int revenue, required int count}) => SalesReportSummary(
  isDemo: true,
  period: ReportPeriod.last30Days,
  start: DateTime(2026, 10, 26),
  end: DateTime(2026, 11, 24, 9),
  revenue: revenue,
  transactionCount: count,
  itemsSold: 0,
  bucketUnit: SalesBucketUnit.day,
  buckets: const [],
  topProducts: const [],
  recentSales: const [],
);

void main() {
  test('keterangan periode untuk setiap ReportPeriod', () {
    expect(
      [for (final p in ReportPeriod.values) SalesReportLabels.periodCaption(p)],
      ['30 hari terakhir', '7 hari terakhir', 'Bulan ini', 'Tahun ini'],
    );
  });

  test('keterangan rata-rata: kosong vs ada transaksi (Rupiah dibulatkan)', () {
    expect(SalesReportLabels.averageCaption(_summary(revenue: 0, count: 0)), 'Belum ada transaksi pada periode ini');
    expect(
      SalesReportLabels.averageCaption(_summary(revenue: 1580500, count: 3)),
      'Rata-rata Rp 526.833 per transaksi',
    );
  });

  test('catatan satuan campur menyebut pcs, unit, rol', () {
    expect(SalesReportLabels.mixedUnitsNote, contains('pcs, unit, rol'));
  });
}
