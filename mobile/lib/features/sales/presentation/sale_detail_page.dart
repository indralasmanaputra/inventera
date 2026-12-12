import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/widgets.dart';
import '../../inventory/presentation/widgets/item_photo.dart';
import '../domain/sale.dart';
import '../domain/sales_repository.dart';

/// Detail Transaksi: isi lengkap satu penjualan dari [repository]
/// (`GET /sales/:id` pada mode server).
///
/// Hanya menampilkan data yang memang ada di [Sale]: nomor, waktu, barang
/// (nama, SKU, jumlah × harga satuan = subtotal), total, total kuantitas, dan
/// catatan. Harga adalah harga saat transaksi, bukan harga barang sekarang.
class SaleDetailPage extends StatefulWidget {
  const SaleDetailPage({super.key, required this.repository, required this.saleId});

  final SalesRepository repository;
  final String saleId;

  /// `24 Nov 2026 • 09:05 WIB`
  static String timeCaption(DateTime time) => '${AppFormatters.date(time)} • ${AppFormatters.timeWib(time)}';

  /// `2 pcs × Rp 18.500`
  static String lineCaption(SaleLine line) =>
      '${AppFormatters.quantity(line.quantity, line.unit)} × ${AppFormatters.rupiah(line.unitPrice)}';

  @override
  State<SaleDetailPage> createState() => _SaleDetailPageState();
}

class _SaleDetailPageState extends State<SaleDetailPage> {
  late Future<Sale?> _sale = widget.repository.fetchSale(widget.saleId);

  void _retry() {
    setState(() {
      _sale = widget.repository.fetchSale(widget.saleId);
    });
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.reports);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Sale?>(
      future: _sale,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator(key: Key('sale-detail-loading'))));
        }
        if (snapshot.hasError) {
          return _MessageView(
            key: const Key('sale-detail-error'),
            onBack: _back,
            icon: Symbols.cloud_off,
            title: 'Gagal Memuat Transaksi',
            message: 'Detail transaksi tidak dapat dimuat. Periksa koneksi lalu coba lagi.',
            actionLabel: 'Coba Lagi',
            onAction: _retry,
          );
        }
        final sale = snapshot.data;
        if (sale == null) {
          return _MessageView(
            key: const Key('sale-detail-not-found'),
            onBack: _back,
            icon: Symbols.receipt_long,
            title: 'Transaksi Tidak Ditemukan',
            message: 'Transaksi ini tidak ada atau sudah tidak tersedia.',
            actionLabel: 'Kembali',
            onAction: _back,
          );
        }
        return _SaleDetailContent(sale: sale, onBack: _back);
      },
    );
  }
}

class _SaleDetailContent extends StatelessWidget {
  const _SaleDetailContent({required this.sale, required this.onBack});

  final Sale sale;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final muted = AppTypography.bodySm.tabular.copyWith(color: AppColors.onSurfaceVariant);
    final note = sale.note;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ResponsiveContent(
          maxWidth: ResponsiveContent.formMaxWidth,
          child: ListView(
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + AppSpacing.xl),
            children: [
              AppTopBar(title: 'Detail Transaksi', onBack: onBack),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.lg,
                  children: [
                    AppCard(
                      key: const Key('sale-detail-header'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSpacing.xs,
                        children: [
                          SelectableText(
                            sale.number,
                            key: const Key('sale-detail-number'),
                            style: AppTypography.monoSm.copyWith(color: AppColors.onSurface),
                          ),
                          Text(SaleDetailPage.timeCaption(sale.time), key: const Key('sale-detail-time'), style: muted),
                        ],
                      ),
                    ),
                    AppCard(
                      key: const Key('sale-detail-lines'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: AppSpacing.md,
                        children: [
                          SectionHeader(
                            title: 'Daftar Barang',
                            subtitle: '${AppFormatters.number(sale.lines.length)} jenis barang',
                          ),
                          DividedColumn(
                            children: [
                              for (final line in sale.lines)
                                _LineRow(key: Key('sale-line-${line.itemId}'), line: line),
                            ],
                          ),
                        ],
                      ),
                    ),
                    AppCard(
                      key: const Key('sale-detail-summary'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: AppSpacing.sm,
                        children: [
                          _SummaryRow(
                            key: const Key('sale-detail-total-quantity'),
                            label: 'Total Barang',
                            value: '${AppFormatters.number(sale.totalQuantity)} barang',
                          ),
                          _SummaryRow(
                            key: const Key('sale-detail-total'),
                            label: 'Total',
                            value: AppFormatters.rupiah(sale.total),
                            emphasized: true,
                          ),
                        ],
                      ),
                    ),
                    if (note != null)
                      AppCard(
                        key: const Key('sale-detail-note'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: AppSpacing.xs,
                          children: [
                            Text('Catatan', style: AppTypography.labelMd.copyWith(color: AppColors.onSurface)),
                            Text(note, style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Satu barang: foto 40px, nama & SKU, `jumlah × harga` di bawahnya, subtotal di kanan.
/// Foto = foto barang saat ini (ikon bila tidak ada); teks lainnya snapshot.
class _LineRow extends StatelessWidget {
  const _LineRow({super.key, required this.line});

  final SaleLine line;

  @override
  Widget build(BuildContext context) {
    final muted = AppTypography.bodySm.tabular.copyWith(color: AppColors.onSurfaceVariant);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.md,
        children: [
          ItemPhoto(
            key: Key('sale-line-photo-${line.itemId}'),
            path: null,
            photoUrl: line.photoUrl,
            width: ItemPhotoSize.compact,
            height: ItemPhotoSize.compact,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: 2,
              children: [
                Text(line.itemName, style: AppTypography.labelMd.copyWith(color: AppColors.onSurface)),
                Text(
                  line.sku,
                  style: AppTypography.monoSm.copyWith(color: AppColors.onSurfaceVariant),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(SaleDetailPage.lineCaption(line), style: muted),
              ],
            ),
          ),
          // Foto ikut memakan lebar: di layar sempit subtotal mengecil, bukan meluap.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topRight,
              child: Text(
                AppFormatters.rupiah(line.subtotal),
                style: AppTypography.labelMd.tabular.copyWith(color: AppColors.onSurface),
                maxLines: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({super.key, required this.label, required this.value, this.emphasized = false});

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: AppSpacing.md,
      children: [
        Expanded(
          child: Text(
            label,
            style: (emphasized ? AppTypography.labelMd : AppTypography.bodySm).copyWith(
              color: emphasized ? AppColors.onSurface : AppColors.onSurfaceVariant,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppTypography.labelMd.tabular.copyWith(color: emphasized ? AppColors.primary : AppColors.onSurface),
          ),
        ),
      ],
    );
  }
}

/// Status gagal muat / tidak ditemukan, dengan tombol kembali di atas.
class _MessageView extends StatelessWidget {
  const _MessageView({
    super.key,
    required this.onBack,
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final VoidCallback onBack;
  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ResponsiveContent(
          maxWidth: ResponsiveContent.formMaxWidth,
          child: ListView(
            children: [
              AppTopBar(title: 'Detail Transaksi', onBack: onBack),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
                child: EmptyState(
                  icon: icon,
                  title: title,
                  message: message,
                  actionLabel: actionLabel,
                  onAction: onAction,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
