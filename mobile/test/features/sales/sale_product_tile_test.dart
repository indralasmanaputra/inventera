import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/inventory/presentation/widgets/item_photo.dart';
import 'package:mobile/features/sales/presentation/widgets/sale_product_tile.dart';

import '../../support/photo_fixtures.dart';

const _url = 'http://api.test/media/products/kabel.jpg';

InventoryItem _item({String? photoUrl, bool withBytes = false}) => InventoryItem(
  id: '7',
  name: 'Kabel LAN Cat6 305m',
  sku: 'KBL-C6-305',
  category: 'Perangkat',
  stock: 12,
  unit: 'rol',
  minStock: 5,
  unitPrice: 1450000,
  purchasePrice: 1100000,
  photoUrl: photoUrl,
  photoBytes: withBytes ? pngA : null,
);

Future<void> _pump(WidgetTester tester, InventoryItem item) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SaleProductTile(item: item, quantityInCart: 0, onAdd: () {}),
      ),
    ),
  );
}

final _network = find.byKey(const Key('item-photo-network'));
final _placeholder = find.byKey(const Key('item-photo-placeholder'));

void main() {
  testWidgets('produk dengan photoUrl → foto lewat Image.network (sama dengan kartu Inventaris)', (tester) async {
    await _pump(tester, _item(photoUrl: _url));

    expect(_network, findsOneWidget);
    final provider = tester.widget<Image>(_network).image;
    expect(((provider is ResizeImage ? provider.imageProvider : provider) as NetworkImage).url, _url);

    final photo = tester.widget<ItemPhoto>(find.byType(ItemPhoto));
    expect(photo.photoUrl, _url);
    expect((photo.width, photo.height), (48.0, 48.0));
  });

  testWidgets('produk tanpa foto → ikon placeholder', (tester) async {
    await _pump(tester, _item());

    expect(_placeholder, findsOneWidget);
    expect(_network, findsNothing);
  });

  testWidgets('foto gagal diunduh → ikon placeholder, tidak crash', (tester) async {
    await _pump(tester, _item(photoUrl: _url));
    // `flutter test` menolak semua permintaan HTTP → errorBuilder.
    for (var i = 0; i < 20 && _placeholder.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    expect(_placeholder, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('foto lokal (bytes) tetap diutamakan di atas photoUrl, seperti ItemPhoto di tempat lain', (tester) async {
    await _pump(tester, _item(photoUrl: _url, withBytes: true));

    expect(find.byKey(const Key('item-photo-bytes')), findsOneWidget);
    expect(_network, findsNothing);
  });
}
