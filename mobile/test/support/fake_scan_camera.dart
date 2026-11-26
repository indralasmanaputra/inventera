import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:mobile/features/scan/data/scan_camera.dart';

/// Kamera palsu untuk pengujian `ScanPage` (kamera asli butuh perangkat).
///
/// Mengikuti kontrak [ScanCamera]: permintaan [start]/[stop] terbaru yang
/// berlaku, setiap Future selesai (tidak ada yang tertinggal), dan setelah
/// [dispose] tidak ada efek maupun notifikasi.
///
/// - [startResult]: status setelah [start] selesai (bawaan: berjalan).
/// - [holdStart]: [start] menunggu [completeStart] agar status "memuat" dapat diuji.
///   Semua start yang tertahan dilepas bersama oleh [completeStart], [stop], atau
///   [dispose]; start yang sudah digantikan permintaan lebih baru tidak mengubah status.
/// - [emit]: menyuntikkan kode seolah dibaca kamera.
/// - [startCalls]/[stopCalls]/[torchToggles]: jumlah panggilan, termasuk yang
///   diabaikan (mis. setelah [dispose]).
class FakeScanCamera extends ScanCamera {
  FakeScanCamera({
    this.startResult = ScanCameraStatus.running,
    this.torchWhenRunning = ScanTorch.off,
    this.holdStart = false,
  });

  ScanCameraStatus startResult;
  ScanTorch torchWhenRunning;
  bool holdStart;

  int startCalls = 0;
  int stopCalls = 0;
  int torchToggles = 0;
  bool disposed = false;

  ScanCameraStatus _status = ScanCameraStatus.idle;
  ScanTorch _torch = ScanTorch.unavailable;
  final StreamController<String> _codes = StreamController<String>.broadcast();
  Completer<void>? _pendingStart;

  /// Nomor permintaan start/stop terbaru; start yang tertahan hanya menerapkan
  /// hasilnya bila masih menjadi permintaan terbaru.
  int _request = 0;

  @override
  ScanCameraStatus get status => _status;

  @override
  ScanTorch get torch => _torch;

  @override
  Stream<String> get codes => _codes.stream;

  @override
  Future<void> start() async {
    startCalls++;
    if (disposed) return;
    final request = ++_request;
    // Seperti kamera asli: kamera yang sudah berjalan tidak dibuka ulang.
    if (_status == ScanCameraStatus.running && _pendingStart == null) return;
    _set(ScanCameraStatus.starting, ScanTorch.unavailable);
    if (holdStart) {
      // Satu completer untuk semua start yang tertahan, agar semuanya selesai.
      await (_pendingStart ??= Completer<void>()).future;
    } else {
      // Start tertahan sebelumnya (mis. sebelum holdStart dimatikan) digantikan
      // start ini; lepaskan agar Future-nya selesai.
      _releasePendingStart();
    }
    // Digantikan permintaan lebih baru (start/stop) atau kamera dibuang.
    if (disposed || request != _request) return;
    _set(startResult, startResult == ScanCameraStatus.running ? torchWhenRunning : ScanTorch.unavailable);
  }

  /// Menyelesaikan semua [start] yang ditahan oleh [holdStart].
  void completeStart() => _releasePendingStart();

  void _releasePendingStart() {
    final pending = _pendingStart;
    _pendingStart = null;
    if (pending != null && !pending.isCompleted) pending.complete();
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    if (disposed) return;
    _request++;
    // Start yang tertahan selesai tanpa efek: permintaan stop ini lebih baru.
    _releasePendingStart();
    if (!_status.isError) _set(ScanCameraStatus.idle, ScanTorch.unavailable);
  }

  @override
  Future<void> toggleTorch() async {
    torchToggles++;
    if (disposed || _torch == ScanTorch.unavailable) return;
    _set(_status, _torch == ScanTorch.on ? ScanTorch.off : ScanTorch.on);
  }

  /// Kode seolah dibaca kamera. Diabaikan setelah [dispose].
  void emit(String code) {
    if (disposed) return;
    _codes.add(code);
  }

  @override
  Widget buildPreview(BuildContext context) =>
      const ColoredBox(key: Key('fake-camera-preview'), color: Color(0xFF000000));

  /// Seperti `_update` kamera asli: tanpa notifikasi setelah [dispose] atau
  /// bila nilainya tidak berubah.
  void _set(ScanCameraStatus status, ScanTorch torch) {
    if (disposed || (status == _status && torch == _torch)) return;
    _status = status;
    _torch = torch;
    notifyListeners();
  }

  @override
  void dispose() {
    disposed = true;
    _releasePendingStart();
    unawaited(_codes.close());
    super.dispose();
  }
}
