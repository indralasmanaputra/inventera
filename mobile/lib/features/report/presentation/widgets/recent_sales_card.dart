import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../../sales/domain/sale.dart';

/// Kartu "Riwayat Transaksi": transaksi terbaru dari [sales], urutan apa adanya
/// (repository: terbaru lebih dulu, maks. 10).
///
/// Setiap baris hanya memuat data yang memang ada di [Sale]: nomor transaksi
/// (mono), tanggal & jam, jumlah jenis barang, total kuantitas, dan total.
/// Tidak ada metode bayar, kasir, atau pelanggan — model tidak menyimpannya.
/// Dengan [onSaleSelected], baris dapat diketuk untuk membuka Detail Transaksi.
class RecentSalesCard extends StatelessWidget {
  const RecentSalesCard({super.key, required this.sales, required this.totalCount, this.onSaleSelected});

  /// Dipanggil saat baris diketuk; `null` → baris hanya informasi.
  final ValueChanged<Sale>? onSaleSelected;

  /// Transaksi terbaru, sudah terurut dan dibatasi repository.
  final List<Sale> sales;

  /// Jumlah seluruh transaksi dalam periode (untuk keterangan "10 dari N").
  final int totalCount;

  /// Batas tampilan, sama dengan batas repository (dijaga juga di sini).
  static const int limit = 10;

  /// `24 Nov 2026 • 09:00 WIB`
  static String timeCaption(Sale sale) => '${AppFormatters.date(sale.time)} • ${AppFormatters.timeWib(sale.time)}';

  /// `3 jenis • 5 barang` — total kuantitas menjumlahkan semua satuan.
  static String itemsCaption(Sale sale) =>
      '${AppFormatters.number(sale.lines.length)} jenis • ${AppFormatters.number(sale.totalQuantity)} barang';

  /// Keterangan bila transaksi dalam periode lebih banyak dari yang ditampilkan.
  static String? moreCaption(int shown, int total) => total > shown
      ? 'Menampilkan ${AppFormatters.number(shown)} transaksi terbaru dari ${AppFormatters.number(total)}.'
      : null;

  @override
  Widget build(BuildContext context) {
    final shown = sales.take(limit).toList();
    final more = moreCaption(shown.length, totalCount);
    final muted = AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant);
    return AppCard(
      key: const Key('recent-sales-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          SectionHeader(title: 'Riwayat Transaksi', subtitle: 'Maks. ${AppFormatters.number(limit)} transaksi terbaru'),
          if (shown.isEmpty)
            Text('Belum ada transaksi tercatat pada periode ini.', key: const Key('recent-sales-empty'), style: muted)
          else
            DividedColumn(
              children: [
                for (final sale in shown)
                  _SaleRow(
                    key: Key('recent-sale-${sale.id}'),
                    sale: sale,
                    onTap: onSaleSelected == null ? null : () => onSaleSelected!(sale),
                  ),
              ],
            ),
          if (more != null) Text(more, key: const Key('recent-sales-more'), style: muted.tabular),
        ],
      ),
    );
  }
}

class _SaleRow extends StatelessWidget {
  const _SaleRow({super.key, required this.sale, this.onTap});

  final Sale sale;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tap = onTap;
    if (tap == null) return _content();
    return Pressable(
      onPressed: tap,
      semanticLabel: 'Lihat detail transaksi ${sale.number}',
      builder: (context, pressed) => Opacity(opacity: pressed ? 0.6 : 1, child: _content(chevron: true)),
    );
  }

  Widget _content({bool chevron = false}) {
    final muted = AppTypography.bodySm.tabular.copyWith(color: AppColors.onSurfaceVariant);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        spacing: AppSpacing.md,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: 2,
              children: [
                Text(
                  sale.number,
                  style: AppTypography.monoSm.copyWith(color: AppColors.onSurface),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(RecentSalesCard.timeCaption(sale), style: muted, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(RecentSalesCard.itemsCaption(sale), style: muted, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          Text(
            AppFormatters.rupiah(sale.total),
            style: AppTypography.labelMd.tabular.copyWith(color: AppColors.primary),
            maxLines: 1,
          ),
          if (chevron)
            const AppIcon(Symbols.chevron_right, size: AppIconSize.labelMd, color: AppColors.onSurfaceVariant),
        ],
      ),
    );
  }
}
