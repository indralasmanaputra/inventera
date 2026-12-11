import 'dart:math' as math;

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
import 'package:mobile/features/report/presentation/widgets/recent_sales_card.dart';
import 'package:mobile/features/report/presentation/widgets/sales_chart_card.dart';
import 'package:mobile/features/report/presentation/widgets/top_products_card.dart';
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
    expect(chips.map((c) => c.label), ['30 Hari', '7 Hari', 'Bulan Ini', 'Tahun Ini', 'Pilih Tanggal']);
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

  group('grafik penjualan (C1)', () {
    List<SalesChartBar> bars(WidgetTester tester) =>
        tester.widgetList<SalesChartBar>(find.byType(SalesChartBar)).toList();
    String peak(WidgetTester tester) => _text(tester, const Key('sales-chart-peak'));

    testWidgets('tanpa transaksi: grafik tetap tampil dengan garis dasar nol; status kosong tidak berubah', (
      tester,
    ) async {
      await pumpApp(tester, AppRoutes.reports, size: _tall);
      await _openSalesTab(tester);

      expect(find.byType(SalesChartCard), findsOneWidget);
      expect(bars(tester).length, 30);
      expect(bars(tester).every((b) => b.zero), isTrue);
      expect(peak(tester), 'Belum ada omzet pada periode ini');
      // Grafik di bawah catatan satuan, di atas status kosong halaman.
      final chart = tester.getRect(find.byType(SalesChartCard));
      expect(chart.top, greaterThan(tester.getRect(find.byKey(const Key('sales-report-units-note'))).bottom));
      expect(chart.bottom, lessThan(tester.getRect(find.byKey(const Key('sales-report-empty'))).top));
      expect(find.byKey(const Key('sales-report-empty')), findsOneWidget);
      expect(find.textContaining('pcs, unit, rol'), findsOneWidget, reason: 'catatan satuan tetap sekali');
    });

    testWidgets('setelah checkout: batang hari ini & nilai tertinggi diperbarui otomatis, konsisten dengan omzet', (
      tester,
    ) async {
      final app = await pumpApp(tester, AppRoutes.reports, size: _tall);
      await _openSalesTab(tester);

      final paper = (await app.repository.fetchItem('demo-001'))!; // Rp 18.500
      final printer = (await app.repository.fetchItem('demo-002'))!; // Rp 1.450.000
      await app.sales.checkout(const Cart().add(paper, quantity: 2).add(printer)); // Rp 1.487.000
      await tester.pumpAndSettle();

      final b = bars(tester);
      expect(b.last.zero, isFalse);
      expect(b.last.height, SalesChartCard.maxBarHeight);
      expect(b.sublist(0, 29).every((x) => x.zero), isTrue);
      expect(peak(tester), 'Tertinggi Rp 1,49 Jt · 24 Nov');
      expect(_text(tester, const Key('sales-report-revenue')), 'Rp 1.487.000');
    });

    testWidgets('grafik mengikuti periode: 7 Hari 7, Bulan Ini 24, Tahun Ini 11 bulan', (tester) async {
      await pumpApp(tester, AppRoutes.reports, size: _tall);
      await _openSalesTab(tester);

      for (final (label, count, subtitle) in const [
        ('7 Hari', 7, 'Omzet per hari'),
        ('Bulan Ini', 24, 'Omzet per hari'),
        ('Tahun Ini', 11, 'Omzet per bulan'),
        ('30 Hari', 30, 'Omzet per hari'),
      ]) {
        await _selectPeriod(tester, label);
        expect(bars(tester).length, count, reason: label);
        expect(find.text(subtitle), findsOneWidget, reason: label);
      }
    });

    testWidgets('data uji lintas hari: batang di hari transaksi, sisanya garis dasar', (tester) async {
      final sales = [
        Sale(
          id: 's1',
          number: 'TRX-20261120-0001',
          time: DateTime(2026, 11, 20, 10),
          lines: const [SaleLine(itemId: 'a', itemName: 'A', sku: 'SKU-A', unit: 'pcs', unitPrice: 50000, quantity: 2)],
        ),
        Sale(
          id: 's2',
          number: 'TRX-20261124-0001',
          time: DateTime(2026, 11, 24, 8),
          lines: const [SaleLine(itemId: 'a', itemName: 'A', sku: 'SKU-A', unit: 'pcs', unitPrice: 50000, quantity: 1)],
        ),
      ];
      await _pumpStandalone(tester, SalesHistoryReportRepository(sales: _FakeSales(sales), clock: testNow));
      await _selectPeriod(tester, '7 Hari'); // 18–24 Nov

      final b = bars(tester);
      expect([for (final x in b) x.zero], [true, true, false, true, true, true, false]);
      expect(b[2].height, SalesChartCard.maxBarHeight); // 20 Nov: Rp 100.000
      expect(b[6].height, moreOrLessEquals(SalesChartCard.maxBarHeight / 2)); // 24 Nov: Rp 50.000
      expect(peak(tester), 'Tertinggi Rp 100.000 · 20 Nov');
    });
  });

  group('produk terlaris & riwayat (C2)', () {
    double top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

    testWidgets('tanpa transaksi (C3): kedua kartu disembunyikan; grafik lalu satu status kosong utama', (
      tester,
    ) async {
      await pumpApp(tester, AppRoutes.reports, size: _tall);
      await _openSalesTab(tester);

      expect(find.byType(TopProductsCard), findsNothing);
      expect(find.byType(RecentSalesCard), findsNothing);
      expect(find.byKey(const Key('top-products-empty')), findsNothing);
      expect(find.byKey(const Key('recent-sales-empty')), findsNothing);
      // Urutan: grafik (garis dasar nol) → status kosong halaman dengan CTA.
      expect(find.byType(SalesChartCard), findsOneWidget);
      final chart = tester.getRect(find.byType(SalesChartCard));
      expect(tester.getRect(find.byKey(const Key('sales-report-empty'))).top, greaterThan(chart.bottom));
      expect(find.byKey(const Key('sales-report-empty')), findsOneWidget);
      expect(find.text('Buka Penjualan'), findsOneWidget);
      expect(find.textContaining('pcs, unit, rol'), findsOneWidget, reason: 'catatan satuan tetap sekali');
    });

    testWidgets('setelah checkout: produk terlaris & riwayat diperbarui dari ringkasan yang sama', (tester) async {
      final app = await pumpApp(tester, AppRoutes.reports, size: const Size(412, 2600));
      await _openSalesTab(tester);

      final paper = (await app.repository.fetchItem('demo-001'))!; // Kertas Thermal, rol, Rp 18.500
      final printer = (await app.repository.fetchItem('demo-002'))!; // Printer, unit, Rp 1.450.000
      final scanner = (await app.repository.fetchItem('demo-003'))!; // Scanner, unit, Rp 890.000
      final s1 = await app.sales.checkout(const Cart().add(paper, quantity: 2).add(printer));
      final s2 = await app.sales.checkout(const Cart().add(scanner));
      final s3 = await app.sales.checkout(const Cart().add(paper, quantity: 3));
      await tester.pumpAndSettle();

      // Produk terlaris: Kertas 5 rol; Printer & Scanner sama 1 unit → omzet lebih besar dulu.
      final rows = [
        for (final id in ['demo-001', 'demo-002', 'demo-003']) find.byKey(Key('top-product-$id')),
      ];
      expect(top(tester, rows[0]), lessThan(top(tester, rows[1])));
      expect(top(tester, rows[1]), lessThan(top(tester, rows[2])));
      expect(find.descendant(of: rows[0], matching: find.text('5 rol')), findsOneWidget);
      expect(
        find.descendant(of: rows[0], matching: find.text('SKU-KRT-080 • Rp 92.500', findRichText: true)),
        findsOneWidget,
      );
      expect(find.descendant(of: rows[1], matching: find.text('1 unit')), findsOneWidget);
      expect(find.text('Top 5'), findsOneWidget);
      expect(find.byKey(const Key('top-products-empty')), findsNothing);

      // Riwayat: terbaru lebih dulu, nomor asli dari checkout.
      final saleRows = [
        for (final s in [s3, s2, s1]) find.byKey(Key('recent-sale-${s.id}')),
      ];
      expect(top(tester, saleRows[0]), lessThan(top(tester, saleRows[1])));
      expect(top(tester, saleRows[1]), lessThan(top(tester, saleRows[2])));
      expect(find.descendant(of: saleRows[0], matching: find.text(s3.number)), findsOneWidget);
      expect(s3.number, 'TRX-20261124-0003');
      expect(find.descendant(of: saleRows[2], matching: find.text('2 jenis • 3 barang')), findsOneWidget);
      expect(find.descendant(of: saleRows[2], matching: find.text('Rp 1.487.000')), findsOneWidget);
      expect(find.descendant(of: saleRows[0], matching: find.text('24 Nov 2026 • 09:00 WIB')), findsOneWidget);
      expect(find.byKey(const Key('recent-sales-empty')), findsNothing);
      expect(find.byKey(const Key('recent-sales-more')), findsNothing);
    });

    testWidgets('periode menyaring produk & riwayat secara konsisten (data uji lintas hari)', (tester) async {
      Sale sale(String id, DateTime time, String itemId, int qty) => Sale(
        id: id,
        number: 'TRX-$id',
        time: time,
        lines: [
          SaleLine(
            itemId: itemId,
            itemName: 'Barang $itemId',
            sku: 'SKU-$itemId',
            unit: 'pcs',
            unitPrice: 1000,
            quantity: qty,
          ),
        ],
      );
      final repo = SalesHistoryReportRepository(
        sales: _FakeSales([
          sale('baru', DateTime(2026, 11, 23, 10), 'a', 1),
          sale('lama', DateTime(2026, 11, 10, 10), 'b', 9),
        ]),
        clock: testNow,
      );
      await _pumpStandalone(tester, repo);

      // 30 Hari: keduanya; b lebih banyak terjual.
      expect(find.byKey(const Key('recent-sale-baru')), findsOneWidget);
      expect(find.byKey(const Key('recent-sale-lama')), findsOneWidget);
      expect(
        top(tester, find.byKey(const Key('top-product-b'))),
        lessThan(top(tester, find.byKey(const Key('top-product-a')))),
      );

      // 7 Hari: hanya transaksi 23 Nov, di kedua kartu.
      await _selectPeriod(tester, '7 Hari');
      expect(find.byKey(const Key('recent-sale-baru')), findsOneWidget);
      expect(find.byKey(const Key('recent-sale-lama')), findsNothing);
      expect(find.byKey(const Key('top-product-a')), findsOneWidget);
      expect(find.byKey(const Key('top-product-b')), findsNothing);
    });

    testWidgets('lebih dari 10 transaksi: riwayat 10 baris + keterangan "dari N"', (tester) async {
      final sales = [
        for (var h = 0; h < 12; h++)
          Sale(
            id: 'h$h',
            number: 'TRX-$h',
            time: DateTime(2026, 11, 23, h),
            lines: const [
              SaleLine(itemId: 'a', itemName: 'A', sku: 'SKU-A', unit: 'pcs', unitPrice: 1000, quantity: 1),
            ],
          ),
      ];
      await _pumpStandalone(tester, SalesHistoryReportRepository(sales: _FakeSales(sales), clock: testNow));

      expect(find.byWidgetPredicate((w) => '${w.key}'.contains('recent-sale-h')), findsNWidgets(10));
      expect(find.byKey(const Key('recent-sale-h11')), findsOneWidget);
      expect(find.byKey(const Key('recent-sale-h1')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const Key('recent-sales-more'))).data,
        'Menampilkan 10 transaksi terbaru dari 12.',
      );
    });
  });

  group('status kosong & tata letak responsif (C3)', () {
    Sale sale(String id, DateTime time, {int unitPrice = 1000, int quantity = 1}) => Sale(
      id: id,
      number: 'TRX-$id',
      time: time,
      lines: [
        SaleLine(
          itemId: 'a',
          itemName: 'Barang A',
          sku: 'SKU-A',
          unit: 'pcs',
          unitPrice: unitPrice,
          quantity: quantity,
        ),
      ],
    );

    testWidgets('transaksi Rp 0: kedua kartu tetap tampil, tanpa status kosong halaman', (tester) async {
      final repo = SalesHistoryReportRepository(
        sales: _FakeSales([sale('gratis', DateTime(2026, 11, 23, 10), unitPrice: 0, quantity: 2)]),
        clock: testNow,
      );
      await _pumpStandalone(tester, repo);

      expect(_inCard(const Key('sales-report-transactions'), '1'), findsOneWidget);
      expect(_text(tester, const Key('sales-report-revenue')), 'Rp 0');
      expect(find.byType(TopProductsCard), findsOneWidget);
      expect(find.byType(RecentSalesCard), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('top-product-a')),
          matching: find.text('SKU-A • Rp 0', findRichText: true),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byKey(const Key('recent-sale-gratis')), matching: find.text('Rp 0')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('sales-report-empty')), findsNothing);
      expect(_text(tester, const Key('sales-chart-peak')), 'Belum ada omzet pada periode ini');
    });

    testWidgets('pergantian periode: ada data → kosong → ada data lagi', (tester) async {
      // Satu transaksi 10 Nov: masuk 30 Hari, di luar 7 Hari (18–24 Nov).
      final repo = SalesHistoryReportRepository(
        sales: _FakeSales([sale('lama', DateTime(2026, 11, 10, 10))]),
        clock: testNow,
      );
      await _pumpStandalone(tester, repo);

      void expectHasData() {
        expect(find.byType(TopProductsCard), findsOneWidget);
        expect(find.byType(RecentSalesCard), findsOneWidget);
        expect(find.byKey(const Key('sales-report-empty')), findsNothing);
      }

      expectHasData();

      await _selectPeriod(tester, '7 Hari');
      expect(find.byType(TopProductsCard), findsNothing);
      expect(find.byType(RecentSalesCard), findsNothing);
      expect(find.byType(SalesChartCard), findsOneWidget);
      expect(find.byKey(const Key('sales-report-empty')), findsOneWidget);

      await _selectPeriod(tester, '30 Hari');
      expectHasData();
    });

    for (final size in const [Size(320, 568), Size(412, 915), Size(800, 360), Size(1024, 768)]) {
      final label = '${size.width.toInt()}x${size.height.toInt()}';
      // Rumus tab Stok: konten = lebar (maks. 960) − margin 2×16; berdampingan bila ≥ 720.
      final contentWidth = (size.width > 960 ? 960.0 : size.width) - 32;
      final wide = contentWidth >= 720;

      testWidgets('$label: ${wide ? 'grafik & produk berdampingan' : 'satu kolom'}, riwayat selebar konten', (
        tester,
      ) async {
        final app = await pumpApp(tester, AppRoutes.reports, size: size);
        await _openSalesTab(tester);
        final paper = (await app.repository.fetchItem('demo-001'))!;
        final printer = (await app.repository.fetchItem('demo-002'))!;
        await app.sales.checkout(const Cart().add(paper, quantity: 2).add(printer));
        await tester.pumpAndSettle();

        // Seluruh isi halaman satu anak ListView, jadi semua kartu sudah dibangun
        // walau di luar layar; posisi dibandingkan relatif terhadap satu sama lain.
        final chart = tester.getRect(find.byType(SalesChartCard));
        final products = tester.getRect(find.byType(TopProductsCard));
        final recent = tester.getRect(find.byType(RecentSalesCard));
        final contentLeft = (size.width - contentWidth) / 2;

        if (wide) {
          expect(products.top, moreOrLessEquals(chart.top, epsilon: 0.5), reason: 'sejajar atas');
          expect(products.left, greaterThan(chart.right), reason: 'produk di kanan grafik');
          expect(chart.width, moreOrLessEquals(products.width, epsilon: 0.5), reason: 'lebar sama');
          expect(recent.top, greaterThan(math.max(chart.bottom, products.bottom)));
          expect(recent.left, moreOrLessEquals(chart.left, epsilon: 0.5));
          expect(recent.right, moreOrLessEquals(products.right, epsilon: 0.5));
        } else {
          for (final r in [chart, products]) {
            expect(r.left, moreOrLessEquals(recent.left, epsilon: 0.5));
            expect(r.width, moreOrLessEquals(recent.width, epsilon: 0.5));
          }
          expect(products.top, greaterThan(chart.bottom));
          expect(recent.top, greaterThan(products.bottom));
        }
        // Riwayat selebar konten (maks. 960 di tengah).
        expect(recent.width, moreOrLessEquals(contentWidth, epsilon: 0.5));
        expect(recent.left, moreOrLessEquals(contentLeft, epsilon: 0.5));

        await tester.drag(
          find.descendant(of: find.byType(SalesReportPage), matching: find.byType(ListView)),
          const Offset(0, -4000),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    for (final size in const [Size(800, 360), Size(1024, 768)]) {
      testWidgets('${size.width.toInt()}x${size.height.toInt()} kosong: grafik selebar konten, tanpa kartu', (
        tester,
      ) async {
        await pumpApp(tester, AppRoutes.reports, size: size);
        await _openSalesTab(tester);

        final contentWidth = (size.width > 960 ? 960.0 : size.width) - 32;
        final chart = tester.getRect(find.byType(SalesChartCard));
        expect(chart.width, moreOrLessEquals(contentWidth, epsilon: 0.5));
        expect(chart.left, moreOrLessEquals((size.width - contentWidth) / 2, epsilon: 0.5));
        expect(find.byType(TopProductsCard), findsNothing);
        expect(find.byType(RecentSalesCard), findsNothing);
        expect(tester.getRect(find.byKey(const Key('sales-report-empty'))).top, greaterThan(chart.bottom));

        await tester.drag(
          find.descendant(of: find.byType(SalesReportPage), matching: find.byType(ListView)),
          const Offset(0, -4000),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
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
