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
    : this.withController(
        MobileScannerController(
          autoStart: false,
          formats: supportedFormats,
          detectionSpeed: DetectionSpeed.noDuplicates,
        ),
      );

  /// Untuk test: memakai [controller] yang disiapkan pemanggil.
  @visibleForTesting
  MobileScannerCamera.withController(this.controller) {
    controller.addListener(_syncFromController);
    _barcodeSubscription = controller.barcodes.listen(
      _onCapture,
      onError: _onCaptureError,
    );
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
  static ScanCameraStatus statusForError(MobileScannerErrorCode code) =>
      switch (code) {
        MobileScannerErrorCode.permissionDenied =>
          ScanCameraStatus.permissionDenied,
        MobileScannerErrorCode.unsupported => ScanCameraStatus.unsupported,
        _ => ScanCameraStatus.failed,
      };

  final MobileScannerController controller;
  final StreamController<String> _codes = StreamController<String>.broadcast();
  late final StreamSubscription<BarcodeCapture> _barcodeSubscription;

  ScanCameraStatus _status = ScanCameraStatus.idle;
  ScanTorch _torch = ScanTorch.unavailable;
  bool _disposed = false;

  /// Keadaan yang diminta pemanggil: `true` setelah [start], `false` setelah [stop].
  bool _wantRunning = false;

  /// Nomor permintaan start/stop terbaru. Percobaan yang gagal diulang hanya
  /// bila ada permintaan baru selama percobaan itu berjalan, sehingga
  /// permintaan tersebut tidak hilang dan kegagalan tidak diulang tanpa batas.
  int _request = 0;

  /// Penyesuaian yang sedang berjalan. Operasi start/stop plugin dijalankan
  /// berurutan di sini sehingga tidak saling menimpa.
  Future<void>? _reconciling;

  @override
  ScanCameraStatus get status => _status;

  @override
  ScanTorch get torch => _torch;

  @override
  Stream<String> get codes => _codes.stream;

  @override
  Future<void> start() {
    _wantRunning = true;
    _request++;
    return _reconcile();
  }

  /// Menghentikan kamera. Bila dipanggil saat kamera masih dibuka, kamera
  /// dihentikan begitu proses buka selesai (`controller.stop()` sendiri tidak
  /// berefek sebelum kamera berjalan).
  @override
  Future<void> stop() {
    _wantRunning = false;
    _request++;
    return _reconcile();
  }

  Future<void> _reconcile() {
    if (_disposed) return Future<void>.value();
    return _reconciling ??= _runReconcile();
  }

  /// Menyamakan kamera dengan [_wantRunning] sampai sesuai, dispose, atau gagal.
  Future<void> _runReconcile() async {
    // Memberi kesempatan `_reconciling` terisi sebelum penyesuaian dapat selesai.
    await null;
    try {
      while (!_disposed && _wantRunning != controller.value.isRunning) {
        final request = _request;
        final succeeded = _wantRunning
            ? await _attemptStart()
            : await _attemptStop();
        // Gagal (mis. izin ditolak, stop ditolak platform): berhenti sampai ada
        // permintaan baru, kecuali permintaan itu masuk selama percobaan ini.
        if (!succeeded && request == _request) break;
      }
    } finally {
      // Dilepas sebelum notifikasi status akhir: start/stop yang dipanggil
      // listener secara sinkron di sana memulai penyesuaian baru, bukan
      // menumpang penyesuaian yang sudah selesai (permintaannya akan hilang).
      _reconciling = null;
    }
    if (_disposed) return;
    if (_wantRunning && controller.value.isRunning) {
      _update(
        status: ScanCameraStatus.running,
        torch: _torchFrom(controller.value.torchState),
      );
    } else if (!_wantRunning && !_status.isError) {
      // Status error dipertahankan agar pesannya tetap tampil.
      _update(status: ScanCameraStatus.idle, torch: ScanTorch.unavailable);
    }
  }

  /// `true` bila kamera berhasil berjalan.
  Future<bool> _attemptStart() async {
    _update(status: ScanCameraStatus.starting, torch: ScanTorch.unavailable);
    try {
      await controller.start();
    } on MobileScannerException catch (e) {
      // Hanya kesalahan pemakaian yang dilempar (mis. belum terpasang).
      _update(status: statusForError(e.errorCode));
      return false;
    } catch (_) {
      _update(status: ScanCameraStatus.failed);
      return false;
    }
    if (_disposed) return false;
    final value = controller.value;
    final error = value.error;
    if (error != null) {
      // Error platform (mis. izin ditolak) disimpan plugin di `value.error`.
      _update(status: statusForError(error.errorCode));
      return false;
    }
    if (!value.isRunning) {
      // Pengaman: jangan tertahan di status memuat tanpa tombol "Coba Lagi".
      _update(status: ScanCameraStatus.failed);
      return false;
    }
    return true;
  }

  /// `true` bila berhasil. Kegagalan tidak ditampilkan sebagai error: stop
  /// dipanggil saat pengguna tidak menunggu kamera (mis. hasil pindai tampil),
  /// dan pesan "Coba Lagi" di sana justru akan membuka kamera kembali.
  Future<bool> _attemptStop() async {
    try {
      await controller.stop();
      return true;
    } catch (_) {
      return false;
    }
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

  /// Meneruskan perubahan lampu kilat selama kamera berjalan. Status kamera
  /// diatur oleh [_runReconcile], sehingga "berjalan" tidak sempat tampil
  /// sesaat untuk kamera yang langsung dihentikan.
  void _syncFromController() {
    if (_disposed || _status != ScanCameraStatus.running) return;
    _update(torch: _torchFrom(controller.value.torchState));
  }

  static ScanTorch _torchFrom(TorchState state) => switch (state) {
    TorchState.on => ScanTorch.on,
    TorchState.off || TorchState.auto => ScanTorch.off,
    TorchState.unavailable => ScanTorch.unavailable,
  };

  void _onCapture(BarcodeCapture capture) {
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null && raw.trim().isNotEmpty) {
        _codes.add(raw);
        return;
      }
    }
  }

  /// Error analisis satu frame (mis. [MobileScannerBarcodeException]) diabaikan:
  /// frame berikutnya tetap dianalisis dan status kamera tidak berubah. Tanpa
  /// penangan ini, error tersebut menjadi uncaught asynchronous error.
  void _onCaptureError(Object error) {}

  void _update({ScanCameraStatus? status, ScanTorch? torch}) {
    // Operasi yang selesai setelah dispose tidak boleh memberi notifikasi.
    if (_disposed) return;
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
    // Kegagalannya tidak bisa ditangani lagi setelah halaman ditutup, jadi
    // jangan sampai menjadi uncaught asynchronous error.
    unawaited(controller.dispose().catchError((Object _) {}));
    super.dispose();
  }
}
