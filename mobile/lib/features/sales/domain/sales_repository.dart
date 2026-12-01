/// Kontrak sumber data penjualan.
///
/// UI hanya bergantung pada [SalesRepository]; implementasi API dapat
/// menggantikan repository memori tanpa mengubah widget.
library;

import 'package:flutter/foundation.dart';

import 'cart.dart';
import 'sale.dart';

/// Checkout dengan keranjang kosong.
class EmptyCartException implements Exception {
  const EmptyCartException();
  @override
  String toString() => 'Keranjang masih kosong.';
}

/// Barang di keranjang sudah tidak ada di inventaris (mungkin sudah dihapus).
class SaleItemNotFoundException implements Exception {
  const SaleItemNotFoundException({required this.itemId, required this.itemName});
  final String itemId;

  /// Nama barang seperti yang tercatat di keranjang.
  final String itemName;
  @override
  String toString() => '$itemName sudah tidak ada di inventaris.';
}

/// Stok salah satu barang tidak mencukupi saat checkout.
class SaleInsufficientStockException implements Exception {
  const SaleInsufficientStockException({
    required this.itemId,
    required this.itemName,
    required this.requested,
    required this.available,
  });
  final String itemId;
  final String itemName;
  final int requested;
  final int available;
  @override
  String toString() => 'Stok $itemName tidak mencukupi (diminta $requested, tersedia $available).';
}

abstract interface class SalesRepository {
  /// `true` bila data berasal dari contoh lokal, bukan server.
  bool get isDemo;

  /// Memberi sinyal setiap kali transaksi baru tersimpan.
  Listenable get changes;

  /// Riwayat transaksi, terbaru lebih dulu.
  Future<List<Sale>> fetchSales();

  /// `null` bila transaksi tidak ada.
  Future<Sale?> fetchSale(String id);

  /// Menyimpan transaksi dari [cart] dan mengurangi stok setiap barangnya.
  ///
  /// Semua barang divalidasi terhadap data inventaris TERBARU sebelum stok
  /// diubah; bila satu barang gagal, tidak ada stok yang berubah dan tidak ada
  /// transaksi yang tersimpan. Harga, nama, SKU, dan satuan disimpan sebagai
  /// snapshot data terbaru tersebut.
  ///
  /// Melempar [EmptyCartException], [SaleItemNotFoundException], atau
  /// [SaleInsufficientStockException].
  Future<Sale> checkout(Cart cart, {String? note});
}
