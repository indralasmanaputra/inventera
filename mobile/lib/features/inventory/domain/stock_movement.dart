/// Catatan pergerakan stok.
///
/// Disimpan terpisah dari barang dan menyimpan salinan nama/satuan barang,
/// sehingga riwayat tetap utuh walaupun barangnya sudah dihapus.
library;

enum StockMovementType {
  /// Barang baru ditambahkan (jumlah = stok awal).
  created,

  /// Stok masuk.
  inbound,

  /// Stok keluar.
  outbound,

  /// Barang dihapus dari inventaris (jumlah = sisa stok saat dihapus).
  removed,
}

class StockMovement {
  const StockMovement({
    required this.id,
    required this.itemId,
    required this.itemName,
    required this.unit,
    required this.type,
    required this.quantity,
    required this.time,
    this.note,
  });

  final String id;
  final String itemId;

  /// Nama barang saat pergerakan terjadi.
  final String itemName;
  final String unit;
  final StockMovementType type;

  /// Selalu positif; arah ditentukan oleh [type].
  final int quantity;
  final DateTime time;
  final String? note;

  /// Pergerakan yang menambah stok fisik (untuk grafik "Masuk").
  bool get isIncoming => type == StockMovementType.created || type == StockMovementType.inbound;
}
