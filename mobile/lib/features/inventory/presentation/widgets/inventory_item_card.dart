import 'package:flutter/material.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/inventory_item.dart';
import 'item_photo.dart';

/// Label dan nada badge per status stok (teks sesuai referensi desain).
extension StockStatusBadge on StockStatus {
  String get label => switch (this) {
    StockStatus.available => 'Stok Aman',
    StockStatus.low => 'Menipis',
    StockStatus.out => 'Habis',
  };

  AppTone get tone => switch (this) {
    StockStatus.available => AppTone.success,
    StockStatus.low => AppTone.warning,
    StockStatus.out => AppTone.danger,
  };
}

/// Kartu barang di daftar Inventaris (`card-interactive`).
///
/// p-12, foto 64px rounded-md, nama `title-sm` + badge status, SKU (mono) •
/// kategori, lalu stok + satuan dan harga satuan (primary).
class InventoryItemCard extends StatelessWidget {
  const InventoryItemCard({super.key, required this.item, required this.onPressed});

  final InventoryItem item;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final status = item.status;
    final secondary = AppColors.onSurfaceVariant;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onPressed: onPressed,
      semanticLabel: '${item.name}, ${status.label}',
      child: Row(
        spacing: AppSpacing.md,
        children: [
          ItemPhoto(
            path: item.imagePath,
            photoBytes: item.photoBytes,
            photoUrl: item.photoUrl,
            width: ItemPhotoSize.card,
            height: ItemPhotoSize.card,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.xs,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                    StatusBadge(label: status.label, tone: status.tone),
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
                        text: ' • ${item.category}',
                        style: AppTypography.bodySm.copyWith(color: secondary),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Row(
                    spacing: AppSpacing.sm,
                    children: [
                      Expanded(
                        child: Text(
                          AppFormatters.quantity(item.stock, item.unit),
                          style: AppTypography.labelMd.tabular.copyWith(
                            color: status == StockStatus.out ? AppColors.onDangerContainer : AppColors.onSurface,
                          ),
                        ),
                      ),
                      Text(
                        AppFormatters.rupiah(item.unitPrice),
                        style: AppTypography.labelMd.tabular.copyWith(color: AppColors.primary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
