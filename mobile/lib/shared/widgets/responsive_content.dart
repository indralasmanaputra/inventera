import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Tata letak responsif: konten di tengah dengan lebar maksimal.
///
/// Di HP (< lebar maks.) tidak ada perubahan. Di tablet/desktop konten tidak
/// melar selebar layar, sehingga kartu dan form tetap proporsional.
class ResponsiveContent extends StatelessWidget {
  const ResponsiveContent({super.key, required this.child, this.maxWidth = pageMaxWidth});

  final Widget child;
  final double maxWidth;

  /// Halaman daftar & Beranda.
  static const double pageMaxWidth = 960;

  /// Detail barang, form, dan bottom sheet.
  static const double formMaxWidth = 640;

  /// Lebar konten minimum untuk tata letak multi-kolom (grid 2 kolom, KPI 4 kolom).
  static const double wideMinWidth = 720;

  /// Jarak kiri/kanan agar konten selebar [maxWidth] berada di tengah layar
  /// selebar [width] — dipakai sebagai padding ListView agar seluruh layar
  /// tetap bisa digulir.
  static double sideInset(double width, [double maxWidth = pageMaxWidth]) => math.max(0, (width - maxWidth) / 2);

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      // Tinggi mengikuti isi — tanpa ini Align memenuhi seluruh tinggi yang
      // tersedia (mis. bar aksi di `bottomNavigationBar` menutupi layar).
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
