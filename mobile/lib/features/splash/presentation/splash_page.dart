import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_info.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/inventera_logo.dart';

/// Splash Screen INVENTERA — diterjemahkan dari
/// `design-reference/splash_screen_inventera/code.html`.
///
/// Gradien biru (`from-on-primary-container via-primary to-primary`), dua cincin
/// dekoratif, badge versi, kotak logo yang melayang, nama aplikasi, tagline, dan
/// progress bar "Memuat data inventaris...".
///
/// Progress bar berjalan selama [duration]; setelah penuh, [onFinished] dipanggil.
/// Navigasi ke halaman berikutnya diserahkan ke pemanggil.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key, this.duration = const Duration(milliseconds: 2400), this.onFinished});

  final Duration duration;
  final VoidCallback? onFinished;

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with TickerProviderStateMixin {
  /// `floatCube` & `pulseRing`: siklus 3.2s ease-in-out (0% → 50% → 100%).
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  late final AnimationController _progress = AnimationController(vsync: this, duration: widget.duration)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed && !_finished && mounted) {
        _finished = true; // cegah navigasi ganda
        widget.onFinished?.call();
      }
    })
    ..forward();

  bool _finished = false;

  late final Animation<double> _loopCurve = CurvedAnimation(parent: _loop, curve: Curves.easeInOut);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hormati pengaturan "hapus animasi" di Android.
    if (MediaQuery.disableAnimationsOf(context)) {
      _loop.stop();
    } else if (!_loop.isAnimating) {
      _loop.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Latar gelap → ikon status bar terang.
      value: AppTheme.systemOverlay.copyWith(
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: AppColors.primary,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppColors.primary,
        body: LayoutBuilder(
          builder: (context, constraints) => DecoratedBox(
            decoration: BoxDecoration(gradient: _cssToBottomRight(constraints.biggest)),
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.hardEdge,
              children: [
                // `-top-20 -right-20 w-72 h-72 border-on-primary/15 animate-ring`
                Positioned(
                  top: -80,
                  right: -80,
                  child: AnimatedBuilder(
                    animation: _loopCurve,
                    builder: (context, child) => Opacity(
                      opacity: 0.25 + 0.2 * _loopCurve.value,
                      child: Transform.scale(scale: 1 + 0.08 * _loopCurve.value, child: child),
                    ),
                    child: const _Ring(size: 288, alpha: 0.15),
                  ),
                ),
                // `-bottom-24 -left-24 w-80 h-80 border-on-primary/10`
                const Positioned(bottom: -96, left: -96, child: _Ring(size: 320, alpha: 0.10)),
                SafeArea(
                  child: _Content(loop: _loopCurve, progress: _progress),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Meniru `bg-gradient-to-br` CSS: garis 50% melewati sudut kanan-atas dan
  /// kiri-bawah, sehingga arahnya bergantung pada rasio layar.
  static LinearGradient _cssToBottomRight(Size size) {
    final w2 = size.width * size.width;
    final h2 = size.height * size.height;
    final d2 = math.max(w2 + h2, 1.0);
    final begin = Alignment(-2 * h2 / d2, -2 * w2 / d2);
    return LinearGradient(
      begin: begin,
      end: -begin,
      colors: const [AppColors.onPrimaryContainer, AppColors.primary, AppColors.primary],
      stops: const [0, 0.5, 1],
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.loop, required this.progress});

  final Animation<double> loop;
  final Animation<double> progress;

  static const double _taglineMaxWidth = 260;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // `max-w-[260px]` diwujudkan sebagai padding horizontal (bukan
        // ConstrainedBox) agar IntrinsicHeight menghitung jumlah baris tagline
        // pada lebar yang benar.
        final innerWidth = constraints.maxWidth - AppSpacing.xl * 2;
        final taglineInset = ((innerWidth - _taglineMaxWidth) / 2).clamp(0.0, double.infinity);
        return SingleChildScrollView(
          // Tidak bisa digeser kecuali layar terlalu pendek (mis. lanskap).
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Padding(
                // `px-gutter-xl py-12`
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: 48),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Align(alignment: Alignment.centerRight, child: _VersionBadge()),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                      child: _Brand(loop: loop, taglineInset: taglineInset),
                    ),
                    _LoadingFooter(progress: progress),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// `px-12 py-4 rounded-full bg-surface text-on-primary-container label-sm tracking-wide`
class _VersionBadge extends StatelessWidget {
  const _VersionBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      decoration: const BoxDecoration(color: AppColors.surface, borderRadius: AppRadius.fullAll),
      child: Text(
        AppInfo.shortVersion,
        style: AppTypography.labelSm.copyWith(
          color: AppColors.onPrimaryContainer,
          letterSpacing: 11 * 0.025, // tracking-wide
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.loop, required this.taglineInset});

  final Animation<double> loop;
  final double taglineInset;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.lg,
      children: [
        // `animate-cube`: translateY 0 → -6px → 0.
        AnimatedBuilder(
          animation: loop,
          builder: (context, child) => Transform.translate(offset: Offset(0, -6 * loop.value), child: child),
          child: Container(
            width: 96,
            height: 96,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.onPrimary.withValues(alpha: 0.15),
              borderRadius: AppRadius.xlAll,
              border: Border.all(color: AppColors.onPrimary.withValues(alpha: 0.25)),
              boxShadow: AppShadows.lg,
            ),
            child: const InventeraLogo(size: 52, variant: InventeraLogoVariant.detailed),
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.xs,
          children: [
            Semantics(
              header: true,
              child: Text(
                AppInfo.name,
                textAlign: TextAlign.center,
                style: AppTypography.displayLgMobile.copyWith(
                  color: AppColors.onPrimary,
                  letterSpacing: 28 * -0.025, // tracking-tight
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: taglineInset),
              child: Text(
                AppInfo.tagline,
                textAlign: TextAlign.center,
                style: AppTypography.bodyMd.copyWith(color: AppColors.onPrimary),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _LoadingFooter extends StatelessWidget {
  const _LoadingFooter({required this.progress});

  final Animation<double> progress;

  static const String _label = 'Memuat data inventaris...';

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.md,
      children: [
        // Track `w-40 h-1.5 rounded-full bg-on-primary/20`; isi putih digeser
        // (transform) dari kiri, bukan diubah lebarnya.
        Semantics(
          label: _label,
          child: ExcludeSemantics(
            child: SizedBox(
              width: 160,
              height: 6,
              child: ClipRRect(
                borderRadius: AppRadius.fullAll,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: AppColors.onPrimary.withValues(alpha: 0.2)),
                  child: AnimatedBuilder(
                    animation: progress,
                    builder: (context, child) => FractionalTranslation(
                      translation: Offset(Curves.easeInOut.transform(progress.value) - 1, 0),
                      child: child,
                    ),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(color: AppColors.onPrimary, borderRadius: AppRadius.fullAll),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        ExcludeSemantics(
          child: Text(_label, style: AppTypography.labelSm.copyWith(color: AppColors.onPrimary)),
        ),
      ],
    );
  }
}

/// Lingkaran garis tepi 1px putih transparan.
class _Ring extends StatelessWidget {
  const _Ring({required this.size, required this.alpha});

  final double size;
  final double alpha;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.onPrimary.withValues(alpha: alpha)),
        ),
      ),
    );
  }
}
