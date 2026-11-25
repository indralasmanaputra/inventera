import '../domain/auth_repository.dart';

/// Autentikasi mode demo: tidak ada akun, token, atau penyimpanan sesi.
///
/// [currentUser] selalu `null` (tidak ada data akun tiruan). [signOut] tidak
/// perlu menghapus apa pun karena belum ada sesi; navigasi ke halaman Masuk
/// dilakukan oleh pemanggil. Data inventaris di memori tidak ikut terhapus.
class DemoAuthRepository implements AuthRepository {
  const DemoAuthRepository();

  @override
  bool get isDemo => true;

  @override
  AuthUser? get currentUser => null;

  @override
  Future<void> signOut() async {}
}
