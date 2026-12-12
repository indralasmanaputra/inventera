import 'package:go_router/go_router.dart';

import '../../features/auth/data/demo_auth_repository.dart';
import '../../features/auth/domain/auth_repository.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/category/domain/category.dart';
import '../../features/category/presentation/category_page.dart';
import '../../features/dashboard/data/inventory_dashboard_repository.dart';
import '../../features/dashboard/domain/dashboard_summary.dart';
import '../../features/dashboard/presentation/activity_history_page.dart';
import '../../features/dashboard/presentation/dashboard_page.dart';
import '../../features/inventory/data/in_memory_inventory_repository.dart';
import '../../features/inventory/data/product_photo_picker.dart';
import '../../features/inventory/domain/inventory_item.dart';
import '../../features/inventory/data/list_movement_feed.dart';
import '../../features/inventory/domain/inventory_filter.dart';
import '../../features/inventory/presentation/inventory_filter_request.dart';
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
import '../../features/sales/presentation/sale_detail_page.dart';
import '../../features/sales/presentation/sales_page.dart';
import '../../features/scan/data/mobile_scanner_camera.dart';
import '../../features/scan/data/scan_camera.dart';
import '../../features/scan/presentation/scan_page.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../features/user/domain/managed_user.dart';
import '../../features/user/presentation/user_page.dart';
import '../../features/shell/presentation/main_shell.dart';
import '../../features/splash/presentation/splash_page.dart';
import 'app_routes.dart';

export 'app_routes.dart';

/// Lama maksimum Splash menunggu sesi tersimpan dipulihkan.
const Duration sessionRestoreWait = Duration(seconds: 5);

/// Membuat konfigurasi GoRouter terpusat.
///
/// Dibuat per instance aplikasi (bukan global) agar setiap pengujian
/// mendapat router baru. Repository dibuat sekali di sini sehingga data demo
/// di memori bertahan selama router (aplikasi) hidup; pengujian dapat
/// menyuntikkan repository dan [clock] sendiri.
///
/// Bila [authRepository] adalah [SessionAuthRepository] (mode server):
/// - sesi tersimpan dipulihkan (`/auth/me`) saat router dibuat; Splash
///   menunggu hasilnya sebelum pindah halaman;
/// - penjaga halaman: belum masuk → Masuk, sudah masuk → Beranda (Masuk tidak
///   bisa dibuka lagi); dievaluasi ulang setiap sesi berubah, termasuk saat
///   sesi berakhir paksa;
/// - tautan "Lihat Demo" di Masuk disembunyikan.
///
/// Bawaannya tetap [DemoAuthRepository] (tanpa penjaga) agar pengujian dan
/// mode demo berperilaku seperti sebelumnya.
GoRouter createAppRouter({
  String initialLocation = AppRoutes.splash,
  DashboardRepository? dashboardRepository,
  InventoryRepository? inventoryRepository,
  // Sumber stok Penjualan; bawaan = [inventoryRepository] (aplikasi tidak lagi
  // memisahkannya sejak Tahap 6c). Diabaikan bila [salesRepository] diberikan
  // kecuali untuk daftar barang di halaman Penjualan.
  InventoryRepository? salesInventoryRepository,
  ReportRepository? reportRepository,
  SalesRepository? salesRepository,
  SalesReportRepository? salesReportRepository,
  // Kelola Kategori (khusus admin). `null` (mode demo/pengujian bawaan) →
  // route /kategori tidak didaftarkan dan menunya tidak tampil di Pengaturan.
  CategoryRepository? categoryRepository,
  // Kelola Pengguna (khusus admin). `null` (mode demo/pengujian bawaan) →
  // route /pengguna tidak didaftarkan dan menunya tidak tampil di Pengaturan.
  UserRepository? userRepository,
  AuthRepository authRepository = const DemoAuthRepository(),
  ScanCameraFactory scanCameraFactory = MobileScannerCamera.new,
  // Pemilih foto produk; implementasi nyata (galeri/kamera) dipasang di F4.
  ProductPhotoPicker photoPicker = const UnavailableProductPhotoPicker(),
  DateTime Function() clock = DateTime.now,
}) {
  final inventoryRepo = inventoryRepository ?? InMemoryInventoryRepository(clock: clock);
  // Beranda dihitung dari repository Inventaris yang sama.
  // Sapaan memakai nama pengguna yang masuk (mode demo: tanpa akun → nama bawaan).
  final dashboardRepo =
      dashboardRepository ??
      InventoryDashboardRepository(
        inventory: inventoryRepo,
        currentUserName: () => authRepository.currentUser?.name,
        clock: clock,
      );
  // Laporan juga dihitung dari repository Inventaris yang sama.
  final reportRepo = reportRepository ?? InventoryReportRepository(inventory: inventoryRepo, clock: clock);
  // Penjualan mengurangi stok lewat repository Inventaris yang sama (kecuali
  // [salesInventoryRepository] diberikan), sehingga Inventaris, Beranda, dan
  // Laporan ikut ter-update.
  final salesInventoryRepo = salesInventoryRepository ?? inventoryRepo;
  final salesRepo = salesRepository ?? InMemorySalesRepository(inventory: salesInventoryRepo, clock: clock);
  // Pemindai mencocokkan kode bila sumber data mendukungnya (server).
  final catalog = inventoryRepo is InventoryCatalog ? inventoryRepo as InventoryCatalog : null;
  // Laporan Penjualan dihitung dari repository Penjualan yang sama (bukan instance kedua).
  final salesReportRepo = salesReportRepository ?? SalesHistoryReportRepository(sales: salesRepo, clock: clock);

  // Lonceng Beranda → tab Inventaris dengan filter "Perlu Restok".
  final inventoryFilterRequest = InventoryFilterRequest();

  final session = authRepository is SessionAuthRepository ? authRepository : null;
  // Galat sudah ditangani di restoreSession (hasil `null` = belum masuk).
  final Future<void> sessionReady = session?.restoreSession().then((_) {}, onError: (_) {}) ?? Future.value();

  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: session?.changes,
    redirect: session == null
        ? null
        : (context, state) {
            final location = state.matchedLocation;
            // Splash sendiri yang pindah setelah sesi dipulihkan.
            if (location == AppRoutes.splash) return null;
            final atLogin = location == AppRoutes.login;
            if (!session.isSignedIn) return atLogin ? null : AppRoutes.login;
            return atLogin ? AppRoutes.dashboard : null;
          },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        name: 'splash',
        // `go` mengganti tumpukan, jadi tombol kembali di Masuk tidak kembali ke Splash.
        // Mode server: tunggu pemulihan sesi; penjaga lalu mengarahkan ke Beranda bila sudah masuk.
        builder: (context, state) => SplashPage(
          onFinished: () async {
            // Dibatasi agar Splash tidak macet bila penyimpanan/server lambat;
            // bila sesi pulih belakangan, penjaga tetap memindahkan ke Beranda.
            await sessionReady.timeout(sessionRestoreWait, onTimeout: () {});
            if (context.mounted) context.go(AppRoutes.login);
          },
        ),
      ),
      GoRoute(
        path: AppRoutes.login,
        name: 'masuk',
        // Mode demo memakai `go`: pindah tab di shell (`goBranch`) selalu
        // mengganti tumpukan, jadi `push` tidak akan konsisten. Kembali ke Masuk
        // ditangani oleh tombol kembali di MainShell.
        builder: (context, state) => session == null
            ? LoginPage(onOpenDemo: () => context.go(AppRoutes.dashboard))
            : LoginPage(
                onSignIn: (email, password, rememberMe) =>
                    session.signIn(email: email, password: password, rememberMe: rememberMe),
              ),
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
        builder: (context, state) => ScanPage(cameraFactory: scanCameraFactory, lookup: catalog?.findByCode),
      ),
      // Penjualan layar penuh tanpa bottom nav; keranjang hidup selama halaman terbuka.
      GoRoute(
        path: AppRoutes.sales,
        name: 'penjualan',
        builder: (context, state) => SalesPage(inventory: salesInventoryRepo, sales: salesRepo),
      ),
      // Kelola Kategori layar penuh; selain admin diarahkan kembali ke Pengaturan.
      if (categoryRepository != null)
        GoRoute(
          path: AppRoutes.categories,
          name: 'kelola-kategori',
          redirect: (context, state) => (authRepository.currentUser?.isAdmin ?? false) ? null : AppRoutes.settings,
          builder: (context, state) => CategoryPage(repository: categoryRepository),
        ),
      // Kelola Pengguna layar penuh; selain admin diarahkan kembali ke Pengaturan.
      if (userRepository != null)
        GoRoute(
          path: AppRoutes.users,
          name: 'kelola-pengguna',
          redirect: (context, state) => (authRepository.currentUser?.isAdmin ?? false) ? null : AppRoutes.settings,
          builder: (context, state) =>
              UserPage(repository: userRepository, currentUserId: authRepository.currentUser?.id),
        ),
      // Riwayat Aktivitas layar penuh, dibuka dari "Lihat Semua" di Beranda.
      GoRoute(
        path: AppRoutes.activities,
        name: 'riwayat-aktivitas',
        builder: (context, state) => ActivityHistoryPage(feed: ListMovementFeed.of(inventoryRepo), clock: clock),
      ),
      // Detail transaksi layar penuh, dibuka dari Riwayat Transaksi di Laporan.
      GoRoute(
        path: '/transaksi/:id',
        name: 'detail-transaksi',
        builder: (context, state) => SaleDetailPage(repository: salesRepo, saleId: state.pathParameters['id']!),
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
                // Avatar header memakai foto profil pengguna yang masuk.
                builder: (context, state) => DashboardPage(
                  repository: dashboardRepo,
                  clock: clock,
                  auth: authRepository,
                  onOpenRestock: () {
                    inventoryFilterRequest.request(StockFilter.needsRestock);
                    context.go(AppRoutes.inventory);
                  },
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.inventory,
                name: 'inventaris',
                builder: (context, state) =>
                    InventoryPage(repository: inventoryRepo, filterRequest: inventoryFilterRequest),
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
                builder: (context, state) => SettingsPage(
                  auth: authRepository,
                  onSignedOut: () => context.go(AppRoutes.login),
                  onOpenCategories: categoryRepository == null ? null : () => context.push(AppRoutes.categories),
                  onOpenUsers: userRepository == null ? null : () => context.push(AppRoutes.users),
                  // Pemilih yang sama dengan foto produk (galeri/kamera).
                  photoPicker: photoPicker,
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
