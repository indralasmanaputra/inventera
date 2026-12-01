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

  group('grafik penjualan', () {
    SalesBucket day(int d, int revenue, {int month = 11}) => SalesBucket(
      start: DateTime(2026, month, d),
      revenue: revenue,
      transactionCount: revenue > 0 ? 1 : 0,
      quantity: revenue > 0 ? 1 : 0,
    );
    List<SalesBucket> days(DateTime start, int n) => [
      for (var i = 0; i < n; i++)
        SalesBucket(
          start: DateTime(start.year, start.month, start.day + i),
          revenue: 0,
          transactionCount: 0,
          quantity: 0,
        ),
    ];
    List<SalesBucket> months(int n) => [
      for (var m = 1; m <= n; m++) SalesBucket(start: DateTime(2026, m), revenue: 0, transactionCount: 0, quantity: 0),
    ];

    test('subjudul dan nama bucket', () {
      expect(SalesReportLabels.chartSubtitle(SalesBucketUnit.day), 'Omzet per hari');
      expect(SalesReportLabels.chartSubtitle(SalesBucketUnit.month), 'Omzet per bulan');
      expect(SalesReportLabels.bucketName(day(24, 0), SalesBucketUnit.day), '24 Nov 2026');
      expect(SalesReportLabels.bucketName(months(3)[2], SalesBucketUnit.month), 'Mar 2026');
    });

    test('bucket tertinggi: terbaru bila sama; null bila semua nol', () {
      expect(SalesReportLabels.peakBucket([day(1, 0), day(2, 0)]), isNull);
      expect(SalesReportLabels.peakBucket([day(1, 500), day(2, 900), day(3, 900), day(4, 100)])!.start.day, 3);
    });

    test('teks nilai tertinggi memakai Rupiah ringkas', () {
      expect(
        SalesReportLabels.peakCaption([day(23, 1487000), day(24, 890000)], SalesBucketUnit.day),
        'Tertinggi Rp 1,49 Jt · 23 Nov',
      );
      final year = months(11);
      year[2] = SalesBucket(start: DateTime(2026, 3), revenue: 2500000000, transactionCount: 4, quantity: 9);
      expect(SalesReportLabels.peakCaption(year, SalesBucketUnit.month), 'Tertinggi Rp 2,5 M · Mar 2026');
      expect(SalesReportLabels.peakCaption([day(1, 0)], SalesBucketUnit.day), 'Belum ada omzet pada periode ini');
    });

    test('label sumbu 7 hari: nama hari Indonesia, semua tampil', () {
      // 18 Nov 2026 = Rabu.
      expect(
        SalesReportLabels.axisLabels(
          days(DateTime(2026, 11, 18), 7),
          SalesBucketUnit.day,
          period: ReportPeriod.last7Days,
        ),
        ['Rab', 'Kam', 'Jum', 'Sab', 'Min', 'Sen', 'Sel'],
      );
    });

    test('Bulan Ini tanggal 1–7 (≤ 7 bucket) tetap memakai tanggal, bukan nama hari', () {
      for (var n = 1; n <= 7; n++) {
        final labels = SalesReportLabels.axisLabels(
          days(DateTime(2026, 11, 1), n),
          SalesBucketUnit.day,
          period: ReportPeriod.thisMonth,
        );
        expect(labels, ['1 Nov', for (var d = 2; d <= n; d++) '$d'], reason: 'tanggal $n');
      }
      // Bucket yang sama sebagai 7 Hari tetap memakai nama hari (1 Nov 2026 = Minggu).
      expect(
        SalesReportLabels.axisLabels(
          days(DateTime(2026, 11, 1), 7),
          SalesBucketUnit.day,
          period: ReportPeriod.last7Days,
        ),
        ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'],
      );
    });

    test('label sumbu 30 hari: berkala + hari terakhir, bulan ditulis saat berganti', () {
      final labels = SalesReportLabels.axisLabels(
        days(DateTime(2026, 10, 26), 30),
        SalesBucketUnit.day,
        period: ReportPeriod.last30Days,
        step: 5,
      );
      expect(labels.length, 30);
      // Indeks 25 dilewati karena terlalu dekat (< 5) dengan indeks terakhir (29).
      expect(
        {
          for (var i = 0; i < 30; i++)
            if (labels[i] != null) i: labels[i],
        },
        {0: '26 Okt', 5: '31', 10: '5 Nov', 15: '10', 20: '15', 29: '24'},
      );
    });

    test('label sumbu Bulan Ini dan step 1', () {
      final month = SalesReportLabels.axisLabels(
        days(DateTime(2026, 11, 1), 24),
        SalesBucketUnit.day,
        period: ReportPeriod.thisMonth,
        step: 7,
      );
      expect(
        {
          for (var i = 0; i < 24; i++)
            if (month[i] != null) i: month[i],
        },
        {0: '1 Nov', 7: '8', 14: '15', 23: '24'},
      );
      final dense = SalesReportLabels.axisLabels(
        days(DateTime(2026, 10, 30), 8),
        SalesBucketUnit.day,
        period: ReportPeriod.last30Days,
      );
      expect(dense, ['30 Okt', '31', '1 Nov', '2', '3', '4', '5', '6']);
    });

    test('label sumbu bulanan: nama bulan, bisa dijarangkan', () {
      expect(SalesReportLabels.axisLabels(months(11), SalesBucketUnit.month, period: ReportPeriod.thisYear), [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'Mei',
        'Jun',
        'Jul',
        'Agu',
        'Sep',
        'Okt',
        'Nov',
      ]);
      expect(SalesReportLabels.axisLabels(months(11), SalesBucketUnit.month, period: ReportPeriod.thisYear, step: 2), [
        'Jan',
        null,
        'Mar',
        null,
        'Mei',
        null,
        'Jul',
        null,
        'Sep',
        null,
        'Nov',
      ]);
      expect(SalesReportLabels.axisLabels(const [], SalesBucketUnit.month, period: ReportPeriod.thisYear), isEmpty);
    });

    test('ringkasan semantik memakai total ringkasan, bukan dihitung ulang', () {
      final buckets = [day(22, 0), day(23, 1487000), day(24, 890000)];
      final summary = SalesReportSummary(
        isDemo: true,
        period: ReportPeriod.thisMonth,
        start: DateTime(2026, 11),
        end: DateTime(2026, 11, 24, 9),
        revenue: 2377000,
        transactionCount: 2,
        itemsSold: 4,
        bucketUnit: SalesBucketUnit.day,
        buckets: buckets,
        topProducts: const [],
        recentSales: const [],
      );
      expect(
        SalesReportLabels.chartSemantics(summary),
        'Grafik omzet per hari, bulan ini: total Rp 2.377.000, tertinggi Rp 1.487.000 pada 23 Nov 2026, '
        '1 hari tanpa transaksi.',
      );
      expect(
        SalesReportLabels.chartSemantics(_summary(revenue: 0, count: 0)),
        'Grafik omzet per hari, 30 hari terakhir: belum ada transaksi.',
      );
    });

    test('semantik: benar-benar kosong vs ada transaksi tetapi omzet Rp 0', () {
      SalesReportSummary withTransactions(int count) => SalesReportSummary(
        isDemo: true,
        period: ReportPeriod.last7Days,
        start: DateTime(2026, 11, 18),
        end: DateTime(2026, 11, 24, 9),
        revenue: 0,
        transactionCount: count,
        itemsSold: count,
        bucketUnit: SalesBucketUnit.day,
        // Transaksi barang berharga Rp 0: ada transaksi, tanpa omzet.
        buckets: [
          for (var d = 18; d <= 24; d++)
            SalesBucket(
              start: DateTime(2026, 11, d),
              revenue: 0,
              transactionCount: d == 24 ? count : 0,
              quantity: d == 24 ? count : 0,
            ),
        ],
        topProducts: const [],
        recentSales: const [],
      );

      expect(
        SalesReportLabels.chartSemantics(withTransactions(0)),
        'Grafik omzet per hari, 7 hari terakhir: belum ada transaksi.',
      );
      expect(
        SalesReportLabels.chartSemantics(withTransactions(3)),
        'Grafik omzet per hari, 7 hari terakhir: belum ada omzet, 3 transaksi bernilai Rp 0.',
      );
      // Tampilan header tetap jujur: tidak ada omzet.
      expect(
        SalesReportLabels.peakCaption(withTransactions(3).buckets, SalesBucketUnit.day),
        'Belum ada omzet pada periode ini',
      );
    });
  });
}
