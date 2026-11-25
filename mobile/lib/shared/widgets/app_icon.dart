import 'package:flutter/widgets.dart';

/// Ukuran ikon Material Symbols sesuai kelas teks yang dipakai pada `<span>`
/// ikon di HTML (mis. `text-title-md` → 16px).
abstract final class AppIconSize {
  /// `text-label-md`
  static const double labelMd = 12;

  /// `text-title-sm`
  static const double titleSm = 14;

  /// `text-title-md` — ukuran paling umum (tombol, input, kotak ikon).
  static const double titleMd = 16;

  /// `text-title-lg` — tombol ikon bulat di header.
  static const double titleLg = 18;

  /// `text-headline-md` — bottom navigation, kotak ikon besar.
  static const double headlineMd = 20;

  /// `text-headline-lg` / ukuran bawaan Material Symbols (chevron).
  static const double headlineLg = 24;

  /// `text-display-lg` — ikon pemindai.
  static const double displayLg = 36;
}

/// Ikon Material Symbols Outlined dengan sumbu variabel seperti di browser:
/// wght 400, FILL 0/1, dan optical size mengikuti ukuran (20–48).
class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.size = AppIconSize.headlineLg, this.color, this.filled = false});

  final IconData icon;
  final double size;
  final Color? color;

  /// `font-variation-settings: 'FILL' 1` — dipakai pada tab aktif.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Icon(
      icon,
      size: size,
      color: color,
      fill: filled ? 1 : 0,
      weight: 400,
      grade: 0,
      opticalSize: size.clamp(20, 48).toDouble(),
    );
  }
}
