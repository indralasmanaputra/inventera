import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/scan_camera.dart';
import '../domain/scanned_code.dart';
import 'widgets/camera_status_view.dart';
import 'widgets/manual_code_panel.dart';
import 'widgets/scan_viewfinder.dart';
import 'widgets/scanned_code_panel.dart';

/// Pindai Barcode — mengikuti `design-reference/pindai_barcode_inventera/code.html`.
///
/// Pratinjau kamera di belakang, header (Tutup & lampu kilat), kotak bidik
/// dengan laser, petunjuk, lalu panel putih "Input Kode Manual". Kode dari
/// kamera atau input manual ditampilkan di panel "Kode Terbaca" dan kamera
/// dihentikan sampai pengguna memilih "Pindai Lagi".
///
/// Kamera dibuat dari [cameraFactory] saat halaman dibuka dan dibuang saat
/// halaman ditutup.
///
/// Dengan [lookup], kode dicocokkan dengan data inventaris dan barang yang
/// cocok dapat dibuka di Detail.
class ScanPage extends StatefulWidget {
  const ScanPage({super.key, required this.cameraFactory, this.lookup});

  final ScanCameraFactory cameraFactory;
  final InventoryCodeLookup? lookup;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> with WidgetsBindingObserver {
  /// Ruang minimum untuk tata letak tetap (potret); di bawahnya isi digulir.
  static const double _fixedLayoutMinHeight = 520;

  final GlobalKey _panelKey = GlobalKey();

  late final ScanCamera _camera = widget.cameraFactory();
  late final StreamSubscription<String> _codeSubscription;
  ScannedCode? _result;

  /// `true` bila kamera dihentikan (atau start-nya ditunda) oleh halaman ini
  /// karena aplikasi ke latar belakang; kamera dimulai lagi saat `resumed`.
  bool _stoppedForBackground = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _codeSubscription = _camera.codes.listen(_onCameraCode);
    // Pratinjau harus sudah terpasang sebelum kamera dimulai.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Frame paksa (mis. saat peluncuran) bisa terjadi ketika aplikasi di latar
      // belakang: tunda start sampai `resumed`. `null` (belum ada pesan
      // lifecycle) dianggap di latar depan.
      final state = WidgetsBinding.instance.lifecycleState;
      if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) {
        _stoppedForBackground = true;
        return;
      }
      unawaited(_camera.start());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_codeSubscription.cancel());
    _camera.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        // Hanya kamera yang sedang dibuka/berjalan; hasil pindai & status error
        // dibiarkan. `hidden` lalu `paused` hanya menghentikan sekali.
        if (_stoppedForBackground || _result != null) return;
        final status = _camera.status;
        if (status == ScanCameraStatus.running || status == ScanCameraStatus.starting) {
          _stoppedForBackground = true;
          unawaited(_camera.stop());
        }
      case AppLifecycleState.resumed:
        if (!_stoppedForBackground) return;
        _stoppedForBackground = false;
        if (mounted && _result == null) unawaited(_camera.start());
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        // `inactive` juga dipicu dialog izin kamera: jangan hentikan kamera.
        break;
    }
  }

  void _onCameraCode(String raw) {
    final code = ManualCodeValidator.normalize(raw);
    if (!mounted || _result != null || code.isEmpty) return;
    _showResult(ScannedCode(code, ScanSource.camera));
  }

  void _showResult(ScannedCode code) {
    setState(() => _result = code);
    unawaited(_camera.stop());
  }

  void _scanAgain() {
    setState(() => _result = null);
    unawaited(_camera.start());
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.dashboard);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Latar gelap → ikon status bar terang; panel bawah putih → ikon navigasi gelap.
      value: AppTheme.systemOverlay.copyWith(
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.onBackground,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(child: _camera.buildPreview(context)),
            const Positioned.fill(child: IgnorePointer(child: _Scrim())),
            ListenableBuilder(
              listenable: _camera,
              builder: (context, _) => LayoutBuilder(
                builder: (context, constraints) {
                  final header = SafeArea(bottom: false, child: _buildHeader());
                  final panel = _BottomPanel(
                    // Kunci global: saat tata letak berganti (mis. keyboard muncul),
                    // panel dipindahkan beserta state-nya — teks & fokus input tidak hilang.
                    key: _panelKey,
                    child: _result == null
                        ? ManualCodePanel(onSubmitted: (code) => _showResult(ScannedCode(code, ScanSource.manual)))
                        : ScannedCodePanel(
                            code: _result!,
                            onScanAgain: _scanAgain,
                            lookup: widget.lookup,
                            onOpenItem: (item) => context.push(AppRoutes.itemDetail(item.id)),
                          ),
                  );
                  if (constraints.maxHeight >= _fixedLayoutMinHeight) {
                    // Cukup ruang (potret): header & panel selalu utuh; area kamera
                    // mengisi sisa ruang dan diperkecil proporsional bila perlu.
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        header,
                        Expanded(
                          child: Center(
                            child: FittedBox(fit: BoxFit.scaleDown, child: _buildCameraArea()),
                          ),
                        ),
                        panel,
                      ],
                    );
                  }
                  // Ruang pendek (lanskap/keyboard terbuka): seluruh isi dapat digulir.
                  return SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: constraints.maxHeight),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          header,
                          Center(child: _buildCameraArea()),
                          panel,
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// `px-16 pt-24 pb-12`: Tutup — judul `title-lg` — lampu kilat.
  Widget _buildHeader() {
    final torch = _camera.torch;
    final showTorch = _camera.status == ScanCameraStatus.running && torch != ScanTorch.unavailable;
    // Tablet/desktop: selebar panel bawah (maks. 640) agar tombol sejajar dengan isi.
    return ResponsiveContent(
      maxWidth: ResponsiveContent.formMaxWidth,
      child: Padding(
        padding: kAppHeaderPadding,
        child: Row(
          spacing: AppSpacing.sm,
          children: [
            IconCircleButton(
              icon: Symbols.close,
              semanticLabel: 'Tutup Pemindai',
              variant: IconCircleButtonVariant.overlay,
              onPressed: _close,
            ),
            Expanded(
              child: Text(
                'Pindai Barcode',
                style: AppTypography.titleLg.copyWith(color: AppColors.surface),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (showTorch)
              IconCircleButton(
                key: const Key('scan-torch'),
                icon: torch == ScanTorch.on ? Symbols.flashlight_on : Symbols.flashlight_off,
                semanticLabel: torch == ScanTorch.on ? 'Matikan Lampu Kilat' : 'Nyalakan Lampu Kilat',
                variant: IconCircleButtonVariant.overlay,
                active: torch == ScanTorch.on,
                onPressed: () => unawaited(_camera.toggleTorch()),
              )
            else
              const SizedBox(width: 40, height: 40),
          ],
        ),
      ),
    );
  }

  /// Kotak bidik + petunjuk, atau pesan bila kamera bermasalah.
  Widget _buildCameraArea() {
    final status = _camera.status;
    final waiting = _result == null && (status == ScanCameraStatus.starting || status == ScanCameraStatus.idle);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.xl),
      child: status.isError
          ? CameraStatusView(status: status, onRetry: () => unawaited(_camera.start()))
          : Column(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.xl,
              children: [
                ScanViewfinder(scanning: status == ScanCameraStatus.running && _result == null, showProgress: waiting),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 260),
                  child: Text(
                    waiting ? 'Membuka kamera...' : 'Arahkan kamera ke barcode produk agar terbaca otomatis.',
                    key: const Key('scan-hint'),
                    style: AppTypography.bodyMd.copyWith(color: AppColors.surface),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
    );
  }
}

/// Lapisan gelap di atas pratinjau: pekat di atas & bawah, tipis di tengah
/// (padanan `bg-gradient-to-b from-on-background via-…/25 to-on-background`
/// yang dibuat tembus pandang agar kamera tetap terlihat).
class _Scrim extends StatelessWidget {
  const _Scrim();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.onBackground.withValues(alpha: 0.75),
            AppColors.onBackground.withValues(alpha: 0.15),
            AppColors.onBackground.withValues(alpha: 0.75),
          ],
        ),
      ),
    );
  }
}

/// Panel putih bawah (`rounded-t-xl p-24 shadow-lg`) dengan pegangan; maks. 640
/// di tablet/desktop.
class _BottomPanel extends StatelessWidget {
  const _BottomPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: ResponsiveContent.formMaxWidth),
        child: DecoratedBox(
          key: const Key('scan-bottom-panel'),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadius.xlTop,
            boxShadow: AppShadows.lg,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.xl + bottomInset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.md,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: const BoxDecoration(color: AppColors.outlineVariant, borderRadius: AppRadius.fullAll),
                  ),
                ),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
