/// Keranjang penjualan — logika murni tanpa UI maupun repository.
///
/// [Cart] bersifat immutable: setiap operasi mengembalikan keranjang baru,
/// sehingga mudah dipakai dengan `setState` dan mudah diuji.
library;

import '../../inventory/domain/inventory_item.dart';
import 'sale.dart';

/// Barang dengan stok 0 tidak bisa dimasukkan ke keranjang.
class ItemOutOfStockException implements Exception {
  const ItemOutOfStockException(this.itemName);
  final String itemName;
  @override
  String toString() => 'Stok $itemName habis.';
}

/// Barang tersebut tidak ada di keranjang.
class CartItemNotFoundException implements Exception {
  const CartItemNotFoundException(this.itemId);
  final String itemId;
  @override
  String toString() => 'Barang tidak ada di keranjang.';
}

/// Jenis penyesuaian keranjang saat diselaraskan dengan data inventaris terbaru.
enum CartAdjustmentType {
  /// Barang sudah dihapus dari inventaris → dikeluarkan dari keranjang.
  removedDeleted,

  /// Stok barang menjadi 0 → dikeluarkan dari keranjang.
  removedOutOfStock,

  /// Stok kurang dari jumlah di keranjang → jumlah diturunkan sebesar stok.
  quantityReduced,

  /// Harga jual berubah → harga keranjang mengikuti harga terbaru.
  priceChanged,
}

/// Satu penyesuaian hasil [Cart.syncWith].
///
/// [from]/[to] berisi jumlah (untuk [CartAdjustmentType.quantityReduced]) atau
/// harga (untuk [CartAdjustmentType.priceChanged]); `null` untuk jenis lain.
class CartAdjustment {
  const CartAdjustment({required this.itemId, required this.itemName, required this.type, this.from, this.to});

  final String itemId;

  /// Nama terbaru bila barang masih ada, selain itu nama yang tercatat di keranjang.
  final String itemName;
  final CartAdjustmentType type;
  final int? from;
  final int? to;
}

/// Hasil [Cart.syncWith].
class CartSyncResult {
  const CartSyncResult(this.cart, this.adjustments);

  final Cart cart;

  /// Penyesuaian yang perlu diberitahukan ke pengguna (urut sesuai baris keranjang).
  final List<CartAdjustment> adjustments;
}

/// Satu baris keranjang: data barang terakhir yang diketahui + jumlah.
class CartLine {
  const CartLine({required this.item, required this.quantity});

  final InventoryItem item;

  /// Selalu 1 … [InventoryItem.stock].
  final int quantity;

  /// Harga jual satuan × jumlah (Rupiah).
  int get subtotal => item.unitPrice * quantity;
}

class Cart {
  const Cart() : _lines = const [];

  const Cart._(this._lines);

  /// Urutan baris = urutan barang pertama kali ditambahkan.
  final List<CartLine> _lines;

  List<CartLine> get lines => List.unmodifiable(_lines);

  bool get isEmpty => _lines.isEmpty;
  bool get isNotEmpty => _lines.isNotEmpty;

  /// Banyaknya barang berbeda.
  int get lineCount => _lines.length;

  /// Σ jumlah semua baris.
  int get totalQuantity => _lines.fold(0, (sum, l) => sum + l.quantity);

  /// Σ subtotal semua baris (Rupiah).
  int get total => _lines.fold(0, (sum, l) => sum + l.subtotal);

  /// Jumlah [itemId] di keranjang, atau 0 bila tidak ada.
  int quantityOf(String itemId) {
    final index = _indexOf(itemId);
    return index < 0 ? 0 : _lines[index].quantity;
  }

  /// Menambahkan [quantity] buah [item]. Barang yang sudah ada digabung, dan
  /// data barangnya diganti dengan [item] (harga & stok terbaru).
  ///
  /// - [ArgumentError] bila [quantity] < 1.
  /// - [ItemOutOfStockException] bila stok [item] 0.
  /// - [InsufficientStockException] bila total jumlah melebihi stok.
  Cart add(InventoryItem item, {int quantity = 1}) {
    _ensurePositive(quantity);
    if (item.stock <= 0) throw ItemOutOfStockException(item.name);
    final index = _indexOf(item.id);
    final merged = (index < 0 ? 0 : _lines[index].quantity) + quantity;
    _ensureWithinStock(item, merged);
    final line = CartLine(item: item, quantity: merged);
    if (index < 0) return Cart._([..._lines, line]);
    return Cart._([..._lines]..[index] = line);
  }

  /// Mengganti jumlah [itemId] menjadi [quantity].
  ///
  /// - [CartItemNotFoundException] bila barang tidak ada di keranjang.
  /// - [ArgumentError] bila [quantity] < 1 (gunakan [remove] untuk menghapus).
  /// - [InsufficientStockException] bila [quantity] melebihi stok.
  Cart setQuantity(String itemId, int quantity) {
    final index = _indexOf(itemId);
    if (index < 0) throw CartItemNotFoundException(itemId);
    _ensurePositive(quantity);
    final item = _lines[index].item;
    _ensureWithinStock(item, quantity);
    return Cart._([..._lines]..[index] = CartLine(item: item, quantity: quantity));
  }

  /// Menghapus [itemId]; tidak berpengaruh bila barang tidak ada.
  Cart remove(String itemId) => Cart._([
    for (final l in _lines)
      if (l.item.id != itemId) l,
  ]);

  /// Keranjang kosong.
  Cart clear() => const Cart();

  /// Menyelaraskan keranjang dengan daftar barang terbaru dari inventaris,
  /// agar total yang terlihat sama dengan total saat checkout.
  ///
  /// Data barang (nama, SKU, harga, stok) diganti dengan versi terbaru. Barang
  /// yang dihapus atau stoknya 0 dikeluarkan, jumlah di atas stok diturunkan.
  /// Perubahan nama/SKU tanpa perubahan harga tidak dilaporkan.
  CartSyncResult syncWith(Iterable<InventoryItem> latest) {
    final byId = {for (final i in latest) i.id: i};
    final lines = <CartLine>[];
    final adjustments = <CartAdjustment>[];
    for (final line in _lines) {
      final old = line.item;
      final item = byId[old.id];
      if (item == null) {
        adjustments.add(CartAdjustment(itemId: old.id, itemName: old.name, type: CartAdjustmentType.removedDeleted));
        continue;
      }
      if (item.stock <= 0) {
        adjustments.add(
          CartAdjustment(itemId: item.id, itemName: item.name, type: CartAdjustmentType.removedOutOfStock),
        );
        continue;
      }
      if (item.unitPrice != old.unitPrice) {
        adjustments.add(
          CartAdjustment(
            itemId: item.id,
            itemName: item.name,
            type: CartAdjustmentType.priceChanged,
            from: old.unitPrice,
            to: item.unitPrice,
          ),
        );
      }
      var quantity = line.quantity;
      if (quantity > item.stock) {
        adjustments.add(
          CartAdjustment(
            itemId: item.id,
            itemName: item.name,
            type: CartAdjustmentType.quantityReduced,
            from: quantity,
            to: item.stock,
          ),
        );
        quantity = item.stock;
      }
      lines.add(CartLine(item: item, quantity: quantity));
    }
    return CartSyncResult(Cart._(lines), adjustments);
  }

  /// Snapshot baris untuk disimpan sebagai [Sale].
  List<SaleLine> toSaleLines() => [for (final l in _lines) SaleLine.fromItem(l.item, l.quantity)];

  int _indexOf(String itemId) => _lines.indexWhere((l) => l.item.id == itemId);

  static void _ensurePositive(int quantity) {
    if (quantity < 1) throw ArgumentError.value(quantity, 'quantity', 'minimal 1');
  }

  static void _ensureWithinStock(InventoryItem item, int quantity) {
    if (quantity > item.stock) throw InsufficientStockException(item.stock);
  }
}
