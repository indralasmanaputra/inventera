/// Model transaksi penjualan.
///
/// Setiap baris menyimpan SALINAN (snapshot) nama, SKU, satuan, dan harga jual
/// barang pada saat transaksi, sehingga riwayat tidak berubah walaupun barang
/// kemudian diubah atau dihapus dari inventaris — sama seperti [StockMovement]
/// yang menyimpan salinan nama/satuan barang. Pengecualian: [SaleLine.photoUrl]
/// adalah foto barang SAAT INI (bukan snapshot).
library;

import '../../inventory/domain/inventory_item.dart';

/// Satu baris barang dalam transaksi.
class SaleLine {
  const SaleLine({
    required this.itemId,
    required this.itemName,
    required this.sku,
    required this.unit,
    required this.unitPrice,
    required this.quantity,
    this.photoUrl,
  });

  /// Snapshot dari [item] dengan harga jual ([InventoryItem.unitPrice]) saat ini.
  ///
  /// Melempar [ArgumentError] bila [quantity] kurang dari 1.
  factory SaleLine.fromItem(InventoryItem item, int quantity) {
    if (quantity < 1) throw ArgumentError.value(quantity, 'quantity', 'minimal 1');
    return SaleLine(
      itemId: item.id,
      itemName: item.name,
      sku: item.sku,
      unit: item.unit,
      unitPrice: item.unitPrice,
      quantity: quantity,
      photoUrl: item.photoUrl,
    );
  }

  /// Id barang di inventaris (barangnya mungkin sudah dihapus).
  final String itemId;

  /// Nama barang saat transaksi.
  final String itemName;

  /// SKU saat transaksi.
  final String sku;

  /// Satuan saat transaksi, mis. `unit`, `rol`.
  final String unit;

  /// Harga jual satuan saat transaksi (Rupiah).
  final int unitPrice;

  /// Jumlah terjual, selalu ≥ 1.
  final int quantity;

  /// Foto barang SAAT INI (bukan snapshot); `null` bila barang tanpa foto
  /// atau sudah dihapus.
  final String? photoUrl;

  /// [unitPrice] × [quantity] (Rupiah).
  int get subtotal => unitPrice * quantity;
}

/// Transaksi penjualan yang sudah disimpan.
///
/// [id] dan [number] dibuat oleh repository penjualan; domain hanya
/// menyediakan format nomor lewat [formatNumber].
class Sale {
  /// Melempar [ArgumentError] bila [lines] kosong.
  Sale({required this.id, required this.number, required this.time, required List<SaleLine> lines, this.note})
    : lines = List.unmodifiable(lines) {
    if (lines.isEmpty) throw ArgumentError.value(lines, 'lines', 'transaksi minimal berisi satu barang');
  }

  /// Id internal transaksi.
  final String id;

  /// Nomor transaksi yang tampil ke pengguna, mis. `TRX-20261124-0001`.
  final String number;

  /// Tanggal dan jam transaksi.
  final DateTime time;

  /// Baris barang (tidak bisa diubah).
  final List<SaleLine> lines;

  /// Catatan opsional.
  final String? note;

  /// Σ subtotal semua baris (Rupiah).
  int get total => lines.fold(0, (sum, l) => sum + l.subtotal);

  /// Σ jumlah barang (semua satuan dijumlahkan).
  int get totalQuantity => lines.fold(0, (sum, l) => sum + l.quantity);

  /// `DateTime(2026, 11, 24), 1` → `TRX-20261124-0001`.
  ///
  /// [sequence] adalah urutan transaksi pada hari tersebut, mulai dari 1.
  static String formatNumber(DateTime time, int sequence) {
    if (sequence < 1) throw ArgumentError.value(sequence, 'sequence', 'minimal 1');
    String pad(int n, int width) => n.toString().padLeft(width, '0');
    return 'TRX-${pad(time.year, 4)}${pad(time.month, 2)}${pad(time.day, 2)}-${pad(sequence, 4)}';
  }
}
