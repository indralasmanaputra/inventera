/// Identitas aplikasi yang ditampilkan di UI (Splash, kartu aplikasi Pengaturan).
abstract final class AppInfo {
  static const String name = 'INVENTERA';

  static const String tagline = 'Kelola stok gudang, SKU, dan nilai aset usaha dalam satu genggaman.';

  /// Harus sama dengan `version: <version>+<buildNumber>` di `pubspec.yaml`
  /// (dijaga oleh `test/core/app_info_test.dart`). Disalin manual karena
  /// pubspec tidak bisa dibaca saat runtime tanpa dependency tambahan.
  static const String version = '1.0.0';

  /// Nomor build (`versionCode` Android), bagian setelah `+` di pubspec.
  static const int buildNumber = 1;

  /// `1.0.0` → `v1.0`
  static String get shortVersion {
    final parts = version.split('.');
    return 'v${parts.take(2).join('.')}';
  }
}
