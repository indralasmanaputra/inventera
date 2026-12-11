import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../domain/cart.dart';
import '../domain/sale.dart';
import '../domain/sales_repository.dart';

/// Teks halaman Penjualan, termasuk pesan galat checkout dalam Bahasa Indonesia.
abstract final class SalesLabels {
  /// `3, 1287000` → `3 barang • Rp 1.287.000`
  static String cartSummary(int quantity, int total) =>
      '${AppFormatters.number(quantity)} barang • ${AppFormatters.rupiah(total)}';

  /// Isi dialog konfirmasi checkout.
  static String confirmMessage(int quantity, int total) =>
      '${AppFormatters.number(quantity)} barang dengan total ${AppFormatters.rupiah(total)}. '
      'Stok barang akan dikurangi setelah transaksi disimpan.';

  /// Snackbar setelah checkout berhasil.
  static String saved(Sale sale) => 'Transaksi ${sale.number} tersimpan • ${AppFormatters.rupiah(sale.total)}.';

  /// Pesan galat checkout yang jelas untuk pengguna.
  static String checkoutError(Object error) => switch (error) {
    EmptyCartException() => 'Keranjang masih kosong. Tambahkan barang terlebih dahulu.',
    SaleItemNotFoundException(:final itemName) =>
      '$itemName sudah dihapus dari inventaris dan dikeluarkan dari keranjang.',
    SaleInsufficientStockException(:final itemName, :final requested, :final available) =>
      'Stok $itemName tidak mencukupi (diminta ${AppFormatters.number(requested)}, '
          'tersedia ${AppFormatters.number(available)}). Keranjang sudah disesuaikan dengan stok terbaru.',
    // Hasil tidak pasti: kirim ulang keranjang yang sama memakai Idempotency-Key yang sama.
    NetworkException() =>
      'Koneksi ke server terputus — status transaksi belum pasti. Tekan simpan lagi; '
          'transaksi yang sama tidak akan tercatat dua kali.',
    ApiException(:final message) => message,
    _ => 'Transaksi gagal disimpan. Periksa keranjang lalu coba lagi.',
  };

  /// Pesan saat barang tidak bisa ditambahkan lagi karena batas stok.
  static String stockLimit(String itemName, int stock, String unit) =>
      'Jumlah $itemName di keranjang sudah mencapai stok (${AppFormatters.quantity(stock, unit)}).';

  /// Pesan satu penyesuaian keranjang.
  static String adjustment(CartAdjustment a) => switch (a.type) {
    CartAdjustmentType.removedDeleted => '${a.itemName} dihapus dari inventaris dan dikeluarkan dari keranjang.',
    CartAdjustmentType.removedOutOfStock => 'Stok ${a.itemName} habis dan dikeluarkan dari keranjang.',
    CartAdjustmentType.quantityReduced =>
      'Jumlah ${a.itemName} diturunkan menjadi ${AppFormatters.number(a.to ?? 0)} sesuai stok tersedia.',
    CartAdjustmentType.priceChanged => 'Harga ${a.itemName} diperbarui menjadi ${AppFormatters.rupiah(a.to ?? 0)}.',
  };

  /// Ringkasan beberapa penyesuaian: pesan pertama + jumlah sisanya.
  static String adjustments(List<CartAdjustment> list) {
    if (list.isEmpty) return '';
    final first = adjustment(list.first);
    if (list.length == 1) return first;
    return '$first Ada ${list.length - 1} penyesuaian lain di keranjang.';
  }
}
