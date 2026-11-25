import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/scan/data/mobile_scanner_camera.dart';
import 'package:mobile/features/scan/data/scan_camera.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

void main() {
  test('controller: tanpa autoStart, 6 format yang disetujui, tanpa deteksi ganda', () {
    final camera = MobileScannerCamera();
    addTearDown(camera.dispose);

    expect(camera.controller.autoStart, isFalse);
    expect(camera.controller.detectionSpeed, DetectionSpeed.noDuplicates);
    expect(camera.controller.formats, [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
    ]);
    expect(camera.controller.formats, isNot(contains(BarcodeFormat.qrCode)));
  });

  test('keadaan awal: idle, lampu kilat tidak tersedia', () {
    final camera = MobileScannerCamera();
    addTearDown(camera.dispose);

    expect(camera.status, ScanCameraStatus.idle);
    expect(camera.torch, ScanTorch.unavailable);
  });

  test('pemetaan error plugin ke status UI', () {
    expect(
      MobileScannerCamera.statusForError(MobileScannerErrorCode.permissionDenied),
      ScanCameraStatus.permissionDenied,
    );
    expect(MobileScannerCamera.statusForError(MobileScannerErrorCode.unsupported), ScanCameraStatus.unsupported);
    for (final code in [
      MobileScannerErrorCode.genericError,
      MobileScannerErrorCode.controllerUninitialized,
      MobileScannerErrorCode.controllerAlreadyInitialized,
    ]) {
      expect(MobileScannerCamera.statusForError(code), ScanCameraStatus.failed, reason: code.name);
    }
  });

  test('isError hanya untuk izin ditolak, tidak didukung, dan gagal', () {
    expect(
      [
        for (final s in ScanCameraStatus.values)
          if (s.isError) s,
      ],
      [ScanCameraStatus.permissionDenied, ScanCameraStatus.unsupported, ScanCameraStatus.failed],
    );
  });
}
