import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/inventory_filter.dart';
import '../domain/inventory_item.dart';
import 'inventory_filter_request.dart';
import 'widgets/inventory_filter_sheet.dart';
import 'widgets/inventory_item_card.dart';

/// Daftar Inventaris — diterjemahkan dari
/// `design-reference/daftar_inventaris_inventera/code.html`.
///
/// Pencarian (nama/SKU/barcode/kategori, per kata), filter kategori, serta
/// status stok & urutan dari panel filter (`tune`) bekerja bersamaan dan
/// langsung, tanpa mengubah data sumber. Kartu membuka Detail, FAB membuka
/// form Tambah. Daftar dimuat ulang otomatis saat repository berubah, dengan
/// semua kriteria tetap dipertahankan.
class InventoryPage extends StatefulWidget {
  const InventoryPage({super.key, required this.repository, this.filterRequest});

  final InventoryRepository repository;

  /// Permintaan filter dari halaman lain (mis. lonceng Beranda → Perlu Restok).
  final InventoryFilterRequest? filterRequest;

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  static const String _allLabel = 'Semua';

  final _searchController = TextEditingController();

  List<InventoryItem>? _items;
  Object? _error;
  bool _loading = true;

  /// Pencarian, kategori (`null` = Semua), status stok, dan urutan.
  InventoryQuery _filter = const InventoryQuery();

  @override
  void initState() {
    super.initState();
    widget.repository.changes.addListener(_reloadSilently);
    widget.filterRequest?.addListener(_applyFilterRequest);
    _applyFilterRequest();
    _load();
  }

  @override
  void didUpdateWidget(InventoryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filterRequest != widget.filterRequest) {
      oldWidget.filterRequest?.removeListener(_applyFilterRequest);
      widget.filterRequest?.addListener(_applyFilterRequest);
      _applyFilterRequest();
    }
  }

  @override
  void dispose() {
    widget.repository.changes.removeListener(_reloadSilently);
    widget.filterRequest?.removeListener(_applyFilterRequest);
    _searchController.dispose();
    super.dispose();
  }

  /// Menerapkan permintaan filter tertunda: hanya status stok yang diminta,
  /// kriteria lain dikosongkan agar semua barang berstatus itu tampil.
  void _applyFilterRequest() {
    final stock = widget.filterRequest?.take();
    if (stock == null) return;
    _searchController.clear();
    setState(() => _filter = InventoryQuery(stock: stock));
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
        final category = _filter.category;
        if (category != null && !InventoryFilter.categoriesOf(items).contains(category)) {
          _filter = _filter.copyWith(category: null);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  /// Mengosongkan semua kriteria: pencarian, kategori, status, dan urutan.
  void _resetFilters() {
    _searchController.clear();
    setState(() => _filter = const InventoryQuery());
  }

  Future<void> _openFilterSheet() async {
    final items = _items ?? const <InventoryItem>[];
    final current = _filter;
    final result = await showInventoryFilterSheet(
      context,
      stock: current.stock,
      sort: current.sort,
      // Pratinjau memakai pencarian & kategori yang sedang aktif.
      countFor: (stock) =>
          InventoryFilter.apply(items, query: current.text, category: current.category, stock: stock).length,
    );
    if (result == null || !mounted) return;
    if (result.resetAll) {
      _resetFilters();
    } else {
      setState(() => _filter = _filter.copyWith(stock: result.stock, sort: result.sort));
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items ?? const <InventoryItem>[];
    final categories = InventoryFilter.categoriesOf(items);
    final results = InventoryFilter.applyQuery(items, _filter);
    final filtering = _filter.narrowsResults;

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
                          onChanged: (v) => setState(() => _filter = _filter.copyWith(text: v)),
                          onCleared: () => setState(() => _filter = _filter.copyWith(text: '')),
                          onFilterPressed: _openFilterSheet,
                          filterActive: _filter.hasAdvancedFilters,
                        ),
                        FilterChipRow(
                          labels: [_allLabel, ...categories],
                          selectedIndex: _filter.category == null ? 0 : categories.indexOf(_filter.category!) + 1,
                          onSelected: (i) =>
                              setState(() => _filter = _filter.copyWith(category: i == 0 ? null : categories[i - 1])),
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
