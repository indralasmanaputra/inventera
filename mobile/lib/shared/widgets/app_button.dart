import 'package:flutter/material.dart';

import '../../core/theme/theme.dart';
import 'app_icon.dart';
import 'pressable.dart';

enum AppButtonVariant {
  /// `button-primary` — bg-primary, teks putih, shadow-sm.
  /// Saat ditekan: bg-primary-secondary (`hover:` di HTML).
  primary,

  /// `button-secondary` — bg-primary-container + border (mis. "Ubah Data").
  secondary,

  /// bg-primary-soft, teks primary (mis. "Reset Pencarian").
  soft,

  /// bg-surface-container-low, teks on-surface (mis. "Batal").
  neutral,

  /// `button-destructive` — bg-danger-container (mis. "Keluar Akun", "Ya, Hapus").
  /// Saat ditekan: bg-danger, teks putih.
  destructive,
}

enum AppButtonSize {
  /// py-12 px-24, label-lg — tombol utama form ("Masuk ke Dasbor", "Simpan Barang").
  large,

  /// py-12 px-16, label-md — tombol dialog dan "Cari".
  medium,

  /// py-8 px-16, label-md — tombol ringan ("Reset Pencarian").
  small,
}

/// Tombol teks (opsional dengan ikon) sesuai varian di HTML referensi.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.large,
    this.icon,
    this.iconGap = AppSpacing.sm,
    this.expand = false,
    this.loading = false,
    this.horizontalPadding,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;

  /// `gap-gutter-sm` (8) bawaan; bar aksi Detail memakai `gap-gutter-xs` (4).
  final double iconGap;

  /// `w-full` — memenuhi lebar induk.
  final bool expand;

  /// Sedang memproses: ikon diganti spinner 16px dan tombol tidak bisa ditekan,
  /// tanpa diredupkan seperti status nonaktif.
  final bool loading;

  /// Menimpa padding horizontal bawaan ukuran. Bar aksi Detail memakai nilai kecil
  /// karena di referensi tombolnya `flex-1` tanpa padding horizontal.
  final double? horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final colors = _ButtonColors.of(variant);
    final textStyle = size == AppButtonSize.large ? AppTypography.labelLg : AppTypography.labelMd;
    final basePadding = switch (size) {
      AppButtonSize.large => const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.md),
      AppButtonSize.medium => const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      AppButtonSize.small => const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
    };
    final padding = horizontalPadding == null
        ? basePadding
        : EdgeInsets.symmetric(horizontal: horizontalPadding!, vertical: basePadding.vertical / 2);

    return Opacity(
      opacity: onPressed == null && !loading ? 0.5 : 1,
      child: Pressable(
        onPressed: loading ? null : onPressed,
        pressedScale: 0.99,
        builder: (context, pressed) {
          final fg = pressed ? colors.pressedForeground : colors.foreground;
          return AnimatedContainer(
            duration: AppMotion.stateChange,
            curve: AppMotion.stateChangeCurve,
            width: expand ? double.infinity : null,
            padding: padding,
            decoration: BoxDecoration(
              color: pressed ? colors.pressedBackground : colors.background,
              borderRadius: AppRadius.mdAll,
              border: colors.border == null ? null : Border.all(color: colors.border!),
              boxShadow: colors.shadow,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: iconGap,
              children: [
                if (loading)
                  SizedBox.square(
                    dimension: AppIconSize.titleMd,
                    child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                  )
                else if (icon != null)
                  AppIcon(icon!, size: AppIconSize.titleMd, color: fg),
                Flexible(
                  child: Text(
                    label,
                    style: textStyle.copyWith(color: fg),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ButtonColors {
  const _ButtonColors({
    required this.background,
    required this.foreground,
    Color? pressedBackground,
    Color? pressedForeground,
    this.border,
    this.shadow,
  }) : pressedBackground = pressedBackground ?? background,
       pressedForeground = pressedForeground ?? foreground;

  final Color background;
  final Color foreground;
  final Color pressedBackground;
  final Color pressedForeground;
  final Color? border;
  final List<BoxShadow>? shadow;

  static _ButtonColors of(AppButtonVariant variant) => switch (variant) {
    AppButtonVariant.primary => const _ButtonColors(
      background: AppColors.primary,
      foreground: AppColors.onPrimary,
      pressedBackground: AppColors.primarySecondary,
      shadow: AppShadows.sm,
    ),
    AppButtonVariant.secondary => const _ButtonColors(
      background: AppColors.primaryContainer,
      foreground: AppColors.onPrimaryContainer,
      border: AppColors.outlineVariant,
    ),
    AppButtonVariant.soft => const _ButtonColors(background: AppColors.primarySoft, foreground: AppColors.primary),
    AppButtonVariant.neutral => const _ButtonColors(
      background: AppColors.surfaceContainerLow,
      foreground: AppColors.onSurface,
    ),
    AppButtonVariant.destructive => const _ButtonColors(
      background: AppColors.dangerContainer,
      foreground: AppColors.onDangerContainer,
      pressedBackground: AppColors.danger,
      pressedForeground: AppColors.surface,
    ),
  };
}
