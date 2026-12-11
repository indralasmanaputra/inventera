/// Model barang inventaris dan kontrak sumber datanya.
///
/// UI hanya bergantung pada [InventoryRepository]; implementasi API dapat
/// menggantikan repository memori tanpa mengubah widget.
library;

import 'package:flutter/foundation.dart';

import 'stock_movement.dart';

/// Status stok, dihitung otomatis dari [InventoryItem.stock] dan
/// [InventoryItem.minStock].
enum StockStatus {
  /// Stok di atas batas minimum.
  available,

  /// Stok > 0 tetapi ≤ batas minimum.
  low,

  /// Stok 0.
  out,
}

class InventoryItem {
  const InventoryItem({
    required this.id,
    required this.name,
    required this.sku,
    required this.category,
    required this.stock,
    required this.unit,
    required this.minStock,
    required this.unitPrice,
    required this.purchasePrice,
    this.barcode,
    this.description,
    this.imagePath,
    this.photoBytes,
    this.photoUrl,
  });

  final String id;
  final String name;
  final String sku;
  final String category;
  final int stock;

  /// Satuan, mis. `unit`, `rol`, `pcs`.
  final String unit;

  /// Batas minimum; stok pada atau di bawah nilai ini dianggap menipis.
  final int minStock;

  /// Harga jual satuan (Rupiah).
  final int unitPrice;

  /// Harga beli satuan (Rupiah) — dasar perhitungan nilai aset.
  final int purchasePrice;

  /// Kode barcode (EAN/UPC), opsional.
  final String? barcode;
  final String? description;

  /// Path aset foto (barang demo); `null` → tidak ada foto aset.
  final String? imagePath;

  /// Foto unggahan pengguna (bytes di memori); `null` → tidak ada foto unggahan.
  ///
  /// Diatur hanya lewat [InventoryItemInput.photo] saat tambah/ubah barang.
  /// Bila keduanya ada, foto unggahan diutamakan; namun repository memori
  /// mengosongkan [imagePath] saat foto diganti agar tidak terjadi konflik.
  final Uint8List? photoBytes;

  /// URL foto di server (barang dari API); `null` → tidak ada foto server.
  /// Diatur oleh repository API, bukan oleh pengguna.
  final String? photoUrl;

  StockStatus get status {
    if (stock <= 0) return StockStatus.out;
    if (stock <= minStock) return StockStatus.low;
    return StockStatus.available;
  }

  /// Salinan dengan stok baru; data lain — termasuk [imagePath] dan
  /// [photoBytes] — selalu dipertahankan.
  ///
  /// Sengaja tidak menerima parameter foto: dengan `copyWith` berparameter
  /// nullable, "tidak diubah" dan "dihapus" sama-sama bernilai `null`.
  /// Perubahan foto dilakukan lewat [InventoryItemInput.photo].
  InventoryItem copyWith({int? stock}) => InventoryItem(
    id: id,
    name: name,
    sku: sku,
    category: category,
    stock: stock ?? this.stock,
    unit: unit,
    minStock: minStock,
    unitPrice: unitPrice,
    purchasePrice: purchasePrice,
    barcode: barcode,
    description: description,
    imagePath: imagePath,
    photoBytes: photoBytes,
    photoUrl: photoUrl,
  );
}

/// Perubahan foto barang saat tambah/ubah (tiga keadaan).
///
/// - [PhotoChange.keep] — pertahankan foto yang ada (barang baru: tanpa foto).
/// - [PhotoChange.replace] — ganti dengan foto unggahan baru; foto aset lama dihapus.
/// - [PhotoChange.remove] — hapus foto unggahan maupun foto aset.
sealed class PhotoChange {
  const PhotoChange();

  const factory PhotoChange.keep() = KeepPhoto;

  /// Melempar [ArgumentError] bila [bytes] kosong.
  factory PhotoChange.replace(Uint8List bytes) = ReplacePhoto;

  const factory PhotoChange.remove() = RemovePhoto;
}

final class KeepPhoto extends PhotoChange {
  const KeepPhoto();
}

final class ReplacePhoto extends PhotoChange {
  ReplacePhoto(this.bytes) {
    if (bytes.isEmpty) throw ArgumentError.value(bytes, 'bytes', 'foto tidak boleh kosong');
  }

  final Uint8List bytes;
}

final class RemovePhoto extends PhotoChange {
  const RemovePhoto();
}

/// Data yang diisi pengguna saat menambah atau mengubah barang (sudah valid).
class InventoryItemInput {
  const InventoryItemInput({
    required this.name,
    required this.sku,
    required this.category,
    required this.unit,
    required this.stock,
    required this.minStock,
    required this.purchasePrice,
    required this.unitPrice,
    this.barcode,
    this.description,
    this.photo = const PhotoChange.keep(),
    this.expectedStock,
  });

  final String name;
  final String sku;
  final String category;
  final String unit;
  final int stock;
  final int minStock;
  final int purchasePrice;
  final int unitPrice;
  final String? barcode;
  final String? description;

  /// Bawaan [PhotoChange.keep] agar pemanggil yang belum mengenal foto tidak
  /// menghapus foto lama tanpa sengaja saat mengubah barang.
  final PhotoChange photo;

  /// Stok barang saat form Ubah dibuka. Server menolak perubahan
  /// ([StockConflictException]) bila stok sudah berubah sejak itu, agar
  /// perubahan stok pihak lain tidak tertimpa. Diabaikan saat tambah barang
  /// dan oleh repository memori.
  final int? expectedStock;
}

/// Arah penyesuaian stok dari bottom sheet "Sesuaikan Stok".
enum StockAdjustment { inbound, outbound }

/// SKU sudah dipakai barang lain.
class DuplicateSkuException implements Exception {
  const DuplicateSkuException(this.sku);
  final String sku;
  @override
  String toString() => 'SKU $sku sudah digunakan barang lain.';
}

/// Barang dengan id tersebut tidak ada (mungkin sudah dihapus).
class InventoryItemNotFoundException implements Exception {
  const InventoryItemNotFoundException(this.id);
  final String id;
  @override
  String toString() => 'Barang tidak ditemukan.';
}

/// Stok keluar melebihi stok yang tersedia.
class InsufficientStockException implements Exception {
  const InsufficientStockException(this.available);
  final int available;
  @override
  String toString() => 'Stok tidak mencukupi (tersedia $available).';
}

/// Barcode sudah dipakai barang lain.
class DuplicateBarcodeException implements Exception {
  const DuplicateBarcodeException(this.barcode);
  final String barcode;
  @override
  String toString() => 'Barcode $barcode sudah digunakan barang lain.';
}

/// Stok barang sudah diubah pihak lain sejak form Ubah dibuka.
class StockConflictException implements Exception {
  const StockConflictException(this.currentStock);
  final int currentStock;
  @override
  String toString() =>
      'Stok barang sudah berubah menjadi $currentStock sejak form dibuka. Muat ulang data lalu coba lagi.';
}

/// Data barang sudah tersimpan, tetapi perubahan fotonya gagal (mis. koneksi
/// putus saat unggah). [item] adalah data yang tersimpan; jangan kirim ulang
/// form tambah karena barangnya sudah ada.
class PhotoSaveFailedException implements Exception {
  const PhotoSaveFailedException(this.item, this.reason);
  final InventoryItem item;
  final String reason;
  @override
  String toString() => 'Data ${item.name} tersimpan, tetapi foto gagal disimpan: $reason';
}

/// Kemampuan tambahan sumber data inventaris server: daftar kategori dan
/// pencarian barang dari kode pindaian.
///
/// Dipisah dari [InventoryRepository] agar implementasi lain (memori, data
/// uji) tidak wajib menyediakannya; UI memeriksa `repository is InventoryCatalog`.
abstract interface class InventoryCatalog {
  /// Nama kategori yang tersedia, sesuai urutan server.
  Future<List<String>> fetchCategories();

  /// Barang dengan barcode atau SKU [code]; `null` bila tidak ada.
  Future<InventoryItem?> findByCode(String code);
}

abstract interface class InventoryRepository {
  /// `true` bila data berasal dari contoh lokal, bukan server.
  bool get isDemo;

  /// Memberi sinyal setiap kali data barang atau riwayat berubah.
  Listenable get changes;

  Future<List<InventoryItem>> fetchItems();

  /// `null` bila barang tidak ada.
  Future<InventoryItem?> fetchItem(String id);

  /// Melempar [DuplicateSkuException] bila SKU sudah dipakai.
  Future<InventoryItem> create(InventoryItemInput input);

  /// Melempar [InventoryItemNotFoundException] atau [DuplicateSkuException].
  Future<InventoryItem> update(String id, InventoryItemInput input);

  /// Menghapus barang; riwayat pergerakannya tetap disimpan.
  Future<void> delete(String id);

  /// Melempar [InsufficientStockException] bila stok keluar melebihi stok.
  Future<InventoryItem> adjustStock(String id, {required StockAdjustment type, required int quantity, String? note});

  /// Riwayat terbaru lebih dulu; [itemId] membatasi ke satu barang.
  Future<List<StockMovement>> fetchMovements({String? itemId});
}
