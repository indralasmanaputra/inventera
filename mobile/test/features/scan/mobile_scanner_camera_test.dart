import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/scan/data/mobile_scanner_camera.dart';
import 'package:mobile/features/scan/data/scan_camera.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Platform kamera palsu untuk menguji [MobileScannerCamera] bersama controller
/// `mobile_scanner` asli, tanpa perangkat.
///
/// - [holdStart]/[holdStop]: start/stop ditahan sampai [releaseStart]/[releaseStop].
/// - [startError]: start platform gagal (mis. izin ditolak).
/// - [nextStartError]: hanya start berikutnya yang gagal; start sesudahnya berhasil.
/// - [stopError]: stop platform gagal.
/// - [disposeError]: pelepasan sesi kamera di platform gagal.
/// - [emit]: kode seolah dibaca kamera.
class _FakeScannerPlatform extends MobileScannerPlatform {
  final StreamController<BarcodeCapture?> _barcodes =
      StreamController<BarcodeCapture?>.broadcast();
  final StreamController<TorchState> _torchStates =
      StreamController<TorchState>.broadcast();
  final StreamController<double> _zoom = StreamController<double>.broadcast();

  bool holdStart = false;
  bool holdStop = false;
  MobileScannerException? startError;
  MobileScannerException? nextStartError;
  Object? stopError;
  Object? disposeError;

  int startCalls = 0;
  int stopCalls = 0;
  int disposeCalls = 0;

  Completer<void>? _startGate;
  Completer<void>? _stopGate;

  static const MobileScannerViewAttributes _attributes =
      MobileScannerViewAttributes(
        cameraDirection: CameraFacing.back,
        currentTorchMode: TorchState.off,
        size: Size(1280, 720),
      );

  @override
  Stream<BarcodeCapture?> get barcodesStream => _barcodes.stream;

  @override
  Stream<TorchState> get torchStateStream => _torchStates.stream;

  @override
  Stream<double> get zoomScaleStateStream => _zoom.stream;

  @override
  Widget buildCameraView() => const SizedBox.expand();

  @override
  Future<MobileScannerViewAttributes> start(StartOptions startOptions) async {
    startCalls++;
    if (holdStart) {
      _startGate = Completer<void>();
      await _startGate!.future;
    }
    final error = nextStartError ?? startError;
    nextStartError = null;
    if (error != null) throw error;
    return _attributes;
  }

  void releaseStart() => _startGate?.complete();

  @override
  Future<void> stop() async {
    stopCalls++;
    if (holdStop) {
      _stopGate = Completer<void>();
      await _stopGate!.future;
    }
    final error = stopError;
    if (error != null) throw error;
  }

  void releaseStop() => _stopGate?.complete();

  @override
  Future<void> pause() async {}

  @override
  Future<void> dispose() async {
    disposeCalls++;
    final error = disposeError;
    if (error != null) throw error;
  }

  @override
  Future<void> toggleTorch() async => _torchStates.add(TorchState.on);

  @override
  Future<void> updateScanWindow(Rect? window) async {}

  void emit(String raw) =>
      _barcodes.add(BarcodeCapture(barcodes: [Barcode(rawValue: raw)]));
}

/// Controller yang `stop()`-nya gagal tanpa mengubah `isRunning`, seolah kamera
/// tetap berjalan. Setelah [_maxFailures] kali ia benar-benar berhenti, sehingga
/// regresi (stop diulang tanpa batas) membuat test gagal, bukan menggantung.
class _StopFailsController extends MobileScannerController {
  _StopFailsController() : super(autoStart: false);

  static const int _maxFailures = 5;
  int stopCalls = 0;

  @override
  Future<void> stop() async {
    stopCalls++;
    if (stopCalls > _maxFailures) return super.stop();
    throw const MobileScannerException(
      errorCode: MobileScannerErrorCode.genericError,
    );
  }
}

/// Controller dengan stream barcode sendiri. Dipakai untuk mengirim error
/// analisis frame langsung ke subscription [MobileScannerCamera], sehingga test
/// hanya bergantung pada handler `onError` milik kamera, bukan pada penerusan
/// event oleh plugin. Catatan: widget test yang dulu menggantung disebabkan oleh
/// `await subscription.cancel()` di badan `testWidgets`, bukan oleh event barcode.
class _OwnBarcodesController extends MobileScannerController {
  _OwnBarcodesController() : super(autoStart: false);

  final StreamController<BarcodeCapture> _ownBarcodes =
      StreamController<BarcodeCapture>.broadcast();

  @override
  Stream<BarcodeCapture> get barcodes => _ownBarcodes.stream;

  /// `true` bila [MobileScannerCamera] berlangganan stream ini.
  bool get hasBarcodeListener => _ownBarcodes.hasListener;

  void emitError(Object error) => _ownBarcodes.addError(error);

  @override
  Future<void> dispose() async {
    await _ownBarcodes.close();
    return super.dispose();
  }
}

void main() {
  test(
    'controller: tanpa autoStart, 6 format yang disetujui, tanpa deteksi ganda',
    () {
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
    },
  );

  test('keadaan awal: idle, lampu kilat tidak tersedia', () {
    final camera = MobileScannerCamera();
    addTearDown(camera.dispose);

    expect(camera.status, ScanCameraStatus.idle);
    expect(camera.torch, ScanTorch.unavailable);
  });

  test('pemetaan error plugin ke status UI', () {
    expect(
      MobileScannerCamera.statusForError(
        MobileScannerErrorCode.permissionDenied,
      ),
      ScanCameraStatus.permissionDenied,
    );
    expect(
      MobileScannerCamera.statusForError(MobileScannerErrorCode.unsupported),
      ScanCameraStatus.unsupported,
    );
    for (final code in [
      MobileScannerErrorCode.genericError,
      MobileScannerErrorCode.controllerUninitialized,
      MobileScannerErrorCode.controllerAlreadyInitialized,
    ]) {
      expect(
        MobileScannerCamera.statusForError(code),
        ScanCameraStatus.failed,
        reason: code.name,
      );
    }
  });

  test('isError hanya untuk izin ditolak, tidak didukung, dan gagal', () {
    expect(
      [
        for (final s in ScanCameraStatus.values)
          if (s.isError) s,
      ],
      [
        ScanCameraStatus.permissionDenied,
        ScanCameraStatus.unsupported,
        ScanCameraStatus.failed,
      ],
    );
  });

  group('dengan platform palsu (start/stop/dispose)', () {
    late MobileScannerPlatform originalPlatform;
    late _FakeScannerPlatform platform;

    setUp(() {
      originalPlatform = MobileScannerPlatform.instance;
      platform = _FakeScannerPlatform();
      MobileScannerPlatform.instance = platform;
      MobileScannerController.resetPlatformSessionOwner();
    });

    tearDown(() {
      MobileScannerPlatform.instance = originalPlatform;
      MobileScannerController.resetPlatformSessionOwner();
    });

    /// Kamera dengan pratinjau terpasang (controller harus terpasang sebelum start).
    Future<MobileScannerCamera> mount(
      WidgetTester tester, {
      MobileScannerCamera? camera,
    }) async {
      camera ??= MobileScannerCamera();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Builder(builder: camera.buildPreview)),
        ),
      );
      return camera;
    }

    Future<void> unmount(
      WidgetTester tester,
      MobileScannerCamera camera,
    ) async {
      await tester.pumpWidget(const SizedBox());
      camera.dispose();
      await tester.pump();
    }

    List<ScanCameraStatus> recordStatuses(MobileScannerCamera camera) {
      final statuses = <ScanCameraStatus>[];
      camera.addListener(() => statuses.add(camera.status));
      return statuses;
    }

    testWidgets('start → berjalan dan lampu kilat tersedia', (tester) async {
      final camera = await mount(tester);
      await camera.start();
      await tester.pump();

      expect(camera.status, ScanCameraStatus.running);
      expect(camera.torch, ScanTorch.off);
      expect(camera.controller.value.isRunning, isTrue);
      expect(platform.startCalls, 1);
      await unmount(tester, camera);
    });

    testWidgets(
      'stop saat kamera masih dibuka → kamera berhenti setelah terbuka, tidak pernah "berjalan"',
      (tester) async {
        final camera = await mount(tester);
        final statuses = recordStatuses(camera);
        platform.holdStart = true;

        final starting = camera.start();
        await tester.pump();
        expect(camera.status, ScanCameraStatus.starting);

        final stopping = camera.stop();
        platform.releaseStart();
        await starting;
        await stopping;
        await tester.pump();

        expect(camera.controller.value.isRunning, isFalse);
        expect(platform.stopCalls, 1);
        expect(camera.status, ScanCameraStatus.idle);
        expect(camera.torch, ScanTorch.unavailable);
        expect(statuses, isNot(contains(ScanCameraStatus.running)));
        await unmount(tester, camera);
      },
    );

    testWidgets('start → stop → start beruntun berakhir berjalan', (
      tester,
    ) async {
      final camera = await mount(tester);
      await camera.start();
      await tester.pump();

      final stopping = camera.stop();
      final restarting = camera.start();
      await Future.wait([stopping, restarting]);
      await tester.pump();

      expect(camera.status, ScanCameraStatus.running);
      expect(camera.controller.value.isRunning, isTrue);
      await unmount(tester, camera);
    });

    testWidgets(
      'izin ditolak → permissionDenied; Coba Lagi setelah diizinkan → berjalan',
      (tester) async {
        final camera = await mount(tester);
        platform.startError = const MobileScannerException(
          errorCode: MobileScannerErrorCode.permissionDenied,
        );

        await camera.start();
        await tester.pump();
        expect(camera.status, ScanCameraStatus.permissionDenied);
        expect(camera.torch, ScanTorch.unavailable);

        platform.startError = null;
        await camera.start();
        await tester.pump();
        expect(camera.status, ScanCameraStatus.running);
        expect(platform.startCalls, 2);
        await unmount(tester, camera);
      },
    );

    testWidgets('stop saat error mempertahankan status error', (tester) async {
      final camera = await mount(tester);
      platform.startError = const MobileScannerException(
        errorCode: MobileScannerErrorCode.permissionDenied,
      );
      await camera.start();
      await tester.pump();

      await camera.stop();
      await tester.pump();
      expect(camera.status, ScanCameraStatus.permissionDenied);
      await unmount(tester, camera);
    });

    testWidgets(
      'dispose saat kamera masih dibuka: tanpa exception dan tanpa notifikasi sesudahnya',
      (tester) async {
        final camera = await mount(tester);
        var notifications = 0;
        camera.addListener(() => notifications++);
        platform.holdStart = true;

        final starting = camera.start();
        await tester.pump();
        final before = notifications;

        // Urutan seperti ScanPage ditutup: pratinjau dilepas, lalu kamera dibuang.
        await tester.pumpWidget(const SizedBox());
        camera.dispose();
        platform.releaseStart();
        await starting;
        await tester.pump();

        expect(notifications, before);
        expect(tester.takeException(), isNull);
        expect(
          platform.disposeCalls,
          greaterThanOrEqualTo(1),
        ); // sesi kamera dilepas plugin
      },
    );

    testWidgets('dispose saat kamera sedang dihentikan: tanpa exception', (
      tester,
    ) async {
      final camera = await mount(tester);
      await camera.start();
      await tester.pump();
      platform.holdStop = true;

      final stopping = camera.stop();
      await tester.pump();
      // Urutan seperti ScanPage ditutup: pratinjau dilepas, lalu kamera dibuang.
      await tester.pumpWidget(const SizedBox());
      camera.dispose();
      platform.releaseStop();
      await stopping;
      await tester.pump();

      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'banyak siklus start/stop: tiap siklus tepat satu start dan satu stop ke platform',
      (tester) async {
        final camera = await mount(tester);

        for (var i = 1; i <= 3; i++) {
          await camera.start();
          await tester.pump();
          expect(
            camera.status,
            ScanCameraStatus.running,
            reason: 'siklus $i setelah start',
          );
          expect(
            camera.controller.value.isRunning,
            isTrue,
            reason: 'siklus $i setelah start',
          );
          expect(platform.startCalls, i, reason: 'siklus $i: start platform');
          expect(
            platform.stopCalls,
            i - 1,
            reason: 'siklus $i: stop platform sebelum stop',
          );

          await camera.stop();
          await tester.pump();
          expect(
            camera.status,
            ScanCameraStatus.idle,
            reason: 'siklus $i setelah stop',
          );
          expect(
            camera.torch,
            ScanTorch.unavailable,
            reason: 'siklus $i setelah stop',
          );
          expect(
            camera.controller.value.isRunning,
            isFalse,
            reason: 'siklus $i setelah stop',
          );
          expect(
            platform.startCalls,
            i,
            reason: 'siklus $i: stop tidak memicu start',
          );
          expect(platform.stopCalls, i, reason: 'siklus $i: stop platform');
        }

        // Start terakhir: kamera kembali berjalan tanpa pemanggilan platform tambahan.
        await camera.start();
        await tester.pump();
        expect(camera.status, ScanCameraStatus.running);
        expect(camera.torch, ScanTorch.off);
        expect(camera.controller.value.isRunning, isTrue);
        expect(platform.startCalls, 4);
        expect(platform.stopCalls, 3);
        expect(tester.takeException(), isNull);

        await unmount(tester, camera);
      },
    );

    testWidgets('lampu kilat mengikuti platform saat kamera berjalan', (
      tester,
    ) async {
      final camera = await mount(tester);
      await camera.start();
      await tester.pump();

      await camera.toggleTorch();
      await tester.pump();
      expect(camera.torch, ScanTorch.on);
      await unmount(tester, camera);
    });

    testWidgets('start/stop setelah dispose diabaikan', (tester) async {
      final camera = await mount(tester);
      camera.dispose();

      await camera.start();
      await camera.stop();
      await tester.pump();

      expect(platform.startCalls, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'start kedua saat start pertama berjalan lalu gagal → permintaan kedua diproses',
      (tester) async {
        final camera = await mount(tester);
        final statuses = recordStatuses(camera);
        platform.holdStart = true;
        platform.nextStartError = const MobileScannerException(
          errorCode: MobileScannerErrorCode.permissionDenied,
        );

        final first = camera.start();
        await tester.pump();
        expect(camera.status, ScanCameraStatus.starting);

        // Mis. halaman kembali aktif saat start pertama masih menunggu platform.
        final second = camera.start();
        platform.holdStart = false;
        platform.releaseStart();
        await Future.wait([first, second]);
        await tester.pump();

        expect(platform.startCalls, 2);
        expect(camera.status, ScanCameraStatus.running);
        expect(camera.controller.value.isRunning, isTrue);
        // Start pertama benar-benar gagal (izin ditolak) sebelum start kedua berhasil.
        expect(
          statuses,
          containsAllInOrder([
            ScanCameraStatus.starting,
            ScanCameraStatus.permissionDenied,
            ScanCameraStatus.starting,
            ScanCameraStatus.running,
          ]),
        );
        await unmount(tester, camera);
      },
    );

    testWidgets('start gagal tanpa permintaan baru → tidak diulang otomatis', (
      tester,
    ) async {
      final camera = await mount(tester);
      platform.nextStartError = const MobileScannerException(
        errorCode: MobileScannerErrorCode.genericError,
      );

      await camera.start();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(platform.startCalls, 1);
      expect(camera.status, ScanCameraStatus.failed);
      expect(camera.controller.value.isRunning, isFalse);
      await unmount(tester, camera);
    });

    testWidgets(
      'stop platform gagal setelah controller menandai berhenti → satu kali stop, status idle, kamera bisa dimulai lagi',
      (tester) async {
        // Plugin menandai `isRunning = false` sebelum memanggil stop platform,
        // sehingga loop berhenti dengan sendirinya. Test ini memastikan kegagalan
        // itu ditangani dan kamera tetap bisa dimulai lagi; pengaman loop stop
        // diuji oleh test "stop gagal dan controller tetap berjalan".
        final camera = await mount(tester);
        await camera.start();
        await tester.pump();
        platform.stopError = StateError('stop gagal');

        await camera.stop();
        await tester.pump();
        expect(platform.stopCalls, 1);
        expect(camera.status, ScanCameraStatus.idle);
        expect(camera.torch, ScanTorch.unavailable);
        expect(tester.takeException(), isNull);

        platform.stopError = null;
        await camera.start();
        await tester.pump();
        expect(platform.startCalls, 2);
        expect(camera.status, ScanCameraStatus.running);
        await unmount(tester, camera);
      },
    );

    testWidgets(
      'stop gagal dan controller tetap berjalan → stop tidak diulang tanpa batas',
      (tester) async {
        final controller = _StopFailsController();
        final camera = await mount(
          tester,
          camera: MobileScannerCamera.withController(controller),
        );
        await camera.start();
        await tester.pump();
        expect(camera.controller.value.isRunning, isTrue);

        await camera.stop();
        await tester.pump();
        expect(controller.stopCalls, 1);
        expect(camera.controller.value.isRunning, isTrue);
        expect(camera.status, ScanCameraStatus.idle);
        expect(camera.torch, ScanTorch.unavailable);

        // Permintaan baru tetap diproses: kamera masih berjalan, tanpa start platform baru.
        await camera.start();
        await tester.pump();
        expect(camera.status, ScanCameraStatus.running);
        expect(platform.startCalls, 1);
        expect(controller.stopCalls, 1);
        await unmount(tester, camera);
      },
    );

    testWidgets(
      'dispose saat start berjalan dengan permintaan tertunda → tanpa start baru dan tanpa notifikasi',
      (tester) async {
        final camera = await mount(tester);
        var notifications = 0;
        camera.addListener(() => notifications++);
        platform.holdStart = true;

        final starting = camera.start();
        await tester.pump();
        final stopping = camera.stop();
        final restarting = camera.start();
        final before = notifications;

        await tester.pumpWidget(const SizedBox());
        camera.dispose();
        final startCallsAtDispose = platform.startCalls;
        platform.holdStart = false;
        platform.releaseStart();
        await Future.wait([starting, stopping, restarting]);
        await tester.pump();

        expect(platform.startCalls, startCallsAtDispose);
        expect(notifications, before);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'dispose saat stop berjalan dengan start tertunda → tanpa start baru dan tanpa notifikasi',
      (tester) async {
        final camera = await mount(tester);
        await camera.start();
        await tester.pump();
        var notifications = 0;
        camera.addListener(() => notifications++);
        platform.holdStop = true;

        final stopping = camera.stop();
        await tester.pump();
        final restarting = camera.start();
        final before = notifications;

        await tester.pumpWidget(const SizedBox());
        camera.dispose();
        platform.releaseStop();
        await Future.wait([stopping, restarting]);
        await tester.pump();

        expect(platform.startCalls, 1);
        expect(notifications, before);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'error analisis frame di stream barcode → bukan uncaught error, status dan torch tetap',
      (tester) async {
        final controller = _OwnBarcodesController();
        final camera = await mount(
          tester,
          camera: MobileScannerCamera.withController(controller),
        );
        final received = <String>[];
        // `await subscription.cancel()` di badan testWidgets menggantung, jadi
        // langganan ditutup lewat tearDown, di luar badan test.
        addTearDown(camera.codes.listen(received.add).cancel);
        await camera.start();
        await tester.pump();
        expect(camera.status, ScanCameraStatus.running);
        expect(camera.torch, ScanTorch.off);
        // Error benar-benar sampai ke subscription milik MobileScannerCamera.
        expect(controller.hasBarcodeListener, isTrue);
        var notifications = 0;
        camera.addListener(() => notifications++);

        controller.emitError(
          const MobileScannerBarcodeException('frame gagal dianalisis'),
        );
        await tester.pump();

        // Tanpa `onError`, error ini menjadi uncaught error di zona test dan test gagal.
        expect(tester.takeException(), isNull);
        expect(camera.status, ScanCameraStatus.running);
        expect(camera.torch, ScanTorch.off);
        expect(notifications, 0);
        expect(received, isEmpty);
        await unmount(tester, camera);
      },
    );

    testWidgets(
      'start dari listener saat notifikasi status akhir (idle) tetap diproses',
      (tester) async {
        final camera = await mount(tester);
        await camera.start();
        await tester.pump();

        Future<void>? restarting;
        void restartOnIdle() {
          if (camera.status == ScanCameraStatus.idle && restarting == null) {
            restarting = camera.start();
          }
        }

        camera.addListener(restartOnIdle);
        await camera.stop();
        expect(restarting, isNotNull);
        await restarting;
        await tester.pump();

        expect(platform.stopCalls, 1);
        expect(platform.startCalls, 2);
        expect(camera.status, ScanCameraStatus.running);
        expect(camera.controller.value.isRunning, isTrue);
        camera.removeListener(restartOnIdle);
        await unmount(tester, camera);
      },
    );

    testWidgets(
      'dispose: pelepasan sesi kamera gagal → bukan uncaught error, tanpa notifikasi',
      (tester) async {
        final camera = await mount(tester);
        await camera.start();
        await tester.pump();
        var notifications = 0;
        camera.addListener(() => notifications++);
        platform.disposeError = StateError('dispose gagal');

        await unmount(tester, camera);
        await tester.pump();

        expect(platform.disposeCalls, 1);
        expect(tester.takeException(), isNull);
        expect(notifications, 0);
      },
    );
  });
}
