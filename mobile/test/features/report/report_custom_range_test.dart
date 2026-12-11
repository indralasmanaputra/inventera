import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/inventory/data/in_memory_inventory_repository.dart';
import 'package:mobile/features/report/data/inventory_report_repository.dart';
import 'package:mobile/features/report/data/sales_history_report_repository.dart';
import 'package:mobile/features/report/domain/report_summary.dart';
import 'package:mobile/features/report/domain/sales_report_summary.dart';
import 'package:mobile/features/report/presentation/report_labels.dart';
import 'package:mobile/features/report/presentation/report_page.dart';
import 'package:mobile/features/report/presentation/sales_report_labels.dart';
import 'package:mobile/features/report/presentation/sales_report_page.dart';
import 'package:mobile/features/sales/domain/cart.dart';
import 'package:mobile/features/sales/domain/sale.dart';
import 'package:mobile/features/sales/domain/sales_repository.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';

ReportDateRange _range(DateTime start, DateTime end) => ReportDateRange(start: start, end: end);

class _FakeSales implements SalesRepository {
  _FakeSales(this.sales);
  final List<Sale> sales;

  @override
  bool get isDemo => false;
  @override
  Listenable get changes => const AlwaysStoppedAnimation<double>(0);
  @override
  Future<List<Sale>> fetchSales() async => sales;
  @override
  Future<Sale?> fetchSale(String id) async => null;
  @override
  Future<Sale> checkout(Cart cart, {String? note}) => throw UnimplementedError();
}

Sale _sale(String id, DateTime time, {int price = 1000, int quantity = 1}) => Sale(
  id: id,
  number: 'TRX-$id',
  time: time,
  lines: [SaleLine(itemId: 'a', itemName: 'Barang A', sku: 'SKU-A', unit: 'pcs', unitPrice: price, quantity: quantity)],
);

/// Laporan tanpa dukungan rentang custom (seperti repository palsu lama).
class _FixedOnlyReport implements SalesReportRepository {
  final _inner = SalesHistoryReportRepository(sales: _FakeSales(const []), clock: testNow);
  @override
  Listenable get changes => _inner.changes;
  @override
  Future<SalesReportSummary> fetchSummary(ReportPeriod period) => _inner.fetchSummary(period);
}

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// Format kolom input pemilih Material (lokal bawaan en_US): `MM/dd/yyyy`.
String _input(DateTime d) =>
    '${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}/${d.year}';

Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(412, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: page));
  await tester.pumpAndSettle();
}

Finder _chip(String label) => find.widgetWithText(AppFilterChip, label);

String? _selectedChip(WidgetTester tester) =>
    tester.widgetList<AppFilterChip>(find.byType(AppFilterChip)).where((c) => c.selected).single.label;

String _pill(WidgetTester tester, Key key) =>
    tester.widget<Text>(find.descendant(of: find.byKey(key), matching: find.byType(Text))).data!;

/// Membuka pemilih, pindah ke mode input, mengisi kedua tanggal, lalu "Pilih".
Future<void> _enterRange(WidgetTester tester, DateTime start, DateTime end) async {
  await tapVisible(tester, _chip('Pilih Tanggal'));
  expect(find.text('Pilih Rentang Tanggal'), findsOneWidget);
  await tester.tap(find.byTooltip('Switch to input'));
  await tester.pumpAndSettle();
  await tester.enterText(find.widgetWithText(TextField, 'Mulai'), _input(start));
  await tester.enterText(find.widgetWithText(TextField, 'Sampai'), _input(end));
  await tester.tap(find.text('Pilih'));
  await tester.pumpAndSettle();
}

void main() {
  group('ReportDateRange', () {
    test('hanya tanggal: jam dibuang; batas 00.00 s.d. 23.59.59,999 waktu lokal', () {
      final r = _range(DateTime(2026, 12, 1, 15, 30), DateTime(2026, 12, 10, 8));
      expect(r.start, DateTime(2026, 12, 1));
      expect(r.end, DateTime(2026, 12, 10));
      expect(r.startBound, DateTime(2026, 12, 1));
      expect(r.endBound, DateTime(2026, 12, 10, 23, 59, 59, 999));
      expect(r.dayCount, 10);
      expect(r.contains(DateTime(2026, 12, 1)), isTrue);
      expect(r.contains(DateTime(2026, 12, 10, 23, 59, 59, 999)), isTrue);
      expect(r.contains(DateTime(2026, 11, 30, 23, 59, 59, 999)), isFalse);
      expect(r.contains(DateTime(2026, 12, 11)), isFalse);
    });

    test('tanggal mulai setelah tanggal sampai ditolak; satu hari boleh', () {
      expect(() => _range(DateTime(2026, 12, 10), DateTime(2026, 12, 1)), throwsArgumentError);
      final day = _range(DateTime(2026, 12, 5, 23), DateTime(2026, 12, 5, 1));
      expect(day.dayCount, 1);
    });

    test('jumlah hari lintas bulan & tahun', () {
      expect(_range(DateTime(2026, 2, 27), DateTime(2026, 3, 2)).dayCount, 4);
      expect(_range(DateTime(2025, 12, 28), DateTime(2026, 1, 3)).dayCount, 7);
      expect(_range(DateTime(2026, 1, 1), DateTime(2026, 12, 31)).dayCount, 365);
    });
  });

  group('label', () {
    test('rentang custom', () {
      expect(ReportLabels.customRange(_range(DateTime(2026, 12, 1), DateTime(2026, 12, 10))), '1 Des – 10 Des 2026');
      expect(ReportLabels.customRange(_range(DateTime(2026, 11, 26), DateTime(2026, 12, 3))), '26 Nov – 3 Des 2026');
      expect(ReportLabels.customRange(_range(DateTime(2026, 12, 5), DateTime(2026, 12, 5))), '5 Des 2026');
      expect(
        ReportLabels.customRange(_range(DateTime(2025, 12, 28), DateTime(2026, 1, 3))),
        '28 Des 2025 – 3 Jan 2026',
      );
    });

    test('rangeOf: periode tetap tidak berubah, custom mengikuti rentang', () {
      final start = DateTime(2026, 11, 18);
      final end = DateTime(2026, 11, 24, 9);
      expect(ReportLabels.rangeOf(period: ReportPeriod.last7Days, start: start, end: end), '18–24 Nov');
      expect(
        ReportLabels.rangeOf(
          period: ReportPeriod.last7Days,
          start: start,
          end: end,
          customRange: _range(DateTime(2026, 12, 1), DateTime(2026, 12, 10)),
        ),
        '1 Des – 10 Des 2026',
      );
    });
  });

  group('Laporan Penjualan: fetchSummaryForRange', () {
    final sales = [
      _sale('after', DateTime(2026, 12, 11)), // 00.00 hari setelahnya → di luar
      _sale('last', DateTime(2026, 12, 10, 23, 59, 59)), // akhir hari terakhir → masuk
      _sale('mid', DateTime(2026, 12, 5, 12), price: 5000, quantity: 2),
      _sale('first', DateTime(2026, 12, 1)), // tepat 00.00 → masuk
      _sale('before', DateTime(2026, 11, 30, 23, 59, 59)), // di luar
    ];
    final repo = SalesHistoryReportRepository(sales: _FakeSales(sales), clock: () => DateTime(2026, 12, 12, 9));

    test('batas inklusif & ringkasan; per hari untuk rentang pendek', () async {
      final range = _range(DateTime(2026, 12, 1), DateTime(2026, 12, 10));
      final s = await repo.fetchSummaryForRange(range);

      expect(s.customRange, range);
      expect(s.start, DateTime(2026, 12, 1));
      expect(s.end, DateTime(2026, 12, 10, 23, 59, 59, 999));
      expect(s.recentSales.map((x) => x.id), ['last', 'mid', 'first']);
      expect(s.transactionCount, 3);
      expect(s.revenue, 12000);
      expect(s.itemsSold, 4);
      expect(s.bucketUnit, SalesBucketUnit.day);
      expect(s.buckets, hasLength(10));
      expect(s.buckets.first.start, DateTime(2026, 12, 1));
      expect(s.buckets.last.start, DateTime(2026, 12, 10));
      expect(s.buckets[4].revenue, 10000);
      expect(SalesReportLabels.captionFor(s), 'Rentang 10 hari');
      expect(SalesReportLabels.chartSemantics(s), startsWith('Grafik omzet per hari, rentang 10 hari: total Rp 12.000'));
    });

    test('rentang panjang lintas tahun: per bulan, semua bulan ada', () async {
      final s = await SalesHistoryReportRepository(
        sales: _FakeSales([_sale('jan', DateTime(2026, 1, 15)), _sale('nov', DateTime(2025, 11, 2))]),
        clock: testNow,
      ).fetchSummaryForRange(_range(DateTime(2025, 11, 1), DateTime(2026, 2, 28)));

      expect(s.bucketUnit, SalesBucketUnit.month);
      expect(s.buckets.map((b) => b.start), [
        DateTime(2025, 11),
        DateTime(2025, 12),
        DateTime(2026),
        DateTime(2026, 2),
      ]);
      expect(s.buckets.map((b) => b.transactionCount), [1, 0, 1, 0]);
    });

    test('batas per hari/per bulan di ${SalesHistoryReportRepository.maxDailyBucketDays} hari', () async {
      final daily = await repo.fetchSummaryForRange(_range(DateTime(2026, 10, 1), DateTime(2026, 12, 1)));
      expect(daily.bucketUnit, SalesBucketUnit.day);
      expect(daily.buckets, hasLength(62));
      final monthly = await repo.fetchSummaryForRange(_range(DateTime(2026, 10, 1), DateTime(2026, 12, 2)));
      expect(monthly.bucketUnit, SalesBucketUnit.month);
    });

    test('periode tetap tetap seperti sebelumnya (tanpa customRange)', () async {
      final s = await repo.fetchSummary(ReportPeriod.last7Days);
      expect(s.customRange, isNull);
      expect(s.start, DateTime(2026, 12, 6));
      expect(s.recentSales.map((x) => x.id), ['after', 'last']);
    });
  });

  group('Laporan Stok: fetchSummaryForRange', () {
    test('rentang setara 30 hari = hasil periode 30 Hari; rentang tanpa pergerakan = 0', () async {
      final report = InventoryReportRepository(inventory: InMemoryInventoryRepository(clock: testNow), clock: testNow);
      final fixed = await report.fetchSummary(ReportPeriod.last30Days);
      final custom = await report.fetchSummaryForRange(_range(DateTime(2026, 10, 26), DateTime(2026, 11, 24)));

      expect(custom.customRange, isNotNull);
      expect(custom.inbound.quantity, fixed.inbound.quantity);
      expect(custom.inbound.transactionCount, fixed.inbound.transactionCount);
      expect(custom.outbound.quantity, fixed.outbound.quantity);
      expect(custom.outbound.transactionCount, fixed.outbound.transactionCount);
      // Nilai inventaris & tren selalu kondisi sekarang.
      expect(custom.inventoryValue, fixed.inventoryValue);
      expect(custom.valueTrend.map((p) => p.value), fixed.valueTrend.map((p) => p.value));

      final empty = await report.fetchSummaryForRange(_range(DateTime(2020, 1, 1), DateTime(2020, 1, 31)));
      expect(empty.inbound.quantity, 0);
      expect(empty.outbound.transactionCount, 0);
    });
  });

  group('halaman', () {
    testWidgets('Laporan Stok: Pilih Tanggal → terapkan → chip & label rentang; kembali ke periode tetap', (
      tester,
    ) async {
      final report = InventoryReportRepository(inventory: InMemoryInventoryRepository(clock: testNow), clock: testNow);
      await _pump(tester, ReportPage(repository: report));
      expect(_selectedChip(tester), '30 Hari');

      // Bawaan pemilih: 7 hari terakhir s.d. hari ini → langsung diterapkan.
      await tapVisible(tester, _chip('Pilih Tanggal'));
      expect(find.text('Pilih Rentang Tanggal'), findsOneWidget);
      await tester.tap(find.text('Terapkan'));
      await tester.pumpAndSettle();

      final today = _today();
      final expected = ReportLabels.customRange(
        _range(DateTime(today.year, today.month, today.day - 6), today),
      );
      expect(_selectedChip(tester), 'Pilih Tanggal');
      expect(_pill(tester, const Key('report-period-range')), expected);

      await tapVisible(tester, _chip('30 Hari'));
      expect(_selectedChip(tester), '30 Hari');
      expect(_pill(tester, const Key('report-period-range')), '26 Okt – 24 Nov');
    });

    testWidgets('Laporan Penjualan: input tanggal; mulai setelah sampai ditolak; batal tidak mengubah pilihan', (
      tester,
    ) async {
      final today = _today();
      final start = DateTime(today.year, today.month, today.day - 9);
      final sales = SalesHistoryReportRepository(
        sales: _FakeSales([_sale('s1', DateTime(start.year, start.month, start.day, 10), price: 25000)]),
        clock: DateTime.now,
      );
      await _pump(tester, SalesReportPage(repository: sales));

      // Mulai setelah sampai: pesan galat, dialog tetap terbuka.
      await _enterRange(tester, today, start);
      expect(find.text('Tanggal mulai tidak boleh setelah tanggal sampai.'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(_selectedChip(tester), '30 Hari');

      await _enterRange(tester, start, today);
      expect(_selectedChip(tester), 'Pilih Tanggal');
      expect(_pill(tester, const Key('sales-report-period-range')), ReportLabels.customRange(_range(start, today)));
      expect(
        find.descendant(of: find.byKey(const Key('sales-report-transactions')), matching: find.text('Rentang 10 hari')),
        findsOneWidget,
      );
      expect(tester.widget<Text>(find.byKey(const Key('sales-report-revenue'))).data, 'Rp 25.000');

      // Batal saat chip sudah terpilih → rentang lama tetap. Mode kalender
      // (layar penuh) ditutup lewat tombol ×.
      await tapVisible(tester, _chip('Pilih Tanggal'));
      expect(find.text('Pilih Rentang Tanggal'), findsOneWidget);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(_selectedChip(tester), 'Pilih Tanggal');
      expect(_pill(tester, const Key('sales-report-period-range')), ReportLabels.customRange(_range(start, today)));
    });

    testWidgets('repository tanpa dukungan rentang custom: chip Pilih Tanggal tidak tampil', (tester) async {
      await _pump(tester, SalesReportPage(repository: _FixedOnlyReport()));
      expect(find.byType(AppFilterChip), findsNWidgets(4));
      expect(_chip('Pilih Tanggal'), findsNothing);
    });
  });
}
