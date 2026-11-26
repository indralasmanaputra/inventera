import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/dashboard/presentation/dashboard_page.dart';
import 'package:mobile/features/inventory/presentation/inventory_page.dart';
import 'package:mobile/features/scan/data/scan_camera.dart';
import 'package:mobile/features/scan/domain/scanned_code.dart';
import 'package:mobile/features/scan/presentation/scan_page.dart';
import 'package:mobile/features/scan/presentation/widgets/camera_status_view.dart';
import 'package:mobile/features/scan/presentation/widgets/scan_viewfinder.dart';
import 'package:mobile/features/scan/presentation/widgets/scanned_code_panel.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';
import '../../support/fake_scan_camera.dart';

/// Laser berulang tanpa henti; mode "kurangi animasi" menghentikannya agar
/// `pumpAndSettle` dapat selesai (sekaligus menguji perilaku aksesibilitas).
void _reduceMotion(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

Future<AppHarness> _pumpScan(WidgetTester tester, FakeScanCamera camera, {Size size = const Size(412, 915)}) {
  _reduceMotion(tester);
  return pumpApp(tester, AppRoutes.scan, size: size, scanCameraFactory: () => camera);
}

final _field = find.descendant(of: find.byKey(const Key('manual-code-field')), matching: find.byType(EditableText));
final _torch = find.byKey(const Key('scan-torch'));
final _laser = find.byKey(const Key('scan-laser'));

Future<void> _submitManual(WidgetTester tester, String text) async {
  await tester.enterText(_field, text);
  await tapVisible(tester, find.widgetWithText(AppButton, 'Cari'));
}

/// Mengirim perubahan lifecycle berurutan. `handleAppLifecycleStateChanged`
/// tidak membuat transisi perantara, jadi urutannya ditulis lengkap seperti di
/// perangkat. Status lifecycle direset otomatis di antara test.
void _setLifecycle(WidgetTester tester, List<AppLifecycleState> states) {
  for (final state in states) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

const _toBackground = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
const _toForeground = [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed];

/// Pemindai dengan kamera yang masih dibuka (`holdStart`). Indikator memuat
/// berputar terus, jadi tidak memakai pumpAndSettle (pola test "memuat").
Future<void> _pumpHeldScan(WidgetTester tester, FakeScanCamera camera) async {
  _reduceMotion(tester);
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = createAppRouter(initialLocation: AppRoutes.scan, scanCameraFactory: () => camera);
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pump(); // frame pertama → kamera mulai dibuka
  await tester.pump();
}

void main() {
  testWidgets('kamera berjalan: tampilan sesuai referensi', (tester) async {
    final camera = FakeScanCamera();
    await _pumpScan(tester, camera);

    expect(find.byType(ScanPage), findsOneWidget);
    expect(find.byType(MainBottomNav), findsNothing);
    expect(camera.startCalls, 1);
    expect(find.byKey(const Key('fake-camera-preview')), findsOneWidget);

    expect(find.text('Pindai Barcode'), findsOneWidget);
    expect(find.bySemanticsLabel('Tutup Pemindai'), findsOneWidget);
    expect(find.byType(ScanViewfinder), findsOneWidget);
    expect(tester.getSize(find.byType(ScanViewfinder)), ScanViewfinder.size);
    expect(_laser, findsOneWidget);
    expect(find.text('Arahkan kamera ke barcode produk agar terbaca otomatis.'), findsOneWidget);

    expect(find.text('Input Kode Manual'), findsOneWidget);
    expect(find.text('Jika barcode rusak atau sulit dipindai'), findsOneWidget);
    expect(find.text('Masukkan nomor barcode / SKU...'), findsOneWidget);
    expect(find.widgetWithText(AppButton, 'Cari'), findsOneWidget);
  });

  testWidgets('memuat: indikator di kotak bidik sampai kamera siap', (tester) async {
    // Indikator berputar terus selama memuat, jadi tidak memakai pumpAndSettle.
    final camera = FakeScanCamera(holdStart: true);
    _reduceMotion(tester);
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = createAppRouter(initialLocation: AppRoutes.scan, scanCameraFactory: () => camera);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pump(); // frame pertama → kamera mulai dibuka
    await tester.pump();

    expect(camera.status, ScanCameraStatus.starting);
    expect(
      find.descendant(of: find.byType(ScanViewfinder), matching: find.byType(CircularProgressIndicator)),
      findsOne,
    );
    expect(find.text('Membuka kamera...'), findsOneWidget);
    expect(_laser, findsNothing);
    expect(_torch, findsNothing);

    camera.completeStart();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(_laser, findsOneWidget);
    expect(find.text('Arahkan kamera ke barcode produk agar terbaca otomatis.'), findsOneWidget);
  });

  group('kamera bermasalah', () {
    testWidgets('izin ditolak: pesan, Coba Lagi membuka ulang, input manual tetap jalan', (tester) async {
      final camera = FakeScanCamera(startResult: ScanCameraStatus.permissionDenied);
      await _pumpScan(tester, camera);

      expect(find.byKey(const Key('camera-status-permissionDenied')), findsOneWidget);
      expect(find.text(CameraStatusView.permissionTitle), findsOneWidget);
      expect(find.textContaining('Pengaturan HP'), findsOneWidget);
      expect(find.byType(ScanViewfinder), findsNothing);
      expect(_torch, findsNothing);

      // Input manual tidak bergantung pada kamera.
      await _submitManual(tester, '8991234567890');
      expect(find.byType(ScannedCodePanel), findsOneWidget);
      await tapVisible(tester, find.widgetWithText(AppButton, 'Pindai Lagi'));

      camera.startResult = ScanCameraStatus.running;
      final calls = camera.startCalls;
      await tapVisible(tester, find.widgetWithText(AppButton, 'Coba Lagi'));
      expect(camera.startCalls, calls + 1);
      expect(find.byType(CameraStatusView), findsNothing);
      expect(find.byType(ScanViewfinder), findsOneWidget);
    });

    testWidgets('kamera tidak tersedia', (tester) async {
      await _pumpScan(tester, FakeScanCamera(startResult: ScanCameraStatus.unsupported));
      expect(find.text(CameraStatusView.unsupportedTitle), findsOneWidget);
      expect(find.textContaining(CameraStatusView.manualHint), findsOneWidget);
      expect(find.widgetWithText(AppButton, 'Coba Lagi'), findsOneWidget);
    });

    testWidgets('kamera gagal dibuka', (tester) async {
      await _pumpScan(tester, FakeScanCamera(startResult: ScanCameraStatus.failed));
      expect(find.text(CameraStatusView.failedTitle), findsOneWidget);
      expect(find.widgetWithText(AppButton, 'Coba Lagi'), findsOneWidget);
    });
  });

  group('lampu kilat', () {
    testWidgets('tampil saat tersedia dan dapat dinyalakan/dimatikan', (tester) async {
      final camera = FakeScanCamera();
      await _pumpScan(tester, camera);

      expect(_torch, findsOneWidget);
      expect(find.bySemanticsLabel('Nyalakan Lampu Kilat'), findsOneWidget);
      expect(tester.widget<IconCircleButton>(_torch).active, isFalse);

      await tester.tap(_torch);
      await tester.pumpAndSettle();
      expect(camera.torchToggles, 1);
      expect(camera.torch, ScanTorch.on);
      expect(find.bySemanticsLabel('Matikan Lampu Kilat'), findsOneWidget);
      expect(tester.widget<IconCircleButton>(_torch).active, isTrue);

      await tester.tap(_torch);
      await tester.pumpAndSettle();
      expect(camera.torch, ScanTorch.off);
    });

    testWidgets('disembunyikan bila perangkat tidak punya lampu kilat (mis. web)', (tester) async {
      await _pumpScan(tester, FakeScanCamera(torchWhenRunning: ScanTorch.unavailable));
      expect(_torch, findsNothing);
      expect(find.byType(ScanViewfinder), findsOneWidget);
    });
  });

  group('input kode manual', () {
    testWidgets('validasi: kosong dan terlalu pendek', (tester) async {
      final camera = FakeScanCamera();
      await _pumpScan(tester, camera);

      await tapVisible(tester, find.widgetWithText(AppButton, 'Cari'));
      expect(find.text(ManualCodeValidator.required), findsOneWidget);

      await _submitManual(tester, 'AB');
      expect(find.text(ManualCodeValidator.invalidLength), findsOneWidget);
      expect(find.byType(ScannedCodePanel), findsNothing);
      expect(camera.stopCalls, 0);

      // Mengetik lagi menghapus pesan error.
      await tester.enterText(_field, 'ABC');
      await tester.pump();
      expect(find.text(ManualCodeValidator.invalidLength), findsNothing);
    });

    testWidgets('karakter selain huruf, angka, dan tanda hubung tidak dapat diketik', (tester) async {
      await _pumpScan(tester, FakeScanCamera());
      await tester.enterText(_field, 'SKU PRT_080#');
      await tester.pump();
      expect(tester.widget<EditableText>(_field).controller.text, 'SKUPRT080');
    });

    testWidgets('kode sah ditampilkan (huruf besar), kamera berhenti, Pindai Lagi membuka ulang', (tester) async {
      final camera = FakeScanCamera();
      await _pumpScan(tester, camera);

      await _submitManual(tester, 'sku-prt-080');
      expect(find.text('Kode Terbaca'), findsOneWidget);
      expect(find.text('Dari input manual'), findsOneWidget);
      expect(tester.widget<SelectableText>(find.byKey(const Key('scanned-code-value'))).data, 'SKU-PRT-080');
      expect(find.text(ScannedCodePanel.matchingUnavailable), findsOneWidget);
      expect(camera.stopCalls, 1);
      expect(_laser, findsNothing);
      expect(find.text('Input Kode Manual'), findsNothing);

      await tapVisible(tester, find.widgetWithText(AppButton, 'Pindai Lagi'));
      expect(camera.startCalls, 2);
      expect(find.byType(ScannedCodePanel), findsNothing);
      expect(find.text('Input Kode Manual'), findsOneWidget);
      expect(_laser, findsOneWidget);
    });
  });

  testWidgets('kode dari kamera ditampilkan; kode berikutnya diabaikan sampai Pindai Lagi', (tester) async {
    final camera = FakeScanCamera();
    await _pumpScan(tester, camera);

    camera.emit(' 8991234567890 ');
    await tester.pumpAndSettle();
    expect(find.text('Dibaca dari kamera'), findsOneWidget);
    expect(tester.widget<SelectableText>(find.byKey(const Key('scanned-code-value'))).data, '8991234567890');
    expect(camera.stopCalls, 1);

    camera.emit('8997012345612');
    await tester.pumpAndSettle();
    expect(tester.widget<SelectableText>(find.byKey(const Key('scanned-code-value'))).data, '8991234567890');
    expect(camera.stopCalls, 1);
  });

  group('menutup pemindai', () {
    testWidgets('tombol Tutup kembali ke halaman asal dan membuang kamera', (tester) async {
      final camera = FakeScanCamera();
      _reduceMotion(tester);
      final app = await pumpApp(tester, AppRoutes.inventory, scanCameraFactory: () => camera);
      app.router.push(AppRoutes.scan);
      await tester.pumpAndSettle();
      expect(app.path, AppRoutes.scan);

      await tester.tap(find.bySemanticsLabel('Tutup Pemindai'));
      await tester.pumpAndSettle();
      expect(app.path, AppRoutes.inventory);
      expect(find.byType(InventoryPage), findsOneWidget);
      expect(camera.disposed, isTrue);
    });

    testWidgets('tombol kembali sistem menutup pemindai dan membuang kamera', (tester) async {
      final camera = FakeScanCamera();
      _reduceMotion(tester);
      final app = await pumpApp(tester, AppRoutes.inventory, scanCameraFactory: () => camera);
      app.router.push(AppRoutes.scan);
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(app.path, AppRoutes.inventory);
      expect(camera.disposed, isTrue);
    });

    testWidgets('dibuka langsung (tanpa halaman asal): Tutup membuka Beranda', (tester) async {
      final camera = FakeScanCamera();
      final app = await _pumpScan(tester, camera);
      await tester.tap(find.bySemanticsLabel('Tutup Pemindai'));
      await tester.pumpAndSettle();
      expect(app.path, AppRoutes.dashboard);
      expect(find.byType(DashboardPage), findsOneWidget);
      expect(camera.disposed, isTrue);
    });
  });

  group('animasi laser', () {
    testWidgets('bergerak saat animasi aktif', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = createAppRouter(initialLocation: AppRoutes.scan, scanCameraFactory: FakeScanCamera.new);
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pump(); // frame pertama → kamera dimulai
      await tester.pump();

      final y0 = tester.getTopLeft(_laser).dy;
      await tester.pump(const Duration(milliseconds: 600));
      final y1 = tester.getTopLeft(_laser).dy;
      expect(y1, greaterThan(y0));

      await tester.pumpWidget(const SizedBox()); // hentikan animasi berulang
    });

    testWidgets('diam bila "kurangi animasi" aktif', (tester) async {
      await _pumpScan(tester, FakeScanCamera());
      final y0 = tester.getTopLeft(_laser).dy;
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.getTopLeft(_laser).dy, y0);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  testWidgets('keyboard muncul: tata letak beralih ke mode gulir tanpa kehilangan fokus dan teks', (tester) async {
    await _pumpScan(tester, FakeScanCamera(), size: const Size(320, 568));
    expect(find.byType(SingleChildScrollView), findsNothing); // mode tetap (potret)

    await tester.showKeyboard(_field);
    await tester.enterText(_field, 'SKU-PRT');
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();

    expect(find.descendant(of: find.byType(ScanPage), matching: find.byType(SingleChildScrollView)), findsOneWidget);
    // Panel dipindahkan beserta state-nya (GlobalKey), bukan dibuat ulang.
    expect(tester.widget<EditableText>(_field).focusNode.hasFocus, isTrue);
    expect(tester.widget<EditableText>(_field).controller.text, 'SKU-PRT');
    expect(tester.takeException(), isNull);
  });

  testWidgets('320x568 dengan keyboard terbuka dan pesan validasi: tanpa overflow', (tester) async {
    await _pumpScan(tester, FakeScanCamera(), size: const Size(320, 568));
    await tester.showKeyboard(_field);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.search); // kirim kosong
    await tester.pumpAndSettle();

    expect(find.text(ManualCodeValidator.required), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (size, inset, status) in const [
    (Size(320, 568), 0.0, ScanCameraStatus.running),
    (Size(320, 568), 260.0, ScanCameraStatus.running), // keyboard terbuka
    (Size(320, 568), 0.0, ScanCameraStatus.permissionDenied),
    (Size(800, 360), 0.0, ScanCameraStatus.running),
    (Size(800, 360), 0.0, ScanCameraStatus.failed),
  ]) {
    testWidgets('tidak overflow pada ${size.width.toInt()}x${size.height.toInt()} '
        '(keyboard ${inset.toInt()}, ${status.name})', (tester) async {
      await _pumpScan(tester, FakeScanCamera(startResult: status), size: size);
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Panel hasil (lebih tinggi) juga muat; tombolnya dapat dijangkau.
      await _submitManual(tester, '8991234567890');
      expect(find.byType(ScannedCodePanel), findsOneWidget);
      await tapVisible(tester, find.widgetWithText(AppButton, 'Pindai Lagi'));
      expect(find.text('Input Kode Manual'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  group('lifecycle aplikasi', () {
    testWidgets('L1: berjalan → latar belakang → kembali: berhenti sekali, lalu berjalan lagi', (tester) async {
      final camera = FakeScanCamera();
      await _pumpScan(tester, camera);
      expect(camera.status, ScanCameraStatus.running);
      expect(camera.startCalls, 1);

      _setLifecycle(tester, _toBackground);
      await tester.pump();
      // `hidden` lalu `paused`: kamera hanya dihentikan sekali.
      expect(camera.stopCalls, 1);
      expect(camera.status, ScanCameraStatus.idle);

      _setLifecycle(tester, _toForeground);
      await tester.pumpAndSettle();
      expect(camera.startCalls, 2);
      expect(camera.stopCalls, 1);
      expect(camera.status, ScanCameraStatus.running);
      expect(_laser, findsOneWidget);
    });

    testWidgets('L2: kamera dibuka → inactive (dialog izin): tidak dihentikan', (tester) async {
      final camera = FakeScanCamera(holdStart: true);
      await _pumpHeldScan(tester, camera);
      expect(camera.status, ScanCameraStatus.starting);

      _setLifecycle(tester, [AppLifecycleState.inactive]);
      await tester.pump();
      expect(camera.stopCalls, 0);
      expect(camera.status, ScanCameraStatus.starting);

      // Dialog izin ditutup dan izin diberikan.
      _setLifecycle(tester, [AppLifecycleState.resumed]);
      camera.completeStart();
      await tester.pumpAndSettle();
      expect(camera.status, ScanCameraStatus.running);
      expect(camera.startCalls, 1);
      expect(camera.stopCalls, 0);
      expect(_laser, findsOneWidget);
    });

    testWidgets('L3: hasil pindai tampil → latar belakang → kembali: kamera tidak dibuka ulang', (tester) async {
      final camera = FakeScanCamera();
      await _pumpScan(tester, camera);
      await _submitManual(tester, '8991234567890');
      expect(find.byType(ScannedCodePanel), findsOneWidget);
      expect(camera.stopCalls, 1); // dihentikan oleh hasil pindai, bukan lifecycle

      _setLifecycle(tester, _toBackground);
      await tester.pump();
      _setLifecycle(tester, _toForeground);
      await tester.pumpAndSettle();

      expect(camera.startCalls, 1);
      expect(camera.stopCalls, 1);
      expect(camera.status, ScanCameraStatus.idle);
      expect(find.byType(ScannedCodePanel), findsOneWidget);
    });

    testWidgets('L4: izin ditolak → latar belakang → kembali: tanpa start/stop tambahan', (tester) async {
      final camera = FakeScanCamera(startResult: ScanCameraStatus.permissionDenied);
      await _pumpScan(tester, camera);
      expect(find.byKey(const Key('camera-status-permissionDenied')), findsOneWidget);

      _setLifecycle(tester, _toBackground);
      await tester.pump();
      _setLifecycle(tester, _toForeground);
      await tester.pumpAndSettle();

      // Tidak ada percobaan ulang otomatis; pengguna tetap memakai "Coba Lagi".
      expect(camera.startCalls, 1);
      expect(camera.stopCalls, 0);
      expect(camera.status, ScanCameraStatus.permissionDenied);
      expect(find.byKey(const Key('camera-status-permissionDenied')), findsOneWidget);
    });

    testWidgets('L5: kamera dibuka → latar belakang → kembali: permintaan terakhir (start) menang', (tester) async {
      final camera = FakeScanCamera(holdStart: true);
      await _pumpHeldScan(tester, camera);
      expect(camera.status, ScanCameraStatus.starting);

      _setLifecycle(tester, _toBackground);
      await tester.pump();
      // Stop melepas start yang tertahan tanpa efek.
      expect(camera.stopCalls, 1);
      expect(camera.status, ScanCameraStatus.idle);

      _setLifecycle(tester, _toForeground);
      await tester.pump();
      // Start baru dari observer, masih tertahan sampai completeStart().
      expect(camera.startCalls, 2);
      expect(camera.status, ScanCameraStatus.starting);

      camera.completeStart();
      await tester.pumpAndSettle();
      expect(camera.status, ScanCameraStatus.running);
      expect(camera.startCalls, 2);
      expect(camera.stopCalls, 1);
      expect(_laser, findsOneWidget);
    });

    testWidgets('L6: pemindai ditutup → perubahan lifecycle tidak memanggil kamera', (tester) async {
      final camera = FakeScanCamera();
      final app = await _pumpScan(tester, camera);
      await tester.tap(find.bySemanticsLabel('Tutup Pemindai'));
      await tester.pumpAndSettle();
      expect(app.path, AppRoutes.dashboard);
      expect(camera.disposed, isTrue);
      final starts = camera.startCalls;
      final stops = camera.stopCalls;

      // FakeScanCamera tetap menghitung panggilan setelah dispose, jadi observer
      // yang tidak dilepas akan terlihat sebagai stop/start tambahan.
      _setLifecycle(tester, _toBackground);
      await tester.pump();
      _setLifecycle(tester, _toForeground);
      await tester.pumpAndSettle();

      expect(camera.startCalls, starts);
      expect(camera.stopCalls, stops);
      expect(tester.takeException(), isNull);
    });

    testWidgets('L7: frame paksa saat latar belakang: kamera baru dimulai setelah resumed', (tester) async {
      final camera = FakeScanCamera();
      _reduceMotion(tester);
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = createAppRouter(initialLocation: AppRoutes.scan, scanCameraFactory: () => camera);
      addTearDown(router.dispose);

      // Saat `hidden`, frame dimatikan: pumpWidget tidak menjalankan frame, jadi
      // post-frame callback ScanPage baru berjalan lewat frame paksa.
      _setLifecycle(tester, _toBackground);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      tester.binding.scheduleForcedFrame();
      await tester.pump();
      expect(find.byType(ScanPage), findsOneWidget);
      expect(camera.startCalls, 0);

      _setLifecycle(tester, _toForeground);
      await tester.pumpAndSettle();
      expect(camera.startCalls, 1);
      expect(camera.status, ScanCameraStatus.running);
      expect(_laser, findsOneWidget);
    });
  });
}
