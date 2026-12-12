import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../domain/managed_user.dart';

/// Pengguna dari backend Inventera (`/users`) — seluruhnya khusus admin;
/// server membalas 403 untuk staf.
///
/// Galat server sudah dipetakan [ApiClient] ke [DuplicateEmailException],
/// [UserNotFoundException], dan [SelfLockoutException]. Setiap penulisan yang
/// berhasil memberi sinyal [changes].
class ApiUserRepository extends ChangeNotifier implements UserRepository {
  ApiUserRepository({required this.client});

  final ApiClient client;

  @override
  Listenable get changes => this;

  @override
  Future<List<ManagedUser>> fetchUsers() async {
    final json = await client.get('/users');
    final items = json is Map<String, dynamic> ? json['items'] : null;
    if (items is! List) throw const InvalidResponseException();
    return [for (final u in items) parseUser(u)];
  }

  @override
  Future<ManagedUser> create(NewUserInput input) async {
    final json = await client.post(
      '/users',
      body: {
        'name': input.name.trim(),
        'email': input.email.trim().toLowerCase(),
        'password': input.password,
        'role': input.role.value,
      },
    );
    return _changed(parseUser(_user(json)));
  }

  @override
  Future<ManagedUser> update(String id, {String? name, UserRole? role, bool? isActive}) async {
    final json = await client.put(
      _path(id),
      body: {'name': ?name?.trim(), 'role': ?role?.value, 'isActive': ?isActive},
    );
    return _changed(parseUser(_user(json)));
  }

  @override
  Future<void> resetPassword(String id, String newPassword) async {
    await client.put('${_path(id)}/password', body: {'newPassword': newPassword});
    // Daftar tidak berubah (kata sandi tidak ditampilkan): tanpa sinyal.
  }

  T _changed<T>(T value) {
    notifyListeners();
    return value;
  }

  /// JSON `{ id, name, email, role, isActive, photoUrl }` (lihat backend `user.mapper.js` → toManagedUser).
  static ManagedUser parseUser(Object? json) {
    if (json is! Map) throw const InvalidResponseException();
    final id = json['id'];
    final name = json['name'];
    final email = json['email'];
    final role = UserRole.fromValue(json['role']);
    final isActive = json['isActive'];
    if (id == null || name is! String || email is! String || role == null || isActive is! bool) {
      throw const InvalidResponseException();
    }
    final photoUrl = json['photoUrl'];
    return ManagedUser(
      id: id.toString(),
      name: name,
      email: email,
      role: role,
      isActive: isActive,
      photoUrl: photoUrl is String && photoUrl.isNotEmpty ? photoUrl : null,
    );
  }

  static Object? _user(Object? json) => json is Map<String, dynamic> ? json['user'] : null;

  static String _path(String id) => '/users/${Uri.encodeComponent(id)}';
}
