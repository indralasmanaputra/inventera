import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/auth/data/demo_auth_repository.dart';
import 'package:mobile/features/auth/domain/auth_repository.dart';
import 'package:mobile/features/inventory/data/in_memory_inventory_repository.dart';
import 'package:mobile/features/inventory/data/product_photo_picker.dart';
import 'package:mobile/features/sales/data/in_memory_sales_repository.dart';
import 'package:mobile/features/scan/data/mobile_scanner_camera.dart';
import 'package:mobile/features/scan/data/scan_camera.dart';
import 'package:mobile/shared/widgets/widgets.dart';

/// Selasa, 24 Nov 2026 pukul 09.00 — jam tetap untuk data demo.
DateTime testNow() => DateTime(2026, 11, 24, 9);

class AppHarness {
  AppHarness(this.router, this.repository, this.sales);

  final GoRouter router;
  final InMemoryInventoryRepository repository;

  /// Repository penjualan yang memakai [repository] yang sama.
  final InMemorySalesRepository sales;

  /// Lokasi halaman teratas (termasuk route yang di-push).
  String get path => router.routerDelegate.currentConfiguration.last.matchedLocation;
}

/// Memasang aplikasi lengkap (router + repository bersama) di [location].
Future<AppHarness> pumpApp(
  WidgetTester tester,
  String location, {
  Size size = const Size(412, 915),
  AuthRepository authRepository = const DemoAuthRepository(),
  ScanCameraFactory? scanCameraFactory,
  ProductPhotoPicker photoPicker = const UnavailableProductPhotoPicker(),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = InMemoryInventoryRepository(clock: testNow);
  final sales = InMemorySalesRepository(inventory: repo, clock: testNow);
  final router = createAppRouter(
    initialLocation: location,
    inventoryRepository: repo,
    salesRepository: sales,
    authRepository: authRepository,
    // Kamera asli tidak tersedia di `flutter test`; pengujian pemindai memakai kamera palsu.
    scanCameraFactory: scanCameraFactory ?? MobileScannerCamera.new,
    // Galeri/kamera asli tidak tersedia di `flutter test`; uji foto memakai pemilih palsu.
    photoPicker: photoPicker,
    clock: testNow,
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(theme: AppTheme.light, routerConfig: router));
  await tester.pumpAndSettle();
  return AppHarness(router, repo, sales);
}

/// Mengetuk widget setelah digulir ke dalam layar.
///
/// Frame/animasi tertunda diselesaikan dulu (mis. gulir otomatis ke kursor
/// field yang baru diisi), agar tidak menggeser layar lagi setelah ensureVisible.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Kolom isian [AppTextField] berdasarkan labelnya.
Finder fieldByLabel(String label) =>
    find.descendant(of: find.widgetWithText(AppTextField, label), matching: find.byType(EditableText));

/// Menunggu snackbar hilang agar tidak ada timer tertunda di akhir test.
Future<void> drainSnackBar(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}
