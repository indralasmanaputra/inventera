import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/inventory/presentation/inventory_page.dart';
import 'package:mobile/features/inventory/presentation/widgets/inventory_item_card.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';

/// Layar tinggi agar seluruh kartu Inventaris terbangun sekaligus.
const _tall = Size(412, 2400);

final _bell = find.byKey(const Key('dashboard-bell'));
Finder get _cards => find.byType(InventoryItemCard);
Finder _nav(String label) => find.descendant(of: find.byType(MainBottomNav), matching: find.text(label));

/// Semua kartu yang tampil berstatus Menipis/Habis (= filter "Perlu Restok").
void _expectOnlyRestock(WidgetTester tester) {
  final cards = tester.widgetList<InventoryItemCard>(_cards).toList();
  expect(cards, isNotEmpty);
  for (final c in cards) {
    expect(c.item.status.label, anyOf('Menipis', 'Habis'), reason: c.item.name);
  }
  expect(find.text('Menampilkan 5 dari 10 barang'), findsOneWidget);
}

void main() {
  testWidgets('lonceng tanpa titik merah walau ada barang perlu restok', (tester) async {
    await pumpApp(tester, AppRoutes.dashboard);

    expect(_bell, findsOneWidget);
    expect(tester.widget<IconCircleButton>(_bell).showBadge, isFalse);
    expect(find.descendant(of: _bell, matching: find.byType(BadgeDot)), findsNothing);
    expect(tester.widget<IconCircleButton>(_bell).semanticLabel, 'Lihat barang perlu restok');
  });

  testWidgets('ketuk lonceng → tab Inventaris dengan filter Perlu Restok', (tester) async {
    final app = await pumpApp(tester, AppRoutes.dashboard, size: _tall);

    await tapVisible(tester, _bell);

    expect(app.path, AppRoutes.inventory);
    expect(find.byType(InventoryPage), findsOneWidget);
    expect(tester.widget<MainBottomNav>(find.byType(MainBottomNav)).currentTab, MainTab.inventaris);
    _expectOnlyRestock(tester);
    expect(find.text('Notifikasi belum tersedia di versi ini.'), findsNothing);
  });

  testWidgets('ketuk lagi setelah filter diubah → Perlu Restok diterapkan ulang', (tester) async {
    await pumpApp(tester, AppRoutes.dashboard, size: _tall);

    await tapVisible(tester, _bell);
    _expectOnlyRestock(tester);

    // Pengguna mencari sesuatu yang lain di Inventaris lalu kembali ke Beranda.
    await tester.enterText(find.byType(EditableText), 'zzz-tidak-ada');
    await tester.pumpAndSettle();
    expect(_cards, findsNothing);
    await tapVisible(tester, _nav('Beranda'));

    await tapVisible(tester, _bell);
    _expectOnlyRestock(tester);
    expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, isEmpty);
  });

  testWidgets('tab Inventaris biasa tetap tanpa filter', (tester) async {
    await pumpApp(tester, AppRoutes.dashboard, size: _tall);
    await tapVisible(tester, _nav('Inventaris'));
    expect(_cards, findsNWidgets(10));
  });
}
