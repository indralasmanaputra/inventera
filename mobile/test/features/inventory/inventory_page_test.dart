import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/inventory/presentation/item_detail_page.dart';
import 'package:mobile/features/inventory/data/in_memory_inventory_repository.dart';
import 'package:mobile/features/inventory/presentation/inventory_page.dart';
import 'package:mobile/features/inventory/presentation/widgets/inventory_item_card.dart';
import 'package:mobile/shared/widgets/widgets.dart';

/// Layar tinggi agar seluruh 10 kartu terbangun sekaligus.
Future<InMemoryInventoryRepository> _pump(WidgetTester tester, {Size size = const Size(412, 2000)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = InMemoryInventoryRepository();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: InventoryPage(repository: repo),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

Finder get _cards => find.byType(InventoryItemCard);

Finder _badgeOf(String itemName, String badge) =>
    find.descendant(of: find.widgetWithText(InventoryItemCard, itemName), matching: find.text(badge));

Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(EditableText), text);
  await tester.pumpAndSettle();
}

/// Chip bisa berada di luar layar pada deretan yang digeser horizontal.
Future<void> _chip(WidgetTester tester, String label) async {
  final chip = find.widgetWithText(AppFilterChip, label);
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('halaman Inventaris tampil dengan semua elemen', (tester) async {
    await _pump(tester);

    expect(find.text('Inventaris'), findsOneWidget);
    expect(find.text('10 barang tercatat'), findsOneWidget);
    expect(find.text('Muat Ulang'), findsOneWidget);
    expect(find.byType(AppSearchBar), findsOneWidget);
    for (final c in ['Semua', 'Perlengkapan', 'Perangkat', 'Gudang', 'Aksesori']) {
      expect(find.widgetWithText(AppFilterChip, c), findsOneWidget);
    }
    expect(find.widgetWithText(AppExtendedFab, 'Tambah'), findsOneWidget);
  });

  testWidgets('penanda data demo terlihat', (tester) async {
    await _pump(tester, size: const Size(412, 915));
    final banner = find.byKey(const Key('inventory-demo-banner'));
    expect(banner, findsOneWidget);
    expect(find.textContaining('Data demo'), findsOneWidget);
    expect(tester.getBottomLeft(banner).dy, lessThan(915));
  });

  testWidgets('data demo tampil lengkap: foto, nama, SKU, kategori, stok, harga', (tester) async {
    await _pump(tester);

    expect(_cards, findsNWidgets(10));
    final printer = find.widgetWithText(InventoryItemCard, 'Printer Kasir Thermal 80mm');
    expect(find.descendant(of: printer, matching: find.text('SKU-PRT-080 • Perangkat')), findsOneWidget);
    expect(find.descendant(of: printer, matching: find.text('42 unit')), findsOneWidget);
    expect(find.descendant(of: printer, matching: find.text('Rp 1.450.000')), findsOneWidget);
    expect(find.descendant(of: printer, matching: find.byType(Image)), findsOneWidget);
    // Barang tanpa foto memakai placeholder.
    final kabel = find.widgetWithText(InventoryItemCard, 'Kabel USB Type-C 1 m');
    expect(find.descendant(of: kabel, matching: find.byIcon(Symbols.inventory_2)), findsOneWidget);
  });

  testWidgets('badge status stok sesuai aturan', (tester) async {
    await _pump(tester);

    expect(_badgeOf('Rak Besi Modular 5 Susun', 'Habis'), findsOneWidget); // 0
    expect(_badgeOf('Laci Uang Kasir 5 Sekat', 'Habis'), findsOneWidget); // 0
    expect(_badgeOf('Scanner Barcode Wireless 2D', 'Menipis'), findsOneWidget); // 6 ≤ 10
    expect(_badgeOf('Tinta Printer Hitam 100 ml', 'Menipis'), findsOneWidget); // 8 = 8
    expect(_badgeOf('Mesin Kasir Android 15"', 'Stok Aman'), findsOneWidget); // 3 > 2
    expect(_badgeOf('Kertas Thermal 80x80mm', 'Stok Aman'), findsOneWidget); // 120 > 30
  });

  testWidgets('pencarian berdasarkan nama', (tester) async {
    await _pump(tester);
    await _search(tester, 'printer kasir');

    expect(_cards, findsOneWidget);
    expect(find.widgetWithText(InventoryItemCard, 'Printer Kasir Thermal 80mm'), findsOneWidget);
    expect(find.text('Menampilkan 1 dari 10 barang'), findsOneWidget);
  });

  testWidgets('pencarian berdasarkan SKU', (tester) async {
    await _pump(tester);
    await _search(tester, 'sku-lbl');

    expect(_cards, findsOneWidget);
    expect(find.widgetWithText(InventoryItemCard, 'Label Stiker Barcode 50x30'), findsOneWidget);
  });

  testWidgets('pencarian berdasarkan kategori', (tester) async {
    await _pump(tester);
    await _search(tester, 'aksesori');

    expect(_cards, findsNWidgets(2));
  });

  testWidgets('filter kategori', (tester) async {
    await _pump(tester);
    await _chip(tester, 'Gudang');

    expect(_cards, findsNWidgets(2));
    expect(find.widgetWithText(InventoryItemCard, 'Rak Besi Modular 5 Susun'), findsOneWidget);
    expect(find.widgetWithText(InventoryItemCard, 'Hand Pallet 2 Ton'), findsOneWidget);

    await _chip(tester, 'Semua');
    expect(_cards, findsNWidgets(10));
  });

  testWidgets('pencarian dan filter bersamaan', (tester) async {
    await _pump(tester);
    await _chip(tester, 'Perangkat');
    await _search(tester, 'kasir');

    expect(_cards, findsNWidgets(2));
    expect(find.widgetWithText(InventoryItemCard, 'Laci Uang Kasir 5 Sekat'), findsNothing); // Aksesori
  });

  testWidgets('EmptyState muncul dan Reset Pencarian mengembalikan semua barang', (tester) async {
    final repo = await _pump(tester);
    await _chip(tester, 'Aksesori');
    await _search(tester, 'printer');

    expect(_cards, findsNothing);
    expect(find.text('Barang Tidak Ditemukan'), findsOneWidget);

    await tester.tap(find.text('Reset Pencarian'));
    await tester.pumpAndSettle();
    expect(_cards, findsNWidgets(10));
    expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, isEmpty);
    expect(tester.widget<AppFilterChip>(find.widgetWithText(AppFilterChip, 'Semua')).selected, isTrue);
    // Data sumber tidak berubah.
    expect((await repo.fetchItems()).length, 10);
  });

  testWidgets('tombol × menghapus pencarian', (tester) async {
    await _pump(tester);
    await _search(tester, 'tinta');
    expect(_cards, findsOneWidget);

    await tester.tap(find.byIcon(Symbols.close));
    await tester.pumpAndSettle();
    expect(_cards, findsNWidgets(10));
    expect(find.byIcon(Symbols.close), findsNothing);
  });

  // Tahap 6: kartu kini membuka Detail Barang (sebelumnya hanya pemberitahuan).
  testWidgets('kartu barang membuka Detail Barang', (tester) async {
    tester.view.physicalSize = const Size(412, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = createAppRouter(initialLocation: AppRoutes.inventory);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(theme: AppTheme.light, routerConfig: router));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Kertas Thermal 80x80mm'));
    await tester.pumpAndSettle();
    expect(find.byType(ItemDetailPage), findsOneWidget);
    // Route yang di-push tercatat di match terakhir.
    expect(router.routerDelegate.currentConfiguration.last.matchedLocation, AppRoutes.itemDetail('demo-001'));
  });

  for (final (size, inset) in const [
    (Size(320, 568), 0.0),
    (Size(320, 568), 260.0), // keyboard terbuka
    (Size(800, 360), 0.0),
  ]) {
    testWidgets('tidak overflow pada ${size.width.toInt()}x${size.height.toInt()} (keyboard ${inset.toInt()})', (
      tester,
    ) async {
      await _pump(tester, size: size);
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await tester.pumpAndSettle();
      await _search(tester, 'a');
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
