import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_radius.dart';
import 'app_typography.dart';

/// Merakit token INVENTERA menjadi [ThemeData] Material 3.
///
/// Komponen di `shared/widgets` membaca token langsung dari `App*`; tema ini
/// memastikan widget bawaan Flutter (teks, ikon, dialog, kursor, dll.) ikut
/// memakai identitas visual yang sama.
abstract final class AppTheme {
  static const ColorScheme _colorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.primary,
    onPrimary: AppColors.onPrimary,
    primaryContainer: AppColors.primaryContainer,
    onPrimaryContainer: AppColors.onPrimaryContainer,
    secondary: AppColors.primarySecondary,
    onSecondary: AppColors.onPrimary,
    error: AppColors.danger,
    onError: AppColors.onPrimary,
    errorContainer: AppColors.dangerContainer,
    onErrorContainer: AppColors.onDangerContainer,
    surface: AppColors.surface,
    onSurface: AppColors.onSurface,
    onSurfaceVariant: AppColors.onSurfaceVariant,
    surfaceContainerLowest: AppColors.surface,
    surfaceContainerLow: AppColors.surfaceContainerLow,
    surfaceContainer: AppColors.surfaceContainer,
    surfaceContainerHigh: AppColors.surfaceContainerHigh,
    outline: AppColors.outline,
    outlineVariant: AppColors.outlineVariant,
    surfaceTint: Colors.transparent,
    scrim: AppColors.onBackground,
  );

  static final TextTheme _textTheme = TextTheme(
    displayLarge: AppTypography.displayLg,
    displayMedium: AppTypography.displayLgMobile,
    headlineLarge: AppTypography.headlineLg,
    headlineMedium: AppTypography.headlineMd,
    titleLarge: AppTypography.titleLg,
    titleMedium: AppTypography.titleMd,
    titleSmall: AppTypography.titleSm,
    bodyLarge: AppTypography.bodyLg,
    bodyMedium: AppTypography.bodyMd,
    bodySmall: AppTypography.bodySm,
    labelLarge: AppTypography.labelLg,
    labelMedium: AppTypography.labelMd,
    labelSmall: AppTypography.labelSm,
  );

  static final ThemeData light = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: _colorScheme,
    scaffoldBackgroundColor: AppColors.background,
    canvasColor: AppColors.background,
    fontFamily: AppTypography.fontFamily,
    textTheme: _textTheme,
    // Material Symbols Outlined: wght 400, FILL 0 (default CSS referensi).
    iconTheme: const IconThemeData(
      color: AppColors.onSurface,
      size: 24,
      weight: 400,
      fill: 0,
      grade: 0,
      opticalSize: 24,
    ),
    dividerTheme: DividerThemeData(color: AppColors.divider, thickness: 1, space: 1),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: AppColors.primary,
      selectionColor: AppColors.focusRing,
      selectionHandleColor: AppColors.primary,
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.xlTop),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primary),
  );

  /// Ikon status bar gelap di atas latar terang.
  static const SystemUiOverlayStyle systemOverlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: AppColors.surface,
    systemNavigationBarIconBrightness: Brightness.dark,
  );
}
