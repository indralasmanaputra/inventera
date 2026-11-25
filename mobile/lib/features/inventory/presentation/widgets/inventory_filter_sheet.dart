import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/inventory_filter.dart';

/// Label chip status (sama dengan badge kartu barang).
extension StockFilterLabel on StockFilter {
  String get label => switch (this) {
    StockFilter.all => 'Semua',
    StockFilter.available => 'Stok Aman',
    StockFilter.low => 'Menipis',
    StockFilter.out => 'Habis',
    StockFilter.needsRestock => 'Perlu Restok',
  };
}

/// Label chip urutan.
extension InventorySortLabel on InventorySort {
  String get label => switch (this) {
    InventorySort.recorded => 'Bawaan',
    InventorySort.nameAsc => 'Nama A–Z',
    InventorySort.nameDesc => 'Nama Z–A',
    InventorySort.stockAsc => 'Stok Terendah',
    InventorySort.stockDesc => 'Stok Tertinggi',
  };
}

/// Hasil panel filter.
class InventoryFilterResult {
  /// Terapkan status & urutan yang dipilih.
  const InventoryFilterResult.apply({required StockFilter this.stock, required InventorySort this.sort})
    : resetAll = false;

  /// Kosongkan semua kriteria: pencarian, kategori, status, dan urutan.
  const InventoryFilterResult.resetAll() : stock = null, sort = null, resetAll = true;

  final StockFilter? stock;
  final InventorySort? sort;
  final bool resetAll;
}

/// Membuka panel "Filter & Urutkan". Mengembalikan `null` bila ditutup tanpa memilih.
///
/// [countFor] menghitung jumlah barang untuk status tertentu (dengan pencarian
/// & kategori yang sedang aktif) agar pratinjau jumlah ikut berubah.
Future<InventoryFilterResult?> showInventoryFilterSheet(
  BuildContext context, {
  required StockFilter stock,
  required InventorySort sort,
  required int Function(StockFilter stock) countFor,
}) {
  return showModalBottomSheet<InventoryFilterResult>(
    context: context,
    // Navigator utama: dari tab shell, sheet & latarnya menutupi bottom navigation.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    constraints: const BoxConstraints(maxWidth: ResponsiveContent.formMaxWidth),
    sheetAnimationStyle: const AnimationStyle(duration: AppMotion.surfaceEnter, reverseDuration: AppMotion.surfaceExit),
    builder: (_) => InventoryFilterSheet(stock: stock, sort: sort, countFor: countFor),
  );
}

/// Isi panel: status stok, urutan, pratinjau jumlah, tombol Reset & Terapkan.
class InventoryFilterSheet extends StatefulWidget {
  const InventoryFilterSheet({super.key, required this.stock, required this.sort, required this.countFor});

  final StockFilter stock;
  final InventorySort sort;
  final int Function(StockFilter stock) countFor;

  @override
  State<InventoryFilterSheet> createState() => _InventoryFilterSheetState();
}

class _InventoryFilterSheetState extends State<InventoryFilterSheet> {
  late StockFilter _stock = widget.stock;
  late InventorySort _sort = widget.sort;

  @override
  Widget build(BuildContext context) {
    final count = widget.countFor(_stock);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.lg,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: const BoxDecoration(color: AppColors.outlineVariant, borderRadius: AppRadius.fullAll),
            ),
          ),
          Row(
            spacing: AppSpacing.sm,
            children: [
              const IconTile.medium(icon: Symbols.tune),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Filter & Urutkan', style: AppTypography.titleMd),
                    Text(
                      '${AppFormatters.number(count)} barang sesuai filter',
                      key: const Key('filter-sheet-count'),
                      style: AppTypography.bodySm.tabular.copyWith(color: AppColors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          _ChipGroup<StockFilter>(
            title: 'Status Stok',
            values: StockFilter.values,
            selected: _stock,
            labelOf: (s) => s.label,
            onSelected: (s) => setState(() => _stock = s),
          ),
          _ChipGroup<InventorySort>(
            title: 'Urutkan',
            values: InventorySort.values,
            selected: _sort,
            labelOf: (s) => s.label,
            onSelected: (s) => setState(() => _sort = s),
          ),
          Row(
            spacing: AppSpacing.sm,
            children: [
              Expanded(
                child: AppButton(
                  label: 'Reset',
                  variant: AppButtonVariant.neutral,
                  onPressed: () => Navigator.of(context).pop(const InventoryFilterResult.resetAll()),
                  expand: true,
                ),
              ),
              Expanded(
                child: AppButton(
                  label: 'Terapkan',
                  icon: Symbols.check,
                  onPressed: () => Navigator.of(context).pop(InventoryFilterResult.apply(stock: _stock, sort: _sort)),
                  expand: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Judul grup (`FieldLabel`) + chip pilihan tunggal yang membungkus ke baris berikutnya.
class _ChipGroup<T> extends StatelessWidget {
  const _ChipGroup({
    required this.title,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final String title;
  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.sm,
      children: [
        FieldLabel(title),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final v in values)
              AppFilterChip(label: labelOf(v), selected: v == selected, onPressed: () => onSelected(v)),
          ],
        ),
      ],
    );
  }
}
