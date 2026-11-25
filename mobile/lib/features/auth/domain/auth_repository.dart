/// Kontrak autentikasi dan data pengguna yang sedang masuk.
///
/// UI hanya bergantung pada [AuthRepository]; saat backend siap, implementasi
/// berbasis API menyediakan [AuthRepository.currentUser] asli dan menghapus
/// token di [AuthRepository.signOut] tanpa mengubah widget.
library;

/// Pengguna yang masuk dengan akun server.
class AuthUser {
  const AuthUser({required this.id, required this.name, required this.email, this.role});

  final String id;
  final String name;
  final String email;

  /// Peran di gudang, mis. "Manajer Gudang"; `null` bila server tidak mengirimnya.
  final String? role;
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
