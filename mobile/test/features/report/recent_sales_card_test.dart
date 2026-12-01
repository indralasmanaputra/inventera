import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/theme.dart';
import 'package:mobile/features/report/presentation/widgets/recent_sales_card.dart';
import 'package:mobile/features/sales/domain/sale.dart';

SaleLine _line(String id, {int quantity = 1, int price = 1000}) =>
    SaleLine(itemId: id, itemName: 'Barang $id', sku: 'SKU-$id', unit: 'pcs', unitPrice: price, quantity: quantity);

Sale _sale(String id, DateTime time, List<SaleLine> lines, {String? number}) =>
    Sale(id: id, number: number ?? 'TRX-$id', time: time, lines: lines);

Future<void> _pump(WidgetTester tester, List<Sale> sales, {int? totalCount, double width = 412}) async {
  tester.view.physicalSize = Size(width, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: RecentSalesCard(sales: sales, totalCount: totalCount ?? sales.length),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _row(String id) => find.byKey(Key('recent-sale-$id'));

List<String> _order(WidgetTester tester, List<String> ids) => [
  for (final id in ids)
    if (_row(id).evaluate().isNotEmpty) id,
]..sort((a, b) => tester.getTopLeft(_row(a)).dy.compareTo(tester.getTopLeft(_row(b)).dy));

void main() {
  testWidgets('urutan apa adanya dari repository (terbaru lebih dulu)', (tester) async {
    await _pump(tester, [
      _sale('s3', DateTime(2026, 11, 24, 9), [_line('a')]),
      _sale('s2', DateTime(2026, 11, 23, 15), [_line('a')]),
      _sale('s1', DateTime(2026, 11, 20, 8), [_line('a')]),
    ]);
    expect(_order(tester, ['s1', 's2', 's3']), ['s3', 's2', 's1']);
  });

  testWidgets('baris: nomor transaksi, tanggal & jam, jenis & kuantitas, total', (tester) async {
    await _pump(tester, [
      _sale('s1', DateTime(2026, 11, 24, 9, 5), [
        _line('a', quantity: 2, price: 18500),
        _line('b', price: 1450000),
      ], number: 'TRX-20261124-0001'),
    ]);

    Finder inRow(String text) => find.descendant(of: _row('s1'), matching: find.text(text));
    expect(inRow('TRX-20261124-0001'), findsOneWidget);
    expect(inRow('24 Nov 2026 • 09:05 WIB'), findsOneWidget);
    expect(inRow('2 jenis • 3 barang'), findsOneWidget);
    expect(inRow('Rp 1.487.000'), findsOneWidget);
    expect(find.text('Riwayat Transaksi'), findsOneWidget);
    expect(find.text('Maks. 10 transaksi terbaru'), findsOneWidget);
  });

  testWidgets('maksimal 10 baris; keterangan "10 dari N" bila transaksi lebih banyak', (tester) async {
    final sales = [
      for (var h = 11; h >= 0; h--) _sale('h$h', DateTime(2026, 11, 23, h), [_line('a')]),
    ];
    await _pump(tester, sales, totalCount: 12);

    expect(_order(tester, [for (var h = 0; h < 12; h++) 'h$h']), [for (var h = 11; h >= 2; h--) 'h$h']);
    expect(
      tester.widget<Text>(find.byKey(const Key('recent-sales-more'))).data,
      'Menampilkan 10 transaksi terbaru dari 12.',
    );
  });

  testWidgets('tanpa keterangan tambahan bila semua transaksi sudah tampil', (tester) async {
    await _pump(tester, [
      _sale('s1', DateTime(2026, 11, 24), [_line('a')]),
    ], totalCount: 1);
    expect(find.byKey(const Key('recent-sales-more')), findsNothing);
  });

  testWidgets('kosong: pesan khusus tanpa baris', (tester) async {
    await _pump(tester, const []);
    expect(find.byKey(const Key('recent-sales-empty')), findsOneWidget);
    expect(find.text('Belum ada transaksi tercatat pada periode ini.'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => '${w.key}'.contains('recent-sale-')), findsNothing);
    expect(find.byKey(const Key('recent-sales-more')), findsNothing);
  });

  testWidgets('tidak mengarang info yang tidak ada di model (bayar, kasir, pelanggan)', (tester) async {
    await _pump(tester, [
      _sale('s1', DateTime(2026, 11, 24, 9), [_line('a', quantity: 2)]),
      _sale('s2', DateTime(2026, 11, 23, 9), [_line('b')]),
    ]);
    expect(
      find.textContaining(
        RegExp('kasir|pelanggan|customer|tunai|cash|qris|transfer|metode|bayar|invoice|faktur', caseSensitive: false),
      ),
      findsNothing,
    );
  });

  test('format keterangan memakai formatter aplikasi', () {
    final sale = _sale('s1', DateTime(2026, 1, 5, 14, 30), [
      _line('a', quantity: 1200),
      _line('b', quantity: 3),
      _line('c'),
    ]);
    expect(RecentSalesCard.timeCaption(sale), '5 Jan 2026 • 14:30 WIB');
    expect(RecentSalesCard.itemsCaption(sale), '3 jenis • 1.204 barang');
    expect(RecentSalesCard.moreCaption(10, 10), isNull);
    expect(RecentSalesCard.moreCaption(10, 1500), 'Menampilkan 10 transaksi terbaru dari 1.500.');
  });

  testWidgets('total besar tidak overflow di 320 px', (tester) async {
    await _pump(tester, [
      _sale('s1', DateTime(2026, 11, 24, 9), [
        _line('a', quantity: 999, price: 148500000),
      ], number: 'TRX-20261124-9999'),
    ], width: 320);
    expect(tester.takeException(), isNull);
  });
}
