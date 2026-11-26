import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/auth/presentation/login_page.dart';
import 'package:mobile/features/dashboard/presentation/dashboard_page.dart';
import 'package:mobile/features/inventory/presentation/inventory_page.dart';
import 'package:mobile/features/inventory/presentation/widgets/inventory_item_card.dart';
import 'package:mobile/features/report/presentation/report_page.dart';
import 'package:mobile/features/scan/data/scan_camera.dart';
import 'package:mobile/features/scan/presentation/scan_page.dart';
import 'package:mobile/features/settings/presentation/settings_page.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/fake_scan_camera.dart';

late GoRouter _router;

/// Kamera asli tidak tersedia di `flutter test`: pemindai selalu memakai
/// [FakeScanCamera] ([camera] bila diberikan, selain itu kamera palsu baru).
Future<void> _pumpApp(WidgetTester tester, String location, {FakeScanCamera? camera}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _router = createAppRouter(initialLocation: location, scanCameraFactory: () => camera ?? FakeScanCamera());
  addTearDown(_router.dispose);
  await tester.pumpWidget(MaterialApp.router(theme: AppTheme.light, routerConfig: _router));
  await tester.pumpAndSettle();
}

String get _path => _router.routerDelegate.currentConfiguration.uri.path;

Finder _nav(String label) => find.descendant(of: find.byType(MainBottomNav), matching: find.text(label));

Future<void> _tapNav(WidgetTester tester, String label) async {
  await tester.tap(_nav(label));
  await tester.pumpAndSettle();
}

/// Laser pemindai berulang tanpa henti; mode "kurangi animasi" menghentikannya
/// agar `pumpAndSettle` dapat selesai saat pemindai terbuka.
void _reduceMotion(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

Future<void> _closeScanner(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel('Tutup Pemindai'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Login menampilkan tautan Lihat Demo yang langsung membuka Beranda demo', (tester) async {
    await _pumpApp(tester, AppRoutes.login);

    final link = find.byKey(const Key('login-demo-link'));
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.text('Lihat Demo'), findsOneWidget);

    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();

    // Tanpa mengisi form, tanpa pesan validasi, langsung ke Beranda demo.
    expect(find.byType(DashboardPage), findsOneWidget);
    expect(find.byKey(const Key('demo-banner')), findsOneWidget);
    expect(_path, AppRoutes.dashboard);
    expect(find.byType(InlineMessage), findsOneWidget); // hanya penanda demo
  });

  testWidgets('shell: empat tab berpindah lewat bottom nav, Pindai membuka pemindai', (tester) async {
    _reduceMotion(tester);
    await _pumpApp(tester, AppRoutes.dashboard);
    expect(find.byType(MainBottomNav), findsOneWidget);

    await _tapNav(tester, 'Laporan');
    expect(find.byType(ReportPage), findsOneWidget);
    expect(_path, AppRoutes.reports);
    expect(tester.widget<MainBottomNav>(find.byType(MainBottomNav)).currentTab, MainTab.laporan);

    await _tapNav(tester, 'Pengaturan');
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(_path, AppRoutes.settings);
    expect(tester.widget<MainBottomNav>(find.byType(MainBottomNav)).currentTab, MainTab.pengaturan);

    await _tapNav(tester, 'Inventaris');
    expect(find.byType(InventoryPage), findsOneWidget);
    expect(_path, AppRoutes.inventory);
    expect(find.byType(MainBottomNav), findsOneWidget);

    // Pindai bukan tab: membuka pemindai layar penuh, Tutup kembali ke tab asal.
    await _tapNav(tester, 'Pindai');
    expect(find.byType(ScanPage), findsOneWidget);
    expect(find.byType(MainBottomNav), findsNothing);
    expect(find.text('Pemindai barcode belum tersedia di versi ini.'), findsNothing);
    await _closeScanner(tester);
    expect(_path, AppRoutes.inventory);
    expect(find.byType(InventoryPage), findsOneWidget);

    await _tapNav(tester, 'Beranda');
    expect(_path, AppRoutes.dashboard);
    expect(find.byType(DashboardPage), findsOneWidget);
  });

  testWidgets('lima menu tampil di Inventaris dengan Pindai di tengah', (tester) async {
    await _pumpApp(tester, AppRoutes.inventory);

    const labels = ['Beranda', 'Inventaris', 'Pindai', 'Laporan', 'Pengaturan'];
    final xs = [for (final l in labels) tester.getCenter(_nav(l)).dx];
    for (var i = 1; i < xs.length; i++) {
      expect(xs[i], greaterThan(xs[i - 1]));
    }
    expect(xs[2], moreOrLessEquals(412 / 2, epsilon: 0.5));
  });

  testWidgets('tab mempertahankan state (pencarian & filter Inventaris)', (tester) async {
    await _pumpApp(tester, AppRoutes.dashboard);
    await _tapNav(tester, 'Inventaris');

    await tester.enterText(find.byType(EditableText), 'kasir');
    await tester.tap(find.widgetWithText(AppFilterChip, 'Perangkat'));
    await tester.pumpAndSettle();
    expect(find.byType(InventoryItemCard), findsNWidgets(2));

    await _tapNav(tester, 'Beranda');
    expect(find.byType(DashboardPage), findsOneWidget);
    await _tapNav(tester, 'Inventaris');

    expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, 'kasir');
    expect(find.byType(InventoryItemCard), findsNWidgets(2));
  });

  for (final (tab, path) in const [('Laporan', AppRoutes.reports), ('Pengaturan', AppRoutes.settings)]) {
    testWidgets('tombol kembali dari $tab → Beranda', (tester) async {
      await _pumpApp(tester, AppRoutes.dashboard);
      await _tapNav(tester, tab);
      expect(_path, path);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_path, AppRoutes.dashboard);
    });
  }

  testWidgets('tombol kembali: Inventaris → Beranda → Masuk', (tester) async {
    await _pumpApp(tester, AppRoutes.dashboard);
    await _tapNav(tester, 'Inventaris');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_path, AppRoutes.dashboard);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_path, AppRoutes.login);
    expect(find.byType(LoginPage), findsOneWidget);
  });

  group('Pindai dari bottom nav', () {
    testWidgets('membuka pemindai dengan kamera palsu, Tutup kembali ke tab sebelumnya', (tester) async {
      _reduceMotion(tester);
      final camera = FakeScanCamera();
      await _pumpApp(tester, AppRoutes.inventory, camera: camera);

      await _tapNav(tester, 'Pindai');
      expect(find.byType(ScanPage), findsOneWidget);
      expect(find.byKey(const Key('fake-camera-preview')), findsOneWidget); // bukan kamera asli
      expect(camera.startCalls, 1);
      expect(camera.status, ScanCameraStatus.running);

      await _closeScanner(tester);
      expect(find.byType(ScanPage), findsNothing);
      expect(camera.disposed, isTrue);
      expect(_path, AppRoutes.inventory);
      expect(find.byType(InventoryPage), findsOneWidget);
      expect(tester.widget<MainBottomNav>(find.byType(MainBottomNav)).currentTab, MainTab.inventaris);
    });

    testWidgets('state tab sebelumnya (pencarian & filter Inventaris) terjaga setelah kembali', (tester) async {
      _reduceMotion(tester);
      await _pumpApp(tester, AppRoutes.inventory);
      await tester.enterText(find.byType(EditableText), 'kasir');
      await tester.tap(find.widgetWithText(AppFilterChip, 'Perangkat'));
      await tester.pumpAndSettle();
      expect(find.byType(InventoryItemCard), findsNWidgets(2));

      await _tapNav(tester, 'Pindai');
      expect(find.byType(ScanPage), findsOneWidget);
      await _closeScanner(tester);

      expect(tester.widget<MainBottomNav>(find.byType(MainBottomNav)).currentTab, MainTab.inventaris);
      expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, 'kasir');
      expect(find.byType(InventoryItemCard), findsNWidgets(2));
    });

    testWidgets('dari Laporan: Tutup kembali ke Laporan', (tester) async {
      _reduceMotion(tester);
      await _pumpApp(tester, AppRoutes.reports);

      await _tapNav(tester, 'Pindai');
      expect(find.byType(ScanPage), findsOneWidget);
      await _closeScanner(tester);

      expect(_path, AppRoutes.reports);
      expect(find.byType(ReportPage), findsOneWidget);
      expect(tester.widget<MainBottomNav>(find.byType(MainBottomNav)).currentTab, MainTab.laporan);
    });
  });
}
