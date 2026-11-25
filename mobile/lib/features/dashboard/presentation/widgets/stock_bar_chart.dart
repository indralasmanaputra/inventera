import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/dashboard_summary.dart';
import '../dashboard_labels.dart';

/// Kartu "Statistik Stok": batang masuk/keluar tujuh hari.
///
/// Area grafik 128px (pt-8), batang maks. 96px, lebar 10px, jarak 4px,
/// sudut atas 8px. Masuk = primary, Keluar = primary-container. Label hari
/// `label-sm`; hari ini berwarna primary.
class StockBarChartCard extends StatelessWidget {
  const StockBarChartCard({super.key, required this.movements});

  final List<DailyStockMovement> movements;

  static const double _maxBarHeight = 96;

  @override
  Widget build(BuildContext context) {
    final maxValue = movements.fold<int>(1, (m, d) => math.max(m, math.max(d.inbound, d.outbound)));

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          const SectionHeader(
            title: 'Statistik Stok',
            subtitle: '7 hari terakhir (unit)',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.md,
              children: [
                _Legend(color: AppColors.primary, label: 'Masuk'),
                _Legend(color: AppColors.primaryContainer, label: 'Keluar'),
              ],
            ),
          ),
          Semantics(
            label: 'Grafik stok masuk dan keluar tujuh hari terakhir',
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: SizedBox(
                height: 120,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: AppSpacing.sm,
                  children: [
                    for (var i = 0; i < movements.length; i++)
                      Expanded(
                        child: _DayColumn(
                          movement: movements[i],
                          maxValue: maxValue,
                          isToday: i == movements.length - 1,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayColumn extends StatelessWidget {
  const _DayColumn({required this.movement, required this.maxValue, required this.isToday});

  final DailyStockMovement movement;
  final int maxValue;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    double h(int v) => StockBarChartCard._maxBarHeight * v / maxValue;
    return ExcludeSemantics(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        spacing: AppSpacing.xs,
        children: [
          SizedBox(
            height: StockBarChartCard._maxBarHeight,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: AppSpacing.xs,
              children: [
                _Bar(height: h(movement.inbound), color: AppColors.primary),
                _Bar(height: h(movement.outbound), color: AppColors.primaryContainer),
              ],
            ),
          ),
          // Satu baris; diperkecil bila kolom terlalu sempit (layar < 340px).
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              DashboardLabels.weekdayShort(movement.date),
              maxLines: 1,
              style: AppTypography.labelSm.copyWith(color: isToday ? AppColors.primary : AppColors.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.height, required this.color});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.sm)),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        Text(label, style: AppTypography.labelSm.copyWith(color: AppColors.onSurfaceVariant)),
      ],
    );
  }
}
