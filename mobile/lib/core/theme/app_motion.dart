import 'package:flutter/animation.dart';

/// Token gerak dari `motion` referensi. Animasi hanya mengubah transform & opacity.
abstract final class AppMotion {
  /// Perubahan status tombol, tab, chip.
  static const Duration stateChange = Duration(milliseconds: 120);
  static const Curve stateChangeCurve = Curves.easeOut;

  /// Kemunculan dialog / bottom sheet.
  static const Duration surfaceEnter = Duration(milliseconds: 220);
  static const Curve surfaceEnterCurve = Cubic(0.2, 0, 0, 1);

  /// Penutupan dialog / bottom sheet.
  static const Duration surfaceExit = Duration(milliseconds: 150);
  static const Curve surfaceExitCurve = Cubic(0.3, 0, 1, 1);
}
