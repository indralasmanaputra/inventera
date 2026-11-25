import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/inventory/domain/inventory_filter.dart';
import 'package:mobile/features/inventory/presentation/widgets/inventory_filter_sheet.dart';
import 'package:mobile/shared/widgets/widgets.dart';

/// Hasil terakhir dari sheet; `closed` membedakan "masih terbuka" dari "ditutup tanpa hasil (null)".
class _Host {
  InventoryFilterResult? result;
  bool closed = false;
}

/// Jumlah palsu per status agar pratinjau dapat diuji.
int _fakeCount(StockFilter s) => switch (s) {
  StockFilter.all => 10,
  StockFilter.available => 5,
  StockFilter.low => 3,
  StockFilter.out => 2,
  StockFilter.needsRestock => 5,
};

Future<_Host> _open(
  WidgetTester tester, {
  StockFilter stock = StockFilter.all,
  InventorySort sort = InventorySort.recorded,
  Size size = const Size(412, 915),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final host = _Host();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                host.result = await showInventoryFilterSheet(context, stock: stock, sort: sort, countFor: _fakeCount);
                host.closed = true;
              },
              child: const Text('buka'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('buka'));
  await tester.pumpAndSettle();
  return host;
}

AppFilterChip _chip(WidgetTester tester, String label) =>
    tester.widget<AppFilterChip>(find.widgetWithText(AppFilterChip, label));

Future<void> _tapChip(WidgetTester tester, String label) async {
  final chip = find.widgetWithText(AppFilterChip, label);
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

String _count(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('filter-sheet-count'))).data!;

void main() {
  testWidgets('menampilkan semua pilihan status dan urutan dengan pilihan awal', (tester) async {
    await _open(tester, stock: StockFilter.out, sort: InventorySort.stockAsc);

    expect(find.text('Filter & Urutkan'), findsOneWidget);
    expect(find.text('Status Stok'), findsOneWidget);
    expect(find.text('Urutkan'), findsOneWidget);
    for (final s in StockFilter.values) {
      expect(find.widgetWithText(AppFilterChip, s.label), findsOneWidget, reason: s.label);
    }
    for (final s in InventorySort.values) {
      expect(find.widgetWithText(AppFilterChip, s.label), findsOneWidget, reason: s.label);
    }
    expect(_chip(tester, 'Habis').selected, isTrue);
    expect(_chip(tester, 'Stok Terendah').selected, isTrue);
    expect(_chip(tester, 'Semua').selected, isFalse);
    expect(_count(tester), '2 barang sesuai filter');
    expect(find.widgetWithText(AppButton, 'Reset'), findsOneWidget);
    expect(find.widgetWithText(AppButton, 'Terapkan'), findsOneWidget);
  });

  testWidgets('pratinjau jumlah mengikuti status yang dipilih', (tester) async {
    await _open(tester);
    expect(_count(tester), '10 barang sesuai filter');

    await _tapChip(tester, 'Perlu Restok');
    expect(_count(tester), '5 barang sesuai filter');
    expect(_chip(tester, 'Perlu Restok').selected, isTrue);
    expect(_chip(tester, 'Semua').selected, isFalse);

    await _tapChip(tester, 'Menipis');
    expect(_count(tester), '3 barang sesuai filter');
  });

  testWidgets('Terapkan mengembalikan status dan urutan yang dipilih', (tester) async {
    final host = await _open(tester);
    await _tapChip(tester, 'Habis');
    await _tapChip(tester, 'Nama Z–A');
    await tester.tap(find.widgetWithText(AppButton, 'Terapkan'));
    await tester.pumpAndSettle();

    expect(find.byType(InventoryFilterSheet), findsNothing);
    expect(host.closed, isTrue);
    expect(host.result!.resetAll, isFalse);
    expect(host.result!.stock, StockFilter.out);
    expect(host.result!.sort, InventorySort.nameDesc);
  });

  testWidgets('Reset mengembalikan permintaan reset menyeluruh', (tester) async {
    final host = await _open(tester, stock: StockFilter.low, sort: InventorySort.stockDesc);
    await tester.tap(find.widgetWithText(AppButton, 'Reset'));
    await tester.pumpAndSettle();

    expect(host.result!.resetAll, isTrue);
    expect(host.result!.stock, isNull);
    expect(host.result!.sort, isNull);
  });

  testWidgets('ditutup lewat latar tanpa memilih → null (tidak ada perubahan)', (tester) async {
    final host = await _open(tester);
    await _tapChip(tester, 'Habis');
    await tester.tapAt(const Offset(10, 10)); // area latar di atas sheet
    await tester.pumpAndSettle();

    expect(find.byType(InventoryFilterSheet), findsNothing);
    expect(host.closed, isTrue);
    expect(host.result, isNull);
  });

  for (final size in const [Size(320, 568), Size(800, 360), Size(1440, 900)]) {
    testWidgets('tidak overflow pada ${size.width.toInt()}x${size.height.toInt()}, maks. 640', (tester) async {
      await _open(tester, size: size);
      expect(tester.takeException(), isNull);
      final sheet = tester.getRect(find.byType(InventoryFilterSheet));
      expect(sheet.width, lessThanOrEqualTo(640));
      expect(sheet.center.dx, moreOrLessEquals(size.width / 2, epsilon: 1));

      // Tombol bawah dapat dijangkau (digulir bila layar pendek).
      await tester.ensureVisible(find.widgetWithText(AppButton, 'Terapkan'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(AppButton, 'Terapkan'));
      await tester.pumpAndSettle();
      expect(find.byType(InventoryFilterSheet), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
