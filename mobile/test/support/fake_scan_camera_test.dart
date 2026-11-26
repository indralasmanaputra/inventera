import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/scan/data/scan_camera.dart';

import 'fake_scan_camera.dart';

/// Batas waktu agar Future yang tertinggal membuat test gagal, bukan menggantung.
const Duration _noHang = Duration(seconds: 1);

/// Merekam status setiap kali kamera memberi notifikasi.
List<ScanCameraStatus> _recordStatuses(FakeScanCamera camera) {
  final statuses = <ScanCameraStatus>[];
  camera.addListener(() => statuses.add(camera.status));
  return statuses;
}

/// Regresi [FakeScanCamera] terhadap kontrak [ScanCamera] (permintaan terbaru
/// berlaku, setiap Future selesai, tanpa efek setelah dispose).
void main() {
  test(
    'B2.1: stop saat start tertahan → permintaan terakhir (stop) menang',
    () async {
      final camera = FakeScanCamera(holdStart: true);
      addTearDown(camera.dispose);
      final statuses = _recordStatuses(camera);

      final starting = camera.start();
      expect(camera.status, ScanCameraStatus.starting);
      final stopping = camera.stop();
      expect(camera.status, ScanCameraStatus.idle);

      // Tanpa completeStart(): stop melepas start yang tertahan.
      await Future.wait([starting, stopping]).timeout(_noHang);

      expect(camera.status, ScanCameraStatus.idle);
      expect(camera.torch, ScanTorch.unavailable);
      expect(statuses, [ScanCameraStatus.starting, ScanCameraStatus.idle]);
      expect(camera.startCalls, 1);
      expect(camera.stopCalls, 1);

      // Tidak ada lagi start yang tertahan: completeStart() tidak berefek.
      camera.completeStart();
      await Future<void>.delayed(Duration.zero);
      expect(camera.status, ScanCameraStatus.idle);
      expect(statuses, [ScanCameraStatus.starting, ScanCameraStatus.idle]);
    },
  );

  test(
    'B2.2: operasi setelah dispose tidak berefek dan tidak melempar error',
    () async {
      // Dispose saat start masih tertahan: Future-nya selesai tanpa mengubah status.
      final held = FakeScanCamera(holdStart: true);
      final starting = held.start();
      expect(held.status, ScanCameraStatus.starting);
      held.dispose();
      await starting.timeout(_noHang);
      expect(held.status, ScanCameraStatus.starting);

      // Kamera berjalan lalu dibuang: start/stop/toggleTorch/emit diabaikan.
      final camera = FakeScanCamera();
      await camera.start();
      expect(camera.status, ScanCameraStatus.running);
      expect(camera.torch, ScanTorch.off);
      final received = <String>[];
      camera.codes.listen(received.add);

      // Langganan `codes` benar-benar aktif sebelum dispose.
      camera.emit('8991234567890');
      await Future<void>.delayed(Duration.zero);
      expect(received, ['8991234567890']);

      camera.dispose();
      expect(camera.disposed, isTrue);

      // Bila salah satu operasi ini memanggil notifyListeners() setelah dispose,
      // assertion ChangeNotifier ("used after being disposed") dilempar di dalam
      // method async-nya; Future yang di-await di bawah lalu gagal dan test gagal.
      // `emit` setelah dispose tanpa guard akan melempar StateError (stream ditutup).
      await camera.start().timeout(_noHang);
      await camera.stop().timeout(_noHang);
      await camera.toggleTorch().timeout(_noHang);
      camera.emit('8997012345612');
      camera.completeStart();
      await Future<void>.delayed(Duration.zero);

      expect(received, ['8991234567890']);
      expect(camera.status, ScanCameraStatus.running);
      expect(camera.torch, ScanTorch.off);
      // Panggilan tetap dihitung meski diabaikan.
      expect(camera.startCalls, 2);
      expect(camera.stopCalls, 1);
      expect(camera.torchToggles, 1);
    },
  );

  test(
    'B2.3: dua start tertahan → keduanya selesai, kamera berjalan',
    () async {
      final camera = FakeScanCamera(holdStart: true);
      addTearDown(camera.dispose);
      final statuses = _recordStatuses(camera);

      final first = camera.start();
      final second = camera.start();
      expect(camera.status, ScanCameraStatus.starting);
      expect(camera.startCalls, 2);

      // Memberi kesempatan semua microtask berjalan: start tetap tertahan.
      await Future<void>.delayed(Duration.zero);
      expect(camera.status, ScanCameraStatus.starting);

      camera.completeStart();
      await Future.wait([first, second]).timeout(_noHang);

      expect(camera.status, ScanCameraStatus.running);
      expect(camera.torch, ScanTorch.off);
      // "Memuat" hanya diberitahukan sekali, lalu "berjalan" sekali.
      expect(statuses, [ScanCameraStatus.starting, ScanCameraStatus.running]);
    },
  );

  test(
    'B2.4: start → stop → start → permintaan terakhir (start) menghasilkan running',
    () async {
      final camera = FakeScanCamera(holdStart: true);
      addTearDown(camera.dispose);
      final statuses = _recordStatuses(camera);

      final first = camera.start();
      final stopping = camera.stop();
      final second = camera.start();
      expect(camera.status, ScanCameraStatus.starting);

      // Memberi kesempatan semua microtask berjalan: start kedua tetap tertahan
      // (menunggu completer baru, bukan completer yang sudah dilepas oleh stop).
      await Future<void>.delayed(Duration.zero);
      expect(camera.status, ScanCameraStatus.starting);

      camera.completeStart();
      await Future.wait([first, stopping, second]).timeout(_noHang);

      expect(camera.status, ScanCameraStatus.running);
      expect(camera.torch, ScanTorch.off);
      expect(camera.startCalls, 2);
      expect(camera.stopCalls, 1);
      expect(statuses, [
        ScanCameraStatus.starting,
        ScanCameraStatus.idle,
        ScanCameraStatus.starting,
        ScanCameraStatus.running,
      ]);
    },
  );
}
