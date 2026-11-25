import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/report/domain/report_summary.dart';
import 'package:mobile/features/report/presentation/report_labels.dart';

void main() {
  test('rentang periode untuk pil tanggal', () {
    final now = DateTime(2026, 11, 24, 9);
    String range(ReportPeriod p) => ReportLabels.periodRange(p, p.startFrom(now), now);

    expect(range(ReportPeriod.thisYear), '2026');
    expect(range(ReportPeriod.thisMonth), 'Nov 2026');
    expect(range(ReportPeriod.last7Days), '18–24 Nov');
    expect(range(ReportPeriod.last30Days), '26 Okt – 24 Nov');

    final newYear = DateTime(2027, 1, 1, 9);
    expect(
      ReportLabels.periodRange(ReportPeriod.last30Days, ReportPeriod.last30Days.startFrom(newYear), newYear),
      '3 Des 2026 – 1 Jan 2027',
    );
  });

  test('persentase perubahan bertanda, satu desimal, format Indonesia', () {
    expect(ReportLabels.percentChange(8.43), '+8,4%');
    expect(ReportLabels.percentChange(-11.031), '-11,0%');
    expect(ReportLabels.percentChange(0), '0,0%');
    expect(ReportLabels.percentChange(-0.04), '0,0%'); // dibulatkan ke nol → tanpa tanda
    expect(ReportLabels.percentChange(1234.56), '+1.234,6%');
  });

  test('label minggu dan transaksi', () {
    expect(ReportLabels.week(0), 'Mgg 1');
    expect(ReportLabels.week(3), 'Mgg 4');
    expect(ReportLabels.transactions(8, 'masuk'), '8 transaksi masuk');
    expect(ReportLabels.transactions(1250, 'keluar'), '1.250 transaksi keluar');
    expect(ReportLabels.transactions(0, 'masuk'), 'Belum ada transaksi');
  });
}
