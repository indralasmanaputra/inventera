import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/inventory/data/in_memory_inventory_repository.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/inventory/domain/stock_movement.dart';
import 'package:mobile/features/sales/data/in_memory_sales_repository.dart';
import 'package:mobile/features/sales/domain/cart.dart';
import 'package:mobile/features/sales/domain/sales_repository.dart';

/// Jam yang bisa dimajukan; dipakai bersama oleh inventaris & penjualan.
class _Clock {
  DateTime now = DateTime(2026, 11, 24, 9);
  DateTime call() => now;
}

/// Inventaris asli yang dibuat gagal saat `adjustStock` untuk [failOn] —
/// mensimulasikan data berubah di sela proses checkout.
class _FailingInventory implements InventoryRepository {
  _FailingInventory(this.inner, {required this.failOn});

  final InMemoryInventoryRepository inner;
  final String failOn;

  @override
  bool get isDemo => inner.isDemo;
  @override
  Listenable get changes => inner.changes;
  @override
  Future<List<InventoryItem>> fetchItems() => inner.fetchItems();
  @override
  Future<InventoryItem?> fetchItem(String id) => inner.fetchItem(id);
  @override
  Future<InventoryItem> create(InventoryItemInput input) => inner.create(input);
  @override
  Future<InventoryItem> update(String id, InventoryItemInput input) => inner.update(id, input);
  @override
  Future<void> delete(String id) => inner.delete(id);
  @override
  Future<List<StockMovement>> fetchMovements({String? itemId}) => inner.fetchMovements(itemId: itemId);
  @override
  Future<InventoryItem> adjustStock(
    String id, {
    required StockAdjustment type,
    required int quantity,
    String? note,
  }) async {
    if (id == failOn && type == StockAdjustment.outbound) throw const InsufficientStockException(0);
    return inner.adjustStock(id, type: type, quantity: quantity, note: note);
  }
}

void main() {
  late _Clock clock;
  late InMemoryInventoryRepository inventory;
  late InMemorySalesRepository sales;

  setUp(() {
    clock = _Clock();
    // Tanpa riwayat demo agar pergerakan yang dicatat checkout mudah diperiksa.
    inventory = InMemoryInventoryRepository(clock: clock.call, movementSeed: null);
    sales = InMemorySalesRepository(inventory: inventory, clock: clock.call);
  });

  Future<InventoryItem> item(String id) async => (await inventory.fetchItem(id))!;
  Future<int> stockOf(String id) async => (await item(id)).stock;

  /// Kertas Thermal (stok 120, Rp 18.500) ×2 + Scanner (stok 6, Rp 890.000) ×1.
  Future<Cart> sampleCart() async => const Cart().add(await item('demo-001'), quantity: 2).add(await item('demo-003'));

  group('awal', () {
    test('riwayat kosong dan bertanda demo', () async {
      expect(sales.isDemo, isTrue);
      expect(await sales.fetchSales(), isEmpty);
      expect(await sales.fetchSale('apa-saja'), isNull);
    });
  });

  group('checkout berhasil', () {
    test('mengurangi stok setiap barang', () async {
      await sales.checkout(await sampleCart());
      expect(await stockOf('demo-001'), 118);
      expect(await stockOf('demo-003'), 5);
      expect(await stockOf('demo-002'), 42); // barang lain tidak tersentuh
    });

    test('mencatat pergerakan outbound dengan nomor transaksi', () async {
      final sale = await sales.checkout(await sampleCart());
      final movements = await inventory.fetchMovements();
      expect(movements.length, 2);
      for (final m in movements) {
        expect(m.type, StockMovementType.outbound);
        expect(m.note, 'Penjualan ${sale.number}');
        expect(m.time, clock.now);
      }
      expect({for (final m in movements) m.itemId: m.quantity}, {'demo-001': 2, 'demo-003': 1});
    });

    test('menyimpan transaksi dengan total, waktu, dan snapshot barang', () async {
      final sale = await sales.checkout(await sampleCart(), note: '  Pelanggan umum  ');
      expect(sale.number, 'TRX-20261124-0001');
      expect(sale.time, clock.now);
      expect(sale.total, 2 * 18500 + 890000);
      expect(sale.totalQuantity, 3);
      expect(sale.note, 'Pelanggan umum');
      final line = sale.lines.first;
      expect(
        [line.itemId, line.itemName, line.sku, line.unit, line.unitPrice, line.quantity],
        ['demo-001', 'Kertas Thermal 80x80mm', 'SKU-KRT-080', 'rol', 18500, 2],
      );
      expect(await sales.fetchSale(sale.id), same(sale));
    });

    test('catatan kosong disimpan sebagai null', () async {
      expect((await sales.checkout(await sampleCart(), note: '   ')).note, isNull);
    });
  });

  group('validasi seluruh barang sebelum stok berubah', () {
    test('stok tidak cukup pada salah satu barang → seluruh transaksi gagal', () async {
      final cart = await sampleCart(); // keranjang dibuat saat stok Scanner masih 6
      // Stok Scanner berkurang dari tempat lain sebelum checkout.
      await inventory.adjustStock('demo-003', type: StockAdjustment.outbound, quantity: 6);
      final movementsBefore = (await inventory.fetchMovements()).length;

      await expectLater(
        sales.checkout(cart),
        throwsA(
          isA<SaleInsufficientStockException>()
              .having((e) => e.itemId, 'itemId', 'demo-003')
              .having((e) => e.requested, 'requested', 1)
              .having((e) => e.available, 'available', 0),
        ),
      );
      expect(await stockOf('demo-001'), 120, reason: 'barang pertama yang valid tidak boleh berkurang');
      expect(await stockOf('demo-003'), 0);
      expect((await inventory.fetchMovements()).length, movementsBefore);
      expect(await sales.fetchSales(), isEmpty);
    });

    test('barang yang sudah dihapus → transaksi gagal tanpa perubahan stok', () async {
      final cart = await sampleCart();
      await inventory.delete('demo-003');
      await expectLater(
        sales.checkout(cart),
        throwsA(isA<SaleItemNotFoundException>().having((e) => e.itemName, 'itemName', 'Scanner Barcode Wireless 2D')),
      );
      expect(await stockOf('demo-001'), 120);
      expect(await sales.fetchSales(), isEmpty);
    });

    test('keranjang kosong ditolak', () async {
      await expectLater(sales.checkout(const Cart()), throwsA(isA<EmptyCartException>()));
      expect(await sales.fetchSales(), isEmpty);
    });

    test('gagal di tengah pengurangan stok → stok yang sudah dikurangi dikembalikan', () async {
      final failing = _FailingInventory(inventory, failOn: 'demo-003');
      final repo = InMemorySalesRepository(inventory: failing, clock: clock.call);
      final cart = await sampleCart();

      await expectLater(repo.checkout(cart), throwsA(isA<InsufficientStockException>()));
      expect(await stockOf('demo-001'), 120);
      expect(await stockOf('demo-003'), 6);
      expect(await repo.fetchSales(), isEmpty);
      final notes = [for (final m in await inventory.fetchMovements(itemId: 'demo-001')) m.note];
      expect(notes, ['Pembatalan penjualan TRX-20261124-0001', 'Penjualan TRX-20261124-0001']);
    });

    test('checkout bersamaan dijalankan berurutan, tidak menjual melebihi stok', () async {
      final cart = const Cart().add(await item('demo-003'), quantity: 4); // stok 6
      final results = await Future.wait([
        sales.checkout(cart).then<Object>((s) => s, onError: (Object e) => e),
        sales.checkout(cart).then<Object>((s) => s, onError: (Object e) => e),
      ]);
      expect(results.whereType<SaleInsufficientStockException>().length, 1);
      expect(await stockOf('demo-003'), 2);
      expect((await sales.fetchSales()).length, 1);
    });
  });

  group('nomor transaksi', () {
    test('unik dan urut per tanggal, kembali ke 0001 di hari berikutnya', () async {
      final numbers = <String>[];
      for (final time in [
        DateTime(2026, 11, 24, 9),
        DateTime(2026, 11, 24, 13),
        DateTime(2026, 11, 24, 23, 59),
        DateTime(2026, 11, 25, 0, 5),
        DateTime(2026, 11, 25, 8),
      ]) {
        clock.now = time;
        numbers.add((await sales.checkout(const Cart().add(await item('demo-001')))).number);
      }
      expect(numbers, [
        'TRX-20261124-0001',
        'TRX-20261124-0002',
        'TRX-20261124-0003',
        'TRX-20261125-0001',
        'TRX-20261125-0002',
      ]);
      final saved = await sales.fetchSales();
      expect(saved.map((s) => s.id).toSet().length, 5);
      expect(saved.map((s) => s.number).toSet().length, 5);
    });

    test('transaksi gagal tidak memakai nomor urut', () async {
      await expectLater(sales.checkout(const Cart()), throwsA(isA<EmptyCartException>()));
      expect((await sales.checkout(await sampleCart())).number, 'TRX-20261124-0001');
    });
  });

  group('riwayat', () {
    test('terbaru lebih dulu; waktu sama → yang dicatat belakangan lebih dulu', () async {
      Future<String> sell(DateTime time) async {
        clock.now = time;
        return (await sales.checkout(const Cart().add(await item('demo-001')))).number;
      }

      final first = await sell(DateTime(2026, 11, 24, 9));
      final second = await sell(DateTime(2026, 11, 24, 11));
      final third = await sell(DateTime(2026, 11, 24, 11)); // waktu sama dengan second

      final history = await sales.fetchSales();
      expect(history.map((s) => s.number), [third, second, first]);
      expect(() => history.removeAt(0), throwsUnsupportedError);
    });
  });

  group('snapshot', () {
    test('harga & data barang di transaksi tidak berubah saat barang diubah atau dihapus', () async {
      final sale = await sales.checkout(const Cart().add(await item('demo-002'), quantity: 2));
      final printer = await item('demo-002');
      await inventory.update(
        'demo-002',
        InventoryItemInput(
          name: 'Printer Kasir Thermal 80mm (Model Baru)',
          sku: 'SKU-PRT-081',
          category: printer.category,
          unit: 'pcs',
          stock: printer.stock,
          minStock: printer.minStock,
          purchasePrice: printer.purchasePrice,
          unitPrice: 1600000,
        ),
      );
      await inventory.delete('demo-002');

      final saved = (await sales.fetchSale(sale.id))!;
      final line = saved.lines.single;
      expect(line.itemName, 'Printer Kasir Thermal 80mm');
      expect(line.sku, 'SKU-PRT-080');
      expect(line.unit, 'unit');
      expect(line.unitPrice, 1450000);
      expect(saved.total, 2900000);
    });

    test('snapshot memakai data terbaru saat checkout, bukan data lama di keranjang', () async {
      final cart = const Cart().add(await item('demo-006'), quantity: 2); // Rp 25.000
      final cable = await item('demo-006');
      await inventory.update(
        'demo-006',
        InventoryItemInput(
          name: cable.name,
          sku: cable.sku,
          category: cable.category,
          unit: cable.unit,
          stock: cable.stock,
          minStock: cable.minStock,
          purchasePrice: cable.purchasePrice,
          unitPrice: 27500,
        ),
      );
      final sale = await sales.checkout(cart);
      expect(sale.lines.single.unitPrice, 27500);
      expect(sale.total, 55000);
    });
  });

  group('foto produk (F1)', () {
    test('checkout mengurangi stok tanpa menghilangkan foto unggahan maupun foto aset', () async {
      final photo = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);
      final uploaded = await inventory.create(
        InventoryItemInput(
          name: 'Barang Berfoto',
          sku: 'SKU-FOTO-100',
          category: 'Perlengkapan',
          unit: 'pcs',
          stock: 10,
          minStock: 2,
          purchasePrice: 5000,
          unitPrice: 7500,
          photo: PhotoChange.replace(photo),
        ),
      );
      final demo = await item('demo-002'); // barang demo dengan foto aset
      expect(demo.imagePath, isNotNull);

      await sales.checkout(const Cart().add(uploaded, quantity: 4).add(demo));

      final uploadedAfter = await item(uploaded.id);
      expect(uploadedAfter.stock, 6);
      expect(uploadedAfter.photoBytes, photo);
      final demoAfter = await item('demo-002');
      expect(demoAfter.stock, demo.stock - 1);
      expect(demoAfter.imagePath, demo.imagePath);
    });
  });

  group('notifikasi changes', () {
    test('checkout berhasil memberi sinyal sekali; gagal tidak memberi sinyal', () async {
      var count = 0;
      sales.changes.addListener(() => count++);

      await sales.checkout(await sampleCart());
      expect(count, 1);

      await expectLater(sales.checkout(const Cart()), throwsA(isA<EmptyCartException>()));
      final tooMany = const Cart().add(await item('demo-008'), quantity: 3); // stok 3
      await inventory.adjustStock('demo-008', type: StockAdjustment.outbound, quantity: 1);
      await expectLater(sales.checkout(tooMany), throwsA(isA<SaleInsufficientStockException>()));
      expect(count, 1);
    });

    test('checkout juga memberi sinyal pada inventaris (Beranda & Laporan ikut ter-update)', () async {
      var count = 0;
      inventory.changes.addListener(() => count++);
      await sales.checkout(await sampleCart());
      expect(count, greaterThan(0));
    });
  });
}
