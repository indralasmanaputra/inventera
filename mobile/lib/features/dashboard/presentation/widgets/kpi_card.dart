import 'package:flutter/widgets.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Kartu ringkasan 2×2 di Beranda (`card-elevated`).
///
/// p-16, isi dibagi atas-bawah (gap-8): label `label-md` + kotak ikon 32px di
/// atas, nilai `headline-lg` tabular + keterangan di bawah. Varian [featured]
/// (Nilai Aset) berlatar primary tanpa border, nilai `title-lg`.
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    this.iconTone = IconTileTone.primarySoft,
    this.captionColor = AppColors.onSurfaceVariant,
    this.captionIsLabel = false,
    this.featured = false,
  });

  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final IconTileTone iconTone;
  final Color captionColor;

  /// Keterangan `label-sm` (mis. "+12% bulan ini"); bawaan `body-sm`.
  final bool captionIsLabel;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final fg = featured ? AppColors.onPrimary : AppColors.onSurface;
    final captionStyle = (captionIsLabel ? AppTypography.labelSm : AppTypography.bodySm).copyWith(
      color: featured ? AppColors.onPrimary : captionColor,
    );
    final valueStyle = (featured ? AppTypography.titleLg : AppTypography.headlineLg).tabular.copyWith(color: fg);

    return AppCard(
      color: featured ? AppColors.primary : AppColors.surface,
      showBorder: !featured,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: AppSpacing.sm,
        children: [
          Row(
            spacing: AppSpacing.xs,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.labelMd.copyWith(
                    color: featured ? AppColors.onPrimary : AppColors.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconTile.small(icon: icon, tone: featured ? IconTileTone.onPrimary : iconTone),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.xs,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: valueStyle, maxLines: 1),
              ),
              Text(caption, style: captionStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ],
      ),
    );
  }
}
