import 'package:flutter/widgets.dart';

import '../../core/theme/theme.dart';

/// Varian simbol kubus isometrik INVENTERA.
enum InventeraLogoVariant {
  /// Versi lengkap di Splash: badan kubus transparan 16%, garis biru, dan
  /// detail label kecil. Garis 2.5.
  detailed,

  /// Versi ringkas di header Masuk dan kartu versi Pengaturan. Garis 3.
  simple,
}

/// Simbol kubus INVENTERA, digambar ulang dari SVG referensi (viewBox 48×48).
class InventeraLogo extends StatelessWidget {
  const InventeraLogo({super.key, this.size = 22, this.variant = InventeraLogoVariant.simple});

  final double size;
  final InventeraLogoVariant variant;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Logo INVENTERA',
      image: true,
      child: CustomPaint(size: Size.square(size), painter: _CubePainter(variant)),
    );
  }
}

/// Logo di dalam kotak biru membulat (`w-9 h-9 rounded-md bg-primary`).
///
/// Masuk: kotak 36 + logo 22 + shadow-sm. Pengaturan: kotak 36 + logo 20.
class InventeraLogoBadge extends StatelessWidget {
  const InventeraLogoBadge({super.key, this.boxSize = 36, this.logoSize = 22, this.showShadow = true});

  final double boxSize;
  final double logoSize;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: boxSize,
      height: boxSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: AppRadius.mdAll,
        boxShadow: showShadow ? AppShadows.sm : null,
      ),
      child: InventeraLogo(size: logoSize),
    );
  }
}

class _CubePainter extends CustomPainter {
  const _CubePainter(this.variant);

  final InventeraLogoVariant variant;

  static const Color _white = Color(0xFFFFFFFF);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48, size.height / 48);

    final detailed = variant == InventeraLogoVariant.detailed;
    final strokeWidth = detailed ? 2.5 : 3.0;

    // M24 4 L42 14 V34 L24 44 L6 34 V14 Z — badan heksagon.
    final hexagon = Path()
      ..moveTo(24, 4)
      ..lineTo(42, 14)
      ..lineTo(42, 34)
      ..lineTo(24, 44)
      ..lineTo(6, 34)
      ..lineTo(6, 14)
      ..close();
    if (detailed) {
      canvas.drawPath(hexagon, Paint()..color = _white.withValues(alpha: 0.16));
    }
    canvas.drawPath(
      hexagon,
      Paint()
        ..color = _white
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeJoin = StrokeJoin.round,
    );

    // M24 4 L42 14 L24 24 L6 14 Z — sisi atas.
    final top = Path()
      ..moveTo(24, 4)
      ..lineTo(42, 14)
      ..lineTo(24, 24)
      ..lineTo(6, 14)
      ..close();
    canvas.drawPath(top, Paint()..color = _white.withValues(alpha: detailed ? 0.95 : 0.9));

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // M24 24 V44 — rusuk tengah.
    canvas.drawLine(
      const Offset(24, 24),
      const Offset(24, 44),
      line
        ..color = _white
        ..strokeWidth = strokeWidth,
    );

    if (detailed) {
      // M14 19 L32 9 — garis biru pada sisi atas.
      canvas.drawLine(
        const Offset(14, 19),
        const Offset(32, 9),
        line
          ..color = AppColors.primary
          ..strokeWidth = 2.2,
      );
      // M31 28 L36 25.2 V31.5 L31 34.3 Z — label kecil di sisi kanan.
      final label = Path()
        ..moveTo(31, 28)
        ..lineTo(36, 25.2)
        ..lineTo(36, 31.5)
        ..lineTo(31, 34.3)
        ..close();
      canvas.drawPath(label, Paint()..color = _white);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_CubePainter oldDelegate) => oldDelegate.variant != variant;
}
