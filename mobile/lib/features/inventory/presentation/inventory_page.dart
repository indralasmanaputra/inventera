import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/inventory_filter.dart';
import '../domain/inventory_item.dart';
import 'widgets/inventory_item_card.dart';

/// Daftar Inventaris — diterjemahkan dari
/// `design-reference/daftar_inventaris_inventera/code.html`.
///
/// Pencarian (nama/SKU/kategori) dan filter kategori bekerja bersamaan dan
/// langsung, tanpa mengubah data sumber. Kartu membuka Detail, FAB membuka
/// form Tambah. Daftar dimuat ulang otomatis saat repository berubah, dengan
/// pencarian dan filter tetap dipertahankan.
class InventoryPage extends StatefulWidget {
  const InventoryPage({super.key, required this.repository});

  final InventoryRepository repository;

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  static const String _allLabel = 'Semua';

  final _searchController = TextEditingController();

  List<InventoryItem>? _items;
  Object? _error;
  bool _loading = true;
  String _query = '';

  /// `null` = Semua.
  String? _category;

  @override
  void initState() {
    super.initState();
    widget.repository.changes.addListener(_reloadSilently);
    _load();
  }

  @override
  void dispose() {
    widget.repository.changes.removeListener(_reloadSilently);
    _searchController.dispose();
    super.dispose();
  }

  /// Data berubah di halaman lain — muat ulang tanpa skeleton.
  void _reloadSilently() => _load(showLoading: false);

  Future<void> _load({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final items = await widget.repository.fetchItems();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
        // Kategori terpilih mungkin sudah tidak ada setelah dimuat ulang.
        if (_category != null && !InventoryFilter.categoriesOf(items).contains(_category)) _category = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _category = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = _items ?? const <InventoryItem>[];
    final categories = InventoryFilter.categoriesOf(items);
    final results = InventoryFilter.apply(items, query: _query, category: _category);
    final filtering = _query.trim().isNotEmpty || _category != null;

    // Dengan bottom nav di shell, padding bawah MediaQuery = tinggi bottom nav.
    final navHeight = MediaQuery.paddingOf(context).bottom;
    // `bottom-24` di HTML = 34px di atas batang putih bottom nav.
    final fabBottom = navHeight - MainBottomNav.overhang + 34;

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Tablet/desktop: konten di tengah (maks. 960) dan kartu 2 kolom.
          final inset = ResponsiveContent.sideInset(constraints.maxWidth);
          final contentWidth = constraints.maxWidth - inset * 2 - AppSpacing.pageMargin * 2;
          final columns = contentWidth >= ResponsiveContent.wideMinWidth ? 2 : 1;
          return Stack(
            children: [
              ListView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                // Ruang untuk FAB (tinggi 44) + jarak 16 agar kartu terakhir tidak tertutup.
                padding: EdgeInsets.fromLTRB(inset, 0, inset, fabBottom + 44 + AppSpacing.lg),
                children: [
                  SafeArea(
                    bottom: false,
                    child: AppLargeHeader(
                      title: 'Inventaris',
                      subtitle: _items == null ? ' ' : '${AppFormatters.number(items.length)} barang tercatat',
                      subtitleTabular: true,
                      trailing: _ReloadPill(onPressed: _loading ? null : _load),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.lg,
                      children: [
                        if (widget.repository.isDemo)
                          const InlineMessage(
                            key: Key('inventory-demo-banner'),
                            tone: AppTone.warning,
                            icon: Symbols.info,
                            message: 'Data demo — daftar barang ini contoh dan hanya tersimpan di memori aplikasi.',
                          ),
                        AppSearchBar(
                          controller: _searchController,
                          onChanged: (v) => setState(() => _query = v),
                          onCleared: () => setState(() => _query = ''),
                          onFilterPressed: () => showFeatureUnavailable(context, 'Filter lanjutan'),
                        ),
                        FilterChipRow(
                          labels: [_allLabel, ...categories],
                          selectedIndex: _category == null ? 0 : categories.indexOf(_category!) + 1,
                          onSelected: (i) => setState(() => _category = i == 0 ? null : categories[i - 1]),
                        ),
                        if (filtering && !_loading && _error == null && results.isNotEmpty)
                          Text(
                            'Menampilkan ${AppFormatters.number(results.length)} dari ${AppFormatters.number(items.length)} barang',
                            style: AppTypography.labelMd.tabular.copyWith(color: AppColors.onSurfaceVariant),
                          ),
                        ..._buildList(results, columns),
                      ],
                    ),
                  ),
                ],
              ),
              Positioned(
                // Sejajar tepi kanan konten, bukan tepi layar, di tablet/desktop.
                right: inset + AppSpacing.pageMargin,
                bottom: fabBottom,
                child: AppExtendedFab(
                  icon: Symbols.add,
                  label: 'Tambah',
                  semanticLabel: 'Tambah Barang Baru',
                  onPressed: () => context.push(AppRoutes.inventoryNew),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildList(List<InventoryItem> results, int columns) {
    if (_loading) {
      return const [SkeletonListCard(), SkeletonListCard(titleWidthFactor: 2 / 3, subtitleWidthFactor: 1 / 3)];
    }
    if (_error != null) {
      return [
        const InlineMessage(message: 'Daftar barang gagal dimuat.'),
        Center(
          child: AppButton(
            label: 'Coba Lagi',
            onPressed: _load,
            variant: AppButtonVariant.soft,
            size: AppButtonSize.small,
          ),
        ),
      ];
    }
    if (results.isEmpty) {
      final noData = (_items ?? const []).isEmpty;
      return [
        EmptyState(
          icon: Symbols.inventory_2,
          title: noData ? 'Belum Ada Barang' : 'Barang Tidak Ditemukan',
          message: noData
              ? 'Belum ada barang di inventaris. Tambah barang baru untuk mulai melacak stok.'
              : 'Tidak ada produk yang cocok dengan pencarian Anda. Coba kata kunci lain atau tambah barang baru.',
          actionLabel: noData ? null : 'Reset Pencarian',
          onAction: noData ? null : _resetFilters,
        ),
      ];
    }
    Widget card(InventoryItem item) => InventoryItemCard(
      key: ValueKey(item.id),
      item: item,
      onPressed: () => context.push(AppRoutes.itemDetail(item.id)),
    );
    if (columns == 1) return [for (final item in results) card(item)];
    return [
      for (var i = 0; i < results.length; i += 2)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              Expanded(child: card(results[i])),
              Expanded(child: i + 1 < results.length ? card(results[i + 1]) : const SizedBox.shrink()),
            ],
          ),
        ),
    ];
  }
}

/// Tombol pil "Muat Ulang" (`px-12 py-4 rounded-full bg-surface border label-sm`).
class _ReloadPill extends StatelessWidget {
  const _ReloadPill({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPressed: onPressed,
      semanticLabel: 'Muat ulang daftar barang',
      pressedScale: 0.97,
      builder: (context, pressed) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.fullAll,
          border: Border.all(color: AppColors.outlineVariant),
        ),
        child: Text(
          'Muat Ulang',
          style: AppTypography.labelSm.copyWith(color: pressed ? AppColors.onSurface : AppColors.onSurfaceVariant),
        ),
      ),
    );
  }
}
