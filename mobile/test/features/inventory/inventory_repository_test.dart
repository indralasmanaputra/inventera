import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/inventory/data/in_memory_inventory_repository.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/inventory/domain/stock_movement.dart';

const _input = InventoryItemInput(
  name: 'Timbangan Paket Digital 40kg',
  sku: 'SKU-TMB-040',
  category: 'Gudang',
  unit: 'unit',
  stock: 15,
  minStock: 3,
  purchasePrice: 320000,
  unitPrice: 450000,
  barcode: '8997012345629',
);

InventoryItemInput _withSku(String sku, {int stock = 15}) => InventoryItemInput(
  name: _input.name,
  sku: sku,
  category: _input.category,
  unit: _input.unit,
  stock: stock,
  minStock: _input.minStock,
  purchasePrice: _input.purchasePrice,
  unitPrice: _input.unitPrice,
);

void main() {
  late InMemoryInventoryRepository repo;
  late int notifications;

  setUp(() {
    repo = InMemoryInventoryRepository(clock: () => DateTime(2026, 11, 24, 9));
    notifications = 0;
    repo.changes.addListener(() => notifications++);
  });

  test('tambah barang: tersimpan, tercatat sebagai barang baru, memberi sinyal', () async {
    final item = await repo.create(_input);

    expect((await repo.fetchItems()).length, 11);
    expect((await repo.fetchItem(item.id))!.name, 'Timbangan Paket Digital 40kg');
    final history = await repo.fetchMovements(itemId: item.id);
    expect(history.single.type, StockMovementType.created);
    expect(history.single.quantity, 15);
    expect(notifications, 1);
  });

  test('SKU kembar ditolak (tanpa membedakan huruf besar/kecil)', () async {
    expect(() => repo.create(_withSku('sku-prt-080')), throwsA(isA<DuplicateSkuException>()));
    expect(notifications, 0);
  });

  test('ubah barang: data berganti, perubahan stok dicatat sebagai koreksi', () async {
    final updated = await repo.update('demo-002', _withSku('SKU-PRT-080', stock: 50));

    expect(updated.stock, 50);
    expect(updated.imagePath, isNotNull); // foto lama dipertahankan
    final latest = (await repo.fetchMovements(itemId: 'demo-002')).first;
    expect(latest.type, StockMovementType.inbound);
    expect(latest.quantity, 8);
    expect(latest.note, 'Koreksi stok saat ubah data');
  });

  test('ubah barang dengan SKU milik barang lain ditolak', () async {
    expect(() => repo.update('demo-002', _withSku('SKU-KRT-080')), throwsA(isA<DuplicateSkuException>()));
  });

  test('hapus barang: barang hilang tetapi riwayatnya tetap ada', () async {
    final before = (await repo.fetchMovements(itemId: 'demo-001')).length;
    await repo.delete('demo-001');

    expect(await repo.fetchItem('demo-001'), isNull);
    expect((await repo.fetchItems()).length, 9);
    final history = await repo.fetchMovements(itemId: 'demo-001');
    expect(history.length, before + 1);
    expect(history.first.type, StockMovementType.removed);
    expect(history.first.itemName, 'Kertas Thermal 80x80mm');
    expect(notifications, 1);
  });

  test('sesuaikan stok masuk dan keluar', () async {
    expect((await repo.adjustStock('demo-003', type: StockAdjustment.inbound, quantity: 10, note: 'PO-1')).stock, 16);
    expect((await repo.adjustStock('demo-003', type: StockAdjustment.outbound, quantity: 4)).stock, 12);

    final history = await repo.fetchMovements(itemId: 'demo-003');
    expect(history[0].type, StockMovementType.outbound);
    expect(history[1].note, 'PO-1');
    expect(notifications, 2);
  });

  test('stok keluar melebihi stok ditolak', () async {
    expect(
      () => repo.adjustStock('demo-005', type: StockAdjustment.outbound, quantity: 1),
      throwsA(isA<InsufficientStockException>()),
    );
  });

  test('barang yang tidak ada', () async {
    expect(await repo.fetchItem('tidak-ada'), isNull);
    expect(() => repo.delete('tidak-ada'), throwsA(isA<InventoryItemNotFoundException>()));
  });

  test('riwayat terbaru lebih dulu', () async {
    final all = await repo.fetchMovements();
    for (var i = 1; i < all.length; i++) {
      expect(all[i - 1].time.isBefore(all[i].time), isFalse);
    }
    expect(all.first.itemName, 'Kertas Thermal 80x80mm'); // 35 menit lalu
  });
}
