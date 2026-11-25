import 'package:flutter/widgets.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Kartu "Total Stok Masuk" / "Total Stok Keluar".
///
/// p-16, gap-4: label `label-sm` on-surface-variant, nilai `headline-md`
/// tabular, keterangan `body-sm` on-surface-variant.
class MovementTotalCard extends StatelessWidget {
  const MovementTotalCard({
    super.key,
    required this.label,
    required this.value,
    required this.caption,
    this.valueColor = AppColors.onSurface,
  });

  final String label;
  final String value;
  final String caption;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.onSurfaceVariant;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.xs,
        children: [
          Text(
            label,
            style: AppTypography.labelSm.copyWith(color: muted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: AppTypography.headlineMd.tabular.copyWith(color: valueColor), maxLines: 1),
          ),
          Text(
            caption,
            style: AppTypography.bodySm.tabular.copyWith(color: muted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
