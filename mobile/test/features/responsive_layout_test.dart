import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/dashboard/presentation/widgets/kpi_card.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:mobile/features/inventory/presentation/widgets/inventory_filter_sheet.dart';
import 'package:mobile/features/inventory/presentation/widgets/inventory_item_card.dart';
import 'package:mobile/features/report/presentation/widgets/inventory_value_card.dart';
import 'package:mobile/features/report/presentation/widgets/low_stock_report_card.dart';
import 'package:mobile/features/report/presentation/widgets/movement_total_card.dart';
import 'package:mobile/features/scan/presentation/widgets/scan_viewfinder.dart';
import 'package:mobile/features/settings/presentation/widgets/account_status_card.dart';
import 'package:mobile/features/settings/presentation/widgets/app_info_card.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../support/app_harness.dart';
import '../support/fake_scan_camera.dart';

const _phone = Size(390, 844);
const _tablet = Size(820, 1180);
const _desktop = Size(1440, 900);

Finder _nav(String label) => find.descendant(of: find.byType(MainBottomNav), matching: find.text(label));

void main() {
  /// Pemindai dengan kamera palsu; laser dihentikan agar pumpAndSettle selesai.
  Future<void> pumpScanner(WidgetTester tester, Size size) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, AppRoutes.scan, size: size, scanCameraFactory: FakeScanCamera.new);
  }

  for (final size in const [Size(320, 568), _phone]) {
    testWidgets('${size.width.toInt()}x${size.height.toInt()}: pemindai panel selebar layar, kotak bidik di tengah', (
      tester,
    ) async {
      await pumpScanner(tester, size);
      final panel = tester.getRect(find.byKey(const Key('scan-bottom-panel')));
      expect(panel.width, size.width);
      expect(panel.bottom, size.height); // panel utuh, menempel di bawah tanpa perlu digulir
      final finder = tester.getRect(find.byType(ScanViewfinder));
      // Ukuran penuh bila cukup ruang; di layar kecil diperkecil dengan proporsi sama.
      expect(finder.width, lessThanOrEqualTo(ScanViewfinder.size.width));
      expect(finder.width / finder.height, moreOrLessEquals(256 / 208, epsilon: 0.01));
      if (size == _phone) expect(finder.size, ScanViewfinder.size);
      expect(finder.center.dx, moreOrLessEquals(size.width / 2, epsilon: 0.5));
      expect(finder.top, greaterThan(0));
      expect(finder.bottom, lessThan(panel.top)); // tidak tertutup panel
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in [_tablet, _desktop]) {
    testWidgets('${size.width.toInt()}x${size.height.toInt()}: pemindai panel maks. 640 di tengah', (tester) async {
      await pumpScanner(tester, size);
      final panel = tester.getRect(find.byKey(const Key('scan-bottom-panel')));
      expect(panel.width, lessThanOrEqualTo(640));
      expect(panel.center.dx, moreOrLessEquals(size.width / 2, epsilon: 0.5));
      expect(panel.bottom, size.height);
      final finder = tester.getRect(find.byType(ScanViewfinder));
      expect(finder.size, ScanViewfinder.size);
      expect(finder.center.dx, moreOrLessEquals(size.width / 2, epsilon: 0.5));
      // Header selebar panel: tombol Tutup sejajar tepi kiri isi, bukan tepi layar.
      final close = tester.getRect(find.bySemanticsLabel('Tutup Pemindai'));
      expect(close.left, greaterThanOrEqualTo(panel.left));
      expect(tester.takeException(), isNull);
    });
  }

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

  testWidgets('HP: Laporan kartu masuk/keluar berdampingan, grafik di atas stok menipis', (tester) async {
    await pumpApp(tester, AppRoutes.reports, size: _phone);
    final totals = find.byType(MovementTotalCard);
    final a = tester.getRect(totals.at(0));
    final b = tester.getRect(totals.at(1));
    expect(a.top, b.top);
    expect(a.height, b.height); // tinggi disamakan
    expect(b.left, greaterThan(a.right));

    final value = tester.getRect(find.byType(InventoryValueCard));
    final lowStock = tester.getRect(find.byType(LowStockReportCard));
    expect(lowStock.top, greaterThan(value.bottom));
    expect(value.width, moreOrLessEquals(_phone.width - 32, epsilon: 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('HP: Pengaturan kartu & tombol Keluar selebar konten', (tester) async {
    await pumpApp(tester, AppRoutes.settings, size: _phone);
    final account = tester.getRect(find.byType(AccountStatusCard));
    final info = tester.getRect(find.byType(AppInfoCard));
    final signOut = tester.getRect(find.widgetWithText(AppButton, 'Keluar'));
    expect(account.width, moreOrLessEquals(_phone.width - 32, epsilon: 0.5));
    expect(info.width, account.width);
    expect(signOut.width, account.width);
    expect(info.top, greaterThan(account.bottom));
    expect(signOut.top, greaterThan(info.bottom));
    expect(tester.takeException(), isNull);
  });

  /// Membuka panel filter Inventaris, memilih Perlu Restok, lalu menerapkannya.
  Future<Rect> openAndApplyFilter(WidgetTester tester) async {
    await tapVisible(tester, find.byIcon(Symbols.tune));
    final sheet = tester.getRect(find.byType(InventoryFilterSheet));
    await tapVisible(
      tester,
      find.descendant(
        of: find.byType(InventoryFilterSheet),
        matching: find.widgetWithText(AppFilterChip, 'Perlu Restok'),
      ),
    );
    await tapVisible(tester, find.widgetWithText(AppButton, 'Terapkan'));
    return sheet;
  }

  for (final size in const [Size(320, 568), _phone]) {
    testWidgets(
      '${size.width.toInt()}x${size.height.toInt()}: panel filter selebar layar, daftar tersaring tanpa overflow',
      (tester) async {
        await pumpApp(tester, AppRoutes.inventory, size: size);
        final sheet = await openAndApplyFilter(tester);
        expect(sheet.width, size.width);
        expect(find.byKey(const Key('search-filter-active')), findsOneWidget);
        expect(find.text('Menampilkan 5 dari 10 barang'), findsOneWidget);

        await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final size in [_tablet, _desktop]) {
    testWidgets('${size.width.toInt()}x${size.height.toInt()}: panel filter maks. 640 di tengah, hasil tetap 2 kolom', (
      tester,
    ) async {
      await pumpApp(tester, AppRoutes.inventory, size: size);
      final sheet = await openAndApplyFilter(tester);
      expect(sheet.width, lessThanOrEqualTo(640));
      expect(sheet.center.dx, moreOrLessEquals(size.width / 2, epsilon: 1));

      final cards = find.byType(InventoryItemCard);
      expect(cards, findsNWidgets(5));
      expect(tester.getRect(cards.at(0)).top, tester.getRect(cards.at(1)).top); // berdampingan
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in [_tablet, _desktop]) {
    testWidgets('${size.width.toInt()}x${size.height.toInt()}: Pengaturan maks. 640 di tengah', (tester) async {
      await pumpApp(tester, AppRoutes.settings, size: size);
      for (final finder in [
        find.byType(AccountStatusCard),
        find.byType(AppInfoCard),
        find.widgetWithText(AppButton, 'Keluar'),
      ]) {
        final rect = tester.getRect(finder);
        expect(rect.width, lessThanOrEqualTo(640));
        expect(rect.center.dx, moreOrLessEquals(size.width / 2, epsilon: 1));
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in [_tablet, _desktop]) {
    testWidgets(
      '${size.width.toInt()}x${size.height.toInt()}: Laporan maks. 960 di tengah, grafik & stok menipis berdampingan',
      (tester) async {
        await pumpApp(tester, AppRoutes.reports, size: size);
        final value = tester.getRect(find.byType(InventoryValueCard));
        final lowStock = tester.getRect(find.byType(LowStockReportCard));
        expect(value.top, lowStock.top);
        expect(lowStock.left, greaterThan(value.right));
        expect(lowStock.right - value.left, lessThanOrEqualTo(960));
        expect((value.left + lowStock.right) / 2, moreOrLessEquals(size.width / 2, epsilon: 1));

        final totals = find.byType(MovementTotalCard);
        expect(tester.getRect(totals.at(0)).left, value.left);
        expect(tester.getRect(totals.at(1)).right, lowStock.right);

        await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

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
