import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/report_summary.dart';
import '../domain/sales_report_summary.dart';
import 'report_labels.dart';
import 'sales_report_labels.dart';
import 'widgets/movement_total_card.dart';
import 'widgets/report_period_pill.dart';
import 'widgets/recent_sales_card.dart';
import 'widgets/sales_chart_card.dart';
import 'widgets/sales_revenue_card.dart';
import 'widgets/top_products_card.dart';

/// Laporan Penjualan — tab kedua halaman Laporan.
///
/// Pola sama dengan Laporan Stok: data dari [repository] (dihitung dari riwayat
/// transaksi `SalesRepository`), dimuat ulang otomatis lewat `changes` setelah
/// checkout, periode terpilih bertahan selama tab hidup. Tidak ada data contoh:
/// tanpa transaksi, semua nilai 0 dan tampil status kosong.
class SalesReportPage extends StatefulWidget {
  const SalesReportPage({super.key, required this.repository});

  final SalesReportRepository repository;

  @override
  State<SalesReportPage> createState() => _SalesReportPageState();
}

class _SalesReportPageState extends State<SalesReportPage> {
  ReportPeriod _period = ReportPeriod.last30Days;
  late Future<SalesReportSummary> _summary = widget.repository.fetchSummary(_period);

  @override
  void initState() {
    super.initState();
    widget.repository.changes.addListener(_reload);
  }

  @override
  void dispose() {
    widget.repository.changes.removeListener(_reload);
    super.dispose();
  }

  /// FutureBuilder mempertahankan data lama selama memuat, jadi tidak berkedip.
  void _reload() {
    setState(() {
      _summary = widget.repository.fetchSummary(_period);
    });
  }

  void _selectPeriod(ReportPeriod period) {
    if (period == _period) return;
    _period = period;
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<SalesReportSummary>(
        future: _summary,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _ErrorView(onRetry: _reload);
          final summary = snapshot.data;
          if (summary == null) return const Center(child: CircularProgressIndicator());
          return _SalesReportContent(summary: summary, period: _period, onPeriodSelected: _selectPeriod);
        },
      ),
    );
  }
}

class _SalesReportContent extends StatelessWidget {
  const _SalesReportContent({required this.summary, required this.period, required this.onPeriodSelected});

  final SalesReportSummary summary;

  /// Periode terpilih (bisa lebih baru dari [summary] selama memuat).
  final ReportPeriod period;
  final ValueChanged<ReportPeriod> onPeriodSelected;

  @override
  Widget build(BuildContext context) {
    // Shell memakai `extendBody`, jadi padding bawah MediaQuery sudah mencakup tinggi bottom nav.
    final bottom = MediaQuery.paddingOf(context).bottom + AppSpacing.xl;
    const periods = ReportPeriod.values;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Tablet/desktop: konten di tengah (maks. 960), sama dengan Laporan Stok.
        final inset = ResponsiveContent.sideInset(constraints.maxWidth);
        // Rumus & ambang yang sama dengan Laporan Stok: konten ≥ 720 → grafik &
        // produk terlaris berdampingan.
        final contentWidth = constraints.maxWidth - inset * 2 - AppSpacing.pageMargin * 2;
        final wide = contentWidth >= ResponsiveContent.wideMinWidth;
        final chart = SalesChartCard(summary: summary);
        final topProducts = TopProductsCard(products: summary.topProducts);
        return ListView(
          padding: EdgeInsets.fromLTRB(inset, 0, inset, bottom),
          children: [
            SafeArea(
              bottom: false,
              child: AppLargeHeader(
                title: 'Laporan Penjualan',
                subtitle: 'Ringkasan omzet & transaksi',
                trailing: ReportPeriodPill(
                  key: const Key('sales-report-period-range'),
                  label: ReportLabels.periodRange(summary.period, summary.start, summary.end),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.lg,
                children: [
                  if (summary.isDemo)
                    const InlineMessage(
                      key: Key('sales-report-demo-banner'),
                      tone: AppTone.warning,
                      icon: Symbols.info,
                      message: 'Data demo — laporan dihitung dari transaksi yang tersimpan di memori aplikasi.',
                    ),
                  FilterChipRow(
                    labels: [for (final p in periods) p.label],
                    selectedIndex: periods.indexOf(period),
                    onSelected: (i) => onPeriodSelected(periods[i]),
                  ),
                  SalesRevenueCard(
                    value: AppFormatters.rupiah(summary.revenue),
                    caption: SalesReportLabels.averageCaption(summary),
                  ),
                  _TransactionTotals(summary: summary),
                  const _MixedUnitsNote(),
                  // `isEmpty` = tidak ada transaksi (bukan omzet 0): transaksi Rp 0 tetap
                  // menampilkan produk terlaris & riwayat. Saat kosong kedua kartu itu
                  // tidak membawa informasi, jadi disembunyikan; grafik tetap tampil
                  // (garis dasar nol) dan EmptyState menjadi satu-satunya status kosong.
                  if (!summary.isEmpty) ...[
                    if (wide)
                      // Tanpa IntrinsicHeight: grafik memakai LayoutBuilder (tidak
                      // mendukung ukuran intrinsik), sama seperti pola Laporan Stok.
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSpacing.md,
                        children: [
                          Expanded(child: chart),
                          Expanded(child: topProducts),
                        ],
                      )
                    else ...[
                      chart,
                      topProducts,
                    ],
                    RecentSalesCard(
                      sales: summary.recentSales,
                      totalCount: summary.transactionCount,
                      // `push`: kembali ke Laporan dengan periode terpilih tetap.
                      onSaleSelected: (sale) => context.push(AppRoutes.saleDetail(sale.id)),
                    ),
                  ] else ...[
                    chart,
                    EmptyState(
                      key: const Key('sales-report-empty'),
                      icon: Symbols.point_of_sale,
                      title: 'Belum Ada Penjualan',
                      message:
                          'Belum ada penjualan pada periode ini. Catat transaksi lewat menu Penjualan '
                          'agar omzet dan jumlah transaksi tampil di sini.',
                      actionLabel: 'Buka Penjualan',
                      onAction: () => context.push(AppRoutes.sales),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Dua kartu berdampingan: Jumlah Transaksi & Barang Terjual.
class _TransactionTotals extends StatelessWidget {
  const _TransactionTotals({required this.summary});

  final SalesReportSummary summary;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Expanded(
            child: MovementTotalCard(
              key: const Key('sales-report-transactions'),
              label: 'Jumlah Transaksi',
              value: AppFormatters.number(summary.transactionCount),
              caption: SalesReportLabels.periodCaption(summary.period),
            ),
          ),
          Expanded(
            child: MovementTotalCard(
              key: const Key('sales-report-items'),
              label: 'Barang Terjual',
              value: AppFormatters.number(summary.itemsSold),
              caption: 'Semua satuan',
            ),
          ),
        ],
      ),
    );
  }
}

/// Catatan bahwa "Barang Terjual" menjumlahkan satuan yang berbeda.
class _MixedUnitsNote extends StatelessWidget {
  const _MixedUnitsNote();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.xs,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: AppIcon(Symbols.info, size: AppIconSize.labelMd, color: AppColors.onSurfaceVariant),
        ),
        Expanded(
          child: Text(
            SalesReportLabels.mixedUnitsNote,
            key: const Key('sales-report-units-note'),
            style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.pageMargin),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.md,
          children: [
            const InlineMessage(message: 'Laporan penjualan gagal dimuat.'),
            AppButton(
              label: 'Coba Lagi',
              onPressed: onRetry,
              variant: AppButtonVariant.soft,
              size: AppButtonSize.small,
            ),
          ],
        ),
      ),
    );
  }
}
