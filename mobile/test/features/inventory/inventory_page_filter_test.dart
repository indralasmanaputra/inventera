import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/inventory/presentation/widgets/inventory_filter_sheet.dart';
import 'package:mobile/features/inventory/presentation/widgets/inventory_item_card.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';

/// Layar tinggi agar seluruh kartu terbangun sekaligus.
const _tall = Size(412, 2400);

Finder get _cards => find.byType(InventoryItemCard);

List<String> _cardNames(WidgetTester tester) => [
  for (final c in tester.widgetList<InventoryItemCard>(_cards)) c.item.name,
];

Finder _nav(String label) => find.descendant(of: find.byType(MainBottomNav), matching: find.text(label));

Future<void> _openSheet(WidgetTester tester) async {
  await tapVisible(tester, find.byIcon(Symbols.tune));
  expect(find.byType(InventoryFilterSheet), findsOneWidget);
}

/// Chip di dalam panel (label "Semua" juga ada di deretan kategori halaman).
Future<void> _sheetChip(WidgetTester tester, String label) => tapVisible(
  tester,
  find.descendant(of: find.byType(InventoryFilterSheet), matching: find.widgetWithText(AppFilterChip, label)),
);

Future<void> _applyFilter(WidgetTester tester, {String? stock, String? sort}) async {
  await _openSheet(tester);
  if (stock != null) await _sheetChip(tester, stock);
  if (sort != null) await _sheetChip(tester, sort);
  await tapVisible(tester, find.widgetWithText(AppButton, 'Terapkan'));
  expect(find.byType(InventoryFilterSheet), findsNothing);
}

Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(EditableText), text);
  await tester.pumpAndSettle();
}

Future<void> _categoryChip(WidgetTester tester, String label) =>
    tapVisible(tester, find.widgetWithText(AppFilterChip, label));

void main() {
  testWidgets('tombol filter membuka panel Filter & Urutkan (bukan lagi pemberitahuan)', (tester) async {
    await pumpApp(tester, AppRoutes.inventory, size: _tall);
    await _openSheet(tester);

    expect(find.text('Filter & Urutkan'), findsOneWidget);
    expect(find.text('Filter lanjutan belum tersedia di versi ini.'), findsNothing);
    expect(tester.widget<Text>(find.byKey(const Key('filter-sheet-count'))).data, '10 barang sesuai filter');
  });

  testWidgets('Perlu Restok menampilkan Menipis + Habis beserta jumlahnya', (tester) async {
    await pumpApp(tester, AppRoutes.inventory, size: _tall);
    await _applyFilter(tester, stock: 'Perlu Restok');

    expect(_cards, findsNWidgets(5));
    for (final c in tester.widgetList<InventoryItemCard>(_cards)) {
      expect(c.item.status.label, anyOf('Menipis', 'Habis'));
    }
    expect(find.text('Menampilkan 5 dari 10 barang'), findsOneWidget);
    expect(find.text('10 barang tercatat'), findsOneWidget); // subjudul tetap total
  });

  testWidgets('status Stok Aman, Menipis, dan Habis', (tester) async {
    await pumpApp(tester, AppRoutes.inventory, size: _tall);
    for (final (label, count) in const [('Stok Aman', 5), ('Menipis', 3), ('Habis', 2)]) {
      await _applyFilter(tester, stock: label);
      expect(_cards, findsNWidgets(count), reason: label);
      expect(find.text('Menampilkan $count dari 10 barang'), findsOneWidget, reason: label);
    }
    expect(_cardNames(tester), ['Rak Besi Modular 5 Susun', 'Laci Uang Kasir 5 Sekat']);
  });

  testWidgets('urutan mengubah susunan kartu tanpa mengurangi jumlah', (tester) async {
    await pumpApp(tester, AppRoutes.inventory, size: _tall);

    await _applyFilter(tester, sort: 'Stok Tertinggi');
    expect(_cards, findsNWidgets(10));
    expect(_cardNames(tester).take(2), ['Kertas Thermal 80x80mm', 'Printer Kasir Thermal 80mm']);
    expect(find.textContaining('Menampilkan'), findsNothing); // urutan saja tidak menyaring

    await _applyFilter(tester, sort: 'Nama A–Z');
    expect(_cardNames(tester).first, 'Hand Pallet 2 Ton');
    expect(_cardNames(tester).last, 'Tinta Printer Hitam 100 ml');

    await _applyFilter(tester, sort: 'Bawaan');
    expect(_cardNames(tester).first, 'Kertas Thermal 80x80mm');
  });

  testWidgets('pencarian barcode dan multi-kata di halaman', (tester) async {
    await pumpApp(tester, AppRoutes.inventory, size: _tall);

    await _search(tester, '8991234567890');
    expect(_cardNames(tester), ['Printer Kasir Thermal 80mm']);

    await _search(tester, 'kasir printer');
    expect(_cardNames(tester), ['Printer Kasir Thermal 80mm']);
  });

  testWidgets('kombinasi pencarian + kategori + status + urutan; pratinjau memakai kriteria aktif', (tester) async {
    await pumpApp(tester, AppRoutes.inventory, size: _tall);
    await _categoryChip(tester, 'Perangkat');
    await _search(tester, 'kasir');
    expect(_cards, findsNWidgets(2)); // Printer Kasir, Mesin Kasir

    await _openSheet(tester);
    expect(tester.widget<Text>(find.byKey(const Key('filter-sheet-count'))).data, '2 barang sesuai filter');
    await _sheetChip(tester, 'Stok Aman');
    await _sheetChip(tester, 'Stok Terendah');
    await tapVisible(tester, find.widgetWithText(AppButton, 'Terapkan'));

    expect(_cardNames(tester), ['Mesin Kasir Android 15"', 'Printer Kasir Thermal 80mm']); // 3 lalu 42
    expect(find.text('Menampilkan 2 dari 10 barang'), findsOneWidget);

    await _search(tester, 'barcode');
    expect(_cards, findsNothing); // Scanner (Perangkat) berstatus Menipis, bukan Stok Aman
    expect(find.text('Barang Tidak Ditemukan'), findsOneWidget);
  });

  testWidgets('menutup panel tanpa Terapkan tidak mengubah filter', (tester) async {
    await pumpApp(tester, AppRoutes.inventory, size: _tall);
    await _openSheet(tester);
    await _sheetChip(tester, 'Habis');
    await tester.tapAt(const Offset(10, 10)); // latar di atas panel
    await tester.pumpAndSettle();

    expect(find.byType(InventoryFilterSheet), findsNothing);
    expect(_cards, findsNWidgets(10));
  });

  testWidgets('panel berada di atas bottom nav: ketukan di posisi tab tidak berpindah tab', (tester) async {
    final app = await pumpApp(tester, AppRoutes.inventory);
    await _openSheet(tester);

    // Panel (navigator utama) menutupi area bottom nav, jadi ketukan diserap panel.
    await tester.tapAt(tester.getCenter(_nav('Laporan')));
    await tester.pumpAndSettle();

    expect(app.path, AppRoutes.inventory);
    expect(find.byType(InventoryFilterSheet), findsOneWidget);
  });

  group('indikator filter aktif', () {
    final dot = find.byKey(const Key('search-filter-active'));

    testWidgets('tidak tampil secara bawaan, maupun hanya karena pencarian/kategori', (tester) async {
      await pumpApp(tester, AppRoutes.inventory, size: _tall);
      expect(dot, findsNothing);
      await _search(tester, 'kasir');
      await _categoryChip(tester, 'Perangkat');
      expect(dot, findsNothing); // keduanya sudah terlihat langsung di halaman
    });

    testWidgets('tampil saat status atau urutan bukan bawaan', (tester) async {
      await pumpApp(tester, AppRoutes.inventory, size: _tall);

      await _applyFilter(tester, stock: 'Menipis');
      expect(dot, findsOneWidget);

      await _applyFilter(tester, stock: 'Semua', sort: 'Stok Terendah');
      expect(dot, findsOneWidget); // urutan saja juga dihitung

      await _applyFilter(tester, sort: 'Bawaan');
      expect(dot, findsNothing);
    });
  });

  group('reset menyeluruh', () {
    Future<void> setEverything(WidgetTester tester) async {
      await _categoryChip(tester, 'Perlengkapan');
      await _search(tester, 'printer');
      await _applyFilter(tester, stock: 'Menipis', sort: 'Nama Z–A');
    }

    void expectCleared(WidgetTester tester) {
      expect(_cards, findsNWidgets(10));
      expect(_cardNames(tester).first, 'Kertas Thermal 80x80mm'); // urutan bawaan
      expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, isEmpty);
      expect(tester.widget<AppFilterChip>(find.widgetWithText(AppFilterChip, 'Semua')).selected, isTrue);
      expect(find.byKey(const Key('search-filter-active')), findsNothing);
      expect(find.textContaining('Menampilkan'), findsNothing);
    }

    testWidgets('Reset di panel mengosongkan pencarian, kategori, status, dan urutan', (tester) async {
      await pumpApp(tester, AppRoutes.inventory, size: _tall);
      await setEverything(tester);
      expect(_cardNames(tester), ['Tinta Printer Hitam 100 ml']);

      await _openSheet(tester);
      await tapVisible(tester, find.widgetWithText(AppButton, 'Reset'));

      expect(find.byType(InventoryFilterSheet), findsNothing);
      expectCleared(tester);

      // Panel dibuka lagi dengan pilihan bawaan.
      await _openSheet(tester);
      final selected = tester
          .widgetList<AppFilterChip>(
            find.descendant(of: find.byType(InventoryFilterSheet), matching: find.byType(AppFilterChip)),
          )
          .where((c) => c.selected)
          .map((c) => c.label);
      expect(selected, ['Semua', 'Bawaan']);
    });

    testWidgets('Reset Pencarian di hasil kosong juga mengosongkan status dan urutan', (tester) async {
      await pumpApp(tester, AppRoutes.inventory, size: _tall);
      await _applyFilter(tester, stock: 'Habis', sort: 'Stok Tertinggi');
      await _search(tester, 'printer'); // tidak ada printer yang habis
      expect(find.text('Barang Tidak Ditemukan'), findsOneWidget);

      await tapVisible(tester, find.text('Reset Pencarian'));
      expectCleared(tester);
    });
  });

  testWidgets('status dan urutan bertahan saat pindah tab', (tester) async {
    await pumpApp(tester, AppRoutes.inventory, size: _tall);
    await _applyFilter(tester, stock: 'Habis', sort: 'Nama A–Z');
    expect(_cardNames(tester), ['Laci Uang Kasir 5 Sekat', 'Rak Besi Modular 5 Susun']);

    await tester.tap(_nav('Beranda'));
    await tester.pumpAndSettle();
    await tester.tap(_nav('Inventaris'));
    await tester.pumpAndSettle();

    expect(_cardNames(tester), ['Laci Uang Kasir 5 Sekat', 'Rak Besi Modular 5 Susun']);
  });
}
