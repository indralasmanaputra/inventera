import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/constants/app_images.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/theme/theme.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/inventory/presentation/item_detail_page.dart';
import 'package:mobile/features/inventory/presentation/widgets/inventory_item_card.dart';
import 'package:mobile/features/inventory/presentation/widgets/item_photo.dart';
import 'package:mobile/features/sales/presentation/widgets/sale_product_tile.dart';

import '../../support/app_harness.dart';

/// PNG 1×1 piksel yang valid, dibuat di dalam test (tanpa file eksternal).
final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

const _bytesKey = Key('item-photo-bytes');
const _assetKey = Key('item-photo-asset');
const _placeholderKey = Key('item-photo-placeholder');

/// Sumber gambar sebenarnya (Image dengan cacheWidth membungkusnya dalam ResizeImage).
ImageProvider _provider(WidgetTester tester, Finder image) {
  final provider = tester.widget<Image>(image).image;
  return provider is ResizeImage ? provider.imageProvider : provider;
}

InventoryItem _item({String id = 'x', String? imagePath, Uint8List? photoBytes}) => InventoryItem(
  id: id,
  name: 'Barang $id',
  sku: 'SKU-${id.toUpperCase()}',
  category: 'Perlengkapan',
  stock: 10,
  unit: 'pcs',
  minStock: 2,
  unitPrice: 1000,
  purchasePrice: 800,
  imagePath: imagePath,
  photoBytes: photoBytes,
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('ItemPhoto: prioritas sumber', () {
    testWidgets('bytes tersedia → Image.memory dengan bytes tersebut', (tester) async {
      await _pump(tester, ItemPhoto(path: null, photoBytes: _png, width: 64, height: 64));

      expect(find.byKey(_bytesKey), findsOneWidget);
      expect(find.byKey(_assetKey), findsNothing);
      expect(find.byKey(_placeholderKey), findsNothing);
      final provider = _provider(tester, find.byKey(_bytesKey));
      expect(provider, isA<MemoryImage>());
      expect((provider as MemoryImage).bytes, _png);
      // Ukuran dan cara pangkas sama seperti foto aset.
      final image = tester.widget<Image>(find.byKey(_bytesKey));
      expect([image.width, image.height, image.fit], [64, 64, BoxFit.cover]);
    });

    testWidgets('bytes null atau kosong + path ada → Image.asset', (tester) async {
      for (final bytes in [null, Uint8List(0)]) {
        await _pump(tester, ItemPhoto(path: AppImages.productKertasThermal, photoBytes: bytes, height: 120));

        expect(find.byKey(_assetKey), findsOneWidget, reason: 'bytes = $bytes');
        expect(find.byKey(_bytesKey), findsNothing);
        final provider = _provider(tester, find.byKey(_assetKey));
        expect((provider as AssetImage).assetName, AppImages.productKertasThermal);
      }
    });

    testWidgets('bytes null/kosong + path null → placeholder', (tester) async {
      for (final bytes in [null, Uint8List(0)]) {
        await _pump(tester, ItemPhoto(path: null, photoBytes: bytes, width: 48, height: 48));

        expect(find.byKey(_placeholderKey), findsOneWidget, reason: 'bytes = $bytes');
        expect(find.byType(Image), findsNothing);
      }
    });

    testWidgets('bytes dan path sama-sama ada → bytes diutamakan', (tester) async {
      await _pump(tester, ItemPhoto(path: AppImages.productPrinterThermal, photoBytes: _png, height: 224));

      expect(find.byKey(_bytesKey), findsOneWidget);
      expect(find.byKey(_assetKey), findsNothing);
    });

    testWidgets('bytes bukan gambar → placeholder setelah gagal dibaca, tanpa crash', (tester) async {
      final invalid = Uint8List.fromList(utf8.encode('ini bukan gambar'));
      await _pump(tester, ItemPhoto(path: null, photoBytes: invalid, width: 64, height: 64));

      // Decode gambar berjalan di luar fake-async; beri waktu nyata lalu pump ulang.
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump();

      expect(find.byKey(_placeholderKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('foto demo lama (aset) tetap tampil seperti sebelumnya', (tester) async {
      await _pump(tester, const ItemPhoto(path: AppImages.productScannerBarcode, width: 64, height: 64));

      expect(find.byKey(_assetKey), findsOneWidget);
      final image = tester.widget<Image>(find.byKey(_assetKey));
      expect([image.width, image.height, image.fit], [64, 64, BoxFit.cover]);
      expect(_provider(tester, find.byKey(_assetKey)), isA<AssetImage>());
    });

    testWidgets('lebar null (foto besar) memakai lebar induk untuk bytes juga', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pump(tester, ItemPhoto(path: null, photoBytes: _png, height: 160));

      final image = tester.widget<Image>(find.byKey(_bytesKey));
      expect(image.width, double.infinity);
      expect(tester.getSize(find.byKey(_bytesKey)).width, 400 - 32);
      expect((tester.widget<Image>(find.byKey(_bytesKey)).image as ResizeImage).width, 368);
    });
  });

  group('pemanggil meneruskan photoBytes', () {
    testWidgets('kartu Inventaris: foto unggahan memakai bytes; barang demo tetap aset', (tester) async {
      await _pump(
        tester,
        Column(
          children: [
            InventoryItemCard(
              key: const Key('card-upload'),
              item: _item(id: 'up', photoBytes: _png),
              onPressed: () {},
            ),
            InventoryItemCard(
              key: const Key('card-demo'),
              item: _item(id: 'demo', imagePath: AppImages.productRakBesi),
              onPressed: () {},
            ),
          ],
        ),
      );

      final uploaded = find.descendant(of: find.byKey(const Key('card-upload')), matching: find.byKey(_bytesKey));
      expect(uploaded, findsOneWidget);
      expect((_provider(tester, uploaded) as MemoryImage).bytes, _png);
      expect(find.descendant(of: find.byKey(const Key('card-demo')), matching: find.byKey(_assetKey)), findsOneWidget);
    });

    testWidgets('baris Penjualan: foto unggahan memakai bytes', (tester) async {
      await _pump(
        tester,
        SaleProductTile(
          item: _item(id: 'up', photoBytes: _png),
          quantityInCart: 0,
          onAdd: () {},
        ),
      );

      final photo = find.descendant(of: find.byType(SaleProductTile), matching: find.byKey(_bytesKey));
      expect(photo, findsOneWidget);
      expect((_provider(tester, photo) as MemoryImage).bytes, _png);
      expect(tester.getSize(photo), const Size(48, 48));
    });

    testWidgets('Detail Barang: foto unggahan dari repository; barang demo tetap aset', (tester) async {
      final app = await pumpApp(tester, AppRoutes.inventory, size: const Size(412, 2000));
      final created = await app.repository.create(
        InventoryItemInput(
          name: 'Barang Berfoto',
          sku: 'SKU-FOTO-200',
          category: 'Perlengkapan',
          unit: 'pcs',
          stock: 5,
          minStock: 1,
          purchasePrice: 1000,
          unitPrice: 1500,
          photo: PhotoChange.replace(_png),
        ),
      );
      await tester.pumpAndSettle();

      // Kartu di daftar Inventaris ikut menampilkan foto unggahan.
      final card = find.byWidgetPredicate((w) => w is InventoryItemCard && w.item.id == created.id);
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      expect(find.descendant(of: card, matching: find.byKey(_bytesKey)), findsOneWidget);

      app.router.push(AppRoutes.itemDetail(created.id));
      await tester.pumpAndSettle();
      final photo = find.descendant(of: find.byType(ItemDetailPage), matching: find.byKey(_bytesKey));
      expect(photo, findsOneWidget);
      expect((_provider(tester, photo) as MemoryImage).bytes, _png);
      expect(tester.getSize(photo).height, 224);

      app.router.go(AppRoutes.itemDetail('demo-002'));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byType(ItemDetailPage), matching: find.byKey(_assetKey)), findsOneWidget);
      expect(find.descendant(of: find.byType(ItemDetailPage), matching: find.byKey(_bytesKey)), findsNothing);
    });
  });
}
