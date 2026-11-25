import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/report_summary.dart';
import '../report_labels.dart';

/// Kartu "Nilai Inventaris": nilai saat ini, badge perubahan, grafik garis
/// estimasi per minggu, dan keterangan bahwa nilai historis adalah estimasi.
class InventoryValueCard extends StatelessWidget {
  const InventoryValueCard({super.key, required this.value, required this.trend, required this.changePercent});

  /// Nilai saat ini (Rupiah).
  final int value;

  /// Titik mingguan, terlama lebih dulu.
  final List<InventoryValuePoint> trend;

  /// Perubahan dari titik pertama ke terakhir; `null` = badge disembunyikan.
  final double? changePercent;

  static const String estimateNote =
      'Nilai minggu sebelumnya adalah estimasi: stok direkonstruksi dari riwayat '
      'pergerakan dan dikalikan harga beli saat ini. Bukan nilai historis akuntansi.';

  @override
  Widget build(BuildContext context) {
    final change = changePercent;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.sm,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nilai Inventaris', style: AppTypography.labelSm.copyWith(color: AppColors.onSurfaceVariant)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(AppFormatters.rupiah(value), style: AppTypography.headlineMd.tabular, maxLines: 1),
                    ),
                  ],
                ),
              ),
              if (change != null) _ChangeBadge(percent: change, weeks: trend.length),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: InventoryValueChart(points: trend),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.xs,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: AppIcon(Symbols.info, size: AppIconSize.labelMd, color: AppColors.onSurfaceVariant),
              ),
              Expanded(
                child: Text(
                  estimateNote,
                  key: const Key('report-estimate-note'),
                  style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// `badge-success` dengan ikon tren (`trending_up` / `trending_down` / `trending_flat`).
class _ChangeBadge extends StatelessWidget {
  const _ChangeBadge({required this.percent, required this.weeks});

  final double percent;
  final int weeks;

  @override
  Widget build(BuildContext context) {
    final label = ReportLabels.percentChange(percent);
    final (IconData icon, AppTone tone) = label.startsWith('+')
        ? (Symbols.trending_up, AppTone.success)
        : label.startsWith('-')
        ? (Symbols.trending_down, AppTone.danger)
        : (Symbols.trending_flat, AppTone.primary);
    return Semantics(
      label: 'Perubahan estimasi $weeks minggu $label',
      child: ExcludeSemantics(
        child: StatusBadge(label: label, tone: tone, icon: icon, tabular: true),
      ),
    );
  }
}

/// Grafik garis berisi gradien (`h-28`) + label minggu (`label-sm`, minggu
/// terakhir primary). Titik terakhir diberi lingkaran 5px bercincin putih.
class InventoryValueChart extends StatelessWidget {
  const InventoryValueChart({super.key, required this.points});

  final List<InventoryValuePoint> points;

  static const double height = 112;

  @override
  Widget build(BuildContext context) {
    final description = [
      for (var i = 0; i < points.length; i++) '${ReportLabels.week(i)} ${AppFormatters.rupiah(points[i].value)}',
    ].join(', ');
    return Semantics(
      label: 'Grafik estimasi nilai inventaris ${points.length} minggu terakhir: $description',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.xs,
          children: [
            SizedBox(
              height: height,
              child: CustomPaint(painter: _LineChartPainter([for (final p in points) p.value])),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < points.length; i++)
                  Text(
                    ReportLabels.week(i),
                    style: AppTypography.labelSm.copyWith(
                      color: i == points.length - 1 ? AppColors.primary : AppColors.onSurfaceVariant,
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

class _LineChartPainter extends CustomPainter {
  _LineChartPainter(this.values);

  final List<int> values;

  static const double _dotRadius = 5;
  static const double _strokeWidth = 3;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0) return;

    final hi = values.reduce(math.max).toDouble();
    final lo = values.reduce(math.min).toDouble();
    // Ruang atas untuk titik akhir; bawah disisakan agar area gradien terlihat.
    const top = _dotRadius + _strokeWidth;
    final bottom = size.height * 0.8;
    double y(int v) => hi == lo ? (top + bottom) / 2 : bottom - (v - lo) / (hi - lo) * (bottom - top);
    double x(int i) => values.length == 1 ? size.width : size.width * i / (values.length - 1);

    final points = [for (var i = 0; i < values.length; i++) Offset(x(i), y(values[i]))];
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      // Titik kendali di tengah horizontal: kurva halus tanpa melampaui nilai.
      final a = points[i - 1];
      final b = points[i];
      final mid = (a.dx + b.dx) / 2;
      line.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }

    final area = Path.from(line)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.primary.withValues(alpha: 0.22), AppColors.primary.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = _strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(points.last, _dotRadius, Paint()..color = AppColors.primary);
    canvas.drawCircle(
      points.last,
      _dotRadius,
      Paint()
        ..color = AppColors.surface
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_LineChartPainter oldDelegate) => !listEquals(oldDelegate.values, values);
}
