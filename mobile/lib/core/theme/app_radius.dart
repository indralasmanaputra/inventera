import 'package:flutter/painting.dart';

/// Token sudut membulat dari `rounded` referensi.
abstract final class AppRadius {
  /// 8 — kotak ikon kecil, tombol stepper.
  static const double sm = 8;

  /// 12 — tombol dan input (juga `DEFAULT`).
  static const double md = 12;

  /// 16 — kartu konten.
  static const double lg = 16;

  /// 24 — bottom sheet, kotak logo splash.
  static const double xl = 24;

  /// 9999 — chip, badge, tombol bulat.
  static const double full = 9999;

  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgAll = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius xlAll = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius fullAll = BorderRadius.all(Radius.circular(full));

  /// `rounded-t-xl` — bottom sheet.
  static const BorderRadius xlTop = BorderRadius.vertical(top: Radius.circular(xl));
}
