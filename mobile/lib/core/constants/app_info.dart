/// Identitas aplikasi yang ditampilkan di UI (Splash, kartu versi Pengaturan).
abstract final class AppInfo {
  static const String name = 'INVENTERA';

  static const String tagline = 'Kelola stok gudang, SKU, dan nilai aset usaha dalam satu genggaman.';

  /// Versi seperti di referensi desain ("v2.4" di Splash, "Versi 2.4.0" di Pengaturan).
  /// Catatan: `pubspec.yaml` masih `1.0.0+1`; samakan saat versi rilis ditetapkan.
  static const String version = '2.4.0';

  /// `2.4.0` → `v2.4`
  static String get shortVersion {
    final parts = version.split('.');
    return 'v${parts.take(2).join('.')}';
  }
}
