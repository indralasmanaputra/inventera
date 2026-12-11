import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/report_summary.dart';
import 'report_labels.dart';
import 'widgets/inventory_value_card.dart';
import 'widgets/low_stock_report_card.dart';
import 'widgets/movement_total_card.dart';
import 'widgets/report_range_picker.dart';

/// Laporan Stok — diterjemahkan dari `design-reference/laporan_inventera/code.html`.
///
/// Data diambil dari [repository] — di aplikasi berasal dari repository
/// Inventaris yang sama (`InventoryReportRepository`) dan dimuat ulang otomatis
/// saat data berubah. Periode terpilih bertahan selama tab hidup. Bottom
/// navigation disediakan oleh `MainShell`.
class ReportPage extends StatefulWidget {
  const ReportPage({super.key, required this.repository});

  final ReportRepository repository;

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  ReportPeriod _period = ReportPeriod.last30Days;

  /// Rentang "Pilih Tanggal"; bila ada, menggantikan [_period].
  ReportDateRange? _range;

  late Future<ReportSummary> _summary = _fetch();

  /// `null` bila repository tidak mendukung rentang custom (chip disembunyikan).
  CustomRangeReportRepository? get _customRepo {
    final repo = widget.repository;
    return repo is CustomRangeReportRepository ? repo : null;
  }

  Future<ReportSummary> _fetch() {
    final range = _range;
    final custom = _customRepo;
    return range != null && custom != null
        ? custom.fetchSummaryForRange(range)
        : widget.repository.fetchSummary(_period);
  }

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
      _summary = _fetch();
    });
  }

  void _selectPeriod(ReportPeriod period) {
    if (period == _period && _range == null) return;
    _period = period;
    _range = null;
    _reload();
  }

  /// Membuka pemilih tanggal; batal → pilihan sebelumnya tetap.
  Future<void> _pickRange() async {
    final range = await showReportDateRangePicker(context, initial: _range);
    if (range == null || !mounted) return;
    _range = range;
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<ReportSummary>(
        future: _summary,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _ErrorView(onRetry: _reload);
          final summary = snapshot.data;
          if (summary == null) return const Center(child: CircularProgressIndicator());
          return _ReportContent(
            summary: summary,
            period: _period,
            customSelected: _range != null,
            onPeriodSelected: _selectPeriod,
            onPickRange: _customRepo == null ? null : _pickRange,
          );
        },
      ),
    );
  }
}

class _ReportContent extends StatelessWidget {
  const _ReportContent({
    required this.summary,
    required this.period,
    required this.customSelected,
    required this.onPeriodSelected,
    required this.onPickRange,
  });

  final ReportSummary summary;

  /// Periode terpilih (bisa lebih baru dari [summary] selama memuat).
  final ReportPeriod period;

  /// Chip "Pilih Tanggal" yang terpilih.
  final bool customSelected;
  final ValueChanged<ReportPeriod> onPeriodSelected;

  /// `null` = rentang custom tidak didukung; chip-nya tidak ditampilkan.
  final VoidCallback? onPickRange;

  @override
  Widget build(BuildContext context) {
    // Shell memakai `extendBody`, jadi padding bawah MediaQuery sudah mencakup tinggi bottom nav.
    final bottom = MediaQuery.paddingOf(context).bottom + AppSpacing.xl;
    const periods = ReportPeriod.values;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Tablet/desktop: konten di tengah (maks. 960); grafik & stok menipis berdampingan.
        final inset = ResponsiveContent.sideInset(constraints.maxWidth);
        final contentWidth = constraints.maxWidth - inset * 2 - AppSpacing.pageMargin * 2;
        final wide = contentWidth >= ResponsiveContent.wideMinWidth;

        final valueCard = InventoryValueCard(
          value: summary.inventoryValue,
          trend: summary.valueTrend,
          changePercent: summary.valueChangePercent,
        );
        final lowStockCard = LowStockReportCard(
          items: summary.lowStockItems,
          onItemPressed: (item) => context.push(AppRoutes.itemDetail(item.id)),
        );

        return ListView(
          padding: EdgeInsets.fromLTRB(inset, 0, inset, bottom),
          children: [
            SafeArea(
              bottom: false,
              child: AppLargeHeader(
                title: 'Laporan Stok',
                subtitle: 'Ringkasan pergerakan & valuasi aset',
                trailing: _PeriodRangePill(
                  label: ReportLabels.rangeOf(
                    period: summary.period,
                    start: summary.start,
                    end: summary.end,
                    customRange: summary.customRange,
                  ),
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
                      key: Key('report-demo-banner'),
                      tone: AppTone.warning,
                      icon: Symbols.info,
                      message: 'Data demo — laporan dihitung dari data contoh di memori aplikasi.',
                    ),
                  FilterChipRow(
                    labels: [for (final p in periods) p.label, if (onPickRange != null) ReportLabels.customChip],
                    selectedIndex: customSelected ? periods.length : periods.indexOf(period),
                    // Chip "Pilih Tanggal" selalu membuka pemilih, juga saat sudah terpilih.
                    onSelected: (i) => i < periods.length ? onPeriodSelected(periods[i]) : onPickRange?.call(),
                  ),
                  _MovementTotals(summary: summary),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSpacing.md,
                      children: [
                        Expanded(child: valueCard),
                        Expanded(child: lowStockCard),
                      ],
                    )
                  else ...[
                    valueCard,
                    lowStockCard,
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

/// Dua kartu berdampingan (`grid-cols-2 gap-12 items-stretch`).
class _MovementTotals extends StatelessWidget {
  const _MovementTotals({required this.summary});

  final ReportSummary summary;

  @override
  Widget build(BuildContext context) {
    final inbound = summary.inbound;
    final outbound = summary.outbound;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Expanded(
            child: MovementTotalCard(
              key: const Key('report-inbound'),
              label: 'Total Stok Masuk',
              value: AppFormatters.quantity(inbound.quantity, 'unit', signed: true),
              valueColor: inbound.quantity > 0 ? AppColors.onSuccessContainer : AppColors.onSurface,
              caption: ReportLabels.transactions(inbound.transactionCount, 'masuk'),
            ),
          ),
          Expanded(
            child: MovementTotalCard(
              key: const Key('report-outbound'),
              label: 'Total Stok Keluar',
              value: AppFormatters.quantity(-outbound.quantity, 'unit'),
              caption: ReportLabels.transactions(outbound.transactionCount, 'keluar'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pil rentang periode (`px-12 py-8 rounded-full bg-surface border shadow-sm`).
///
/// Informasi saja: pemilih tanggal bebas belum tersedia, jadi pil ini tidak
/// dapat diketuk dan rentangnya mengikuti chip periode.
class _PeriodRangePill extends StatelessWidget {
  const _PeriodRangePill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Periode laporan $label',
      child: ExcludeSemantics(
        child: Container(
          key: const Key('report-period-range'),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadius.fullAll,
            border: Border.all(color: AppColors.outlineVariant),
            boxShadow: AppShadows.sm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.xs,
            children: [
              const AppIcon(Symbols.calendar_today, size: AppIconSize.titleSm, color: AppColors.primary),
              Text(label, style: AppTypography.labelSm.tabular.copyWith(color: AppColors.onSurface)),
            ],
          ),
        ),
      ),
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
            const InlineMessage(message: 'Laporan gagal dimuat.'),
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
