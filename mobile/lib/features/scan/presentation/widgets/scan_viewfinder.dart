import 'package:flutter/material.dart';

import '../../../../core/theme/theme.dart';

/// Kotak bidik pemindai (`w-64 h-52 rounded-lg border-surface/25`) dengan empat
/// sudut biru tebal (`w-8 h-8 border-4 border-primary`) dan garis laser
/// (`h-0.5 bg-primary shadow-md`, naik-turun 2,4 dtk ease-in-out).
///
/// Laser hanya bergerak saat [scanning] dan berhenti bila pengguna memilih
/// "kurangi animasi". [showProgress] menampilkan indikator saat kamera dibuka.
class ScanViewfinder extends StatefulWidget {
  const ScanViewfinder({super.key, required this.scanning, this.showProgress = false});

  final bool scanning;
  final bool showProgress;

  static const Size size = Size(256, 208);

  /// Jarak laser dari tepi kotak (`top-3 left-3 right-3`).
  static const double laserInset = 12;

  @override
  State<ScanViewfinder> createState() => _ScanViewfinderState();
}

class _ScanViewfinderState extends State<ScanViewfinder> with SingleTickerProviderStateMixin {
  // Satu arah 1,2 dtk; bolak-balik = siklus 2,4 dtk seperti `scanLaser`.
  late final AnimationController _laser = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  late final Animation<double> _curve = CurvedAnimation(parent: _laser, curve: Curves.easeInOut);

  bool get _animate => widget.scanning && !MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLaser();
  }

  @override
  void didUpdateWidget(ScanViewfinder oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncLaser();
  }

  void _syncLaser() {
    if (_animate) {
      if (!_laser.isAnimating) _laser.repeat(reverse: true);
    } else {
      _laser
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _laser.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const inset = ScanViewfinder.laserInset;
    const travel = 208 - inset * 2 - 2;
    return Semantics(
      label: 'Kotak bidik pemindai',
      child: SizedBox.fromSize(
        size: ScanViewfinder.size,
        child: CustomPaint(
          foregroundPainter: _CornersPainter(),
          child: DecoratedBox(
            decoration: BoxDecoration(
              // Tipis agar barcode di pratinjau kamera tetap terlihat jelas.
              color: AppColors.onBackground.withValues(alpha: 0.15),
              borderRadius: AppRadius.lgAll,
              border: Border.all(color: AppColors.surface.withValues(alpha: 0.25)),
            ),
            child: Stack(
              children: [
                if (widget.scanning)
                  AnimatedBuilder(
                    animation: _curve,
                    builder: (context, child) =>
                        Positioned(top: inset + travel * _curve.value, left: inset, right: inset, child: child!),
                    child: const DecoratedBox(
                      key: Key('scan-laser'),
                      decoration: BoxDecoration(color: AppColors.primary, boxShadow: AppShadows.md),
                      child: SizedBox(height: 2),
                    ),
                  ),
                if (widget.showProgress)
                  const Center(
                    child: SizedBox.square(
                      dimension: 28,
                      child: CircularProgressIndicator(color: AppColors.surface, strokeWidth: 3),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Empat sudut berbentuk L (32px, garis 4px, sudut membulat `rounded-md`).
class _CornersPainter extends CustomPainter {
  static const double _length = 32;
  static const double _stroke = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    const h = _stroke / 2;
    const r = AppRadius.md;
    final w = size.width - h;
    final b = size.height - h;
    const radius = Radius.circular(r);

    canvas
      ..drawPath(
        Path()
          ..moveTo(h, h + _length)
          ..lineTo(h, h + r)
          ..arcToPoint(const Offset(h + r, h), radius: radius)
          ..lineTo(h + _length, h),
        paint,
      )
      ..drawPath(
        Path()
          ..moveTo(w - _length, h)
          ..lineTo(w - r, h)
          ..arcToPoint(Offset(w, h + r), radius: radius)
          ..lineTo(w, h + _length),
        paint,
      )
      ..drawPath(
        Path()
          ..moveTo(h, b - _length)
          ..lineTo(h, b - r)
          ..arcToPoint(Offset(h + r, b), radius: radius, clockwise: false)
          ..lineTo(h + _length, b),
        paint,
      )
      ..drawPath(
        Path()
          ..moveTo(w - _length, b)
          ..lineTo(w - r, b)
          ..arcToPoint(Offset(w, b - r), radius: radius, clockwise: false)
          ..lineTo(w, b - _length),
        paint,
      );
  }

  @override
  bool shouldRepaint(_CornersPainter oldDelegate) => false;
}
