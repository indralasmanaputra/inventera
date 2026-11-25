import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/dashboard/data/inventory_dashboard_repository.dart';
import 'package:mobile/features/dashboard/domain/dashboard_summary.dart';
import 'package:mobile/features/inventory/data/in_memory_inventory_repository.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';

DateTime _now() => DateTime(2026, 11, 24, 9);

void main() {
  late InMemoryInventoryRepository inventory;
  late InventoryDashboardRepository dashboard;

  setUp(() {
    inventory = InMemoryInventoryRepository(clock: _now);
    dashboard = InventoryDashboardRepository(inventory: inventory, clock: _now);
  });

  test('ringkasan dihitung dari data Inventaris', () async {
    final s = await dashboard.fetchSummary();

    expect(s.isDemo, isTrue);
    expect(s.totalItems, 10);
    expect(s.categoryCount, 4);
    expect(s.lowStockCount, 5);
    expect(s.assetValue, 70273000);
    expect(s.newItemsThisMonth, 1);
    expect(s.weeklyMovements.length, 7);
    expect(s.weeklyMovements.last.date, DateTime(2026, 11, 24));
    expect(s.weeklyMovements.last.inbound, 20); // Kertas Thermal hari ini
    expect(s.weeklyMovements.last.outbound, 2); // Printer Kasir hari ini
    expect(s.recentActivities.map((a) => a.type), [
      StockActivityType.inbound,
      StockActivityType.outbound,
      StockActivityType.newItem,
    ]);
  });

  test('changes Beranda adalah sinyal repository Inventaris yang sama', () {
    expect(identical(dashboard.changes, inventory.changes), isTrue);
  });

  test('tambah, sesuaikan stok, dan hapus langsung tercermin', () async {
    final created = await inventory.create(
      const InventoryItemInput(
        name: 'Timbangan Paket 40kg',
        sku: 'SKU-TMB-040',
        category: 'Kemasan',
        unit: 'unit',
        stock: 2,
        minStock: 1,
        purchasePrice: 300000,
        unitPrice: 450000,
      ),
    );
    var s = await dashboard.fetchSummary();
    expect(s.totalItems, 11);
    expect(s.categoryCount, 5);
    expect(s.newItemsThisMonth, 2);
    expect(s.assetValue, 70273000 + 600000);
    expect(s.recentActivities.first.itemName, 'Timbangan Paket 40kg');

    await inventory.adjustStock(created.id, type: StockAdjustment.outbound, quantity: 2);
    s = await dashboard.fetchSummary();
    expect(s.assetValue, 70273000);
    expect(s.lowStockCount, 6); // stok 0 → habis

    await inventory.delete(created.id);
    s = await dashboard.fetchSummary();
    expect(s.totalItems, 10);
    expect(s.recentActivities.first.type, StockActivityType.removed);
    // Barang yang sudah dihapus tetap terhitung sebagai barang baru bulan ini (riwayat dipertahankan).
    expect(s.newItemsThisMonth, 2);
  });
}
