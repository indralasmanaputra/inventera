import 'package:flutter/widgets.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../../inventory/domain/inventory_item.dart';
import '../../../inventory/presentation/widgets/item_photo.dart';

/// Kartu "Laporan Stok Menipis": judul `title-md` + badge jumlah, lalu daftar
/// barang (foto 40px, nama `title-sm`, "SKU • Min." `mono-sm`, badge stok) bergaris pemisah.
/// Habis = badge danger, menipis = badge warning. Baris membuka Detail Barang.
class LowStockReportCard extends StatelessWidget {
  const LowStockReportCard({super.key, required this.items, required this.onItemPressed, this.limit = 5});

  /// Sudah terurut paling mendesak lebih dulu.
  final List<InventoryItem> items;
  final ValueChanged<InventoryItem> onItemPressed;

  /// Banyaknya baris yang ditampilkan.
  final int limit;

  @override
  Widget build(BuildContext context) {
    final shown = items.take(limit).toList();
    final muted = AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Row(
            spacing: AppSpacing.sm,
            children: [
              Expanded(child: Text('Laporan Stok Menipis', style: AppTypography.titleMd)),
              StatusBadge(
                label: '${AppFormatters.number(items.length)} barang',
                tone: items.isEmpty ? AppTone.success : AppTone.warning,
                tabular: true,
              ),
            ],
          ),
          if (items.isEmpty)
            Text('Semua stok berada di atas batas minimum.', style: muted)
          else
            DividedColumn(
              children: [
                for (final item in shown)
                  AppListTile(
                    key: ValueKey('low-stock-${item.id}'),
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    leading: ItemPhoto(
                      key: ValueKey('low-stock-photo-${item.id}'),
                      path: item.imagePath,
                      photoBytes: item.photoBytes,
                      photoUrl: item.photoUrl,
                      width: ItemPhotoSize.compact,
                      height: ItemPhotoSize.compact,
                    ),
                    title: item.name,
                    subtitle: '${item.sku} • Min. ${AppFormatters.quantity(item.minStock, item.unit)}',
                    subtitleMono: true,
                    trailing: StatusBadge(
                      label: AppFormatters.quantity(item.stock, item.unit),
                      tone: item.status == StockStatus.out ? AppTone.danger : AppTone.warning,
                      tabular: true,
                    ),
                    onPressed: () => onItemPressed(item),
                  ),
              ],
            ),
          if (items.length > shown.length)
            Text(
              'Menampilkan ${shown.length} barang paling mendesak dari ${AppFormatters.number(items.length)}.',
              style: muted,
            ),
        ],
      ),
    );
  }
}
