import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/sales_report_summary.dart';
import '../sales_report_labels.dart';

/// Kartu "Grafik Penjualan": batang omzet per hari/bulan dari [SalesReportSummary.buckets].
///
/// Gaya mengikuti kartu "Statistik Stok" di Beranda: area 120px, batang maks.
/// 96px bersudut atas `sm`, label sumbu `label-sm` (bucket terakhir = primary).
/// - Batang omzet > 0: primary. Bucket nol: garis dasar 2px outline-variant,
///   sehingga hari/bulan tanpa transaksi tetap terlihat dan tren tidak terputus.
/// - Tinggi dinormalisasi terhadap omzet tertinggi (minimal 1 → tanpa bagi nol).
/// - Tidak interaktif. Nilai tertinggi tampil di header; pembaca layar
///   mendapat satu ringkasan ([SalesReportLabels.chartSemantics]).
class SalesChartCard extends StatelessWidget {
  const SalesChartCard({super.key, required this.summary});

  final SalesReportSummary summary;

  static const double maxBarHeight = 96;

  /// Batang omzet > 0 minimal setinggi ini agar tetap terlihat di samping puncak besar.
  static const double minPositiveBarHeight = 4;

  /// Tinggi garis dasar bucket nol.
  static const double zeroBarHeight = 2;

  static const double _labelHeight = 16;

  /// Jarak minimum antarlabel sumbu (px): tanggal `26 Okt` lebih lebar dari `Sen`/`Jan`.
  static double _minLabelGap(SalesBucketUnit unit, int count) => unit == SalesBucketUnit.day && count > 7 ? 40 : 28;

  @override
  Widget build(BuildContext context) {
    final buckets = summary.buckets;
    final unit = summary.bucketUnit;
    final maxRevenue = buckets.fold<int>(1, (m, b) => math.max(m, b.revenue));

    return AppCard(
      key: const Key('sales-chart-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          SectionHeader(title: 'Grafik Penjualan', subtitle: SalesReportLabels.chartSubtitle(unit)),
          // Tampilan saja: nilai tertinggi sudah diucapkan (format penuh) di
          // ringkasan semantik grafik di bawah, jadi tidak diumumkan dua kali.
          ExcludeSemantics(
            child: Row(
              spacing: AppSpacing.xs,
              children: [
                const AppIcon(Symbols.trending_up, size: AppIconSize.titleSm, color: AppColors.primary),
                Expanded(
                  child: Text(
                    SalesReportLabels.peakCaption(buckets, unit),
                    key: const Key('sales-chart-peak'),
                    style: AppTypography.labelMd.tabular.copyWith(color: AppColors.primary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            key: const Key('sales-chart-semantics'),
            label: SalesReportLabels.chartSemantics(summary),
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final n = buckets.length;
                    if (n == 0 || width <= 0) return const SizedBox(height: maxBarHeight + _labelHeight);
                    final slot = width / n;
                    final step = math.max(1, (_minLabelGap(unit, n) / slot).ceil());
                    final labels = SalesReportLabels.axisLabels(buckets, unit, period: summary.period, step: step);
                    // 7 bucket di HP ±36px/slot → batang 12px; 31 bucket → ±5px.
                    final barWidth = (slot * 0.6).clamp(3.0, 12.0);
                    return Column(
                      spacing: AppSpacing.xs,
                      children: [
                        SizedBox(
                          height: maxBarHeight,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (var i = 0; i < n; i++)
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: SalesChartBar(
                                      key: Key('sales-chart-bar-$i'),
                                      width: barWidth,
                                      height: _barHeight(buckets[i].revenue, maxRevenue),
                                      zero: buckets[i].revenue <= 0,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        SizedBox(
                          height: _labelHeight,
                          child: Stack(children: _axisLabels(labels, slot, width)),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static double _barHeight(int revenue, int maxRevenue) {
    if (revenue <= 0) return zeroBarHeight;
    return math.max(minPositiveBarHeight, maxBarHeight * revenue / maxRevenue);
  }

  /// Menempatkan label di bawah batangnya tanpa bisa bertumpuk.
  ///
  /// Setiap label hanya boleh memakai ruang sampai titik tengah antara dirinya
  /// dan label tetangga: label tengah berpusat di batangnya (ruang simetris),
  /// label pertama rata kiri dari tepi kartu, label terakhir rata kanan sampai
  /// tepi kartu. Teks yang tetap terlalu lebar diperkecil oleh [FittedBox].
  static List<Widget> _axisLabels(List<String?> labels, double slot, double width) {
    final shown = [
      for (var i = 0; i < labels.length; i++)
        if (labels[i] != null) i,
    ];
    final centers = [for (final i in shown) slot * (i + 0.5)];
    final widgets = <Widget>[];
    for (var k = 0; k < shown.length; k++) {
      final c = centers[k];
      final leftBound = k == 0 ? 0.0 : (centers[k - 1] + c) / 2;
      final rightBound = k == shown.length - 1 ? width : (c + centers[k + 1]) / 2;
      final first = k == 0;
      final last = k == shown.length - 1;
      final double left;
      final double right;
      final Alignment alignment;
      if (first && last) {
        (left, right, alignment) = (0, width, Alignment.center);
      } else if (first) {
        (left, right, alignment) = (0, rightBound, Alignment.centerLeft);
      } else if (last) {
        (left, right, alignment) = (leftBound, width, Alignment.centerRight);
      } else {
        final half = math.min(c - leftBound, rightBound - c);
        (left, right, alignment) = (c - half, c + half, Alignment.center);
      }
      final i = shown[k];
      widgets.add(
        Positioned(
          key: Key('sales-chart-label-$i'),
          left: left,
          top: 0,
          width: right - left,
          height: _labelHeight,
          child: Align(
            alignment: alignment,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                labels[i]!,
                maxLines: 1,
                style: AppTypography.labelSm.tabular.copyWith(
                  // Bucket terakhir (hari/bulan berjalan) primary, seperti "Statistik Stok".
                  color: i == labels.length - 1 ? AppColors.primary : AppColors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return widgets;
  }
}

/// Satu batang grafik. Publik agar tinggi & jenisnya dapat diperiksa di pengujian.
class SalesChartBar extends StatelessWidget {
  const SalesChartBar({super.key, required this.width, required this.height, required this.zero});

  final double width;
  final double height;

  /// Bucket tanpa omzet → garis dasar tipis.
  final bool zero;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: zero ? AppColors.outlineVariant : AppColors.primary,
        borderRadius: zero ? AppRadius.fullAll : const BorderRadius.vertical(top: Radius.circular(AppRadius.sm)),
      ),
    );
  }
}
