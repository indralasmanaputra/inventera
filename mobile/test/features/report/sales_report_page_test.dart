import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/report/data/sales_history_report_repository.dart';
import 'package:mobile/features/report/domain/report_summary.dart';
import 'package:mobile/features/report/domain/sales_report_summary.dart';
import 'package:mobile/features/report/presentation/sales_report_page.dart';
import 'package:mobile/features/report/presentation/widgets/movement_total_card.dart';
import 'package:mobile/features/sales/domain/cart.dart';
import 'package:mobile/features/sales/domain/sale.dart';
import 'package:mobile/features/sales/domain/sales_repository.dart';
import 'package:mobile/features/sales/presentation/sales_page.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';

const _tall = Size(412, 2000);

Future<void> _openSalesTab(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('report-tab-sales')));
  await tester.pumpAndSettle();
  expect(find.byType(SalesReportPage), findsOneWidget);
}

String _text(WidgetTester tester, Key key) => tester.widget<Text>(find.byKey(key)).data!;

Finder _inCard(Key card, String text) => find.descendant(of: find.byKey(card), matching: find.text(text));

String _range(WidgetTester tester) => tester
    .widget<Text>(find.descendant(of: find.byKey(const Key('sales-report-period-range')), matching: find.byType(Text)))
    .data!;

Future<void> _selectPeriod(WidgetTester tester, String label) => tapVisible(
  tester,
  find.descendant(of: find.byType(SalesReportPage), matching: find.widgetWithText(AppFilterChip, label)),
);

/// Repository penjualan buatan test: mengembalikan [sales] apa adanya.
class _FakeSales implements SalesRepository {
  _FakeSales([this.sales = const []]);
  final List<Sale> sales;
  final _changes = ChangeNotifier();

  @override
  bool get isDemo => true;
  @override
  Listenable get changes => _changes;
  @override
  Future<List<Sale>> fetchSales() async => sales;
  @override
  Future<Sale?> fetchSale(String id) async => null;
  @override
  Future<Sale> checkout(Cart cart, {String? note}) => throw UnimplementedError();
}

/// Gagal pada pemuatan pertama, berhasil setelahnya.
class _FlakyReport implements SalesReportRepository {
  final _inner = SalesHistoryReportRepository(sales: _FakeSales(), clock: testNow);
  int calls = 0;

  @override
  Listenable get changes => _inner.changes;

  @override
  Future<SalesReportSummary> fetchSummary(ReportPeriod period) {
    calls++;
    if (calls == 1) return Future.error(StateError('gagal'));
    return _inner.fetchSummary(period);
  }
}

Future<void> _pumpStandalone(WidgetTester tester, SalesReportRepository repository) async {
  tester.view.physicalSize = _tall;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: SalesReportPage(repository: repository),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tanpa transaksi: Rp 0, angka 0, status kosong, catatan satuan, tanpa data contoh', (tester) async {
    final app = await pumpApp(tester, AppRoutes.reports, size: _tall);
    await _openSalesTab(tester);

    expect(find.text('Laporan Penjualan'), findsOneWidget);
    expect(find.text('Ringkasan omzet & transaksi'), findsOneWidget);
    expect(find.byKey(const Key('sales-report-demo-banner')), findsOneWidget);
    expect(_range(tester), '26 Okt – 24 Nov');

    expect(_text(tester, const Key('sales-report-revenue')), 'Rp 0');
    expect(_text(tester, const Key('sales-report-average')), 'Belum ada transaksi pada periode ini');
    expect(find.byType(MovementTotalCard), findsNWidgets(2));
    expect(_inCard(const Key('sales-report-transactions'), '0'), findsOneWidget);
    expect(_inCard(const Key('sales-report-transactions'), '30 hari terakhir'), findsOneWidget);
    expect(_inCard(const Key('sales-report-items'), '0'), findsOneWidget);
    expect(_inCard(const Key('sales-report-items'), 'Semua satuan'), findsOneWidget);
    expect(find.textContaining('pcs, unit, rol'), findsOneWidget);

    expect(find.byKey(const Key('sales-report-empty')), findsOneWidget);
    expect(find.text('Belum Ada Penjualan'), findsOneWidget);
    expect(find.textContaining('Belum ada penjualan pada periode ini'), findsOneWidget);
    expect(await app.sales.fetchSales(), isEmpty);
  });

  testWidgets('ringkasan omzet, transaksi, dan barang terjual diperbarui otomatis setelah checkout', (tester) async {
    final app = await pumpApp(tester, AppRoutes.reports, size: _tall);
    await _openSalesTab(tester);
    expect(find.byKey(const Key('sales-report-empty')), findsOneWidget);

    final paper = (await app.repository.fetchItem('demo-001'))!; // Rp 18.500
    final printer = (await app.repository.fetchItem('demo-002'))!; // Rp 1.450.000
    final scanner = (await app.repository.fetchItem('demo-003'))!; // Rp 890.000
    await app.sales.checkout(const Cart().add(paper, quantity: 2).add(printer)); // Rp 1.487.000
    await tester.pumpAndSettle();
    expect(_text(tester, const Key('sales-report-revenue')), 'Rp 1.487.000');
    expect(_inCard(const Key('sales-report-transactions'), '1'), findsOneWidget);

    await app.sales.checkout(const Cart().add(scanner)); // Rp 890.000
    await tester.pumpAndSettle();

    expect(_text(tester, const Key('sales-report-revenue')), 'Rp 2.377.000');
    expect(_text(tester, const Key('sales-report-average')), 'Rata-rata Rp 1.188.500 per transaksi');
    expect(_inCard(const Key('sales-report-transactions'), '2'), findsOneWidget);
    expect(_inCard(const Key('sales-report-items'), '4'), findsOneWidget);
    expect(find.byKey(const Key('sales-report-empty')), findsNothing);
  });

  testWidgets('chip periode: bawaan 30 Hari, urutan sama dengan Laporan Stok, rentang & keterangan ikut', (
    tester,
  ) async {
    await pumpApp(tester, AppRoutes.reports, size: _tall);
    await _openSalesTab(tester);

    final chips = tester
        .widgetList<AppFilterChip>(
          find.descendant(of: find.byType(SalesReportPage), matching: find.byType(AppFilterChip)),
        )
        .toList();
    expect(chips.map((c) => c.label), ['30 Hari', '7 Hari', 'Bulan Ini', 'Tahun Ini']);
    expect(chips.where((c) => c.selected).single.label, '30 Hari');

    for (final (label, range, caption) in const [
      ('7 Hari', '18–24 Nov', '7 hari terakhir'),
      ('Bulan Ini', 'Nov 2026', 'Bulan ini'),
      ('Tahun Ini', '2026', 'Tahun ini'),
      ('30 Hari', '26 Okt – 24 Nov', '30 hari terakhir'),
    ]) {
      await _selectPeriod(tester, label);
      expect(_range(tester), range);
      expect(_inCard(const Key('sales-report-transactions'), caption), findsOneWidget);
    }
  });

  testWidgets('periode benar-benar menyaring transaksi (data uji 10 hari lalu)', (tester) async {
    final sale = Sale(
      id: 's1',
      number: 'TRX-20261114-0001',
      time: DateTime(2026, 11, 14, 10),
      lines: const [SaleLine(itemId: 'a', itemName: 'A', sku: 'SKU-A', unit: 'pcs', unitPrice: 25000, quantity: 3)],
    );
    await _pumpStandalone(tester, SalesHistoryReportRepository(sales: _FakeSales([sale]), clock: testNow));

    expect(_text(tester, const Key('sales-report-revenue')), 'Rp 75.000');
    expect(_inCard(const Key('sales-report-items'), '3'), findsOneWidget);

    await _selectPeriod(tester, '7 Hari');
    expect(_text(tester, const Key('sales-report-revenue')), 'Rp 0');
    expect(find.byKey(const Key('sales-report-empty')), findsOneWidget);
  });

  testWidgets('gagal dimuat → pesan & Coba Lagi; Coba Lagi memuat ulang', (tester) async {
    final repo = _FlakyReport();
    await _pumpStandalone(tester, repo);

    expect(find.text('Laporan penjualan gagal dimuat.'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);

    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();
    expect(repo.calls, 2);
    expect(find.text('Laporan penjualan gagal dimuat.'), findsNothing);
    expect(_text(tester, const Key('sales-report-revenue')), 'Rp 0');
  });

  testWidgets('Buka Penjualan dari status kosong lalu kembali ke tab Penjualan', (tester) async {
    final app = await pumpApp(tester, AppRoutes.reports, size: _tall);
    await _openSalesTab(tester);

    await tapVisible(tester, find.text('Buka Penjualan'));
    expect(find.byType(SalesPage), findsOneWidget);
    expect(app.path, AppRoutes.sales);

    await tester.tap(find.byIcon(Symbols.arrow_back));
    await tester.pumpAndSettle();
    expect(app.path, AppRoutes.reports);
    expect(find.byType(SalesReportPage), findsOneWidget);
  });
}
