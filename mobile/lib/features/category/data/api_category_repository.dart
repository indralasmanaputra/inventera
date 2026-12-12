import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../domain/category.dart';

/// Kategori dari backend Inventera (`/categories`). Tambah/ubah/hapus khusus
/// admin; server membalas 403 untuk staf.
///
/// Galat server sudah dipetakan [ApiClient] ke [DuplicateCategoryException],
/// [CategoryInUseException], dan [CategoryNotFoundException]. Setiap
/// penulisan yang berhasil memberi sinyal [changes] dan memanggil
/// [onChanged] — dipakai agar Inventaris memuat ulang nama kategori barang.
class ApiCategoryRepository extends ChangeNotifier implements CategoryRepository {
  ApiCategoryRepository({required this.client, this.onChanged});

  final ApiClient client;
  final VoidCallback? onChanged;

  @override
  Listenable get changes => this;

  @override
  Future<List<ProductCategory>> fetchCategories() async {
    final json = await client.get('/categories');
    final items = json is Map<String, dynamic> ? json['items'] : null;
    if (items is! List) throw const InvalidResponseException();
    return [for (final c in items) parseCategory(c)];
  }

  @override
  Future<ProductCategory> create(String name) async {
    final json = await client.post('/categories', body: {'name': name.trim()});
    return _changed(parseCategory(_category(json)));
  }

  @override
  Future<ProductCategory> rename(String id, String name) async {
    final json = await client.put(_path(id), body: {'name': name.trim()});
    return _changed(parseCategory(_category(json)));
  }

  @override
  Future<void> delete(String id) async {
    await client.delete(_path(id));
    _changed(null);
  }

  T _changed<T>(T value) {
    notifyListeners();
    onChanged?.call();
    return value;
  }

  /// JSON `{ id, name }` dari server (lihat backend `product.mapper.js` → toCategory).
  static ProductCategory parseCategory(Object? json) {
    if (json is! Map || json['id'] == null || json['name'] is! String) throw const InvalidResponseException();
    return ProductCategory(id: json['id'].toString(), name: json['name'] as String);
  }

  static Object? _category(Object? json) => json is Map<String, dynamic> ? json['category'] : null;

  static String _path(String id) => '/categories/${Uri.encodeComponent(id)}';
}
