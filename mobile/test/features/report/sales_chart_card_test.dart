import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/theme.dart';
import 'package:mobile/features/report/domain/report_summary.dart';
import 'package:mobile/features/report/domain/sales_report_summary.dart';
import 'package:mobile/features/report/presentation/widgets/sales_chart_card.dart';

/// Bucket harian berurutan mulai [start] dengan omzet [revenues].
List<SalesBucket> _days(DateTime start, List<int> revenues) => [
  for (var i = 0; i < revenues.length; i++)
    SalesBucket(
      start: DateTime(start.year, start.month, start.day + i),
      revenue: revenues[i],
      transactionCount: revenues[i] > 0 ? 1 : 0,
      quantity: revenues[i] > 0 ? 1 : 0,
    ),
];

List<SalesBucket> _months(List<int> revenues) => [
  for (var i = 0; i < revenues.length; i++)
    SalesBucket(
      start: DateTime(2026, i + 1),
      revenue: revenues[i],
      transactionCount: revenues[i] > 0 ? 1 : 0,
      quantity: revenues[i] > 0 ? 1 : 0,
    ),
];

SalesReportSummary _summary(ReportPeriod period, List<SalesBucket> buckets) => SalesReportSummary(
  isDemo: true,
  period: period,
  start: buckets.first.start,
  end: DateTime(2026, 11, 24, 9),
  revenue: buckets.fold(0, (s, b) => s + b.revenue),
  transactionCount: buckets.fold(0, (s, b) => s + b.transactionCount),
  itemsSold: buckets.fold(0, (s, b) => s + b.quantity),
  bucketUnit: period == ReportPeriod.thisYear ? SalesBucketUnit.month : SalesBucketUnit.day,
  buckets: buckets,
  topProducts: const [],
  recentSales: const [],
);

Future<void> _pump(WidgetTester tester, SalesReportSummary summary, {double width = 412}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: SalesChartCard(summary: summary),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

List<SalesChartBar> _bars(WidgetTester tester) => tester.widgetList<SalesChartBar>(find.byType(SalesChartBar)).toList();

String _peak(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('sales-chart-peak'))).data!;

/// Label sumbu yang tampil, urut kiri → kanan.
List<String> _labels(WidgetTester tester) {
  final finder = find.byWidgetPredicate(
    (w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('sales-chart-label-'),
  );
  final entries = [
    for (final e in finder.evaluate())
      (
        tester.getRect(find.byWidget(e.widget)).left,
        tester.widget<Text>(find.descendant(of: find.byWidget(e.widget), matching: find.byType(Text))).data!,
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final e in entries) e.$2];
}

/// Kotak teks label sumbu yang tampil, urut kiri → kanan.
List<Rect> _labelTextRects(WidgetTester tester) {
  final finder = find.byWidgetPredicate(
    (w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('sales-chart-label-'),
  );
  return [
    for (final e in finder.evaluate())
      tester.getRect(find.descendant(of: find.byWidget(e.widget), matching: find.byType(Text))),
  ]..sort((a, b) => a.left.compareTo(b.left));
}

String _semantics(WidgetTester tester) =>
    tester.widget<Semantics>(find.byKey(const Key('sales-chart-semantics'))).properties.label!;

void main() {
  group('7 Hari (harian)', () {
    // 18 Nov 2026 = Rabu … 24 Nov 2026 = Selasa.
    final summary = _summary(ReportPeriod.last7Days, _days(DateTime(2026, 11, 18), [1300, 0, 0, 0, 0, 0, 500]));

    testWidgets('7 batang; tinggi dinormalisasi ke omzet tertinggi; bucket nol = garis dasar', (tester) async {
      await _pump(tester, summary);
      final bars = _bars(tester);
      expect(bars.length, 7);
      expect(bars.first.height, SalesChartCard.maxBarHeight);
      expect(bars.last.height, moreOrLessEquals(SalesChartCard.maxBarHeight * 500 / 1300));
      expect(bars.first.zero, isFalse);
      for (final b in bars.sublist(1, 6)) {
        expect(b.zero, isTrue);
        expect(b.height, SalesChartCard.zeroBarHeight);
      }
      // Warna: omzet > 0 primary, nol outline-variant.
      Color colorOf(int i) =>
          (tester
                      .widget<Container>(
                        find.descendant(of: find.byKey(Key('sales-chart-bar-$i')), matching: find.byType(Container)),
                      )
                      .decoration!
                  as BoxDecoration)
              .color!;
      expect(colorOf(0), AppColors.primary);
      expect(colorOf(3), AppColors.outlineVariant);
    });

    testWidgets('label nama hari dalam bahasa Indonesia; header nilai tertinggi', (tester) async {
      await _pump(tester, summary);
      expect(_labels(tester), ['Rab', 'Kam', 'Jum', 'Sab', 'Min', 'Sen', 'Sel']);
      expect(find.text('Grafik Penjualan'), findsOneWidget);
      expect(find.text('Omzet per hari'), findsOneWidget);
      expect(_peak(tester), 'Tertinggi Rp 1.300 · 18 Nov');
    });
  });

  group('30 Hari & Bulan Ini (harian)', () {
    final revenues30 = List<int>.filled(30, 0)
      ..[0] = 100
      ..[29] = 400;
    final summary30 = _summary(ReportPeriod.last30Days, _days(DateTime(2026, 10, 26), revenues30));

    testWidgets('30 batang, label tanggal ringkas tanpa bertumpuk di 320 dan 1024', (tester) async {
      for (final width in [320.0, 1024.0]) {
        await _pump(tester, summary30, width: width);
        expect(_bars(tester).length, 30);
        final labels = _labels(tester);
        expect(labels.first, '26 Okt');
        expect(labels.any((l) => l.endsWith('Nov')), isTrue, reason: 'nama bulan ditulis saat berganti');
        expect(labels.last, '24');
        expect(labels.length, lessThan(30));
        final rects = _labelTextRects(tester);
        for (var i = 1; i < rects.length; i++) {
          expect(rects[i].left, greaterThanOrEqualTo(rects[i - 1].right), reason: 'label ke-$i bertumpuk ($width px)');
        }
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('Bulan Ini: 24 batang (1–24 Nov); nilai tertinggi terbaru bila sama', (tester) async {
      final revenues = List<int>.filled(24, 0)
        ..[2] = 750
        ..[20] = 750;
      await _pump(tester, _summary(ReportPeriod.thisMonth, _days(DateTime(2026, 11, 1), revenues)));
      expect(_bars(tester).length, 24);
      expect(_labels(tester).first, '1 Nov');
      expect(_peak(tester), 'Tertinggi Rp 750 · 21 Nov');
    });
  });

  group('Tahun Ini (bulanan)', () {
    final summary = _summary(ReportPeriod.thisYear, _months([0, 0, 1500000, 0, 0, 0, 0, 0, 0, 200000, 300000]));

    testWidgets('11 batang bulanan, label nama bulan, nilai tertinggi ringkas', (tester) async {
      await _pump(tester, summary);
      expect(_bars(tester).length, 11);
      expect(find.text('Omzet per bulan'), findsOneWidget);
      final labels = _labels(tester);
      expect(labels.first, 'Jan');
      expect(labels.last, 'Nov');
      expect(_peak(tester), 'Tertinggi Rp 1,5 Jt · Mar 2026');
    });

    testWidgets('di 320 px label bulan dijarangkan agar tidak bertumpuk', (tester) async {
      await _pump(tester, summary, width: 320);
      final rects = _labelTextRects(tester);
      for (var i = 1; i < rects.length; i++) {
        expect(rects[i].left, greaterThanOrEqualTo(rects[i - 1].right));
      }
      expect(_labels(tester).last, 'Nov');
      expect(tester.takeException(), isNull);
    });
  });

  group('kasus khusus', () {
    testWidgets('semua nol: semua garis dasar, tanpa bagi nol, header & semantik menjelaskan', (tester) async {
      await _pump(tester, _summary(ReportPeriod.last30Days, _days(DateTime(2026, 10, 26), List.filled(30, 0))));
      final bars = _bars(tester);
      expect(bars.length, 30);
      expect(bars.every((b) => b.zero && b.height == SalesChartCard.zeroBarHeight), isTrue);
      expect(_peak(tester), 'Belum ada omzet pada periode ini');
      expect(_semantics(tester), 'Grafik omzet per hari, 30 hari terakhir: belum ada transaksi.');
      expect(tester.takeException(), isNull);
    });

    testWidgets('omzet besar memakai format ringkas dan tidak overflow di 320 px', (tester) async {
      await _pump(
        tester,
        _summary(ReportPeriod.last7Days, _days(DateTime(2026, 11, 18), [2500000000, 1, 0, 0, 0, 0, 148500000])),
        width: 320,
      );
      expect(_peak(tester), 'Tertinggi Rp 2,5 M · 18 Nov');
      // Omzet sangat kecil dibanding puncak tetap terlihat (tinggi minimum).
      expect(_bars(tester)[1].height, SalesChartCard.minPositiveBarHeight);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ringkasan semantik: total, nilai tertinggi, jumlah hari tanpa transaksi', (tester) async {
      await _pump(tester, _summary(ReportPeriod.last7Days, _days(DateTime(2026, 11, 18), [1300, 0, 0, 0, 0, 0, 500])));
      expect(
        _semantics(tester),
        'Grafik omzet per hari, 7 hari terakhir: total Rp 1.800, tertinggi Rp 1.300 pada 18 Nov 2026, '
        '5 hari tanpa transaksi.',
      );
    });

    testWidgets('tidak interaktif: tidak ada detektor ketukan di dalam kartu', (tester) async {
      await _pump(tester, _summary(ReportPeriod.last7Days, _days(DateTime(2026, 11, 18), [1, 2, 3, 4, 5, 6, 7])));
      expect(
        find.descendant(of: find.byKey(const Key('sales-chart-card')), matching: find.byType(GestureDetector)),
        findsNothing,
      );
    });

    testWidgets('nilai tertinggi tidak diumumkan dua kali: header hanya tampilan, ringkasan tetap memuatnya', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, _summary(ReportPeriod.last7Days, _days(DateTime(2026, 11, 18), [1300, 0, 0, 0, 0, 0, 500])));

      // Tetap terlihat di layar…
      expect(find.text('Tertinggi Rp 1.300 · 18 Nov'), findsOneWidget);
      // …tetapi tidak ada node semantik untuk teks header (huruf besar "Tertinggi").
      expect(find.bySemanticsLabel(RegExp('Tertinggi')), findsNothing);
      // Nilai tertinggi diumumkan tepat sekali, lewat ringkasan grafik.
      expect(find.bySemanticsLabel(RegExp(r'tertinggi Rp 1\.300 pada 18 Nov 2026')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('tertinggi', caseSensitive: false)), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('Bulan Ini di awal bulan (3 bucket) memakai tanggal, bukan nama hari', (tester) async {
      await _pump(tester, _summary(ReportPeriod.thisMonth, _days(DateTime(2026, 11, 1), [0, 25000, 0])));
      expect(_bars(tester).length, 3);
      expect(_labels(tester), ['1 Nov', '2', '3']);
    });
  });

  group('responsif', () {
    for (final size in const [Size(320, 568), Size(412, 915), Size(800, 360), Size(1024, 768)]) {
      testWidgets('31 bucket tidak overflow pada ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        final revenues = [for (var i = 0; i < 31; i++) i.isEven ? (i + 1) * 10000 : 0];
        await _pump(
          tester,
          _summary(ReportPeriod.thisMonth, _days(DateTime(2026, 12, 1), revenues)),
          width: size.width,
        );
        expect(_bars(tester).length, 31);
        final card = tester.getRect(find.byKey(const Key('sales-chart-card')));
        for (final r in _labelTextRects(tester)) {
          expect(r.left, greaterThanOrEqualTo(card.left));
          expect(r.right, lessThanOrEqualTo(card.right));
        }
        expect(tester.takeException(), isNull);
      });
    }
  });
}
