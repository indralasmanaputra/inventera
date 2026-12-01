import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/theme.dart';
import 'package:mobile/features/report/domain/sales_report_summary.dart';
import 'package:mobile/features/report/presentation/widgets/top_products_card.dart';

TopProduct _p(String id, {String? name, String unit = 'pcs', int quantity = 1, int revenue = 1000, String? sku}) =>
    TopProduct(
      itemId: id,
      itemName: name ?? 'Barang $id',
      sku: sku ?? 'SKU-${id.toUpperCase()}',
      unit: unit,
      quantity: quantity,
      revenue: revenue,
    );

Future<void> _pump(WidgetTester tester, List<TopProduct> products, {double width = 412}) async {
  tester.view.physicalSize = Size(width, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: TopProductsCard(products: products),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _row(String itemId) => find.byKey(Key('top-product-$itemId'));

Finder _inRow(String itemId, Finder finder) => find.descendant(of: _row(itemId), matching: finder);

/// itemId baris yang tampil, urut atas → bawah.
List<String> _order(WidgetTester tester, List<String> ids) {
  final present = [
    for (final id in ids)
      if (_row(id).evaluate().isNotEmpty) id,
  ]..sort((a, b) => tester.getTopLeft(_row(a)).dy.compareTo(tester.getTopLeft(_row(b)).dy));
  return present;
}

void main() {
  testWidgets('urutan apa adanya dari repository, dengan peringkat 1…n', (tester) async {
    // Sengaja bukan urutan jumlah: kartu tidak boleh mengurutkan ulang.
    final products = [_p('b', quantity: 2), _p('a', quantity: 9), _p('c', quantity: 5)];
    await _pump(tester, products);

    expect(_order(tester, ['a', 'b', 'c']), ['b', 'a', 'c']);
    expect(_inRow('b', find.text('1')), findsOneWidget);
    expect(_inRow('a', find.text('2')), findsOneWidget);
    expect(_inRow('c', find.text('3')), findsOneWidget);
  });

  testWidgets('maksimal 5 produk walau diberi lebih', (tester) async {
    final ids = ['p1', 'p2', 'p3', 'p4', 'p5', 'p6', 'p7'];
    await _pump(tester, [for (final id in ids) _p(id)]);

    expect(_order(tester, ids), ['p1', 'p2', 'p3', 'p4', 'p5']);
  });

  testWidgets('badge header selalu "Top 5": daftar penuh, sebagian (1–3), dan kosong', (tester) async {
    String badge() => tester
        .widget<Text>(find.descendant(of: find.byKey(const Key('top-products-badge')), matching: find.byType(Text)))
        .data!;

    for (final count in [7, 5, 3, 2, 1, 0]) {
      await _pump(tester, [for (var i = 0; i < count; i++) _p('p$i')]);
      expect(badge(), 'Top 5', reason: '$count produk');
      // Bukan jumlah baris: tidak ada label "N produk".
      expect(find.textContaining(RegExp(r'^\d+ produk$')), findsNothing, reason: '$count produk');
    }
  });

  testWidgets('nama, SKU, omzet dari data; jumlah memakai satuan masing-masing', (tester) async {
    await _pump(tester, [
      _p('krt', name: 'Kertas Thermal 80x80mm', sku: 'SKU-KRT-080', unit: 'rol', quantity: 12, revenue: 222000),
      _p('prt', name: 'Printer Thermal', sku: 'SKU-PRT-080', unit: 'unit', quantity: 3, revenue: 4350000),
      _p('kbl', name: 'Kabel USB', sku: 'SKU-USB-001', unit: 'pcs', quantity: 3, revenue: 75000),
    ]);

    expect(_inRow('krt', find.text('Kertas Thermal 80x80mm')), findsOneWidget);
    expect(_inRow('krt', find.text('SKU-KRT-080 • Rp 222.000', findRichText: true)), findsOneWidget);
    expect(_inRow('krt', find.text('12 rol')), findsOneWidget);
    expect(_inRow('prt', find.text('SKU-PRT-080 • Rp 4.350.000', findRichText: true)), findsOneWidget);
    expect(_inRow('prt', find.text('3 unit')), findsOneWidget);
    expect(_inRow('kbl', find.text('3 pcs')), findsOneWidget);
    expect(find.text('Jumlah terjual memakai satuan masing-masing barang.'), findsOneWidget);
    // Catatan "pcs, unit, rol" milik halaman tidak diulang di kartu.
    expect(find.textContaining('pcs, unit, rol'), findsNothing);
  });

  testWidgets('nama sama dengan itemId berbeda dibedakan oleh SKU', (tester) async {
    await _pump(tester, [
      _p('a', name: 'Kabel USB', sku: 'SKU-USB-001', quantity: 4),
      _p('b', name: 'Kabel USB', sku: 'SKU-USB-002', quantity: 2),
    ]);

    expect(find.text('Kabel USB'), findsNWidgets(2));
    expect(_inRow('a', find.textContaining('SKU-USB-001', findRichText: true)), findsOneWidget);
    expect(_inRow('b', find.textContaining('SKU-USB-002', findRichText: true)), findsOneWidget);
  });

  testWidgets('kosong: pesan khusus tetap ada, badge "Top 5" tetap tampil, tanpa baris', (tester) async {
    await _pump(tester, const []);

    expect(find.byKey(const Key('top-products-empty')), findsOneWidget);
    expect(find.text('Belum ada produk terjual pada periode ini.'), findsOneWidget);
    expect(find.text('Top 5'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => '${w.key}'.contains('top-product-')), findsNothing);
  });

  testWidgets('tidak menampilkan laba/profit (harga modal tidak tersedia)', (tester) async {
    await _pump(tester, [_p('a', quantity: 3, revenue: 30000)]);
    expect(find.textContaining(RegExp('laba|untung|profit|margin|modal', caseSensitive: false)), findsNothing);
    expect(
      find.textContaining(RegExp('laba|untung|profit|margin|modal', caseSensitive: false), findRichText: true),
      findsNothing,
    );
  });

  testWidgets('nama panjang & omzet besar tidak overflow di 320 px', (tester) async {
    await _pump(tester, [
      _p(
        'a',
        name: 'Printer Kasir Thermal Bluetooth + USB 80mm Seri Profesional Gudang',
        sku: 'SKU-PRT-080-PRO-XL',
        unit: 'unit',
        quantity: 12345,
        revenue: 148500000000,
      ),
    ], width: 320);
    expect(tester.takeException(), isNull);
  });
}
