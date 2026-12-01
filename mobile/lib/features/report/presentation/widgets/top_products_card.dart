import 'package:flutter/widgets.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/sales_report_summary.dart';

/// Kartu "Produk Terlaris" (gaya `LowStockReportCard`): judul `title-md` + badge
/// jumlah produk, lalu baris bergaris pemisah.
///
/// Setiap baris: peringkat, nama `title-sm`, "SKU (mono) • omzet", dan badge
/// jumlah terjual dengan satuan produk itu sendiri (pcs/unit/rol tidak
/// disamakan). Data dan urutan diambil apa adanya dari [products]
/// (repository: jumlah → omzet → nama, maks. 5); tidak ada perhitungan ulang
/// dan tidak ada laba, karena harga modal tidak tersimpan di transaksi.
class TopProductsCard extends StatelessWidget {
  const TopProductsCard({super.key, required this.products});

  final List<TopProduct> products;

  /// Batas tampilan, sama dengan batas repository (dijaga juga di sini).
  static const int limit = 5;

  @override
  Widget build(BuildContext context) {
    final shown = products.take(limit).toList();
    final muted = AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant);
    return AppCard(
      key: const Key('top-products-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Row(
            spacing: AppSpacing.sm,
            children: [
              Expanded(child: Text('Produk Terlaris', style: AppTypography.titleMd)),
              // Label tetap (bukan jumlah baris): daftar ini peringkat teratas, bukan
              // jumlah seluruh produk terjual — angka itu tidak tersedia di ringkasan.
              const StatusBadge(
                key: Key('top-products-badge'),
                label: 'Top $limit',
                tone: AppTone.primary,
                tabular: true,
              ),
            ],
          ),
          if (shown.isEmpty)
            Text('Belum ada produk terjual pada periode ini.', key: const Key('top-products-empty'), style: muted)
          else ...[
            DividedColumn(
              children: [
                for (var i = 0; i < shown.length; i++)
                  _ProductRow(key: Key('top-product-${shown[i].itemId}'), rank: i + 1, product: shown[i]),
              ],
            ),
            // Tidak mengulang catatan "pcs, unit, rol" milik halaman; cukup penjelasan badge.
            Text('Jumlah terjual memakai satuan masing-masing barang.', style: muted),
          ],
        ],
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({super.key, required this.rank, required this.product});

  final int rank;
  final TopProduct product;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        spacing: AppSpacing.md,
        children: [
          // Peringkat: lingkaran 28px primary-soft, angka `label-md` primary.
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
            child: Text(
              '$rank',
              style: AppTypography.labelMd.tabular.copyWith(color: AppColors.primary),
              semanticsLabel: 'Peringkat $rank',
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(product.itemName, style: AppTypography.titleSm, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: product.sku,
                        style: AppTypography.monoSm.copyWith(color: muted),
                      ),
                      TextSpan(
                        text: ' • ${AppFormatters.rupiah(product.revenue)}',
                        style: AppTypography.bodySm.tabular.copyWith(color: muted),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          StatusBadge(
            label: AppFormatters.quantity(product.quantity, product.unit),
            tone: AppTone.primary,
            tabular: true,
          ),
        ],
      ),
    );
  }
}
