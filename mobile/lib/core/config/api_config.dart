/// Konfigurasi koneksi backend, dibaca dari `--dart-define` saat build.
///
/// ```
/// flutter run -d chrome                                         # bawaan: localhost
/// flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1   # emulator Android
/// flutter run --dart-define=DEMO_MODE=true                      # kembali ke mode demo
/// ```
abstract final class ApiConfig {
  /// Alamat dasar API, tanpa garis miring di akhir.
  static const String baseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:3000/api/v1');

  /// `true` → aplikasi memakai autentikasi demo (tanpa server), seperti sebelum Tahap 6.
  static const bool demoMode = bool.fromEnvironment('DEMO_MODE');

  /// Batas waktu satu permintaan HTTP.
  static const Duration timeout = Duration(seconds: 15);
}
