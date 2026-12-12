/// Kelola Pengguna (khusus admin): model, aturan, dan kontrak sumber datanya.
///
/// Pengguna tidak pernah dihapus (dirujuk transaksi & riwayat stok); akses
/// dicabut dengan menonaktifkan akun.
library;

import 'package:flutter/foundation.dart';

import '../../auth/domain/login_validator.dart';

/// Role pengguna — nilai mesin sama dengan ENUM `users.role` di server.
enum UserRole {
  admin('admin', 'Admin'),
  staff('staff', 'Staf Gudang');

  const UserRole(this.value, this.label);

  /// Nilai yang dikirim/diterima server.
  final String value;

  /// Label tampilan (sama dengan `ApiAuthRepository.roleLabels`).
  final String label;

  /// `null` bila [value] tidak dikenal.
  static UserRole? fromValue(Object? value) {
    for (final role in values) {
      if (role.value == value) return role;
    }
    return null;
  }
}

@immutable
class ManagedUser {
  const ManagedUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.isActive,
    this.photoUrl,
  });

  final String id;
  final String name;
  final String email;
  final UserRole role;

  /// `false` → tidak dapat masuk; sesi yang ada berakhir.
  final bool isActive;

  /// URL foto profil; `null` bila belum ada.
  final String? photoUrl;

  @override
  bool operator ==(Object other) =>
      other is ManagedUser &&
      other.id == id &&
      other.name == name &&
      other.email == email &&
      other.role == role &&
      other.isActive == isActive &&
      other.photoUrl == photoUrl;

  @override
  int get hashCode => Object.hash(id, name, email, role, isActive, photoUrl);

  @override
  String toString() => 'ManagedUser($id, $email, ${role.value}, aktif: $isActive)';
}

/// Data pengguna baru.
class NewUserInput {
  const NewUserInput({required this.name, required this.email, required this.password, required this.role});

  final String name;
  final String email;

  /// Tidak di-trim (spasi bagian dari kata sandi).
  final String password;
  final UserRole role;
}

/// Email sudah dipakai pengguna lain (tanpa membedakan huruf besar/kecil).
class DuplicateEmailException implements Exception {
  const DuplicateEmailException(this.email);
  final String email;
  @override
  String toString() =>
      email.isEmpty ? 'Email sudah dipakai pengguna lain.' : 'Email $email sudah dipakai pengguna lain.';
}

/// Pengguna dengan id tersebut tidak ada.
class UserNotFoundException implements Exception {
  const UserNotFoundException(this.id);
  final String id;
  @override
  String toString() => 'Pengguna tidak ditemukan.';
}

/// Admin mencoba menonaktifkan atau menurunkan role akunnya sendiri.
class SelfLockoutException implements Exception {
  const SelfLockoutException({this.message, this.field = ''});

  /// Pesan dari server (sudah berbahasa Indonesia); `null` → pesan bawaan.
  final String? message;

  /// `isActive` atau `role`.
  final String field;

  @override
  String toString() =>
      message ??
      (field == 'role'
          ? 'Anda tidak dapat menurunkan role akun Anda sendiri.'
          : 'Anda tidak dapat menonaktifkan akun Anda sendiri.');
}

/// Aturan kelola pengguna — sama dengan `user.validator.js` di backend.
abstract final class UserValidator {
  /// Sama dengan `users.name VARCHAR(100)`.
  static const int nameMax = 100;
  static const int passwordMin = LoginValidator.minPasswordLength;

  static const String nameRequired = 'Nama wajib diisi.';
  static const String nameTooLong = 'Nama maksimal $nameMax karakter.';
  static const String passwordMismatch = 'Konfirmasi kata sandi tidak sama.';

  /// Panjang dihitung setelah trim, per karakter (rune).
  static String? name(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return nameRequired;
    if (trimmed.runes.length > nameMax) return nameTooLong;
    return null;
  }

  static String? email(String value) => LoginValidator.email(value);

  static String? password(String value) => LoginValidator.password(value);

  /// Kata sandi + konfirmasi (form reset).
  static String? confirm(String password, String confirm) => password == confirm ? null : passwordMismatch;
}

abstract interface class UserRepository {
  /// Memberi sinyal setiap kali pengguna ditambah atau diubah.
  Listenable get changes;

  /// Semua pengguna: yang aktif dulu, lalu urut nama (urutan server).
  Future<List<ManagedUser>> fetchUsers();

  /// Melempar [DuplicateEmailException] bila email sudah dipakai.
  Future<ManagedUser> create(NewUserInput input);

  /// Hanya field yang diberikan yang diubah. Melempar [UserNotFoundException]
  /// atau [SelfLockoutException].
  Future<ManagedUser> update(String id, {String? name, UserRole? role, bool? isActive});

  /// Reset kata sandi oleh admin; semua sesi pengguna itu berakhir.
  /// Melempar [UserNotFoundException].
  Future<void> resetPassword(String id, String newPassword);
}
