import 'package:flutter/widgets.dart';

/// Status kamera pemindai, dari sudut pandang UI.
enum ScanCameraStatus {
  /// Belum dimulai atau sudah dihentikan.
  idle,

  /// Sedang membuka kamera (termasuk menunggu dialog izin).
  starting,

  /// Pratinjau aktif dan siap membaca kode.
  running,

  /// Pengguna menolak izin kamera.
  permissionDenied,

  /// Perangkat/browser tidak mendukung pemindaian kamera.
  unsupported,

  /// Kamera gagal dibuka karena alasan lain.
  failed;

  bool get isError => this == permissionDenied || this == unsupported || this == failed;
}

/// Ketersediaan & keadaan lampu kilat.
enum ScanTorch { unavailable, off, on }

/// Kamera pemindai yang dipakai `ScanPage`.
///
/// Abstraksi ini memisahkan UI dari plugin kamera: aplikasi memakai
/// `MobileScannerCamera`, sedangkan pengujian memakai kamera palsu (platform
/// view kamera tidak tersedia di `flutter test`). Perubahan [status] dan
/// [torch] diberitahukan lewat [ChangeNotifier].
abstract class ScanCamera extends ChangeNotifier {
  ScanCameraStatus get status;

  ScanTorch get torch;

  /// Teks mentah kode yang dibaca kamera.
  Stream<String> get codes;

  /// Membuka kamera; meminta izin bila belum diberikan. Tidak melempar error —
  /// hasilnya tercermin di [status].
  ///
  /// Permintaan [start] dan [stop] diproses berurutan, dan kamera disamakan
  /// dengan permintaan terbaru. Future suatu pemanggilan dapat selesai ketika
  /// kamera sudah mengikuti permintaan yang lebih baru: bila [stop] dipanggil
  /// sebelum kamera terbuka, Future ini selesai dengan kamera berhenti.
  ///
  /// Kegagalan tidak dicoba ulang otomatis kecuali ada permintaan baru selama
  /// percobaan berlangsung; panggil [start] lagi (mis. tombol "Coba Lagi").
  /// Setelah [dispose], permintaan tidak lagi memberi efek.
  Future<void> start();

  /// Menghentikan kamera (dapat dimulai lagi dengan [start]). Tidak melempar
  /// error. Mengikuti aturan permintaan dan Future yang sama dengan [start].
  /// Kegagalan menghentikan kamera tidak ditampilkan sebagai status error.
  Future<void> stop();

  Future<void> toggleTorch();

  /// Pratinjau kamera. Harus sudah terpasang di widget tree sebelum [start].
  Widget buildPreview(BuildContext context);
}

/// Pembuat kamera untuk satu halaman pemindai (dibuang saat halaman ditutup).
typedef ScanCameraFactory = ScanCamera Function();
