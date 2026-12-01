import 'package:go_router/go_router.dart';

import '../../features/auth/data/demo_auth_repository.dart';
import '../../features/auth/domain/auth_repository.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/dashboard/data/inventory_dashboard_repository.dart';
import '../../features/dashboard/domain/dashboard_summary.dart';
import '../../features/dashboard/presentation/dashboard_page.dart';
import '../../features/inventory/data/in_memory_inventory_repository.dart';
import '../../features/inventory/data/product_photo_picker.dart';
import '../../features/inventory/domain/inventory_item.dart';
import '../../features/inventory/presentation/inventory_page.dart';
import '../../features/inventory/presentation/item_detail_page.dart';
import '../../features/inventory/presentation/item_form_page.dart';
import '../../features/report/data/inventory_report_repository.dart';
import '../../features/report/data/sales_history_report_repository.dart';
import '../../features/report/domain/report_summary.dart';
import '../../features/report/domain/sales_report_summary.dart';
import '../../features/report/presentation/reports_page.dart';
import '../../features/sales/data/in_memory_sales_repository.dart';
import '../../features/sales/domain/sales_repository.dart';
import '../../features/sales/presentation/sales_page.dart';
import '../../features/scan/data/mobile_scanner_camera.dart';
import '../../features/scan/data/scan_camera.dart';
import '../../features/scan/presentation/scan_page.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../features/shell/presentation/main_shell.dart';
import '../../features/splash/presentation/splash_page.dart';
import 'app_routes.dart';

export 'app_routes.dart';

/// Membuat konfigurasi GoRouter terpusat.
///
/// Dibuat per instance aplikasi (bukan global) agar setiap pengujian
/// mendapat router baru. Repository dibuat sekali di sini sehingga data demo
/// di memori bertahan selama router (aplikasi) hidup; pengujian dapat
/// menyuntikkan repository dan [clock] sendiri.
GoRouter createAppRouter({
  String initialLocation = AppRoutes.splash,
  DashboardRepository? dashboardRepository,
  InventoryRepository? inventoryRepository,
  ReportRepository? reportRepository,
  SalesRepository? salesRepository,
  SalesReportRepository? salesReportRepository,
  AuthRepository authRepository = const DemoAuthRepository(),
  ScanCameraFactory scanCameraFactory = MobileScannerCamera.new,
  // Pemilih foto produk; implementasi nyata (galeri/kamera) dipasang di F4.
  ProductPhotoPicker photoPicker = const UnavailableProductPhotoPicker(),
  DateTime Function() clock = DateTime.now,
}) {
  final inventoryRepo = inventoryRepository ?? InMemoryInventoryRepository(clock: clock);
  // Beranda dihitung dari repository Inventaris yang sama.
  final dashboardRepo = dashboardRepository ?? InventoryDashboardRepository(inventory: inventoryRepo, clock: clock);
  // Laporan juga dihitung dari repository Inventaris yang sama.
  final reportRepo = reportRepository ?? InventoryReportRepository(inventory: inventoryRepo, clock: clock);
  // Penjualan mengurangi stok lewat repository Inventaris yang sama, sehingga
  // Inventaris, Beranda, dan Laporan ikut ter-update.
  final salesRepo = salesRepository ?? InMemorySalesRepository(inventory: inventoryRepo, clock: clock);
  // Laporan Penjualan dihitung dari repository Penjualan yang sama (bukan instance kedua).
  final salesReportRepo = salesReportRepository ?? SalesHistoryReportRepository(sales: salesRepo, clock: clock);

  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        name: 'splash',
        // `go` mengganti tumpukan, jadi tombol kembali di Masuk tidak kembali ke Splash.
        builder: (context, state) => SplashPage(onFinished: () => context.go(AppRoutes.login)),
      ),
      GoRoute(
        path: AppRoutes.login,
        name: 'masuk',
        // Mode demo memakai `go`: pindah tab di shell (`goBranch`) selalu
        // mengganti tumpukan, jadi `push` tidak akan konsisten. Kembali ke Masuk
        // ditangani oleh tombol kembali di MainShell.
        builder: (context, state) => LoginPage(onOpenDemo: () => context.go(AppRoutes.dashboard)),
      ),
      // Detail & form barang berada di luar shell (navigator utama), jadi tampil
      // tanpa bottom nav dan bisa dibuka dari tab mana pun. Kembali → tab asal,
      // dengan state tab (pencarian, filter, scroll) tetap terjaga.
      // `tambah` didaftarkan sebelum `:id` agar tidak dianggap sebagai id barang.
      GoRoute(
        path: AppRoutes.inventoryNew,
        name: 'tambah-barang',
        builder: (context, state) => ItemFormPage(repository: inventoryRepo, photoPicker: photoPicker),
      ),
      GoRoute(
        path: '${AppRoutes.inventory}/:id/ubah',
        name: 'ubah-barang',
        builder: (context, state) =>
            ItemFormPage(repository: inventoryRepo, itemId: state.pathParameters['id']!, photoPicker: photoPicker),
      ),
      GoRoute(
        path: '${AppRoutes.inventory}/:id',
        name: 'detail-barang',
        builder: (context, state) => ItemDetailPage(repository: inventoryRepo, itemId: state.pathParameters['id']!),
      ),
      // Pemindai layar penuh tanpa bottom nav; kamera dibuat per kunjungan.
      GoRoute(
        path: AppRoutes.scan,
        name: 'pindai',
        builder: (context, state) => ScanPage(cameraFactory: scanCameraFactory),
      ),
      // Penjualan layar penuh tanpa bottom nav; keranjang hidup selama halaman terbuka.
      GoRoute(
        path: AppRoutes.sales,
        name: 'penjualan',
        builder: (context, state) => SalesPage(inventory: inventoryRepo, sales: salesRepo),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainShell(navigationShell: navigationShell, onExit: () => context.go(AppRoutes.login)),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.dashboard,
                name: 'beranda',
                builder: (context, state) => DashboardPage(repository: dashboardRepo, clock: clock),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.inventory,
                name: 'inventaris',
                builder: (context, state) => InventoryPage(repository: inventoryRepo),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.reports,
                name: 'laporan',
                // Tab Stok (ReportPage) & tab Penjualan (SalesReportPage) dalam satu halaman.
                builder: (context, state) => ReportsPage(stockRepository: reportRepo, salesRepository: salesReportRepo),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                name: 'pengaturan',
                // Keluar hanya mengakhiri sesi; repository Inventaris tetap hidup
                // di router sehingga data tidak hilang.
                builder: (context, state) =>
                    SettingsPage(auth: authRepository, onSignedOut: () => context.go(AppRoutes.login)),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
