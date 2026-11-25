import 'package:flutter/painting.dart';

import 'app_colors.dart';

/// Skala tipografi INVENTERA (Inter + JetBrains Mono).
///
/// Ukuran, ketebalan, tinggi baris, dan jarak huruf mengikuti token
/// `fontSize` di konfigurasi Tailwind referensi. `height` = lineHeight / fontSize,
/// dengan `leadingDistribution.even` agar spasi baris dibagi rata seperti CSS.
abstract final class AppTypography {
  static const String fontFamily = 'Inter';
  static const String monoFontFamily = 'JetBrains Mono';

  static TextStyle _inter(double size, double lineHeight, FontWeight weight, double letterSpacing) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      height: lineHeight / size,
      fontWeight: weight,
      letterSpacing: letterSpacing,
      leadingDistribution: TextLeadingDistribution.even,
      color: AppColors.onSurface,
    );
  }

  static final TextStyle displayLg = _inter(36, 42, FontWeight.w700, -0.5);
  static final TextStyle displayLgMobile = _inter(28, 34, FontWeight.w700, -0.4);
  static final TextStyle headlineLg = _inter(24, 30, FontWeight.w700, -0.3);
  static final TextStyle headlineMd = _inter(20, 26, FontWeight.w700, -0.2);
  static final TextStyle titleLg = _inter(18, 24, FontWeight.w600, -0.1);
  static final TextStyle titleMd = _inter(16, 22, FontWeight.w600, 0);
  static final TextStyle titleSm = _inter(14, 20, FontWeight.w600, 0);
  static final TextStyle bodyLg = _inter(16, 24, FontWeight.w400, 0);
  static final TextStyle bodyMd = _inter(14, 20, FontWeight.w400, 0);
  static final TextStyle bodySm = _inter(12, 16, FontWeight.w400, 0.1);
  static final TextStyle labelLg = _inter(14, 20, FontWeight.w600, 0.1);
  static final TextStyle labelMd = _inter(12, 16, FontWeight.w600, 0.2);
  static final TextStyle labelSm = _inter(11, 14, FontWeight.w500, 0.2);

  /// Kode SKU dan nomor barcode.
  static const TextStyle monoSm = TextStyle(
    fontFamily: monoFontFamily,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.2,
    leadingDistribution: TextLeadingDistribution.even,
    color: AppColors.onSurface,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

extension AppTextStyleX on TextStyle {
  /// Angka lebar tetap (`tabular-nums`) — wajib untuk stok, harga, dan metrik.
  TextStyle get tabular => copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
