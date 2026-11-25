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

  /// Path aset foto; `null` → tampilkan placeholder.
  final String? imagePath;

  StockStatus get status {
    if (stock <= 0) return StockStatus.out;
    if (stock <= minStock) return StockStatus.low;
    return StockStatus.available;
  }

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
  );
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
