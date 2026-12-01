import 'package:flutter/widgets.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Tab di halaman Laporan.
enum ReportTab {
  stock('Stok'),
  sales('Penjualan');

  const ReportTab(this.label);

  final String label;
}

/// Segmented control berbentuk pil: Stok | Penjualan.
///
/// Wadah bg-surface, border outline-variant, shadow-sm, rounded-full, p-4.
/// Segmen aktif bg-primary + teks putih; lainnya teks on-surface-variant.
/// Label `label-lg`, transisi `state-change` (120ms). Sengaja bukan
/// `AppFilterChip` agar tidak tertukar dengan chip periode di bawahnya.
class ReportTabSwitcher extends StatelessWidget {
  const ReportTabSwitcher({super.key, required this.selected, required this.onSelected});

  final ReportTab selected;
  final ValueChanged<ReportTab> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: AppColors.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: Row(
        spacing: AppSpacing.xs,
        children: [
          for (final tab in ReportTab.values)
            Expanded(
              child: _Segment(
                key: Key('report-tab-${tab.name}'),
                label: tab.label,
                selected: tab == selected,
                onPressed: () => onSelected(tab),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({super.key, required this.label, required this.selected, required this.onPressed});

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: Pressable(
        onPressed: onPressed,
        semanticLabel: 'Laporan $label',
        builder: (context, pressed) => AnimatedContainer(
          duration: AppMotion.stateChange,
          curve: AppMotion.stateChangeCurve,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary
                : pressed
                ? AppColors.surfaceContainer
                : AppColors.surface,
            borderRadius: AppRadius.fullAll,
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelLg.copyWith(color: selected ? AppColors.onPrimary : AppColors.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}
