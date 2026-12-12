import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/widgets.dart';
import '../../auth/domain/auth_repository.dart';
import '../domain/dashboard_summary.dart';
import 'dashboard_labels.dart';
import 'widgets/activity_tile.dart';
import 'widgets/kpi_card.dart';
import 'widgets/quick_action_card.dart';
import 'widgets/stock_bar_chart.dart';

/// Beranda — diterjemahkan dari `design-reference/beranda_inventera/code.html`.
///
/// Data diambil dari [repository] — di aplikasi berasal dari repository
/// Inventaris yang sama (`InventoryDashboardRepository`) dan dimuat ulang
/// otomatis saat data berubah. Bila `summary.isDemo`, halaman menampilkan
/// penanda "Mode demo". Pintasan yang halamannya belum dibuat hanya memberi
/// pemberitahuan. Bottom navigation disediakan oleh `MainShell`.
///
/// Avatar header memakai foto profil pengguna dari [auth] (`photoUrl`), atau
/// ikon akun bila belum ada foto / mode demo; ikut berubah saat profil diubah.
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, required this.repository, this.clock = DateTime.now, this.auth, this.onOpenRestock});

  final DashboardRepository repository;

  /// Lonceng di header: notifikasi belum ada, jadi lonceng membuka Inventaris
  /// dengan filter "Perlu Restok". `null` → membuka Inventaris tanpa filter.
  final VoidCallback? onOpenRestock;

  /// Sumber foto profil; `null` → ikon akun.
  final AuthRepository? auth;

  /// Waktu "sekarang" untuk sapaan dan label waktu — dapat diganti di pengujian.
  final DateTime Function() clock;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<DashboardSummary> _summary = widget.repository.fetchSummary();

  @override
  void initState() {
    super.initState();
    widget.repository.changes.addListener(_reload);
  }

  @override
  void dispose() {
    widget.repository.changes.removeListener(_reload);
    super.dispose();
  }

  /// FutureBuilder mempertahankan data lama selama memuat, jadi tidak berkedip.
  void _reload() {
    // Blok (bukan `=>`) agar callback setState tidak mengembalikan Future.
    setState(() {
      _summary = widget.repository.fetchSummary();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<DashboardSummary>(
        future: _summary,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _ErrorView(onRetry: _reload);
          final summary = snapshot.data;
          if (summary == null) return const Center(child: CircularProgressIndicator());
          return _DashboardContent(
            summary: summary,
            now: widget.clock(),
            auth: widget.auth,
            onOpenRestock: widget.onOpenRestock ?? () => context.go(AppRoutes.inventory),
          );
        },
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({required this.summary, required this.now, required this.auth, required this.onOpenRestock});

  final DashboardSummary summary;
  final DateTime now;
  final AuthRepository? auth;
  final VoidCallback onOpenRestock;

  @override
  Widget build(BuildContext context) {
    // Shell memakai `extendBody`, jadi padding bawah MediaQuery sudah mencakup tinggi bottom nav.
    final bottom = MediaQuery.paddingOf(context).bottom + AppSpacing.xl;

    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        // Tablet/desktop: konten di tengah selebar maks. 960 (ResponsiveContent).
        padding: EdgeInsets.fromLTRB(
          ResponsiveContent.sideInset(constraints.maxWidth),
          0,
          ResponsiveContent.sideInset(constraints.maxWidth),
          bottom,
        ),
        children: [
          SafeArea(
            bottom: false,
            child: _Header(summary: summary, now: now, auth: auth, onOpenRestock: onOpenRestock),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.section,
              children: [
                if (summary.isDemo)
                  const InlineMessage(
                    key: Key('demo-banner'),
                    tone: AppTone.warning,
                    icon: Symbols.info,
                    message: 'Mode demo — semua angka di halaman ini adalah data contoh, bukan dari database.',
                  ),
                _KpiGrid(summary: summary, now: now),
                _QuickActions(),
                StockBarChartCard(movements: summary.weeklyMovements),
                _RecentActivities(activities: summary.recentActivities, now: now),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Foto profil 44px + sapaan + nama, tombol lonceng di kanan.
///
/// Lonceng tanpa titik merah (belum ada notifikasi sungguhan); diketuk →
/// Inventaris dengan filter "Perlu Restok".
class _Header extends StatelessWidget {
  const _Header({required this.summary, required this.now, required this.auth, required this.onOpenRestock});

  final DashboardSummary summary;
  final DateTime now;
  final AuthRepository? auth;
  final VoidCallback onOpenRestock;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: kAppHeaderPadding,
      child: Row(
        spacing: AppSpacing.md,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.surface, width: 2),
              boxShadow: AppShadows.sm,
            ),
            child: _HeaderAvatar(auth: auth),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DashboardLabels.greeting(now),
                  style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant),
                ),
                Text(summary.userName, style: AppTypography.titleLg, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          IconCircleButton(
            key: const Key('dashboard-bell'),
            icon: Symbols.notifications,
            semanticLabel: 'Lihat barang perlu restok',
            onPressed: onOpenRestock,
          ),
        ],
      ),
    );
  }
}

/// Ringkasan 2×2 (gap-12, tinggi kartu disamakan per baris).
class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.summary, required this.now});

  final DashboardSummary summary;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    Widget row(Widget a, Widget b) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Expanded(child: a),
          Expanded(child: b),
        ],
      ),
    );

    // Jumlah nyata dari riwayat, bukan persentase perkiraan.
    final newItems = summary.newItemsThisMonth;
    final allActive = summary.activeCategoryCount == summary.categoryCount;

    final cards = [
      KpiCard(
        label: 'Total Barang',
        value: AppFormatters.number(summary.totalItems),
        caption: newItems > 0 ? '+${AppFormatters.number(newItems)} baru bulan ini' : 'Belum ada barang baru',
        captionIsLabel: true,
        captionColor: newItems > 0 ? AppColors.onSuccessContainer : AppColors.onSurfaceVariant,
        icon: Symbols.inventory_2,
      ),
      KpiCard(
        label: 'Kategori',
        value: AppFormatters.number(summary.categoryCount),
        caption: allActive ? 'Semua aktif' : '${summary.activeCategoryCount} aktif',
        icon: Symbols.category,
        iconTone: IconTileTone.surfaceContainer,
      ),
      KpiCard(
        label: 'Stok Menipis',
        value: AppFormatters.number(summary.lowStockCount),
        caption: summary.lowStockCount > 0 ? 'Perlu restok' : 'Stok aman',
        captionIsLabel: true,
        captionColor: summary.lowStockCount > 0 ? AppColors.onWarningContainer : AppColors.onSuccessContainer,
        icon: Symbols.warning,
        iconTone: IconTileTone.warning,
      ),
      KpiCard(
        label: 'Nilai Aset',
        value: AppFormatters.rupiahCompact(summary.assetValue),
        caption: DashboardLabels.updatedAt(summary.assetValueUpdatedAt, now),
        icon: Symbols.account_balance_wallet,
        featured: true,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // Tablet/desktop: empat kartu dalam satu baris; HP: 2×2 seperti referensi.
        if (constraints.maxWidth >= ResponsiveContent.wideMinWidth) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [for (final c in cards) Expanded(child: c)],
            ),
          );
        }
        return Column(spacing: AppSpacing.md, children: [row(cards[0], cards[1]), row(cards[2], cards[3])]);
      },
    );
  }
}

class _QuickActions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        Text('Aksi Cepat', style: AppTypography.titleMd),
        Row(
          spacing: AppSpacing.md,
          children: [
            Expanded(
              child: QuickActionCard(
                icon: Symbols.add_box,
                label: 'Tambah',
                onPressed: () => context.push(AppRoutes.inventoryNew),
              ),
            ),
            Expanded(
              child: QuickActionCard(
                icon: Symbols.qr_code_scanner,
                label: 'Pindai',
                onPressed: () => context.push(AppRoutes.scan),
              ),
            ),
            Expanded(
              child: QuickActionCard(
                icon: Symbols.point_of_sale,
                label: 'Penjualan',
                tone: IconTileTone.warning,
                onPressed: () => context.push(AppRoutes.sales),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RecentActivities extends StatelessWidget {
  const _RecentActivities({required this.activities, required this.now});

  final List<StockActivity> activities;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        SectionHeader(
          title: 'Aktivitas Terbaru',
          actionLabel: 'Lihat Semua',
          onAction: () => showFeatureUnavailable(context, 'Riwayat aktivitas'),
        ),
        if (activities.isEmpty)
          const EmptyState(
            icon: Symbols.history,
            title: 'Belum Ada Aktivitas',
            message: 'Pergerakan stok terbaru akan tampil di sini.',
          )
        else
          GroupedListCard(
            children: [for (final a in activities) ActivityTile(activity: a, now: now)],
          ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.pageMargin),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.md,
          children: [
            const InlineMessage(message: 'Ringkasan inventaris gagal dimuat.'),
            AppButton(
              label: 'Coba Lagi',
              onPressed: onRetry,
              variant: AppButtonVariant.soft,
              size: AppButtonSize.small,
            ),
          ],
        ),
      ),
    );
  }
}

/// Foto profil pengguna di header (40px di dalam bingkai putih 2px).
///
/// Mode server: dibangun ulang setiap sesi/profil berubah (mis. foto diganti
/// di Pengaturan) tanpa menunggu ringkasan Beranda dimuat ulang.
class _HeaderAvatar extends StatelessWidget {
  const _HeaderAvatar({required this.auth});

  final AuthRepository? auth;

  static const double size = 40;

  @override
  Widget build(BuildContext context) {
    final auth = this.auth;
    Widget avatar() => UserAvatar(
      photoUrl: auth?.currentUser?.photoUrl,
      size: size,
      photoKey: const Key('dashboard-avatar-photo'),
      fallbackKey: const Key('dashboard-avatar-fallback'),
    );
    if (auth is SessionAuthRepository) {
      return ListenableBuilder(listenable: auth.changes, builder: (context, _) => avatar());
    }
    return avatar();
  }
}
