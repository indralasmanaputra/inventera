/// Validasi lokal form Masuk (belum ada autentikasi server).
abstract final class LoginValidator {
  static const int minPasswordLength = 8;

  static const String emailRequired = 'Alamat email wajib diisi.';
  static const String emailInvalid = 'Format alamat email tidak valid.';
  static const String passwordRequired = 'Kata sandi wajib diisi.';
  static const String passwordTooShort = 'Kata sandi minimal $minPasswordLength karakter.';

  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  /// Mengembalikan pesan error, atau `null` bila valid.
  static String? email(String value) {
    final email = value.trim();
    if (email.isEmpty) return emailRequired;
    if (!_emailPattern.hasMatch(email)) return emailInvalid;
    return null;
  }

  /// Kata sandi tidak di-trim: spasi dihitung sebagai karakter, kecuali
  /// isinya hanya spasi (dianggap kosong).
  static String? password(String value) {
    if (value.trim().isEmpty) return passwordRequired;
    if (value.length < minPasswordLength) return passwordTooShort;
    return null;
  }

  /// Semua pesan error form, urut email lalu kata sandi.
  static List<String> validate({required String email, required String password}) => [
    ?LoginValidator.email(email),
    ?LoginValidator.password(password),
  ];
}
