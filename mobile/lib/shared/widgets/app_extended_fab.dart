import 'package:flutter/widgets.dart';

import '../../core/theme/theme.dart';
import 'app_icon.dart';
import 'pressable.dart';

/// Tombol aksi mengambang dengan label (`button-with-icon`), mis. "+ Tambah".
///
/// Pil bg-primary, shadow-lg, px-16 py-12, ikon 16 + `label-lg`, gap-8.
/// Saat ditekan: bg-primary-secondary dan skala 0.95 (`active:scale-95`).
/// Di HTML diletakkan `bottom-24 right-4` (96px dari bawah, 16px dari kanan).
class AppExtendedFab extends StatelessWidget {
  const AppExtendedFab({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.semanticLabel,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPressed: onPressed,
      semanticLabel: semanticLabel ?? label,
      pressedScale: 0.95,
      builder: (context, pressed) => AnimatedContainer(
        duration: AppMotion.stateChange,
        curve: AppMotion.stateChangeCurve,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        decoration: BoxDecoration(
          color: pressed ? AppColors.primarySecondary : AppColors.primary,
          borderRadius: AppRadius.fullAll,
          boxShadow: AppShadows.lg,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: [
            AppIcon(icon, size: AppIconSize.titleMd, color: AppColors.onPrimary),
            Text(label, style: AppTypography.labelLg.copyWith(color: AppColors.onPrimary)),
          ],
        ),
      ),
    );
  }
}
