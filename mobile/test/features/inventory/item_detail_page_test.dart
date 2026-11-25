import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/inventory/domain/stock_movement.dart';
import 'package:mobile/features/inventory/presentation/inventory_page.dart';
import 'package:mobile/features/inventory/presentation/item_detail_page.dart';
import 'package:mobile/features/inventory/presentation/widgets/inventory_item_card.dart';
import 'package:mobile/features/inventory/presentation/widgets/stock_adjust_sheet.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';

Finder _inSheet(Finder f) => find.descendant(of: find.byType(StockAdjustSheet), matching: f);

void main() {
  testWidgets('Detail menampilkan seluruh data barang tanpa bottom nav', (tester) async {
    await pumpApp(tester, AppRoutes.itemDetail('demo-002'), size: const Size(412, 2400));

    expect(find.byType(ItemDetailPage), findsOneWidget);
    expect(find.byType(MainBottomNav), findsNothing);
    for (final text in [
      'Detail Barang',
      'Perangkat',
      'Printer Kasir Thermal 80mm',
      'SKU-PRT-080',
      'Stok Aman',
      '42 unit',
      'Unit',
      'Rp 1,45 Jt',
      'Rp 1,1 Jt',
      '8991234567890',
      'EAN-13',
      'Ubah Data',
      'Sesuaikan Stok',
    ]) {
      expect(find.text(text), findsWidgets, reason: text);
    }
    expect(find.textContaining('Printer struk thermal'), findsOneWidget);
    expect(find.textContaining('Pengiriman cabang barat'), findsOneWidget);
  });

  testWidgets('barang tanpa foto, barcode, dan deskripsi memakai placeholder', (tester) async {
    await pumpApp(tester, AppRoutes.itemDetail('demo-006'), size: const Size(412, 2000));

    expect(find.byKey(const Key('item-photo-placeholder')), findsOneWidget);
    expect(find.text('Belum ada barcode'), findsOneWidget);
    expect(find.text('Belum ada deskripsi.'), findsOneWidget);
  });

  testWidgets('kembali ke daftar mempertahankan pencarian', (tester) async {
    final app = await pumpApp(tester, AppRoutes.inventory, size: const Size(412, 1400));
    await tester.enterText(find.byType(EditableText), 'printer');
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Printer Kasir Thermal 80mm'));
    expect(find.byType(ItemDetailPage), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Kembali'));
    await tester.pumpAndSettle();
    expect(app.path, AppRoutes.inventory);
    expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, 'printer');
    expect(find.byType(InventoryItemCard), findsNWidgets(2));
  });

  testWidgets('hapus: batal tidak mengubah apa pun', (tester) async {
    final app = await pumpApp(tester, AppRoutes.itemDetail('demo-002'));
    await tester.tap(find.bySemanticsLabel('Hapus Barang'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus Barang Ini?'), findsOneWidget);

    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.byType(ItemDetailPage), findsOneWidget);
    expect(await app.repository.fetchItem('demo-002'), isNotNull);
  });

  testWidgets('hapus: konfirmasi menghapus barang, kembali ke daftar, riwayat tetap ada', (tester) async {
    final app = await pumpApp(tester, AppRoutes.inventory, size: const Size(412, 2000));
    await tapVisible(tester, find.text('Printer Kasir Thermal 80mm'));

    await tester.tap(find.bySemanticsLabel('Hapus Barang'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, Hapus'));
    await tester.pumpAndSettle();

    expect(find.byType(InventoryPage), findsOneWidget);
    expect(find.text('Printer Kasir Thermal 80mm dihapus dari inventaris.'), findsOneWidget);
    expect(find.widgetWithText(InventoryItemCard, 'Printer Kasir Thermal 80mm'), findsNothing);
    expect(find.text('9 barang tercatat'), findsOneWidget);
    final history = await app.repository.fetchMovements(itemId: 'demo-002');
    expect(history.first.type, StockMovementType.removed);
    expect(history.length, greaterThan(1));
    await drainSnackBar(tester);
  });

  testWidgets('Sesuaikan Stok masuk memperbarui stok dan riwayat', (tester) async {
    final app = await pumpApp(tester, AppRoutes.itemDetail('demo-003'), size: const Size(412, 1600));
    await tester.tap(find.text('Sesuaikan Stok'));
    await tester.pumpAndSettle();
    expect(find.byType(StockAdjustSheet), findsOneWidget);

    for (var i = 0; i < 4; i++) {
      await tester.tap(_inSheet(find.byIcon(Symbols.add)));
      await tester.pump();
    }
    expect(_inSheet(find.text('Stok akhir 11 unit')), findsOneWidget);
    await tester.enterText(_inSheet(fieldByLabel('Catatan (opsional)')), 'PO-2026-200');
    await tester.tap(_inSheet(find.text('Simpan Stok')));
    await tester.pumpAndSettle();

    expect(find.byType(StockAdjustSheet), findsNothing);
    expect(find.text('Stok diperbarui menjadi 11 unit.'), findsOneWidget);
    expect(find.text('11 unit'), findsOneWidget);
    expect(find.text('Stok Aman'), findsOneWidget); // 11 > minimum 10
    expect(find.textContaining('PO-2026-200'), findsOneWidget);
    expect((await app.repository.fetchItem('demo-003'))!.stock, 11);
    await drainSnackBar(tester);
  });

  testWidgets('Sesuaikan Stok keluar dibatasi stok yang ada', (tester) async {
    await pumpApp(tester, AppRoutes.itemDetail('demo-005'), size: const Size(412, 1600)); // stok 0
    await tester.tap(find.text('Sesuaikan Stok'));
    await tester.pumpAndSettle();
    await tester.tap(_inSheet(find.text('Stok Keluar')));
    await tester.pumpAndSettle();
    expect(_inSheet(find.text('Stok habis')), findsOneWidget);

    await tester.tap(_inSheet(find.text('Simpan Stok')));
    await tester.pumpAndSettle();
    expect(_inSheet(find.text('Stok habis, tidak ada yang bisa dikeluarkan.')), findsOneWidget);

    await tester.tap(_inSheet(find.text('Batal')));
    await tester.pumpAndSettle();
    expect(find.byType(StockAdjustSheet), findsNothing);
  });

  testWidgets('id yang tidak ada menampilkan Barang Tidak Ditemukan', (tester) async {
    final app = await pumpApp(tester, AppRoutes.itemDetail('tidak-ada'));

    expect(find.text('Barang Tidak Ditemukan'), findsOneWidget);
    await tester.tap(find.text('Kembali ke Inventaris'));
    await tester.pumpAndSettle();
    expect(app.path, AppRoutes.inventory);
  });

  for (final size in const [Size(320, 568), Size(820, 1180), Size(1440, 900), Size(800, 360)]) {
    testWidgets('Detail tidak overflow pada ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await pumpApp(tester, AppRoutes.itemDetail('demo-002'), size: size);
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sesuaikan Stok'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
