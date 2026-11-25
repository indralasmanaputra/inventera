import 'package:flutter/widgets.dart';

import '../../core/theme/theme.dart';
import 'app_icon.dart';

/// Lencana status berbentuk pil (`badge-success` / `badge-warning` / `badge-error`).
///
/// - Bawaan: `px-8 py-0.5 label-sm` (kartu produk, laporan stok menipis).
/// - [showDot]: `px-12 py-4` dengan titik 6px + shadow-sm (foto Detail Barang).
/// - [icon]: `px-8 py-4` dengan ikon 12px (tren "+8,4%" di Laporan).
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = AppTone.success,
    this.showDot = false,
    this.icon,
    this.tabular = false,
  });

  final String label;
  final AppTone tone;
  final bool showDot;
  final IconData? icon;

  /// Aktifkan `tabular-nums` untuk label berisi angka ("4 rol", "18 barang").
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final padding = showDot
        ? const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs)
        : icon != null
        ? const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs)
        : const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2);
    final style = AppTypography.labelSm.copyWith(color: tone.onContainer);

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: tone.container,
        borderRadius: AppRadius.fullAll,
        boxShadow: showDot ? AppShadows.sm : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.xs,
        children: [
          if (showDot)
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: tone.solid, shape: BoxShape.circle),
            ),
          if (icon != null) AppIcon(icon!, size: AppIconSize.labelMd, color: tone.onContainer),
          Text(label, style: tabular ? style.tabular : style),
        ],
      ),
    );
  }
}

/// Titik notifikasi merah 8px dengan cincin putih 2px (`badge-dot`).
class BadgeDot extends StatelessWidget {
  const BadgeDot({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: const BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
      padding: const EdgeInsets.all(2),
      child: const DecoratedBox(
        decoration: BoxDecoration(color: AppColors.danger, shape: BoxShape.circle),
      ),
    );
  }
}
