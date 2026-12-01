import 'dart:typed_data';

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

extension on InventoryItemInput {
  /// Salinan masukan dengan perubahan foto tertentu (khusus pengujian).
  InventoryItemInput withPhoto(PhotoChange photo) => InventoryItemInput(
    name: name,
    sku: sku,
    category: category,
    unit: unit,
    stock: stock,
    minStock: minStock,
    purchasePrice: purchasePrice,
    unitPrice: unitPrice,
    barcode: barcode,
    description: description,
    photo: photo,
  );
}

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

  group('foto produk', () {
    // Bytes gambar buatan (bukan file sungguhan): cukup untuk menguji penyimpanan.
    final photoA = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);
    final photoB = Uint8List.fromList([0xFF, 0xD8, 0xFF, 9, 8, 7]);

    InventoryItemInput inputFor(InventoryItem item, {PhotoChange photo = const PhotoChange.keep(), int? stock}) =>
        InventoryItemInput(
          name: item.name,
          sku: item.sku,
          category: item.category,
          unit: item.unit,
          stock: stock ?? item.stock,
          minStock: item.minStock,
          purchasePrice: item.purchasePrice,
          unitPrice: item.unitPrice,
          barcode: item.barcode,
          description: item.description,
          photo: photo,
        );

    test('tambah tanpa foto: tetap berhasil, tanpa foto unggahan maupun aset', () async {
      final item = await repo.create(_input);
      expect(item.photoBytes, isNull);
      expect(item.imagePath, isNull);
      expect(_input.photo, isA<KeepPhoto>(), reason: 'bawaan keep untuk pemanggil lama');
    });

    test('tambah dengan foto: bytes tersimpan dan terbaca kembali', () async {
      final item = await repo.create(_withSku('SKU-FOTO-001').withPhoto(PhotoChange.replace(photoA)));
      expect(item.photoBytes, photoA);
      expect(item.imagePath, isNull);
      expect((await repo.fetchItem(item.id))!.photoBytes, photoA);
      expect((await repo.fetchItems()).firstWhere((i) => i.id == item.id).photoBytes, photoA);
    });

    test('bytes tersimpan adalah salinan yang tidak bisa diubah dari luar', () async {
      final source = Uint8List.fromList([1, 2, 3, 4]);
      final item = await repo.create(_withSku('SKU-FOTO-002').withPhoto(PhotoChange.replace(source)));
      source[0] = 99; // pemanggil mengubah array aslinya
      final stored = (await repo.fetchItem(item.id))!.photoBytes!;
      expect(stored, [1, 2, 3, 4]);
      expect(() => stored[0] = 7, throwsUnsupportedError);
    });

    test('ubah dengan Keep mempertahankan foto unggahan', () async {
      final created = await repo.create(_withSku('SKU-FOTO-003').withPhoto(PhotoChange.replace(photoA)));
      final updated = await repo.update(created.id, inputFor(created, stock: 20));
      expect(updated.stock, 20);
      expect(updated.photoBytes, photoA);
    });

    test('ubah dengan Keep mempertahankan imagePath barang demo', () async {
      final demo = (await repo.fetchItem('demo-002'))!;
      expect(demo.imagePath, isNotNull);
      final updated = await repo.update('demo-002', inputFor(demo));
      expect(updated.imagePath, demo.imagePath);
      expect(updated.photoBytes, isNull);
    });

    test('ubah dengan Replace mengganti bytes foto', () async {
      final created = await repo.create(_withSku('SKU-FOTO-004').withPhoto(PhotoChange.replace(photoA)));
      final updated = await repo.update(created.id, inputFor(created, photo: PhotoChange.replace(photoB)));
      expect(updated.photoBytes, photoB);
      expect((await repo.fetchItem(created.id))!.photoBytes, photoB);
    });

    test('ubah dengan Replace menghapus imagePath aset lama', () async {
      final demo = (await repo.fetchItem('demo-001'))!;
      final updated = await repo.update('demo-001', inputFor(demo, photo: PhotoChange.replace(photoA)));
      expect(updated.photoBytes, photoA);
      expect(updated.imagePath, isNull);
    });

    test('ubah dengan Remove menghapus photoBytes dan imagePath', () async {
      final created = await repo.create(_withSku('SKU-FOTO-005').withPhoto(PhotoChange.replace(photoA)));
      final removed = await repo.update(created.id, inputFor(created, photo: const PhotoChange.remove()));
      expect(removed.photoBytes, isNull);
      expect(removed.imagePath, isNull);

      final demo = (await repo.fetchItem('demo-003'))!;
      final demoRemoved = await repo.update('demo-003', inputFor(demo, photo: const PhotoChange.remove()));
      expect(demoRemoved.photoBytes, isNull);
      expect(demoRemoved.imagePath, isNull);
    });

    test('Replace dengan bytes kosong ditolak', () {
      expect(() => PhotoChange.replace(Uint8List(0)), throwsArgumentError);
    });

    test('sesuaikan stok tidak menghilangkan foto unggahan maupun aset', () async {
      final created = await repo.create(_withSku('SKU-FOTO-006').withPhoto(PhotoChange.replace(photoA)));
      final afterIn = await repo.adjustStock(created.id, type: StockAdjustment.inbound, quantity: 5);
      final afterOut = await repo.adjustStock(created.id, type: StockAdjustment.outbound, quantity: 3);
      expect(afterIn.photoBytes, photoA);
      expect(afterOut.photoBytes, photoA);
      expect((await repo.fetchItem(created.id))!.photoBytes, photoA);

      final demoImage = (await repo.fetchItem('demo-001'))!.imagePath;
      final demoAfter = await repo.adjustStock('demo-001', type: StockAdjustment.outbound, quantity: 1);
      expect(demoAfter.imagePath, demoImage);
    });
  });

  test('riwayat terbaru lebih dulu', () async {
    final all = await repo.fetchMovements();
    for (var i = 1; i < all.length; i++) {
      expect(all[i - 1].time.isBefore(all[i].time), isFalse);
    }
    expect(all.first.itemName, 'Kertas Thermal 80x80mm'); // 35 menit lalu
  });
}
