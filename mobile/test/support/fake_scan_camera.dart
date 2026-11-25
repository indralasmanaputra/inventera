import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:mobile/features/scan/data/scan_camera.dart';

/// Kamera palsu untuk pengujian `ScanPage` (kamera asli butuh perangkat).
///
/// - [startResult]: status setelah [start] selesai (bawaan: berjalan).
/// - [holdStart]: [start] menunggu [completeStart] agar status "memuat" dapat diuji.
/// - [emit]: menyuntikkan kode seolah dibaca kamera.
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

  @override
  ScanCameraStatus get status => _status;

  @override
  ScanTorch get torch => _torch;

  @override
  Stream<String> get codes => _codes.stream;

  @override
  Future<void> start() async {
    startCalls++;
    _set(ScanCameraStatus.starting, ScanTorch.unavailable);
    if (holdStart) {
      _pendingStart = Completer<void>();
      await _pendingStart!.future;
    }
    if (disposed) return;
    _set(startResult, startResult == ScanCameraStatus.running ? torchWhenRunning : ScanTorch.unavailable);
  }

  /// Menyelesaikan [start] yang ditahan oleh [holdStart].
  void completeStart() => _releasePendingStart();

  void _releasePendingStart() {
    final pending = _pendingStart;
    if (pending != null && !pending.isCompleted) pending.complete();
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    if (!_status.isError) _set(ScanCameraStatus.idle, ScanTorch.unavailable);
  }

  @override
  Future<void> toggleTorch() async {
    torchToggles++;
    if (_torch == ScanTorch.unavailable) return;
    _set(_status, _torch == ScanTorch.on ? ScanTorch.off : ScanTorch.on);
  }

  /// Kode seolah dibaca kamera.
  void emit(String code) => _codes.add(code);

  @override
  Widget buildPreview(BuildContext context) =>
      const ColoredBox(key: Key('fake-camera-preview'), color: Color(0xFF000000));

  void _set(ScanCameraStatus status, ScanTorch torch) {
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
