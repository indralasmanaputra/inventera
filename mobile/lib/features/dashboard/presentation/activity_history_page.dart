import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../../inventory/domain/stock_movement.dart';
import '../domain/dashboard_summary.dart';
import 'widgets/activity_tile.dart';

/// Riwayat Aktivitas: semua pergerakan stok (semua barang), terbaru dulu.
///
/// Dibuka dari "Aktivitas Terbaru → Lihat Semua" di Beranda. Data diambil per
/// halaman ([pageSize]) lewat [StockMovementFeed]; halaman berikutnya dimuat
/// dengan tombol "Muat Lebih Banyak". Daftar dimuat ulang dari awal saat data
/// berubah (mis. stok disesuaikan di halaman lain) atau ditarik ke bawah.
class ActivityHistoryPage extends StatefulWidget {
  const ActivityHistoryPage({
    super.key,
    required this.feed,
    this.clock = DateTime.now,
    this.pageSize = defaultPageSize,
  });

  final StockMovementFeed feed;
  final DateTime Function() clock;
  final int pageSize;

  static const int defaultPageSize = 30;
  static const String title = 'Riwayat Aktivitas';
  static const String loadMoreFailed = 'Gagal memuat aktivitas berikutnya. Periksa koneksi lalu coba lagi.';

  @override
  State<ActivityHistoryPage> createState() => _ActivityHistoryPageState();
}

class _ActivityHistoryPageState extends State<ActivityHistoryPage> {
  final List<StockMovement> _items = [];
  String? _nextCursor;

  /// Muat awal (atau Coba Lagi) sedang berjalan.
  bool _loading = true;

  /// Galat muat awal → tampilan error penuh.
  Object? _error;

  bool _loadingMore = false;
  bool _loadMoreFailed = false;

  /// Menaik setiap muat ulang; hasil permintaan lama diabaikan.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    widget.feed.changes.addListener(_reloadSilently);
    _reload();
  }

  @override
  void dispose() {
    widget.feed.changes.removeListener(_reloadSilently);
    super.dispose();
  }

  void _reloadSilently() => _reload(showLoading: false);

  /// Memuat halaman pertama dan mengganti daftar.
  Future<void> _reload({bool showLoading = true}) async {
    final generation = ++_generation;
    if (showLoading) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final page = await widget.feed.fetchMovementPage(limit: widget.pageSize);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _nextCursor = page.nextCursor;
        _loading = false;
        _error = null;
        _loadingMore = false;
        _loadMoreFailed = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        // Muat ulang diam-diam yang gagal tidak menghapus daftar yang sudah tampil.
        if (showLoading || _items.isEmpty) _error = e;
      });
    }
  }

  Future<void> _loadMore() async {
    final cursor = _nextCursor;
    if (cursor == null || _loadingMore) return;
    final generation = _generation;
    setState(() {
      _loadingMore = true;
      _loadMoreFailed = false;
    });
    try {
      final page = await widget.feed.fetchMovementPage(cursor: cursor, limit: widget.pageSize);
      if (!mounted || generation != _generation) return;
      setState(() {
        final known = {for (final m in _items) m.id};
        _items.addAll(page.items.where((m) => !known.contains(m.id)));
        _nextCursor = page.nextCursor;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loadingMore = false;
        _loadMoreFailed = true;
      });
    }
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.dashboard);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ResponsiveContent(
          maxWidth: ResponsiveContent.formMaxWidth,
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => _reload(showLoading: false),
            child: ListView(
              key: const Key('activity-history-list'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + AppSpacing.xl),
              children: [
                AppTopBar(title: ActivityHistoryPage.title, onBack: _back),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
                  child: _body(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator(key: Key('activity-history-loading'))),
      );
    }
    if (_error != null) {
      return EmptyState(
        key: const Key('activity-history-error'),
        icon: Symbols.cloud_off,
        title: 'Gagal Memuat Aktivitas',
        message: 'Riwayat aktivitas tidak dapat dimuat. Periksa koneksi lalu coba lagi.',
        actionLabel: 'Coba Lagi',
        onAction: _reload,
      );
    }
    if (_items.isEmpty) {
      return const EmptyState(
        key: Key('activity-history-empty'),
        icon: Symbols.history,
        title: 'Belum Ada Aktivitas',
        message: 'Pergerakan stok (barang baru, stok masuk/keluar, penghapusan) akan tampil di sini.',
      );
    }

    final now = widget.clock();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        GroupedListCard(
          children: [
            for (final m in _items)
              ActivityTile(
                key: ValueKey('activity-${m.id}'),
                activity: StockActivity.fromMovement(m),
                now: now,
                showDetails: true,
              ),
          ],
        ),
        if (_loadMoreFailed)
          const InlineMessage(key: Key('activity-history-more-error'), message: ActivityHistoryPage.loadMoreFailed),
        if (_nextCursor != null)
          AppButton(
            key: const Key('activity-history-more'),
            label: _loadMoreFailed ? 'Coba Lagi' : 'Muat Lebih Banyak',
            icon: Symbols.expand_more,
            variant: AppButtonVariant.secondary,
            loading: _loadingMore,
            onPressed: _loadingMore ? null : _loadMore,
            expand: true,
          )
        else
          Text(
            'Semua aktivitas sudah ditampilkan.',
            key: const Key('activity-history-end'),
            textAlign: TextAlign.center,
            style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant),
          ),
      ],
    );
  }
}
