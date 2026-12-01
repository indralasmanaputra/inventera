import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/inventory/domain/inventory_validator.dart';
import 'package:mobile/features/inventory/domain/stock_movement.dart';
import 'package:mobile/features/inventory/presentation/inventory_page.dart';
import 'package:mobile/features/inventory/presentation/item_detail_page.dart';
import 'package:mobile/features/inventory/presentation/item_form_page.dart';
import 'package:mobile/features/inventory/presentation/widgets/inventory_item_card.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';

const _tall = Size(412, 2200);

Future<void> _openAddForm(WidgetTester tester) async {
  await tester.tap(find.text('Tambah'));
  await tester.pumpAndSettle();
  expect(find.byType(ItemFormPage), findsOneWidget);
}

Future<void> _fillValid(WidgetTester tester, {String sku = 'SKU-TMB-040', String name = 'Timbangan Paket 40kg'}) async {
  await tester.enterText(fieldByLabel('Nama Barang *'), name);
  await tester.enterText(fieldByLabel('Kode SKU *'), sku);
  await tester.enterText(fieldByLabel('Harga Beli (Rp) *'), '320000');
  await tester.enterText(fieldByLabel('Harga Jual (Rp) *'), '450000');
  await tester.pump();
}

Future<void> _save(WidgetTester tester, [String label = 'Simpan Barang']) async {
  await tapVisible(tester, find.text(label));
}

void main() {
  testWidgets('FAB Tambah membuka form tanpa bottom nav dengan seluruh field', (tester) async {
    await pumpApp(tester, AppRoutes.inventory, size: _tall);
    await _openAddForm(tester);

    expect(find.byType(MainBottomNav), findsNothing);
    for (final label in [
      'Tambah Barang',
      'Foto Produk',
      'Nama Barang *',
      'Kode SKU *',
      'Barcode',
      'Kategori *',
      'Satuan *',
      'Stok Awal',
      'Batas Minimum',
      'Harga Beli (Rp) *',
      'Harga Jual (Rp) *',
      'Deskripsi Barang',
      'Simpan Barang',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    // Unggah foto kini aktif (F3): kotak unggah dengan keterangan format & ukuran.
    expect(find.textContaining('Unggah foto belum tersedia'), findsNothing);
    expect(find.text('Unggah Foto Produk'), findsOneWidget);
    expect(find.text('PNG atau JPG, maks. 5 MB'), findsOneWidget);
  });

  testWidgets('form kosong menampilkan pesan wajib diisi', (tester) async {
    final app = await pumpApp(tester, AppRoutes.inventoryNew, size: _tall);
    await _save(tester);

    for (final msg in [
      InventoryValidator.nameRequired,
      InventoryValidator.skuRequired,
      InventoryValidator.purchaseRequired,
      InventoryValidator.sellingRequired,
    ]) {
      expect(find.textContaining(msg), findsOneWidget, reason: msg);
    }
    expect((await app.repository.fetchItems()).length, 10);
  });

  testWidgets('nama terlalu pendek, SKU kembar, dan barcode salah ditolak', (tester) async {
    await pumpApp(tester, AppRoutes.inventoryNew, size: _tall);
    await _fillValid(tester, name: 'AB', sku: 'sku-prt-080');
    await tester.enterText(fieldByLabel('Barcode'), '12345');
    await _save(tester);

    expect(find.textContaining(InventoryValidator.nameLength), findsOneWidget);
    expect(find.textContaining(InventoryValidator.skuDuplicate), findsOneWidget);
    expect(find.textContaining(InventoryValidator.barcodeFormat), findsOneWidget);
    expect(find.byType(ItemFormPage), findsOneWidget);
  });

  testWidgets('tambah barang valid tersimpan dan muncul di daftar', (tester) async {
    final app = await pumpApp(tester, AppRoutes.inventory, size: _tall);
    await _openAddForm(tester);
    await _fillValid(tester);
    await tapVisible(tester, find.text('Perlengkapan'));
    await tester.tap(find.text('Kemasan').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Symbols.add).first); // stok awal → 1
    await tester.pump();
    await _save(tester);

    expect(find.byType(InventoryPage), findsOneWidget);
    expect(find.text('Timbangan Paket 40kg ditambahkan ke inventaris.'), findsOneWidget);
    expect(find.text('11 barang tercatat'), findsOneWidget);
    final card = find.widgetWithText(InventoryItemCard, 'Timbangan Paket 40kg');
    expect(card, findsOneWidget);
    // Stok 1 dengan batas minimum 0 → Stok Aman.
    expect(find.descendant(of: card, matching: find.text('Stok Aman')), findsOneWidget);
    expect(find.widgetWithText(AppFilterChip, 'Kemasan'), findsOneWidget);

    final created = (await app.repository.fetchItems()).last;
    expect(created.sku, 'SKU-TMB-040');
    expect(created.category, 'Kemasan');
    expect(created.stock, 1);
    expect((await app.repository.fetchMovements(itemId: created.id)).single.type, StockMovementType.created);

    // Pencarian & filter tetap bekerja dengan barang baru.
    await tester.enterText(find.byType(EditableText), 'tmb');
    await tester.pumpAndSettle();
    expect(find.byType(InventoryItemCard), findsOneWidget);
    await drainSnackBar(tester);
  });

  testWidgets('ubah barang dari Detail: form terisi, simpan memperbarui Detail dan riwayat', (tester) async {
    final app = await pumpApp(tester, AppRoutes.itemDetail('demo-003'), size: _tall);
    await tester.tap(find.text('Ubah Data'));
    await tester.pumpAndSettle();

    expect(find.text('Ubah Barang'), findsOneWidget);
    expect(tester.widget<EditableText>(fieldByLabel('Nama Barang *')).controller.text, 'Scanner Barcode Wireless 2D');
    expect(tester.widget<EditableText>(fieldByLabel('Kode SKU *')).controller.text, 'SKU-SCN-204');
    expect(find.text('Stok Saat Ini'), findsOneWidget);

    await tester.enterText(fieldByLabel('Nama Barang *'), 'Scanner Barcode Nirkabel 2D');
    await tester.tap(find.byIcon(Symbols.add).first); // stok 6 → 7
    await tester.pump();
    await _save(tester, 'Simpan Perubahan');

    expect(find.byType(ItemDetailPage), findsOneWidget);
    expect(find.text('Scanner Barcode Nirkabel 2D'), findsOneWidget);
    expect(find.text('7 unit'), findsOneWidget);
    expect(find.textContaining('Koreksi stok saat ubah data'), findsOneWidget);
    expect((await app.repository.fetchItem('demo-003'))!.name, 'Scanner Barcode Nirkabel 2D');
    await drainSnackBar(tester);
  });

  testWidgets('ubah barang tetap boleh memakai SKU miliknya sendiri', (tester) async {
    await pumpApp(tester, AppRoutes.itemEdit('demo-002'), size: _tall);
    await _save(tester, 'Simpan Perubahan');
    expect(find.textContaining(InventoryValidator.skuDuplicate), findsNothing);
    await drainSnackBar(tester);
  });

  testWidgets('kembali dengan perubahan belum disimpan meminta konfirmasi', (tester) async {
    final app = await pumpApp(tester, AppRoutes.inventory, size: _tall);
    await _openAddForm(tester);
    await tester.enterText(fieldByLabel('Nama Barang *'), 'Draf barang');
    await tester.pump();

    await tester.tap(find.byIcon(Symbols.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Buang Perubahan?'), findsOneWidget);
    await tester.tap(find.text('Lanjut Mengisi'));
    await tester.pumpAndSettle();
    expect(find.byType(ItemFormPage), findsOneWidget);

    await tester.binding.handlePopRoute(); // tombol kembali Android
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, Buang'));
    await tester.pumpAndSettle();
    expect(find.byType(InventoryPage), findsOneWidget);
    expect((await app.repository.fetchItems()).length, 10);
  });

  testWidgets('form kosong bisa langsung ditutup tanpa konfirmasi', (tester) async {
    await pumpApp(tester, AppRoutes.inventory, size: _tall);
    await _openAddForm(tester);
    await tester.tap(find.byIcon(Symbols.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(InventoryPage), findsOneWidget);
  });

  for (final (size, inset) in const [
    (Size(320, 568), 0.0),
    (Size(320, 568), 260.0),
    (Size(820, 1180), 0.0),
    (Size(1440, 900), 0.0),
    (Size(800, 360), 0.0),
  ]) {
    testWidgets('form tidak overflow pada ${size.width.toInt()}x${size.height.toInt()} (keyboard ${inset.toInt()})', (
      tester,
    ) async {
      await pumpApp(tester, AppRoutes.itemEdit('demo-002'), size: size);
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await tester.pumpAndSettle();
      await tester.enterText(fieldByLabel('Nama Barang *'), '');
      await _save(tester, 'Simpan Perubahan'); // tampilkan pesan error juga
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
