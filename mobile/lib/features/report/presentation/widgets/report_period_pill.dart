import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Pil rentang periode (`px-12 py-8 rounded-full bg-surface border shadow-sm`).
///
/// Dipakai di header Laporan Stok dan Laporan Penjualan. Informasi saja:
/// menampilkan rentang yang sedang dipilih (chip periode atau rentang custom
/// dari chip "Custom"); pil ini sendiri tidak dapat diketuk.
class ReportPeriodPill extends StatelessWidget {
  const ReportPeriodPill({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Periode laporan $label',
      child: ExcludeSemantics(
        child: Container(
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
