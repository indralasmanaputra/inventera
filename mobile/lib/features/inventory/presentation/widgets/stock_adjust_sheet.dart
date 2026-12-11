import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/inventory_item.dart';
import '../../domain/inventory_validator.dart';

/// Membuka bottom sheet "Sesuaikan Stok". Mengembalikan barang yang sudah
/// diperbarui, atau `null` bila dibatalkan.
Future<InventoryItem?> showStockAdjustSheet(
  BuildContext context, {
  required InventoryItem item,
  required InventoryRepository repository,
}) {
  return showModalBottomSheet<InventoryItem>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    constraints: const BoxConstraints(maxWidth: ResponsiveContent.formMaxWidth),
    sheetAnimationStyle: const AnimationStyle(duration: AppMotion.surfaceEnter, reverseDuration: AppMotion.surfaceExit),
    builder: (_) => StockAdjustSheet(item: item, repository: repository),
  );
}

/// Isi bottom sheet: jenis (masuk/keluar), jumlah, catatan, pratinjau stok akhir.
class StockAdjustSheet extends StatefulWidget {
  const StockAdjustSheet({super.key, required this.item, required this.repository});

  final InventoryItem item;
  final InventoryRepository repository;

  @override
  State<StockAdjustSheet> createState() => _StockAdjustSheetState();
}

class _StockAdjustSheetState extends State<StockAdjustSheet> {
  static const int _noteMax = 120;

  final _note = TextEditingController();
  StockAdjustment _type = StockAdjustment.inbound;
  int _quantity = 1;
  bool _saving = false;
  String? _error;

  bool get _outOfStockForOutbound => _type == StockAdjustment.outbound && widget.item.stock == 0;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _setType(StockAdjustment type) {
    setState(() {
      _type = type;
      _error = null;
      if (type == StockAdjustment.outbound && widget.item.stock > 0 && _quantity > widget.item.stock) {
        _quantity = widget.item.stock;
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    String? error;
    if (_outOfStockForOutbound) {
      error = 'Stok habis, tidak ada yang bisa dikeluarkan.';
    } else if (_quantity < 1) {
      error = 'Jumlah minimal 1.';
    } else if (_type == StockAdjustment.outbound && _quantity > widget.item.stock) {
      error = 'Jumlah keluar melebihi stok (${AppFormatters.quantity(widget.item.stock, widget.item.unit)}).';
    } else if (_note.text.trim().length > _noteMax) {
      error = 'Catatan maksimal $_noteMax karakter.';
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await widget.repository.adjustStock(
        widget.item.id,
        type: _type,
        quantity: _quantity,
        note: _note.text,
      );
      if (mounted) Navigator.of(context).pop(updated);
    } on InsufficientStockException catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } on InventoryItemNotFoundException catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } catch (e) {
      // Galat server/jaringan: pesannya sudah siap tampil.
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final inbound = _type == StockAdjustment.inbound;
    final after = inbound ? item.stock + _quantity : item.stock - _quantity;
    final maxQty = inbound ? InventoryValidator.maxQuantity - item.stock : item.stock;

    return Padding(
      // Naik mengikuti keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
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
                const IconTile.medium(icon: Symbols.inventory),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Sesuaikan Stok', style: AppTypography.titleMd),
                      Text(
                        '${item.name} • stok ${AppFormatters.quantity(item.stock, item.unit)}',
                        style: AppTypography.bodySm.tabular.copyWith(color: AppColors.onSurfaceVariant),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            FilterChipRow(
              labels: const ['Stok Masuk', 'Stok Keluar'],
              selectedIndex: inbound ? 0 : 1,
              onSelected: (i) => _setType(i == 0 ? StockAdjustment.inbound : StockAdjustment.outbound),
            ),
            Row(
              spacing: AppSpacing.md,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FieldLabel('Jumlah'),
                      Text(
                        _outOfStockForOutbound
                            ? 'Stok habis'
                            : 'Stok akhir ${AppFormatters.quantity(after, item.unit)}',
                        key: const Key('stock-after'),
                        style: AppTypography.bodySm.tabular.copyWith(
                          color: _outOfStockForOutbound ? AppColors.onDangerContainer : AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                QuantityStepper(
                  // Kunci baru saat jenis berganti agar batas maks. ikut diperbarui.
                  key: ValueKey(_type),
                  value: _quantity,
                  min: 1,
                  max: maxQty < 1 ? 1 : maxQty,
                  onChanged: (v) => setState(() {
                    _quantity = v;
                    _error = null;
                  }),
                ),
              ],
            ),
            AppTextField(
              label: 'Catatan (opsional)',
              controller: _note,
              hintText: 'Contoh: PO-2026-114 atau pengiriman cabang',
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
            ),
            if (_error != null) InlineMessage(message: _error!),
            Row(
              spacing: AppSpacing.sm,
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Batal',
                    variant: AppButtonVariant.neutral,
                    onPressed: _saving ? null : () => Navigator.of(context).pop(),
                    expand: true,
                  ),
                ),
                Expanded(
                  child: AppButton(
                    label: 'Simpan Stok',
                    icon: Symbols.save,
                    onPressed: _save,
                    loading: _saving,
                    expand: true,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
