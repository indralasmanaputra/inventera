import 'package:flutter/painting.dart';

/// Token warna INVENTERA, disalin 1:1 dari `inventera_design_system.md`
/// dan konfigurasi Tailwind di `design-reference/*/code.html`.
abstract final class AppColors {
  // Brand
  static const Color primary = Color(0xFF4361EE);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color primarySecondary = Color(0xFF6C8CFF);
  static const Color primaryContainer = Color(0xFFDEE1FF);
  static const Color onPrimaryContainer = Color(0xFF00218D);
  static const Color primarySoft = Color(0xFFF0EFFF);

  // Background & surface
  static const Color background = Color(0xFFF7F8FC);
  static const Color onBackground = Color(0xFF172033);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color onSurface = Color(0xFF172033);
  static const Color surfaceContainerLow = Color(0xFFF7F8FC);
  static const Color surfaceContainer = Color(0xFFEBF1FF);
  static const Color surfaceContainerHigh = Color(0xFFD9E3F7);
  static const Color onSurfaceVariant = Color(0xFF555F6F);
  static const Color textSecondary = Color(0xFF8A94A6);

  // Outline
  static const Color outline = Color(0xFFBDC7DA);
  static const Color outlineVariant = Color(0xFFD9E3F7);

  // Semantik
  static const Color success = Color(0xFF16A36A);
  static const Color onSuccess = Color(0xFF282828);
  static const Color successContainer = Color(0xFFC0FFD7);
  static const Color onSuccessContainer = Color(0xFF005232);

  static const Color warning = Color(0xFFF4A62A);
  static const Color onWarning = Color(0xFF2A1800);
  static const Color warningContainer = Color(0xFFFFEEDD);
  static const Color onWarningContainer = Color(0xFF643F00);

  static const Color danger = Color(0xFFE5484D);
  static const Color onDanger = Color(0xFF181818);
  static const Color dangerContainer = Color(0xFFFFEDEB);
  static const Color onDangerContainer = Color(0xFF92011A);

  // Varian transparansi yang dipakai berulang di HTML.
  /// `border-outline-variant/50` — garis tepi kartu.
  static final Color cardBorder = outlineVariant.withValues(alpha: 0.5);

  /// `divide-outline-variant/60` — pemisah daftar.
  static final Color divider = outlineVariant.withValues(alpha: 0.6);

  /// `border-outline-variant/70` — garis atas bottom navigation.
  static final Color navBorder = outlineVariant.withValues(alpha: 0.7);

  /// `ring-primary/20` — cincin fokus input.
  static final Color focusRing = primary.withValues(alpha: 0.2);

  /// `bg-on-background/50` — latar dialog.
  static final Color scrim = onBackground.withValues(alpha: 0.5);
}

/// Nada warna semantik untuk badge, ikon, dan pesan status.
enum AppTone {
  primary(AppColors.primaryContainer, AppColors.onPrimaryContainer, AppColors.primary),
  success(AppColors.successContainer, AppColors.onSuccessContainer, AppColors.success),
  warning(AppColors.warningContainer, AppColors.onWarningContainer, AppColors.warning),
  danger(AppColors.dangerContainer, AppColors.onDangerContainer, AppColors.danger);

  const AppTone(this.container, this.onContainer, this.solid);

  /// Warna latar lembut, mis. `bg-success-container`.
  final Color container;

  /// Warna teks/ikon di atas [container], mis. `text-on-success-container`.
  final Color onContainer;

  /// Warna pekat, mis. titik status `bg-success`.
  final Color solid;
}
