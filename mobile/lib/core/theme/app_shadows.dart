import 'package:flutter/painting.dart';

/// Bayangan dari kelas Tailwind yang dipakai HTML referensi.
abstract final class AppShadows {
  static const Color _black5 = Color(0x0D000000);
  static const Color _black10 = Color(0x1A000000);

  /// `shadow-sm` — kartu, tombol, input. Bayangan yang paling sering dipakai.
  static const List<BoxShadow> sm = [BoxShadow(color: _black5, offset: Offset(0, 1), blurRadius: 2)];

  /// `shadow-md` — tombol Pindai di bottom navigation.
  static const List<BoxShadow> md = [
    BoxShadow(color: _black10, offset: Offset(0, 4), blurRadius: 6, spreadRadius: -1),
    BoxShadow(color: _black10, offset: Offset(0, 2), blurRadius: 4, spreadRadius: -2),
  ];

  /// `shadow-lg` — FAB, dialog, bottom sheet, kotak logo splash.
  static const List<BoxShadow> lg = [
    BoxShadow(color: _black10, offset: Offset(0, 10), blurRadius: 15, spreadRadius: -3),
    BoxShadow(color: _black10, offset: Offset(0, 4), blurRadius: 6, spreadRadius: -4),
  ];

  /// Bayangan ambient dari dokumen design system
  /// (`0 4px 16px rgba(23, 32, 51, 0.04)`). HTML memakai [sm]; ini disediakan
  /// bila suatu saat dibutuhkan.
  static const List<BoxShadow> ambient = [BoxShadow(color: Color(0x0A172033), offset: Offset(0, 4), blurRadius: 16)];
}
