import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/inventory/data/in_memory_inventory_repository.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/inventory/domain/stock_movement.dart';
import 'package:mobile/features/report/data/inventory_report_repository.dart';
import 'package:mobile/features/report/domain/report_summary.dart';

/// Selasa, 24 Nov 2026 pukul 09.00.
DateTime _now() => DateTime(2026, 11, 24, 9);

const _item = InventoryItem(
  id: 'a',
  name: 'Barang Uji',
  sku: 'SKU-UJI-001',
  category: 'Uji',
  stock: 5,
  unit: 'unit',
  minStock: 2,
  unitPrice: 1500,
  purchasePrice: 1000,
);

StockMovement _mv(int n, StockMovementType type, int qty, DateTime time) => StockMovement(
  id: 'mv-$n',
  itemId: 'a',
  itemName: 'Barang Uji',
  unit: 'unit',
  type: type,
  quantity: qty,
  time: time,
);

/// Riwayat konsisten dengan stok 5: 5 + 2 + 3 − 4 − 1.
List<StockMovement> _history(DateTime now) => [
  _mv(1, StockMovementType.created, 5, DateTime(2026, 1, 10)), // tahun ini saja
  _mv(2, StockMovementType.inbound, 2, DateTime(2026, 10, 28)), // 30 hari, bukan bulan ini
  _mv(3, StockMovementType.inbound, 3, DateTime(2026, 11, 2)), // bulan ini & 30 hari
  _mv(4, StockMovementType.outbound, 4, DateTime(2026, 11, 12)), // bulan ini & 30 hari
  _mv(5, StockMovementType.outbound, 1, DateTime(2026, 11, 20)), // semua periode
];

void main() {
  group('ReportPeriod.startFrom', () {
    test('awal periode pukul 00.00, termasuk hari ini', () {
      final now = _now();
      expect(ReportPeriod.last7Days.startFrom(now), DateTime(2026, 11, 18));
      expect(ReportPeriod.last30Days.startFrom(now), DateTime(2026, 10, 26));
      expect(ReportPeriod.thisMonth.startFrom(now), DateTime(2026, 11));
      expect(ReportPeriod.thisYear.startFrom(now), DateTime(2026));
    });

    test('lintas bulan dan tahun', () {
      expect(ReportPeriod.last7Days.startFrom(DateTime(2027, 1, 3, 8)), DateTime(2026, 12, 28));
      expect(ReportPeriod.last30Days.startFrom(DateTime(2026, 3, 1)), DateTime(2026, 1, 31));
    });

    test('urutan pil sesuai referensi: 30 Hari, 7 Hari, Bulan Ini, Tahun Ini', () {
      expect(ReportPeriod.values.map((p) => p.label), ['30 Hari', '7 Hari', 'Bulan Ini', 'Tahun Ini']);
    });
  });

  group('dengan riwayat terkontrol', () {
    late InventoryReportRepository report;

    setUp(() {
      final inventory = InMemoryInventoryRepository(seed: const [_item], movementSeed: _history, clock: _now);
      report = InventoryReportRepository(inventory: inventory, clock: _now);
    });

    test('total masuk/keluar mengikuti periode', () async {
      final expected = {
        ReportPeriod.last7Days: (0, 0, 1, 1),
        ReportPeriod.last30Days: (5, 2, 5, 2),
        ReportPeriod.thisMonth: (3, 1, 5, 2),
        ReportPeriod.thisYear: (10, 3, 5, 2),
      };
      for (final MapEntry(key: period, value: (inQty, inCount, outQty, outCount)) in expected.entries) {
        final s = await report.fetchSummary(period);
        expect(s.period, period);
        expect(s.start, period.startFrom(_now()));
        expect(s.end, _now());
        expect((s.inbound.quantity, s.inbound.transactionCount), (inQty, inCount), reason: period.label);
        expect((s.outbound.quantity, s.outbound.transactionCount), (outQty, outCount), reason: period.label);
      }
    });

    test('tren 4 minggu merekonstruksi stok mundur × harga beli saat ini', () async {
      final s = await report.fetchSummary(ReportPeriod.last30Days);

      expect(s.valueTrend.map((p) => p.time), [
        DateTime(2026, 11, 3, 9),
        DateTime(2026, 11, 10, 9),
        DateTime(2026, 11, 17, 9),
        _now(),
      ]);
      // Stok: 10 (sebelum keluar 4 & 1), 10, 6 (sebelum keluar 1), 5 (sekarang).
      expect(s.valueTrend.map((p) => p.value), [10000, 10000, 6000, 5000]);
      expect(s.inventoryValue, 5000);
      expect(s.valueTrend.last.value, s.inventoryValue);
      expect(s.valueChangePercent, closeTo(-50, 1e-9));
    });
  });

  group('dengan data demo', () {
    late InMemoryInventoryRepository inventory;
    late InventoryReportRepository report;

    setUp(() {
      inventory = InMemoryInventoryRepository(clock: _now);
      report = InventoryReportRepository(inventory: inventory, clock: _now);
    });

    test('ringkasan 30 hari dihitung dari Inventaris, bukan angka mockup', () async {
      final s = await report.fetchSummary(ReportPeriod.last30Days);

      expect(s.isDemo, isTrue);
      // 6 masuk + Scanner ditambahkan kemarin + Kertas masuk hari ini.
      expect(s.inbound.quantity, 122);
      expect(s.inbound.transactionCount, 8);
      expect(s.outbound.quantity, 73);
      expect(s.outbound.transactionCount, 7);
      expect(s.inventoryValue, 70273000); // sama dengan Nilai Aset Beranda
    });

    test('Tahun Ini ikut menghitung stok awal barang demo', () async {
      final s = await report.fetchSummary(ReportPeriod.thisYear);
      expect(s.inbound.quantity, 122 + 214);
      expect(s.inbound.transactionCount, 17);
    });

    test('rekonstruksi tidak pernah membuat stok negatif', () async {
      // Label Stiker (stok 4) menerima +24 minggu ini → secara aritmetika −20,
      // dibatasi 0. Semua pergerakan demo terjadi dalam 7 hari terakhir.
      final s = await report.fetchSummary(ReportPeriod.last30Days);
      expect(s.valueTrend.map((p) => p.value), [78986000, 78986000, 78986000, 70273000]);
      expect(s.valueChangePercent, closeTo(-11.031, 0.001));
    });

    test('stok menipis: habis lebih dulu, lalu rasio stok/minimum terkecil', () async {
      final s = await report.fetchSummary(ReportPeriod.last30Days);
      expect(s.lowStockItems.map((i) => i.id), ['demo-009', 'demo-005', 'demo-004', 'demo-003', 'demo-007']);
    });

    test('perubahan Inventaris langsung tercermin', () async {
      expect(identical(report.changes, inventory.changes), isTrue);

      await inventory.adjustStock('demo-001', type: StockAdjustment.inbound, quantity: 10);
      await inventory.adjustStock('demo-004', type: StockAdjustment.inbound, quantity: 20);
      var s = await report.fetchSummary(ReportPeriod.last7Days);
      expect(s.inbound.quantity, 122 + 30);
      expect(s.inbound.transactionCount, 10);
      expect(s.inventoryValue, 70273000 + 130000 + 640000);
      // Pergerakan baru terjadi setelah titik minggu lalu → titik lama tidak berubah.
      expect(s.valueTrend[2].value, 78986000);
      expect(s.lowStockItems.map((i) => i.id), isNot(contains('demo-004')));

      // Barang yang dihapus tidak lagi punya harga → keluar dari semua titik estimasi.
      await inventory.delete('demo-010');
      s = await report.fetchSummary(ReportPeriod.last7Days);
      expect(s.inventoryValue, 70273000 + 130000 + 640000 - 6200000);
      expect(s.valueTrend.first.value, 78986000 - 6200000);
      expect(s.outbound.quantity, 73); // penghapusan bukan stok keluar
    });
  });

  test('valueChangePercent null bila nilai awal 0 atau titik kurang dari dua', () {
    ReportSummary summary(List<int> values) => ReportSummary(
      isDemo: true,
      period: ReportPeriod.last30Days,
      start: DateTime(2026, 10, 26),
      end: _now(),
      inbound: const MovementTotal(quantity: 0, transactionCount: 0),
      outbound: const MovementTotal(quantity: 0, transactionCount: 0),
      inventoryValue: values.isEmpty ? 0 : values.last,
      valueTrend: [for (final v in values) InventoryValuePoint(time: _now(), value: v)],
      lowStockItems: const [],
    );

    expect(summary([0, 0, 0, 5000]).valueChangePercent, isNull);
    expect(summary([5000]).valueChangePercent, isNull);
    expect(summary([1000, 1084]).valueChangePercent, closeTo(8.4, 1e-9));
  });
}
