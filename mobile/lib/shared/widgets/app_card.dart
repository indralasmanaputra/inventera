import 'package:flutter/widgets.dart';

import '../../core/theme/theme.dart';
import 'pressable.dart';

/// Kartu konten (`card-elevated` / `card-interactive`).
///
/// bg-surface, rounded-lg (16), border outline-variant/50, shadow-sm, p-16.
/// Bila [onPressed] diisi, kartu menjadi interaktif: border berubah ke
/// primary/40 saat ditekan (padanan `hover:border-primary/40`).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.color = AppColors.surface,
    this.showBorder = true,
    this.showShadow = true,
    this.onPressed,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Kartu unggulan "Nilai Aset" memakai [AppColors.primary] tanpa border.
  final Color color;
  final bool showBorder;
  final bool showShadow;
  final VoidCallback? onPressed;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    Widget card(bool pressed) => AnimatedContainer(
      duration: AppMotion.stateChange,
      curve: AppMotion.stateChangeCurve,
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: AppRadius.lgAll,
        border: showBorder
            ? Border.all(color: pressed ? AppColors.primary.withValues(alpha: 0.4) : AppColors.cardBorder)
            : null,
        boxShadow: showShadow ? AppShadows.sm : null,
      ),
      child: child,
    );

    if (onPressed == null) return card(false);
    return Pressable(onPressed: onPressed, semanticLabel: semanticLabel, builder: (context, pressed) => card(pressed));
  }
}
