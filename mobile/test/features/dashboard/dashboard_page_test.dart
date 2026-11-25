import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/dashboard/presentation/dashboard_page.dart';
import 'package:mobile/features/dashboard/presentation/widgets/kpi_card.dart';
import 'package:mobile/shared/widgets/widgets.dart';

/// Selasa, 24 Nov 2026 pukul 09.00.
DateTime _now() => DateTime(2026, 11, 24, 9);

/// Beranda dipasang lewat router agar bottom nav (milik MainShell) ikut tampil.
Future<void> _pumpDashboard(WidgetTester tester, {Size size = const Size(412, 915)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = createAppRouter(initialLocation: AppRoutes.dashboard, clock: _now);
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(theme: AppTheme.light, routerConfig: router));
  await tester.pumpAndSettle();
}

Finder _kpiValue(String label, String value) =>
    find.descendant(of: find.widgetWithText(KpiCard, label), matching: find.text(value));

Finder _navLabel(String label) => find.descendant(of: find.byType(MainBottomNav), matching: find.text(label));

void main() {
  testWidgets('Dashboard tampil dengan header dan semua bagian', (tester) async {
    await _pumpDashboard(tester);

    expect(find.byType(DashboardPage), findsOneWidget);
    expect(find.text('Selamat Pagi,'), findsOneWidget);
    expect(find.text('Pengguna Demo'), findsOneWidget);
    expect(find.byType(IconCircleButton), findsOneWidget); // notifikasi
    expect(find.byType(BadgeDot), findsOneWidget);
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

  testWidgets('menu yang belum tersedia hanya memberi pemberitahuan, tidak berpindah halaman', (tester) async {
    await _pumpDashboard(tester);

    for (final (tap, message) in [
      // Fase 7: Laporan kini membuka halamannya sendiri (lihat main_shell_test).
      (_navLabel('Pengaturan'), 'Menu Pengaturan belum tersedia di versi ini.'),
      (_navLabel('Pindai'), 'Pemindai barcode belum tersedia di versi ini.'),
      // Tahap 6: "Tambah" kini membuka form; "Cek Restok" masih belum tersedia.
      (find.text('Cek Restok'), 'Cek restok belum tersedia di versi ini.'),
    ]) {
      await tester.tap(tap);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(message), findsOneWidget);
      expect(find.byType(DashboardPage), findsOneWidget);
    }

    // Biarkan snackbar selesai agar tidak ada timer tertunda.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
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
}
