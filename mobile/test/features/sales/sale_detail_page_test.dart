import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/router/app_routes.dart';
import 'package:mobile/core/theme/theme.dart';
import 'package:mobile/features/report/presentation/widgets/recent_sales_card.dart';
import 'package:mobile/features/sales/domain/cart.dart';
import 'package:mobile/features/sales/domain/sale.dart';
import 'package:mobile/features/sales/domain/sales_repository.dart';
import 'package:mobile/features/sales/presentation/sale_detail_page.dart';

/// Repository palsu: [onFetch] menentukan hasil setiap `fetchSale`.
class _FakeSales extends ChangeNotifier implements SalesRepository {
  _FakeSales(this.onFetch);

  Future<Sale?> Function(String id) onFetch;
  final List<String> requested = [];

  @override
  bool get isDemo => false;

  @override
  Listenable get changes => this;

  @override
  Future<List<Sale>> fetchSales() async => const [];

  @override
  Future<Sale?> fetchSale(String id) {
    requested.add(id);
    return onFetch(id);
  }

  @override
  Future<Sale> checkout(Cart cart, {String? note}) => throw UnimplementedError();
}

Sale _sale({String? note, String id = '41'}) => Sale(
  id: id,
  number: 'TRX-20261124-0007',
  time: DateTime(2026, 11, 24, 9, 5),
  lines: const [
    SaleLine(itemId: 'a', itemName: 'Kabel USB-C', sku: 'KBL-001', unit: 'pcs', unitPrice: 18500, quantity: 2),
    SaleLine(itemId: 'b', itemName: 'Router WiFi', sku: 'RTR-002', unit: 'unit', unitPrice: 1450000, quantity: 1),
  ],
  note: note,
);

Future<void> _pump(WidgetTester tester, _FakeSales repo, {double width = 412, bool settle = true}) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: SaleDetailPage(repository: repo, saleId: '41'),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

Finder _inLine(String itemId, String text) =>
    find.descendant(of: find.byKey(Key('sale-line-$itemId')), matching: find.text(text));

void main() {
  testWidgets('menampilkan nomor, waktu WIB, barang, total, total barang, dan catatan', (tester) async {
    final repo = _FakeSales((_) async => _sale(note: 'Pelanggan tetap'));
    await _pump(tester, repo);

    expect(repo.requested, ['41']);
    expect(find.text('Detail Transaksi'), findsOneWidget);
    expect(find.text('TRX-20261124-0007'), findsOneWidget);
    expect(find.text('24 Nov 2026 • 09:05 WIB'), findsOneWidget);

    expect(_inLine('a', 'Kabel USB-C'), findsOneWidget);
    expect(_inLine('a', 'KBL-001'), findsOneWidget);
    expect(_inLine('a', '2 pcs × Rp 18.500'), findsOneWidget);
    expect(_inLine('a', 'Rp 37.000'), findsOneWidget);
    expect(_inLine('b', 'Router WiFi'), findsOneWidget);
    expect(_inLine('b', 'RTR-002'), findsOneWidget);
    expect(_inLine('b', '1 unit × Rp 1.450.000'), findsOneWidget);
    expect(_inLine('b', 'Rp 1.450.000'), findsOneWidget);

    Finder inSummary(String text) =>
        find.descendant(of: find.byKey(const Key('sale-detail-summary')), matching: find.text(text));
    expect(inSummary('3 barang'), findsOneWidget);
    expect(inSummary('Rp 1.487.000'), findsOneWidget);

    expect(find.byKey(const Key('sale-detail-note')), findsOneWidget);
    expect(find.text('Pelanggan tetap'), findsOneWidget);
  });

  testWidgets('tanpa catatan: kartu catatan tidak tampil', (tester) async {
    await _pump(tester, _FakeSales((_) async => _sale()));
    expect(find.byKey(const Key('sale-detail-note')), findsNothing);
    expect(find.text('Catatan'), findsNothing);
  });

  testWidgets('memuat: indikator loading sampai data datang', (tester) async {
    final completer = Completer<Sale?>();
    await _pump(tester, _FakeSales((_) => completer.future), settle: false);
    expect(find.byKey(const Key('sale-detail-loading')), findsOneWidget);

    completer.complete(_sale());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sale-detail-loading')), findsNothing);
    expect(find.text('TRX-20261124-0007'), findsOneWidget);
  });

  testWidgets('gagal: pesan galat + "Coba Lagi" memuat ulang tanpa crash', (tester) async {
    var fail = true;
    final repo = _FakeSales((_) async => fail ? throw Exception('offline') : _sale());
    await _pump(tester, repo);

    expect(find.byKey(const Key('sale-detail-error')), findsOneWidget);
    expect(find.text('Gagal Memuat Transaksi'), findsOneWidget);
    expect(tester.takeException(), isNull);

    fail = false;
    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();

    expect(repo.requested, ['41', '41']);
    expect(find.byKey(const Key('sale-detail-error')), findsNothing);
    expect(find.text('TRX-20261124-0007'), findsOneWidget);
  });

  testWidgets('tidak ditemukan: status khusus', (tester) async {
    await _pump(tester, _FakeSales((_) async => null));
    expect(find.byKey(const Key('sale-detail-not-found')), findsOneWidget);
    expect(find.text('Transaksi Tidak Ditemukan'), findsOneWidget);
  });

  testWidgets('nama panjang & total besar tidak overflow di 320 px', (tester) async {
    final sale = Sale(
      id: '41',
      number: 'TRX-20261124-9999',
      time: DateTime(2026, 11, 24, 9),
      lines: const [
        SaleLine(
          itemId: 'a',
          itemName: 'Printer Laser Multifungsi Warna Dengan Nama Sangat Panjang Sekali',
          sku: 'PRN-LASER-MULTIFUNGSI-0001',
          unit: 'unit',
          unitPrice: 148500000,
          quantity: 999,
        ),
      ],
      note: 'Catatan yang cukup panjang untuk memastikan teks dibungkus dengan benar di layar sempit.',
    );
    await _pump(tester, _FakeSales((_) async => sale), width: 320);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Riwayat Transaksi → ketuk baris → /transaksi/:id membuka detail; kembali ke riwayat', (tester) async {
    final sale = _sale();
    final repo = _FakeSales((id) async => id == sale.id ? sale : null);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: SingleChildScrollView(
              child: RecentSalesCard(
                sales: [sale],
                totalCount: 1,
                onSaleSelected: (s) => context.push(AppRoutes.saleDetail(s.id)),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/transaksi/:id',
          builder: (context, state) => SaleDetailPage(repository: repo, saleId: state.pathParameters['id']!),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(theme: AppTheme.light, routerConfig: router));
    await tester.pumpAndSettle();

    expect(AppRoutes.saleDetail('41'), '/transaksi/41');
    await tester.tap(find.byKey(const Key('recent-sale-41')));
    await tester.pumpAndSettle();

    expect(repo.requested, ['41']);
    expect(find.text('Detail Transaksi'), findsOneWidget);
    expect(find.byKey(const Key('sale-detail-summary')), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('recent-sales-card')), findsOneWidget);
  });

  testWidgets('RecentSalesCard tanpa onSaleSelected: baris tidak dapat diketuk', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: RecentSalesCard(sales: [_sale()], totalCount: 1)),
      ),
    );
    expect(
      find.descendant(of: find.byKey(const Key('recent-sales-card')), matching: find.bySemanticsLabel(RegExp('Lihat detail'))),
      findsNothing,
    );
  });
}
