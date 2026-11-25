import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'scan_camera.dart';

/// [ScanCamera] berbasis `mobile_scanner` (ML Kit bundled di Android).
///
/// - `autoStart: false`: kamera dimulai oleh halaman setelah pratinjau terpasang.
/// - Format dibatasi ke [supportedFormats].
/// - Error platform (mis. izin ditolak) disimpan plugin di `controller.value.error`
///   dan dipetakan ke [ScanCameraStatus] oleh [statusForError].
class MobileScannerCamera extends ScanCamera {
  MobileScannerCamera()
    : controller = MobileScannerController(
        autoStart: false,
        formats: supportedFormats,
        detectionSpeed: DetectionSpeed.noDuplicates,
      ) {
    controller.addListener(_syncFromController);
    _barcodeSubscription = controller.barcodes.listen(_onCapture);
  }

  /// EAN-13, EAN-8, UPC-A, UPC-E, Code 128, Code 39.
  static const List<BarcodeFormat> supportedFormats = [
    BarcodeFormat.ean13,
    BarcodeFormat.ean8,
    BarcodeFormat.upcA,
    BarcodeFormat.upcE,
    BarcodeFormat.code128,
    BarcodeFormat.code39,
  ];

  /// Memetakan kode error plugin ke status yang ditampilkan UI.
  static ScanCameraStatus statusForError(MobileScannerErrorCode code) => switch (code) {
    MobileScannerErrorCode.permissionDenied => ScanCameraStatus.permissionDenied,
    MobileScannerErrorCode.unsupported => ScanCameraStatus.unsupported,
    _ => ScanCameraStatus.failed,
  };

  final MobileScannerController controller;
  final StreamController<String> _codes = StreamController<String>.broadcast();
  late final StreamSubscription<BarcodeCapture> _barcodeSubscription;

  ScanCameraStatus _status = ScanCameraStatus.idle;
  ScanTorch _torch = ScanTorch.unavailable;
  bool _disposed = false;

  @override
  ScanCameraStatus get status => _status;

  @override
  ScanTorch get torch => _torch;

  @override
  Stream<String> get codes => _codes.stream;

  @override
  Future<void> start() async {
    if (_disposed || _status == ScanCameraStatus.starting || _status == ScanCameraStatus.running) return;
    _update(status: ScanCameraStatus.starting);
    try {
      await controller.start();
    } on MobileScannerException catch (e) {
      // Hanya kesalahan pemakaian yang dilempar (mis. belum terpasang).
      _update(status: statusForError(e.errorCode));
      return;
    } catch (_) {
      _update(status: ScanCameraStatus.failed);
      return;
    }
    _syncFromController();
  }

  @override
  Future<void> stop() async {
    if (_disposed) return;
    try {
      await controller.stop();
    } catch (_) {
      // Menghentikan kamera yang gagal dibuka tidak perlu dilaporkan.
    }
    if (!_status.isError) _update(status: ScanCameraStatus.idle, torch: ScanTorch.unavailable);
  }

  @override
  Future<void> toggleTorch() async {
    if (_disposed || _torch == ScanTorch.unavailable) return;
    try {
      await controller.toggleTorch();
    } catch (_) {
      // Lampu kilat gagal diubah: keadaan tetap mengikuti controller.
    }
  }

  @override
  Widget buildPreview(BuildContext context) => MobileScanner(
    controller: controller,
    // Status memuat & error digambar oleh halaman, di atas pratinjau.
    placeholderBuilder: (_) => const SizedBox.expand(),
    errorBuilder: (_, _) => const SizedBox.expand(),
  );

  void _syncFromController() {
    if (_disposed) return;
    final value = controller.value;
    final error = value.error;
    final ScanCameraStatus status;
    if (error != null) {
      status = statusForError(error.errorCode);
    } else if (value.isRunning) {
      status = ScanCameraStatus.running;
    } else if (value.isStarting) {
      status = ScanCameraStatus.starting;
    } else {
      status = _status == ScanCameraStatus.starting ? ScanCameraStatus.starting : ScanCameraStatus.idle;
    }
    final torch = switch (value.torchState) {
      TorchState.on => ScanTorch.on,
      TorchState.off || TorchState.auto => ScanTorch.off,
      TorchState.unavailable => ScanTorch.unavailable,
    };
    _update(status: status, torch: status == ScanCameraStatus.running ? torch : ScanTorch.unavailable);
  }

  void _onCapture(BarcodeCapture capture) {
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null && raw.trim().isNotEmpty) {
        _codes.add(raw);
        return;
      }
    }
  }

  void _update({ScanCameraStatus? status, ScanTorch? torch}) {
    final nextStatus = status ?? _status;
    final nextTorch = torch ?? _torch;
    if (nextStatus == _status && nextTorch == _torch) return;
    _status = nextStatus;
    _torch = nextTorch;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    controller.removeListener(_syncFromController);
    unawaited(_barcodeSubscription.cancel());
    unawaited(_codes.close());
    // Menghentikan & melepas kamera (plugin menangani start yang masih berjalan).
    unawaited(controller.dispose());
    super.dispose();
  }
}
