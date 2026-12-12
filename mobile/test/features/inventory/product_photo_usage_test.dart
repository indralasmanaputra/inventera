import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/inventory/presentation/widgets/inventory_item_card.dart';
import 'package:mobile/features/inventory/presentation/widgets/item_photo.dart';
import 'package:mobile/features/report/presentation/widgets/low_stock_report_card.dart';
import 'package:mobile/features/sales/domain/cart.dart';
import 'package:mobile/features/sales/presentation/widgets/cart_sheet.dart';
import 'package:mobile/features/sales/presentation/widgets/sale_product_tile.dart';
import 'package:mobile/features/scan/domain/scanned_code.dart';
import 'package:mobile/features/scan/presentation/widgets/scanned_code_panel.dart';

const _url = 'http://api.test/media/products/kabel.jpg';

InventoryItem _item({String id = '7', String? photoUrl = _url, int stock = 3}) => InventoryItem(
  id: id,
  name: 'Kabel LAN Cat6 305m',
  sku: 'KBL-C6-305',
  category: 'Perangkat',
  stock: stock,
  unit: 'rol',
  minStock: 5,
  unitPrice: 1450000,
  purchasePrice: 1100000,
  photoUrl: photoUrl,
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
  await tester.pump();
}

/// [ItemPhoto] di dalam [scope] menampilkan [url] lewat Image.network, ukuran [size].
void _expectNetworkPhoto(WidgetTester tester, Finder scope, {required String url, required double size}) {
  final photo = tester.widget<ItemPhoto>(find.descendant(of: scope, matching: find.byType(ItemPhoto), matchRoot: true));
  expect(photo.photoUrl, url);
  expect((photo.width, photo.height), (size, size));
  final network = find.descendant(of: scope, matching: find.byKey(const Key('item-photo-network')));
  expect(network, findsOneWidget);
  final provider = tester.widget<Image>(network).image;
  expect(((provider is ResizeImage ? provider.imageProvider : provider) as NetworkImage).url, url);
}

void _expectPlaceholder(Finder scope) {
  expect(find.descendant(of: scope, matching: find.byKey(const Key('item-photo-placeholder'))), findsOneWidget);
  expect(find.descendant(of: scope, matching: find.byKey(const Key('item-photo-network'))), findsNothing);
}

Widget _cartSheet(InventoryItem item) => CartSheet(
  cart: ValueNotifier(const Cart().add(item)),
  notice: ValueNotifier<String?>(null),
  onQuantityChanged: (_, _) {},
  onRemove: (_) {},
  onCheckout: () async => throw UnimplementedError(),
);

Widget _scanPanel(InventoryItem item) => ScannedCodePanel(
  code: const ScannedCode('KBL-C6-305', ScanSource.manual),
  onScanAgain: () {},
  lookup: (_) async => item,
);

void main() {
  test('ukuran baku foto barang', () {
    expect(ItemPhotoSize.card, 64);
    expect(ItemPhotoSize.list, 48);
    expect(ItemPhotoSize.compact, 40);
  });

  group('ukuran baku dipakai konsisten', () {
    testWidgets('kartu Inventaris = card (64)', (tester) async {
      await _pump(tester, InventoryItemCard(item: _item(), onPressed: () {}));
      _expectNetworkPhoto(tester, find.byType(InventoryItemCard), url: _url, size: ItemPhotoSize.card);
    });

    testWidgets('baris Penjualan = list (48)', (tester) async {
      await _pump(tester, SaleProductTile(item: _item(), quantityInCart: 0, onAdd: () {}));
      _expectNetworkPhoto(tester, find.byType(SaleProductTile), url: _url, size: ItemPhotoSize.list);
    });
  });

  group('keranjang (2.1)', () {
    testWidgets('baris keranjang menampilkan foto produk 40px', (tester) async {
      await _pump(tester, _cartSheet(_item()));
      _expectNetworkPhoto(tester, find.byKey(const Key('cart-photo-7')), url: _url, size: ItemPhotoSize.compact);
    });

    testWidgets('tanpa foto → ikon', (tester) async {
      await _pump(tester, _cartSheet(_item(photoUrl: null)));
      _expectPlaceholder(find.byKey(const Key('cart-photo-7')));
    });
  });

  group('hasil pindai (2.2)', () {
    testWidgets('barang cocok menampilkan foto di samping nama', (tester) async {
      await _pump(tester, _scanPanel(_item()));
      await tester.pumpAndSettle();
      final match = find.byKey(const Key('scan-lookup-match'));
      expect(find.descendant(of: match, matching: find.text('Kabel LAN Cat6 305m')), findsOneWidget);
      _expectNetworkPhoto(tester, find.byKey(const Key('scan-match-photo')), url: _url, size: ItemPhotoSize.card);
    });

    testWidgets('tanpa foto → ikon', (tester) async {
      await _pump(tester, _scanPanel(_item(photoUrl: null)));
      await tester.pumpAndSettle();
      _expectPlaceholder(find.byKey(const Key('scan-match-photo')));
    });
  });

  group('Laporan Stok Menipis (2.3)', () {
    testWidgets('setiap baris punya foto 40px; tanpa foto → ikon', (tester) async {
      await _pump(
        tester,
        LowStockReportCard(items: [_item(), _item(id: '8', photoUrl: null, stock: 0)], onItemPressed: (_) {}),
      );
      _expectNetworkPhoto(tester, find.byKey(const ValueKey('low-stock-photo-7')), url: _url, size: ItemPhotoSize.compact);
      _expectPlaceholder(find.byKey(const ValueKey('low-stock-photo-8')));
    });
  });

  testWidgets('foto gagal diunduh → ikon, tidak crash (keranjang)', (tester) async {
    await _pump(tester, _cartSheet(_item()));
    final placeholder = find.byKey(const Key('item-photo-placeholder'));
    for (var i = 0; i < 20 && placeholder.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    expect(placeholder, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
