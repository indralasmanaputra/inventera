import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../../inventory/domain/inventory_item.dart';
import '../../../inventory/presentation/widgets/item_photo.dart';

/// Baris barang yang dapat dijual (gaya `card-interactive` Inventaris, lebih ringkas).
///
/// p-12, foto 48px rounded-md, nama `title-sm` + badge (jumlah di keranjang /
/// Habis), SKU (mono) • stok, harga jual primary, tombol tambah 36px primary.
class SaleProductTile extends StatelessWidget {
  const SaleProductTile({super.key, required this.item, required this.quantityInCart, required this.onAdd});

  final InventoryItem item;
  final int quantityInCart;

  /// `null` → tombol tambah nonaktif.
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final out = item.status == StockStatus.out;
    final secondary = AppColors.onSurfaceVariant;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        spacing: AppSpacing.md,
        children: [
          ItemPhoto(
            path: item.imagePath,
            photoBytes: item.photoBytes,
            photoUrl: item.photoUrl,
            width: ItemPhotoSize.list,
            height: ItemPhotoSize.list,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.xs,
              children: [
                Row(
                  spacing: AppSpacing.sm,
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        style: AppTypography.titleSm,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (out)
                      const StatusBadge(label: 'Habis', tone: AppTone.danger)
                    else if (quantityInCart > 0)
                      StatusBadge(
                        key: Key('in-cart-${item.id}'),
                        label: '×${AppFormatters.number(quantityInCart)}',
                        tone: AppTone.primary,
                        tabular: true,
                      ),
                  ],
                ),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: item.sku,
                        style: AppTypography.monoSm.copyWith(color: secondary),
                      ),
                      TextSpan(
                        text: ' • Stok ${AppFormatters.quantity(item.stock, item.unit)}',
                        style: AppTypography.bodySm.tabular.copyWith(
                          color: out ? AppColors.onDangerContainer : secondary,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  AppFormatters.rupiah(item.unitPrice),
                  style: AppTypography.labelMd.tabular.copyWith(color: AppColors.primary),
                ),
              ],
            ),
          ),
          _AddButton(itemName: item.name, onPressed: onAdd),
        ],
      ),
    );
  }
}

/// Tombol tambah 36px: bg-primary (aktif) atau surface-container-high (nonaktif).
class _AddButton extends StatelessWidget {
  const _AddButton({required this.itemName, required this.onPressed});

  final String itemName;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Pressable(
      onPressed: onPressed,
      semanticLabel: 'Tambah $itemName ke keranjang',
      pressedScale: 0.95,
      builder: (context, pressed) => Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: !enabled
              ? AppColors.surfaceContainerHigh
              : pressed
              ? AppColors.primarySecondary
              : AppColors.primary,
          borderRadius: AppRadius.mdAll,
          boxShadow: enabled ? AppShadows.sm : null,
        ),
        child: AppIcon(
          Symbols.add,
          size: AppIconSize.titleLg,
          color: enabled ? AppColors.onPrimary : AppColors.onSurfaceVariant,
        ),
      ),
    );
  }
}
