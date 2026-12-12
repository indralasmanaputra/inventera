import 'login_validator.dart';

/// Validasi lokal form "Ganti Kata Sandi" — aturan kata sandi baru sama
/// dengan [LoginValidator] dan `validateChangePassword` di backend.
abstract final class PasswordChangeValidator {
  static const String currentRequired = 'Kata sandi lama wajib diisi.';
  static const String newRequired = 'Kata sandi baru wajib diisi.';
  static const String newTooShort = 'Kata sandi baru minimal ${LoginValidator.minPasswordLength} karakter.';
  static const String sameAsCurrent = 'Kata sandi baru harus berbeda dari kata sandi lama.';
  static const String confirmRequired = 'Ulangi kata sandi baru.';
  static const String confirmMismatch = 'Konfirmasi kata sandi tidak sama.';

  /// Pesan galat per kolom (`current`, `new`, `confirm`); kosong bila valid.
  /// Kata sandi tidak di-trim (spasi dihitung), kecuali isinya hanya spasi.
  static Map<String, String> validate({
    required String current,
    required String newPassword,
    required String confirm,
  }) {
    final errors = <String, String>{};
    if (current.trim().isEmpty) errors['current'] = currentRequired;

    if (newPassword.trim().isEmpty) {
      errors['new'] = newRequired;
    } else if (newPassword.length < LoginValidator.minPasswordLength) {
      errors['new'] = newTooShort;
    } else if (newPassword == current) {
      errors['new'] = sameAsCurrent;
    }

    if (confirm.isEmpty) {
      errors['confirm'] = confirmRequired;
    } else if (confirm != newPassword) {
      errors['confirm'] = confirmMismatch;
    }
    return errors;
  }
}
