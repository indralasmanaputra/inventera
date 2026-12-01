import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/inventory/data/demo_inventory_items.dart';
import 'package:mobile/features/inventory/data/in_memory_inventory_repository.dart';
import 'package:mobile/features/inventory/domain/inventory_filter.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';

InventoryItem _item({int stock = 10, int minStock = 5}) => InventoryItem(
  id: 'x',
  name: 'X',
  sku: 'SKU-X',
  category: 'Perlengkapan',
  stock: stock,
  unit: 'pcs',
  minStock: minStock,
  unitPrice: 1000,
  purchasePrice: 800,
);

List<String> _names(List<InventoryItem> items) => [for (final i in items) i.name];

void main() {
  group('copyWith', () {
    test('hanya stok berubah: foto unggahan, imagePath, dan data lain dipertahankan', () {
      final photo = Uint8List.fromList([1, 2, 3]);
      final item = InventoryItem(
        id: 'x',
        name: 'X',
        sku: 'SKU-X',
        category: 'Perlengkapan',
        stock: 10,
        unit: 'pcs',
        minStock: 5,
        unitPrice: 1000,
        purchasePrice: 800,
        barcode: '8997012345612',
        description: 'Deskripsi',
        imagePath: 'assets/images/x.png',
        photoBytes: photo,
      );
      final copy = item.copyWith(stock: 3);

      expect(copy.stock, 3);
      expect(copy.photoBytes, same(photo));
      expect(copy.imagePath, 'assets/images/x.png');
      expect(
        [copy.id, copy.name, copy.sku, copy.barcode, copy.description],
        ['x', 'X', 'SKU-X', '8997012345612', 'Deskripsi'],
      );
      expect(item.copyWith().photoBytes, same(photo), reason: 'tanpa argumen pun foto tetap');
    });

    test('barang tanpa foto tetap tanpa foto', () {
      final copy = _item().copyWith(stock: 1);
      expect(copy.photoBytes, isNull);
      expect(copy.imagePath, isNull);
    });
  });

  group('status stok', () {
    test('0 → habis', () => expect(_item(stock: 0).status, StockStatus.out));
    test('> 0 dan < minimum → menipis', () => expect(_item(stock: 3).status, StockStatus.low));
    test('sama dengan minimum → menipis', () => expect(_item(stock: 5).status, StockStatus.low));
    test('di atas minimum → tersedia', () => expect(_item(stock: 6).status, StockStatus.available));
  });

  group('data demo', () {
    test('minimal 8 barang dengan kategori dan status bervariasi', () {
      expect(demoInventoryItems.length, greaterThanOrEqualTo(8));
      expect(InventoryFilter.categoriesOf(demoInventoryItems), ['Perlengkapan', 'Perangkat', 'Gudang', 'Aksesori']);
      final statuses = demoInventoryItems.map((i) => i.status).toSet();
      expect(statuses, containsAll(StockStatus.values));
      expect(demoInventoryItems.map((i) => i.id).toSet().length, demoInventoryItems.length);
    });

    test('repository memori bertanda demo dan mengembalikan salinan yang tidak bisa diubah', () async {
      final repo = InMemoryInventoryRepository();
      expect(repo.isDemo, isTrue);
      final items = await repo.fetchItems();
      expect(items.length, demoInventoryItems.length);
      expect(() => items.removeAt(0), throwsUnsupportedError);
      expect((await repo.fetchItems()).length, demoInventoryItems.length);
    });
  });

  group('pencarian & filter', () {
    const items = demoInventoryItems;

    test('nama (tanpa beda huruf besar/kecil)', () {
      expect(_names(InventoryFilter.apply(items, query: 'PRINTER')), [
        'Printer Kasir Thermal 80mm',
        'Tinta Printer Hitam 100 ml',
      ]);
      expect(_names(InventoryFilter.apply(items, query: 'printer kasir')), ['Printer Kasir Thermal 80mm']);
    });

    test('SKU', () {
      expect(_names(InventoryFilter.apply(items, query: 'sku-tnt')), ['Tinta Printer Hitam 100 ml']);
    });

    test('kategori lewat teks pencarian', () {
      expect(_names(InventoryFilter.apply(items, query: 'gudang')), ['Rak Besi Modular 5 Susun', 'Hand Pallet 2 Ton']);
    });

    test('filter kategori', () {
      expect(_names(InventoryFilter.apply(items, category: 'Aksesori')), [
        'Kabel USB Type-C 1 m',
        'Laci Uang Kasir 5 Sekat',
      ]);
    });

    test('pencarian + filter bersamaan', () {
      expect(_names(InventoryFilter.apply(items, query: 'kasir', category: 'Perangkat')), [
        'Printer Kasir Thermal 80mm',
        'Mesin Kasir Android 15"',
      ]);
    });

    test('tanpa hasil, dan data sumber tidak berubah', () {
      expect(InventoryFilter.apply(items, query: 'zzz'), isEmpty);
      expect(items.length, 10);
    });
  });
}
