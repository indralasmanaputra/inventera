import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/dashboard/presentation/dashboard_page.dart';
import 'package:mobile/features/dashboard/presentation/widgets/kpi_card.dart';
import 'package:mobile/features/sales/presentation/sales_page.dart';
import 'package:mobile/features/scan/data/scan_camera.dart';
import 'package:mobile/features/scan/presentation/scan_page.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/fake_scan_camera.dart';

/// Selasa, 24 Nov 2026 pukul 09.00.
DateTime _now() => DateTime(2026, 11, 24, 9);

/// Beranda dipasang lewat router agar bottom nav (milik MainShell) ikut tampil.
/// Kamera asli tidak tersedia di `flutter test`: pemindai selalu memakai
/// [FakeScanCamera] ([camera] bila diberikan, selain itu kamera palsu baru).
Future<void> _pumpDashboard(WidgetTester tester, {Size size = const Size(412, 915), FakeScanCamera? camera}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = createAppRouter(
    initialLocation: AppRoutes.dashboard,
    clock: _now,
    scanCameraFactory: () => camera ?? FakeScanCamera(),
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(theme: AppTheme.light, routerConfig: router));
  await tester.pumpAndSettle();
}

Finder _kpiValue(String label, String value) =>
    find.descendant(of: find.widgetWithText(KpiCard, label), matching: find.text(value));

Finder _navLabel(String label) => find.descendant(of: find.byType(MainBottomNav), matching: find.text(label));

/// Aksi Cepat "Pindai" (bukan menu Pindai di bottom nav).
final _quickScan = find.descendant(of: find.byType(DashboardPage), matching: find.text('Pindai'));

/// Laser pemindai berulang tanpa henti; mode "kurangi animasi" menghentikannya
/// agar `pumpAndSettle` dapat selesai saat pemindai terbuka.
void _reduceMotion(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

void main() {
  testWidgets('Dashboard tampil dengan header dan semua bagian', (tester) async {
    await _pumpDashboard(tester);

    expect(find.byType(DashboardPage), findsOneWidget);
    expect(find.text('Selamat Pagi,'), findsOneWidget);
    expect(find.text('Pengguna Demo'), findsOneWidget);
    expect(find.byType(IconCircleButton), findsOneWidget); // notifikasi
    expect(find.byType(BadgeDot), findsNothing); // belum ada notifikasi sungguhan → tanpa titik merah
    expect(find.text('Aksi Cepat'), findsOneWidget);
    expect(find.text('Statistik Stok'), findsOneWidget);
    expect(find.text('Aktivitas Terbaru'), findsOneWidget);
  });

  // Tahap 6: angka kini dihitung dari repository Inventaris (10 barang demo),
  // bukan dari data demo Beranda tersendiri (128 barang).
  testWidgets('data demo tampil sesuai nilai repository Inventaris', (tester) async {
    await _pumpDashboard(tester);

    expect(_kpiValue('Total Barang', '10'), findsOneWidget);
    expect(_kpiValue('Total Barang', '+1 baru bulan ini'), findsOneWidget); // Scanner, kemarin
    expect(_kpiValue('Kategori', '4'), findsOneWidget);
    expect(_kpiValue('Stok Menipis', '5'), findsOneWidget); // 3 menipis + 2 habis
    expect(_kpiValue('Nilai Aset', 'Rp 70,27 Jt'), findsOneWidget); // Σ stok × harga beli
    expect(_kpiValue('Nilai Aset', 'Update hari ini'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('+6 unit'), 200);
    expect(find.text('Kertas Thermal 80x80mm'), findsOneWidget);
    expect(find.text('Stok masuk • 08:25 WIB'), findsOneWidget);
    expect(find.text('+20 rol'), findsOneWidget);
    expect(find.text('Stok keluar • 06:50 WIB'), findsOneWidget);
    expect(find.text('-2 unit'), findsOneWidget);
    expect(find.text('Barang baru • Kemarin'), findsOneWidget);
    expect(find.text('+6 unit'), findsOneWidget);
  });

  testWidgets('penanda data demo terlihat di atas ringkasan', (tester) async {
    await _pumpDashboard(tester);

    final banner = find.byKey(const Key('demo-banner'));
    expect(banner, findsOneWidget);
    expect(find.textContaining('Mode demo'), findsOneWidget);
    expect(find.textContaining('bukan dari database'), findsOneWidget);
    // Terlihat tanpa menggulir dan berada di atas kartu ringkasan.
    expect(tester.getBottomLeft(banner).dy, lessThan(tester.getTopLeft(find.byType(KpiCard).first).dy));
    expect(tester.getBottomLeft(banner).dy, lessThan(915));
  });

  testWidgets('lima menu navigasi tampil berurutan dengan Pindai di tengah', (tester) async {
    await _pumpDashboard(tester);

    const labels = ['Beranda', 'Inventaris', 'Pindai', 'Laporan', 'Pengaturan'];
    final xs = [for (final l in labels) tester.getCenter(_navLabel(l)).dx];
    for (final l in labels) {
      expect(_navLabel(l), findsOneWidget);
    }
    for (var i = 1; i < xs.length; i++) {
      expect(xs[i], greaterThan(xs[i - 1]));
    }
    // Pindai tepat di tengah layar dan lebih tinggi dari menu lain.
    expect(xs[2], moreOrLessEquals(412 / 2, epsilon: 0.5));
    Finder navIcon(IconData icon) => find.descendant(of: find.byType(MainBottomNav), matching: find.byIcon(icon));
    final scanIcon = tester.getRect(navIcon(Symbols.qr_code_scanner));
    final homeIcon = tester.getRect(navIcon(Symbols.home));
    expect(scanIcon.center.dx, moreOrLessEquals(412 / 2, epsilon: 0.5));
    // Ikon Pindai menonjol: posisinya lebih tinggi dari ikon menu lain.
    expect(scanIcon.center.dy, lessThanOrEqualTo(homeIcon.center.dy - 10));
  });

  testWidgets('Aksi Cepat Penjualan (pengganti Cek Restok) membuka Penjualan tanpa bottom nav', (tester) async {
    await _pumpDashboard(tester);

    // Laporan (Fase 7) dan Pengaturan (Fase 8) membuka halamannya sendiri (lihat main_shell_test).
    // Pindai (Fase 10) membuka pemindai (lihat grup "Pindai dari Beranda").
    // Tambah membuka form; "Cek Restok" diganti "Penjualan" (Penjualan Tahap 3).
    expect(find.text('Cek Restok'), findsNothing);
    final quickSales = find.descendant(of: find.byType(DashboardPage), matching: find.text('Penjualan'));
    expect(quickSales, findsOneWidget);

    await tester.tap(quickSales);
    await tester.pumpAndSettle();
    expect(find.byType(SalesPage), findsOneWidget);
    expect(find.text('Penjualan Baru'), findsOneWidget);
    expect(find.byType(MainBottomNav), findsNothing);

    // Kembali ke Beranda (keranjang kosong → tanpa konfirmasi).
    await tester.tap(find.byIcon(Symbols.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(DashboardPage), findsOneWidget);
    expect(find.byType(SalesPage), findsNothing);
  });

  for (final size in const [Size(320, 568), Size(412, 915), Size(800, 360)]) {
    testWidgets('tidak overflow pada ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await _pumpDashboard(tester, size: size);
      await tester.drag(
        find.descendant(of: find.byType(DashboardPage), matching: find.byType(ListView)),
        const Offset(0, -2000),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  group('Pindai dari Beranda', () {
    for (final (name, tap) in [('Aksi Cepat Pindai', _quickScan), ('Pindai di bottom nav', _navLabel('Pindai'))]) {
      testWidgets('$name membuka pemindai dengan kamera palsu; Tutup kembali ke Beranda', (tester) async {
        _reduceMotion(tester);
        final camera = FakeScanCamera();
        await _pumpDashboard(tester, camera: camera);

        await tester.tap(tap);
        await tester.pumpAndSettle();
        expect(find.byType(ScanPage), findsOneWidget);
        expect(find.byKey(const Key('fake-camera-preview')), findsOneWidget); // bukan kamera asli
        expect(find.text('Pemindai barcode belum tersedia di versi ini.'), findsNothing);
        expect(camera.startCalls, 1);
        expect(camera.status, ScanCameraStatus.running);

        await tester.tap(find.bySemanticsLabel('Tutup Pemindai'));
        await tester.pumpAndSettle();
        expect(find.byType(ScanPage), findsNothing);
        expect(find.byType(DashboardPage), findsOneWidget);
        expect(tester.widget<MainBottomNav>(find.byType(MainBottomNav)).currentTab, MainTab.beranda);
        expect(camera.disposed, isTrue);
      });
    }
  });
}
