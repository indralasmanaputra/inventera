import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/inventory/data/demo_inventory_items.dart';
import 'package:mobile/features/inventory/domain/inventory_filter.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';

List<String> _ids(Iterable<InventoryItem> items) => [for (final i in items) i.id];

const _items = demoInventoryItems;

void main() {
  group('pencarian barcode', () {
    test('barcode lengkap menemukan barangnya', () {
      expect(_ids(InventoryFilter.apply(_items, query: '8991234567890')), ['demo-002']);
    });

    test('sebagian barcode juga cocok', () {
      expect(_ids(InventoryFilter.apply(_items, query: '8991234')), ['demo-002']);
      expect(_ids(InventoryFilter.apply(_items, query: '0500301')), ['demo-004']);
    });

    test('barang tanpa barcode tidak membuat pencarian gagal', () {
      expect(_items.where((i) => i.barcode == null), isNotEmpty);
      expect(InventoryFilter.apply(_items, query: '899'), hasLength(4)); // hanya 4 barang demo ber-barcode
    });
  });

  group('pencarian multi-kata', () {
    test('urutan kata bebas', () {
      expect(_ids(InventoryFilter.apply(_items, query: 'kasir printer')), ['demo-002']);
      expect(_ids(InventoryFilter.apply(_items, query: 'printer kasir')), ['demo-002']);
    });

    test('setiap kata harus cocok, boleh di kolom berbeda', () {
      // "perangkat" = kategori, "kasir" = nama.
      expect(_ids(InventoryFilter.apply(_items, query: 'perangkat kasir')), ['demo-002', 'demo-008']);
      // "aksesori" cocok 2 barang, tetapi "printer" tidak ada di keduanya.
      expect(InventoryFilter.apply(_items, query: 'aksesori printer'), isEmpty);
    });

    test('spasi berlebih dan huruf besar diabaikan', () {
      expect(_ids(InventoryFilter.apply(_items, query: '  TINTA    hitam ')), ['demo-007']);
      expect(InventoryFilter.apply(_items, query: '   '), hasLength(10));
    });
  });

  group('filter status stok', () {
    test('jumlah per status pada data demo', () {
      int count(StockFilter s) => InventoryFilter.apply(_items, stock: s).length;
      expect(count(StockFilter.all), 10);
      expect(count(StockFilter.available), 5);
      expect(count(StockFilter.low), 3);
      expect(count(StockFilter.out), 2);
      expect(count(StockFilter.needsRestock), 5);
    });

    test('Menipis, Habis, dan Perlu Restok = Menipis + Habis', () {
      expect(_ids(InventoryFilter.apply(_items, stock: StockFilter.low)), ['demo-003', 'demo-004', 'demo-007']);
      expect(_ids(InventoryFilter.apply(_items, stock: StockFilter.out)), ['demo-005', 'demo-009']);
      expect(_ids(InventoryFilter.apply(_items, stock: StockFilter.needsRestock)), [
        'demo-003',
        'demo-004',
        'demo-005',
        'demo-007',
        'demo-009',
      ]);
    });

    test('StockFilter.matches sesuai StockStatus', () {
      for (final item in _items) {
        expect(StockFilter.all.matches(item), isTrue);
        expect(StockFilter.needsRestock.matches(item), item.status != StockStatus.available);
      }
    });
  });

  group('pengurutan', () {
    test('bawaan = urutan tercatat', () {
      expect(_ids(InventoryFilter.apply(_items)), [for (final i in _items) i.id]);
    });

    test('nama A–Z dan Z–A tanpa beda huruf besar/kecil', () {
      final asc = InventoryFilter.apply(_items, sort: InventorySort.nameAsc).map((i) => i.name).toList();
      expect(asc.first, 'Hand Pallet 2 Ton');
      expect(asc.last, 'Tinta Printer Hitam 100 ml');
      expect(asc, [...asc]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())));
      final desc = InventoryFilter.apply(_items, sort: InventorySort.nameDesc).map((i) => i.name).toList();
      expect(desc, asc.reversed.toList());
    });

    test('stok terendah/tertinggi; nilai sama mempertahankan urutan tercatat', () {
      final asc = InventoryFilter.apply(_items, sort: InventorySort.stockAsc);
      expect(asc.map((i) => i.stock).toList(), [0, 0, 2, 3, 4, 6, 8, 35, 42, 120]);
      expect(_ids(asc.take(2)), ['demo-005', 'demo-009']); // Rak tercatat sebelum Laci
      final desc = InventoryFilter.apply(_items, sort: InventorySort.stockDesc);
      expect(desc.map((i) => i.stock).toList(), [120, 42, 35, 8, 6, 4, 3, 2, 0, 0]);
      expect(_ids(desc.skip(8)), ['demo-005', 'demo-009']);
    });
  });

  test('kombinasi teks + kategori + status + urutan', () {
    final result = InventoryFilter.apply(
      _items,
      query: 'barcode',
      category: 'Perlengkapan',
      stock: StockFilter.needsRestock,
      sort: InventorySort.nameAsc,
    );
    expect(_ids(result), ['demo-004']); // Label Stiker Barcode (menipis); Scanner berkategori Perangkat

    final restockPerangkat = InventoryFilter.apply(
      _items,
      category: 'Perangkat',
      stock: StockFilter.needsRestock,
      sort: InventorySort.stockAsc,
    );
    expect(_ids(restockPerangkat), ['demo-003']);
  });

  test('pemanggilan lama apply(query:, category:) tetap berlaku', () {
    expect(_ids(InventoryFilter.apply(_items, query: 'kasir', category: 'Perangkat')), ['demo-002', 'demo-008']);
    expect(_ids(InventoryFilter.apply(_items, category: 'Gudang')), ['demo-005', 'demo-010']);
  });

  test('data sumber tidak diubah, termasuk saat diurutkan', () {
    final source = List<InventoryItem>.of(_items);
    final before = _ids(source);
    InventoryFilter.apply(source, sort: InventorySort.stockDesc, stock: StockFilter.needsRestock);
    InventoryFilter.apply(source, sort: InventorySort.nameAsc);
    expect(_ids(source), before);
  });

  group('InventoryQuery', () {
    test('bawaan tidak menyaring dan tidak punya filter lanjutan', () {
      const q = InventoryQuery();
      expect(q.isDefault, isTrue);
      expect(q.narrowsResults, isFalse);
      expect(q.hasAdvancedFilters, isFalse);
      expect(InventoryFilter.applyQuery(_items, q), hasLength(10));
    });

    test('narrowsResults vs hasAdvancedFilters', () {
      expect(const InventoryQuery(text: '  ').narrowsResults, isFalse);
      expect(const InventoryQuery(text: 'kasir').narrowsResults, isTrue);
      expect(const InventoryQuery(text: 'kasir').hasAdvancedFilters, isFalse);
      expect(const InventoryQuery(category: 'Gudang').hasAdvancedFilters, isFalse);
      expect(const InventoryQuery(stock: StockFilter.out).narrowsResults, isTrue);
      expect(const InventoryQuery(stock: StockFilter.out).hasAdvancedFilters, isTrue);
      // Urutan tidak mengurangi hasil, tetapi termasuk filter lanjutan.
      const sorted = InventoryQuery(sort: InventorySort.nameAsc);
      expect(sorted.narrowsResults, isFalse);
      expect(sorted.hasAdvancedFilters, isTrue);
      expect(sorted.isDefault, isFalse);
    });

    test('copyWith dapat mengosongkan kategori dan mempertahankan nilai lain', () {
      const q = InventoryQuery(text: 'a', category: 'Gudang', stock: StockFilter.low, sort: InventorySort.stockAsc);
      expect(q.copyWith(category: null).category, isNull);
      expect(
        q.copyWith(text: 'b'),
        const InventoryQuery(text: 'b', category: 'Gudang', stock: StockFilter.low, sort: InventorySort.stockAsc),
      );
      expect(q.copyWith(), q);
      expect(q.copyWith().hashCode, q.hashCode);
    });

    test('applyQuery sama dengan apply', () {
      const q = InventoryQuery(text: 'barcode', stock: StockFilter.needsRestock, sort: InventorySort.stockDesc);
      expect(
        _ids(InventoryFilter.applyQuery(_items, q)),
        _ids(
          InventoryFilter.apply(
            _items,
            query: 'barcode',
            stock: StockFilter.needsRestock,
            sort: InventorySort.stockDesc,
          ),
        ),
      );
    });
  });
}
