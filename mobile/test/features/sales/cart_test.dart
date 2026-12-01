import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/sales/domain/cart.dart';

InventoryItem _item({String id = 'a', String name = 'Barang A', int stock = 10, int unitPrice = 1000}) => InventoryItem(
  id: id,
  name: name,
  sku: 'SKU-${id.toUpperCase()}',
  category: 'Perlengkapan',
  stock: stock,
  unit: 'pcs',
  minStock: 2,
  unitPrice: unitPrice,
  purchasePrice: 500,
);

final _a = _item();
final _b = _item(id: 'b', name: 'Barang B', stock: 5, unitPrice: 18500);

void main() {
  group('keranjang kosong', () {
    test('tanpa baris dan total 0', () {
      const cart = Cart();
      expect(cart.isEmpty, isTrue);
      expect(cart.lineCount, 0);
      expect(cart.totalQuantity, 0);
      expect(cart.total, 0);
      expect(cart.quantityOf('a'), 0);
      expect(cart.toSaleLines(), isEmpty);
    });
  });

  group('menambahkan barang', () {
    test('menambah satu buah secara bawaan', () {
      final cart = const Cart().add(_a);
      expect(cart.isNotEmpty, isTrue);
      expect(cart.lineCount, 1);
      expect(cart.quantityOf('a'), 1);
      expect(cart.lines.single.item, same(_a));
    });

    test('menambah dengan jumlah tertentu, urutan sesuai penambahan pertama', () {
      final cart = const Cart().add(_b, quantity: 2).add(_a, quantity: 3);
      expect([for (final l in cart.lines) l.item.id], ['b', 'a']);
      expect(cart.quantityOf('b'), 2);
      expect(cart.quantityOf('a'), 3);
    });

    test('barang yang sama digabung, tidak menjadi baris baru', () {
      final cart = const Cart().add(_a, quantity: 2).add(_b).add(_a, quantity: 3);
      expect(cart.lineCount, 2);
      expect(cart.quantityOf('a'), 5);
      expect([for (final l in cart.lines) l.item.id], ['a', 'b']);
    });

    test('penggabungan memakai data barang terbaru', () {
      final updated = _item(unitPrice: 1200, stock: 20);
      final cart = const Cart().add(_a).add(updated);
      expect(cart.lines.single.item, same(updated));
      expect(cart.total, 2400);
    });

    test('jumlah kurang dari 1 ditolak', () {
      expect(() => const Cart().add(_a, quantity: 0), throwsArgumentError);
      expect(() => const Cart().add(_a, quantity: -1), throwsArgumentError);
    });

    test('keranjang lama tidak berubah (immutable)', () {
      const empty = Cart();
      final one = empty.add(_a);
      one.add(_a);
      expect(empty.isEmpty, isTrue);
      expect(one.quantityOf('a'), 1);
      expect(() => one.lines.clear(), throwsUnsupportedError);
    });
  });

  group('mengubah jumlah', () {
    test('mengganti jumlah barang', () {
      final cart = const Cart().add(_a, quantity: 2).setQuantity('a', 7);
      expect(cart.quantityOf('a'), 7);
    });

    test('kurang dari 1 ditolak', () {
      final cart = const Cart().add(_a);
      expect(() => cart.setQuantity('a', 0), throwsArgumentError);
    });

    test('barang yang tidak ada di keranjang ditolak', () {
      expect(() => const Cart().setQuantity('a', 1), throwsA(isA<CartItemNotFoundException>()));
    });
  });

  group('menghapus barang', () {
    test('menghapus satu baris, baris lain tetap', () {
      final cart = const Cart().add(_a).add(_b).remove('a');
      expect(cart.lineCount, 1);
      expect(cart.quantityOf('a'), 0);
      expect(cart.quantityOf('b'), 1);
    });

    test('menghapus barang yang tidak ada tidak berpengaruh', () {
      final cart = const Cart().add(_a).remove('zzz');
      expect(cart.quantityOf('a'), 1);
    });

    test('clear mengosongkan keranjang', () {
      expect(const Cart().add(_a).add(_b).clear().isEmpty, isTrue);
    });
  });

  group('subtotal & total', () {
    test('subtotal per baris dan total keranjang', () {
      final cart = const Cart().add(_a, quantity: 3).add(_b, quantity: 2);
      expect(cart.lines[0].subtotal, 3000);
      expect(cart.lines[1].subtotal, 37000);
      expect(cart.total, 40000);
      expect(cart.totalQuantity, 5);
    });

    test('total diperbarui setelah ubah jumlah dan hapus', () {
      var cart = const Cart().add(_a, quantity: 3).add(_b, quantity: 2);
      cart = cart.setQuantity('b', 1);
      expect(cart.total, 3000 + 18500);
      cart = cart.remove('a');
      expect(cart.total, 18500);
    });
  });

  group('validasi stok', () {
    test('menambah sampai tepat sebesar stok diizinkan', () {
      expect(const Cart().add(_b, quantity: 5).quantityOf('b'), 5);
    });

    test('menambah melebihi stok ditolak', () {
      expect(
        () => const Cart().add(_b, quantity: 6),
        throwsA(isA<InsufficientStockException>().having((e) => e.available, 'available', 5)),
      );
    });

    test('penggabungan yang melebihi stok ditolak dan keranjang tetap', () {
      final cart = const Cart().add(_b, quantity: 4);
      expect(() => cart.add(_b, quantity: 2), throwsA(isA<InsufficientStockException>()));
      expect(cart.quantityOf('b'), 4);
    });

    test('ubah jumlah melebihi stok ditolak', () {
      final cart = const Cart().add(_b);
      expect(() => cart.setQuantity('b', 6), throwsA(isA<InsufficientStockException>()));
      expect(cart.setQuantity('b', 5).quantityOf('b'), 5);
    });
  });

  group('stok habis', () {
    test('barang dengan stok 0 ditolak', () {
      final out = _item(id: 'c', name: 'Barang Habis', stock: 0);
      expect(
        () => const Cart().add(out),
        throwsA(isA<ItemOutOfStockException>().having((e) => e.itemName, 'itemName', 'Barang Habis')),
      );
    });

    test('stok habis setelah diperbarui tidak bisa ditambah lagi', () {
      final cart = const Cart().add(_a, quantity: 2);
      expect(() => cart.add(_item(stock: 0)), throwsA(isA<ItemOutOfStockException>()));
      expect(cart.quantityOf('a'), 2);
    });
  });

  group('snapshot ke baris transaksi', () {
    test('toSaleLines menyalin nama, SKU, satuan, harga, dan jumlah', () {
      final lines = const Cart().add(_a, quantity: 3).add(_b, quantity: 2).toSaleLines();
      expect(lines.length, 2);
      expect(lines[1].itemId, 'b');
      expect(lines[1].itemName, 'Barang B');
      expect(lines[1].sku, 'SKU-B');
      expect(lines[1].unit, 'pcs');
      expect(lines[1].unitPrice, 18500);
      expect(lines[1].quantity, 2);
      expect(lines[1].subtotal, 37000);
    });

    test('baris transaksi tidak ikut berubah saat keranjang berubah', () {
      final cart = const Cart().add(_a, quantity: 3);
      final lines = cart.toSaleLines();
      cart.setQuantity('a', 9);
      cart.add(_item(unitPrice: 9999, stock: 50));
      expect(lines.single.quantity, 3);
      expect(lines.single.unitPrice, 1000);
    });
  });

  group('selaraskan dengan inventaris (syncWith)', () {
    test('tanpa perubahan → keranjang sama dan tanpa penyesuaian', () {
      final cart = const Cart().add(_a, quantity: 2).add(_b);
      final result = cart.syncWith([_a, _b]);
      expect(result.adjustments, isEmpty);
      expect(result.cart.quantityOf('a'), 2);
      expect(result.cart.total, cart.total);
    });

    test('harga berubah → total mengikuti harga terbaru dan dilaporkan', () {
      final cart = const Cart().add(_a, quantity: 2).add(_b);
      final result = cart.syncWith([_item(unitPrice: 1500), _b]);
      expect(result.cart.total, 2 * 1500 + 18500);
      expect(result.cart.lines.first.item.unitPrice, 1500);
      final adj = result.adjustments.single;
      expect(adj.type, CartAdjustmentType.priceChanged);
      expect([adj.itemId, adj.from, adj.to], ['a', 1000, 1500]);
    });

    test('nama/SKU berubah tanpa harga → data diperbarui tanpa penyesuaian', () {
      final renamed = InventoryItem(
        id: 'a',
        name: 'Barang A Baru',
        sku: 'SKU-A2',
        category: 'Perlengkapan',
        stock: 10,
        unit: 'pcs',
        minStock: 2,
        unitPrice: 1000,
        purchasePrice: 500,
      );
      final result = const Cart().add(_a).syncWith([renamed]);
      expect(result.adjustments, isEmpty);
      expect(result.cart.lines.single.item.name, 'Barang A Baru');
      expect(result.cart.toSaleLines().single.sku, 'SKU-A2');
    });

    test('barang dihapus dari inventaris → dikeluarkan', () {
      final result = const Cart().add(_a).add(_b).syncWith([_b]);
      expect(result.cart.quantityOf('a'), 0);
      expect(result.cart.lineCount, 1);
      final adj = result.adjustments.single;
      expect([adj.type, adj.itemName], [CartAdjustmentType.removedDeleted, 'Barang A']);
    });

    test('stok menjadi 0 → dikeluarkan', () {
      final result = const Cart().add(_a).syncWith([_item(stock: 0)]);
      expect(result.cart.isEmpty, isTrue);
      expect(result.adjustments.single.type, CartAdjustmentType.removedOutOfStock);
    });

    test('stok kurang dari jumlah → jumlah diturunkan sebesar stok', () {
      final result = const Cart().add(_a, quantity: 8).syncWith([_item(stock: 3)]);
      expect(result.cart.quantityOf('a'), 3);
      final adj = result.adjustments.single;
      expect([adj.type, adj.from, adj.to], [CartAdjustmentType.quantityReduced, 8, 3]);
    });

    test('beberapa penyesuaian sekaligus, urut sesuai baris keranjang', () {
      final cart = const Cart().add(_a, quantity: 5).add(_b, quantity: 2);
      final result = cart.syncWith([_item(stock: 4, unitPrice: 1100)]);
      expect(
        [for (final a in result.adjustments) a.type],
        [CartAdjustmentType.priceChanged, CartAdjustmentType.quantityReduced, CartAdjustmentType.removedDeleted],
      );
      expect(result.cart.total, 4 * 1100);
    });

    test('keranjang asal tidak berubah', () {
      final cart = const Cart().add(_a, quantity: 2);
      cart.syncWith(const []);
      expect(cart.quantityOf('a'), 2);
    });
  });
}
