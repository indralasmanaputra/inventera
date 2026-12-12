/// Kategori barang dan kontrak pengelolaannya (khusus admin).
///
/// Kategori dirujuk barang lewat id di server, jadi mengganti nama kategori
/// langsung tercermin di semua barangnya.
library;

import 'package:flutter/foundation.dart';

@immutable
class ProductCategory {
  const ProductCategory({required this.id, required this.name});

  final String id;
  final String name;

  @override
  bool operator ==(Object other) => other is ProductCategory && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => 'ProductCategory($id, $name)';
}

/// Nama sudah dipakai kategori lain (tanpa membedakan huruf besar/kecil).
class DuplicateCategoryException implements Exception {
  const DuplicateCategoryException(this.name);
  final String name;
  @override
  String toString() => 'Kategori "$name" sudah ada.';
}

/// Kategori masih dirujuk barang, sehingga tidak dapat dihapus.
///
/// [productCount] = barang aktif; [deletedProductCount] = barang yang sudah
/// dihapus tetapi riwayatnya tetap merujuk kategori ini.
class CategoryInUseException implements Exception {
  const CategoryInUseException({this.message, this.productCount = 0, this.deletedProductCount = 0});

  /// Pesan dari server (sudah berbahasa Indonesia); `null` → pesan bawaan.
  final String? message;
  final int productCount;
  final int deletedProductCount;

  @override
  String toString() =>
      message ??
      (productCount > 0
          ? 'Kategori masih dipakai $productCount barang. Pindahkan barang tersebut ke kategori lain sebelum menghapus.'
          : 'Kategori masih tercatat pada barang yang sudah dihapus, sehingga tidak dapat dihapus.');
}

/// Kategori dengan id tersebut tidak ada (mungkin sudah dihapus admin lain).
class CategoryNotFoundException implements Exception {
  const CategoryNotFoundException(this.id);
  final String id;
  @override
  String toString() => 'Kategori tidak ditemukan.';
}

/// Aturan nama kategori — sama dengan `category.validator.js` di backend.
abstract final class CategoryValidator {
  /// Sama dengan `categories.name VARCHAR(50)`.
  static const int nameMax = 50;

  /// Pesan galat untuk [name], atau `null` bila valid. Panjang dihitung
  /// setelah trim, per karakter (rune).
  static String? validateName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Nama kategori wajib diisi.';
    if (trimmed.runes.length > nameMax) return 'Nama kategori maksimal $nameMax karakter.';
    return null;
  }
}

abstract interface class CategoryRepository {
  /// Memberi sinyal setiap kali kategori ditambah, diubah, atau dihapus.
  Listenable get changes;

  /// Semua kategori, sesuai urutan server.
  Future<List<ProductCategory>> fetchCategories();

  /// Melempar [DuplicateCategoryException] bila nama sudah dipakai.
  Future<ProductCategory> create(String name);

  /// Melempar [DuplicateCategoryException] atau [CategoryNotFoundException].
  Future<ProductCategory> rename(String id, String name);

  /// Melempar [CategoryInUseException] bila masih dipakai barang, atau
  /// [CategoryNotFoundException].
  Future<void> delete(String id);
}
