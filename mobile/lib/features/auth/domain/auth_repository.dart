/// Kontrak autentikasi dan data pengguna yang sedang masuk.
///
/// UI hanya bergantung pada [AuthRepository]; saat backend siap, implementasi
/// berbasis API menyediakan [AuthRepository.currentUser] asli dan menghapus
/// token di [AuthRepository.signOut] tanpa mengubah widget.
library;

import 'package:flutter/foundation.dart';

/// Pengguna yang masuk dengan akun server.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    this.role,
    this.isAdmin = false,
    this.photoUrl,
  });

  final String id;
  final String name;
  final String email;

  /// Peran di gudang, mis. "Manajer Gudang"; `null` bila server tidak mengirimnya.
  final String? role;

  /// `true` bila peran server `admin` — membuka fitur khusus admin (mis.
  /// Kelola Kategori). Server tetap memeriksa peran di setiap permintaan.
  final bool isAdmin;

  /// URL foto profil (`Image.network`); `null` bila belum ada foto.
  final String? photoUrl;
}

/// Kata sandi lama yang dimasukkan saat ganti kata sandi salah. Sesi tetap
/// berlaku (bukan [SessionExpiredException]).
class WrongPasswordException implements Exception {
  const WrongPasswordException([this.message = 'Kata sandi lama salah.']);
  final String message;
  @override
  String toString() => message;
}

/// Profil akun milik pengguna yang sedang masuk (mode server).
///
/// Dipisah dari [AuthRepository] agar mode demo (tanpa akun) tidak wajib
/// menyediakannya; UI memeriksa `auth is AccountRepository`. Setiap perubahan
/// memperbarui [AuthRepository.currentUser].
abstract interface class AccountRepository implements AuthRepository {
  /// Melempar [WrongPasswordException] bila [currentPassword] salah. Sesi lain
  /// pengguna ini di-logout oleh server; sesi saat ini tetap berlaku.
  Future<void> changePassword({required String currentPassword, required String newPassword});

  /// Mengganti foto profil (PNG/JPEG ≤ 5 MB, sudah divalidasi).
  Future<AuthUser> updatePhoto(Uint8List bytes);

  /// Menghapus foto profil. Idempoten.
  Future<AuthUser> removePhoto();
}

abstract interface class AuthRepository {
  /// `true` selama aplikasi berjalan tanpa autentikasi server (mode demo).
  bool get isDemo;

  /// Pengguna yang sedang masuk; `null` bila belum masuk dengan akun.
  AuthUser? get currentUser;

  /// Mengakhiri sesi. Hanya data sesi (token, profil) yang dihapus —
  /// data inventaris tidak disentuh.
  Future<void> signOut();
}

/// Autentikasi dengan sesi server: masuk, memulihkan sesi, dan memberi sinyal
/// saat sesi berubah (masuk, keluar, atau berakhir paksa).
///
/// Router memakai [changes] dan [isSignedIn] sebagai penjaga halaman. Dipisah
/// dari [AuthRepository] agar implementasi yang hanya-baca (demo, data uji)
/// tidak perlu berubah.
abstract interface class SessionAuthRepository implements AuthRepository {
  /// Memberi sinyal setiap kali [currentUser] berubah.
  Listenable get changes;

  /// `true` bila ada pengguna yang sedang masuk.
  bool get isSignedIn;

  /// Masuk dengan email & kata sandi. Melempar galat dari server (mis.
  /// kredensial salah) atau galat jaringan.
  Future<AuthUser> signIn({required String email, required String password, bool rememberMe = false});

  /// Memulihkan sesi tersimpan saat aplikasi dibuka. `null` bila tidak ada
  /// sesi yang valid atau server tidak dapat dihubungi.
  Future<AuthUser?> restoreSession();
}
