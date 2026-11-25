import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/dashboard/presentation/widgets/kpi_card.dart';
import 'package:mobile/features/inventory/presentation/widgets/inventory_item_card.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../support/app_harness.dart';

const _phone = Size(390, 844);
const _tablet = Size(820, 1180);
const _desktop = Size(1440, 900);

Finder _nav(String label) => find.descendant(of: find.byType(MainBottomNav), matching: find.text(label));

void main() {
  testWidgets('HP: Inventaris 1 kolom, KPI 2×2', (tester) async {
    await pumpApp(tester, AppRoutes.inventory, size: _phone);
    final cards = find.byType(InventoryItemCard);
    expect(tester.getTopLeft(cards.at(1)).dy, greaterThan(tester.getBottomLeft(cards.at(0)).dy));

    await tester.tap(_nav('Beranda'));
    await tester.pumpAndSettle();
    final kpis = find.byType(KpiCard);
    expect(tester.getTopLeft(kpis.at(0)).dy, tester.getTopLeft(kpis.at(1)).dy);
    expect(tester.getTopLeft(kpis.at(2)).dy, greaterThan(tester.getTopLeft(kpis.at(0)).dy));
  });

  for (final size in [_tablet, _desktop]) {
    final name = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('$name: Inventaris 2 kolom, konten di tengah maks. 960', (tester) async {
      await pumpApp(tester, AppRoutes.inventory, size: size);
      final cards = find.byType(InventoryItemCard);
      final a = tester.getRect(cards.at(0));
      final b = tester.getRect(cards.at(1));
      expect(a.top, b.top); // berdampingan
      expect(b.left, greaterThan(a.right));
      expect(b.right - a.left, lessThanOrEqualTo(960));
      expect(a.left + (size.width - b.right), moreOrLessEquals(2 * a.left, epsilon: 1)); // simetris
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: Beranda KPI 4 kolom dan menu bottom nav terkumpul di tengah', (tester) async {
      await pumpApp(tester, AppRoutes.dashboard, size: size);
      final kpis = find.byType(KpiCard);
      final top = tester.getTopLeft(kpis.at(0)).dy;
      for (var i = 1; i < 4; i++) {
        expect(tester.getTopLeft(kpis.at(i)).dy, top);
      }
      expect(tester.getTopRight(kpis.at(3)).dx - tester.getTopLeft(kpis.at(0)).dx, lessThanOrEqualTo(960));

      final left = tester.getCenter(_nav('Beranda')).dx;
      final right = tester.getCenter(_nav('Pengaturan')).dx;
      expect(right - left, lessThanOrEqualTo(MainBottomNav.maxItemsWidth));
      expect((left + right) / 2, moreOrLessEquals(size.width / 2, epsilon: 1));

      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: Detail & form dibatasi maks. 640', (tester) async {
      await pumpApp(tester, AppRoutes.itemDetail('demo-002'), size: size);
      final card = tester.getRect(find.byType(AppCard).first);
      expect(card.width, lessThanOrEqualTo(640));
      expect(card.center.dx, moreOrLessEquals(size.width / 2, epsilon: 1));

      await tester.tap(find.text('Ubah Data'));
      await tester.pumpAndSettle();
      final field = tester.getRect(find.byType(AppCard).first);
      expect(field.width, lessThanOrEqualTo(640));
      expect(tester.takeException(), isNull);
    });
  }
}
