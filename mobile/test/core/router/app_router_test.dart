import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/auth/presentation/login_page.dart';
import 'package:mobile/features/dashboard/presentation/dashboard_page.dart';
import 'package:mobile/shared/widgets/widgets.dart';
import 'package:mobile/features/splash/presentation/splash_page.dart';

void main() {
  testWidgets('aplikasi dibuka di Splash Screen', (tester) async {
    await tester.pumpWidget(const InventeraApp());

    expect(find.byType(SplashPage), findsOneWidget);
    expect(find.text('Memuat data inventaris...'), findsOneWidget);
    expect(find.byType(LoginPage), findsNothing);
  });

  testWidgets('Splash tetap tampil sampai 2,4 detik lalu pindah ke Masuk sekali saja', (tester) async {
    await tester.pumpWidget(const InventeraApp());

    await tester.pump(const Duration(milliseconds: 2300));
    expect(find.byType(SplashPage), findsOneWidget);
    expect(find.byType(LoginPage), findsNothing);

    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(SplashPage), findsNothing);

    // Tidak ada navigasi tambahan setelahnya.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
  });

  testWidgets('Dasbor demo hanya terbuka lewat tombol demo, dan kembali ke Masuk', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = createAppRouter(initialLocation: AppRoutes.login);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(theme: AppTheme.light, routerConfig: router));
    await tester.pumpAndSettle();

    expect(find.text('Lihat Dasbor Demo'), findsNothing);

    Finder field(String label) =>
        find.descendant(of: find.widgetWithText(AppTextField, label), matching: find.byType(EditableText));
    await tester.enterText(field('Alamat Email'), 'budi@inventera.id');
    await tester.enterText(field('Kata Sandi'), 'rahasia123');
    await tester.ensureVisible(find.text('Masuk ke Dasbor'));
    await tester.tap(find.text('Masuk ke Dasbor'));
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();

    // Form valid tidak membuka Dasbor dengan sendirinya.
    expect(find.byType(DashboardPage), findsNothing);
    expect(router.routerDelegate.currentConfiguration.uri.path, AppRoutes.login);

    await tester.ensureVisible(find.text('Lihat Dasbor Demo'));
    await tester.tap(find.text('Lihat Dasbor Demo'));
    await tester.pumpAndSettle();
    expect(find.byType(DashboardPage), findsOneWidget);
    expect(find.textContaining('Mode demo'), findsOneWidget);

    // Tombol kembali Android dari Beranda keluar dari mode demo ke Masuk.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
  });
}
