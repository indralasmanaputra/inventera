import 'package:flutter/widgets.dart';

import '../../core/theme/theme.dart';

/// Animasi `animate-pulse` Tailwind: opacity 1 → 0.5 → 1 selama 2 detik,
/// kurva cubic-bezier(0.4, 0, 0.6, 1).
class Pulse extends StatefulWidget {
  const Pulse({super.key, required this.child});

  final Widget child;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(seconds: 1))
    ..repeat(reverse: true);

  late final Animation<double> _opacity = Tween<double>(
    begin: 1,
    end: 0.5,
  ).animate(CurvedAnimation(parent: _controller, curve: const Cubic(0.4, 0, 0.6, 1)));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: _opacity, child: widget.child);
}

/// Balok placeholder (`rounded` 4px, bg-surface-container).
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.color = AppColors.surfaceContainer,
    this.borderRadius = const BorderRadius.all(Radius.circular(4)),
  });

  final double? width;
  final double height;
  final Color color;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: color, borderRadius: borderRadius),
    );
  }
}

/// Kartu skeleton daftar barang: kotak foto 64px + dua baris teks.
class SkeletonListCard extends StatelessWidget {
  const SkeletonListCard({super.key, this.titleWidthFactor = 0.75, this.subtitleWidthFactor = 0.5});

  /// `w-3/4` / `w-2/3` di HTML.
  final double titleWidthFactor;

  /// `w-1/2` / `w-1/3` di HTML.
  final double subtitleWidthFactor;

  @override
  Widget build(BuildContext context) {
    return Pulse(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Row(
          spacing: AppSpacing.md,
          children: [
            const SkeletonBox(width: 64, height: 64, borderRadius: AppRadius.mdAll),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.sm,
                children: [
                  FractionallySizedBox(widthFactor: titleWidthFactor, child: const SkeletonBox(height: 16)),
                  FractionallySizedBox(
                    widthFactor: subtitleWidthFactor,
                    child: const SkeletonBox(height: 12, color: AppColors.surfaceContainerLow),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
