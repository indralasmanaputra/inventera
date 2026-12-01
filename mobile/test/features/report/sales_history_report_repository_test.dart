import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/inventory/data/in_memory_inventory_repository.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/report/data/sales_history_report_repository.dart';
import 'package:mobile/features/report/domain/report_summary.dart';
import 'package:mobile/features/report/domain/sales_report_summary.dart';
import 'package:mobile/features/sales/data/in_memory_sales_repository.dart';
import 'package:mobile/features/sales/domain/cart.dart';
import 'package:mobile/features/sales/domain/sale.dart';
import 'package:mobile/features/sales/domain/sales_repository.dart';

/// Selasa, 24 Nov 2026 pukul 09.00.
final _now = DateTime(2026, 11, 24, 9);

SaleLine _line(String itemId, {int quantity = 1, int price = 1000, String? name, String unit = 'pcs'}) => SaleLine(
  itemId: itemId,
  itemName: name ?? 'Barang $itemId',
  sku: 'SKU-${itemId.toUpperCase()}',
  unit: unit,
  unitPrice: price,
  quantity: quantity,
);

var _seq = 0;
Sale _sale(DateTime time, List<SaleLine> lines, {String? id}) {
  final n = ++_seq;
  return Sale(id: id ?? 'sale-$n', number: 'TRX-TEST-$n', time: time, lines: lines);
}

/// Repository penjualan buatan test: mengembalikan [sales] apa adanya.
class _FakeSales implements SalesRepository {
  _FakeSales([this.sales = const []]);

  List<Sale> sales;
  final notifier = ChangeNotifier();

  @override
  bool get isDemo => true;
  @override
  Listenable get changes => notifier;
  @override
  Future<List<Sale>> fetchSales() async => List.unmodifiable(sales);
  @override
  Future<Sale?> fetchSale(String id) async => null;
  @override
  Future<Sale> checkout(Cart cart, {String? note}) => throw UnimplementedError();
}

SalesHistoryReportRepository _repo(List<Sale> sales) =>
    SalesHistoryReportRepository(sales: _FakeSales(sales), clock: () => _now);

List<int> _revenues(SalesReportSummary s) => [for (final b in s.buckets) b.revenue];

void main() {
  group('periode kosong', () {
    test('tanpa transaksi → nol, koleksi kosong, bucket tetap lengkap', () async {
      final summary = await _repo(const []).fetchSummary(ReportPeriod.last30Days);
      expect(summary.isDemo, isTrue);
      expect(summary.period, ReportPeriod.last30Days);
      expect(summary.start, DateTime(2026, 10, 26));
      expect(summary.end, _now);
      expect(summary.revenue, 0);
      expect(summary.transactionCount, 0);
      expect(summary.itemsSold, 0);
      expect(summary.averageTransactionValue, 0);
      expect(summary.isEmpty, isTrue);
      expect(summary.topProducts, isEmpty);
      expect(summary.recentSales, isEmpty);
      expect(summary.buckets.length, 30);
      expect(summary.buckets.every((b) => b.revenue == 0 && b.transactionCount == 0 && b.quantity == 0), isTrue);
    });

    test('semua transaksi di luar periode → nol', () async {
      final summary = await _repo([
        _sale(DateTime(2026, 11, 17, 23, 59), [_line('a', quantity: 3)]),
        _sale(DateTime(2026, 11, 24, 10), [_line('a')]), // setelah "sekarang"
      ]).fetchSummary(ReportPeriod.last7Days);
      expect(summary.isEmpty, isTrue);
      expect(summary.revenue, 0);
      expect(summary.itemsSold, 0);
      expect(summary.topProducts, isEmpty);
      expect(summary.recentSales, isEmpty);
    });
  });

  group('omzet, jumlah transaksi, barang terjual', () {
    final sales = [
      _sale(DateTime(2026, 11, 20, 10), [
        _line('a', quantity: 2, price: 18500, unit: 'rol'),
        _line('b', price: 1450000, unit: 'unit'),
      ]), // 1.487.000
      _sale(DateTime(2026, 11, 22, 14), [_line('a', price: 18500, unit: 'rol')]), // 18.500
      _sale(DateTime(2026, 11, 24, 8), [_line('c', quantity: 3, price: 25000)]), // 75.000
    ];

    test('omzet dari snapshot dan jumlah transaksi', () async {
      final summary = await _repo(sales).fetchSummary(ReportPeriod.last7Days);
      expect(summary.revenue, 1580500);
      expect(summary.transactionCount, 3);
      expect(summary.isEmpty, isFalse);
    });

    test('barang terjual menjumlahkan semua satuan', () async {
      final summary = await _repo(sales).fetchSummary(ReportPeriod.last7Days);
      expect(summary.itemsSold, 2 + 1 + 1 + 3);
    });

    test('rata-rata nilai transaksi dibulatkan ke Rupiah terdekat', () async {
      final summary = await _repo(sales).fetchSummary(ReportPeriod.last7Days);
      expect(summary.averageTransactionValue, 526833); // 1.580.500 / 3 = 526.833,33
    });
  });

  group('batas periode', () {
    test('tepat di awal periode dan tepat "sekarang" ikut; sebelum awal dan setelah sekarang tidak', () async {
      final summary = await _repo([
        _sale(DateTime(2026, 11, 17, 23, 59, 59, 999), [_line('x', price: 1)]),
        _sale(DateTime(2026, 11, 18), [_line('a', price: 100)]),
        _sale(_now, [_line('b', price: 200)]),
        _sale(_now.add(const Duration(milliseconds: 1)), [_line('y', price: 1)]),
      ]).fetchSummary(ReportPeriod.last7Days);

      expect(summary.start, DateTime(2026, 11, 18));
      expect(summary.transactionCount, 2);
      expect(summary.revenue, 300);
      expect(summary.buckets.first.revenue, 100);
      expect(summary.buckets.last.revenue, 200);
      expect([for (final p in summary.topProducts) p.itemId], ['b', 'a']);
    });

    test('Bulan Ini tidak menghitung akhir bulan lalu; Tahun Ini tidak menghitung akhir tahun lalu', () async {
      final repo = _repo([
        _sale(DateTime(2025, 12, 31, 23, 59), [_line('a', price: 1)]),
        _sale(DateTime(2026, 10, 31, 23, 59), [_line('a', price: 10)]),
        _sale(DateTime(2026, 11, 1), [_line('a', price: 100)]),
      ]);
      expect((await repo.fetchSummary(ReportPeriod.thisMonth)).revenue, 100);
      expect((await repo.fetchSummary(ReportPeriod.thisYear)).revenue, 110);
    });
  });

  group('bucket grafik', () {
    test('7 Hari: 7 bucket harian, terlama lebih dulu', () async {
      final summary = await _repo([
        _sale(DateTime(2026, 11, 18, 8), [_line('a', quantity: 2, price: 500)]),
        _sale(DateTime(2026, 11, 18, 17), [_line('b', price: 300)]),
        _sale(DateTime(2026, 11, 24, 7), [_line('a', price: 500)]),
      ]).fetchSummary(ReportPeriod.last7Days);

      expect(summary.bucketUnit, SalesBucketUnit.day);
      expect([for (final b in summary.buckets) b.start], [for (var d = 18; d <= 24; d++) DateTime(2026, 11, d)]);
      expect(_revenues(summary), [1300, 0, 0, 0, 0, 0, 500]);
      expect(summary.buckets.first.transactionCount, 2);
      expect(summary.buckets.first.quantity, 3);
      expect(summary.buckets.last.transactionCount, 1);
    });

    test('30 Hari: 30 bucket harian lintas bulan (26 Okt – 24 Nov)', () async {
      final summary = await _repo([
        _sale(DateTime(2026, 10, 26, 8), [_line('a', price: 100)]),
        _sale(DateTime(2026, 10, 31, 20), [_line('a', price: 200)]),
        _sale(DateTime(2026, 11, 1, 1), [_line('a', price: 300)]),
        _sale(DateTime(2026, 11, 24, 9), [_line('a', price: 400)]),
      ]).fetchSummary(ReportPeriod.last30Days);

      expect(summary.bucketUnit, SalesBucketUnit.day);
      expect(summary.buckets.length, 30);
      expect(summary.buckets.first.start, DateTime(2026, 10, 26));
      expect(summary.buckets[5].start, DateTime(2026, 10, 31));
      expect(summary.buckets[6].start, DateTime(2026, 11, 1));
      expect(summary.buckets.last.start, DateTime(2026, 11, 24));
      expect(summary.buckets[0].revenue, 100);
      expect(summary.buckets[5].revenue, 200);
      expect(summary.buckets[6].revenue, 300);
      expect(summary.buckets[29].revenue, 400);
      expect(_revenues(summary).fold(0, (a, b) => a + b), summary.revenue);
    });

    test('Bulan Ini: bucket harian dari tanggal 1 sampai hari ini', () async {
      final summary = await _repo([
        _sale(DateTime(2026, 11, 1, 0, 0), [_line('a', price: 100)]),
        _sale(DateTime(2026, 11, 15, 12), [_line('a', price: 200)]),
      ]).fetchSummary(ReportPeriod.thisMonth);

      expect(summary.bucketUnit, SalesBucketUnit.day);
      expect(summary.buckets.length, 24);
      expect(summary.buckets.first.start, DateTime(2026, 11, 1));
      expect(summary.buckets.last.start, DateTime(2026, 11, 24));
      expect(summary.buckets[0].revenue, 100);
      expect(summary.buckets[14].revenue, 200);
    });

    test('Tahun Ini: bucket bulanan Januari sampai bulan berjalan', () async {
      final summary = await _repo([
        _sale(DateTime(2026, 1, 1), [_line('a', price: 100)]),
        _sale(DateTime(2026, 3, 15, 10), [_line('a', quantity: 2, price: 200)]),
        _sale(DateTime(2026, 11, 2), [_line('a', price: 300)]),
        _sale(DateTime(2026, 11, 24, 8), [_line('b', price: 50)]),
      ]).fetchSummary(ReportPeriod.thisYear);

      expect(summary.bucketUnit, SalesBucketUnit.month);
      expect([for (final b in summary.buckets) b.start], [for (var m = 1; m <= 11; m++) DateTime(2026, m)]);
      expect(_revenues(summary), [100, 0, 400, 0, 0, 0, 0, 0, 0, 0, 350]);
      expect(summary.buckets[2].quantity, 2);
      expect(summary.buckets[10].transactionCount, 2);
    });
  });

  group('produk terlaris', () {
    test('dikelompokkan per itemId; snapshot dari transaksi terbaru', () async {
      final summary = await _repo([
        _sale(DateTime(2026, 11, 20), [_line('a', quantity: 2, price: 1000, name: 'Kabel Lama')]),
        _sale(DateTime(2026, 11, 23), [_line('a', quantity: 3, price: 1200, name: 'Kabel Baru')]),
        // itemId berbeda dengan nama sama tetap terpisah.
        _sale(DateTime(2026, 11, 22), [_line('b', quantity: 1, price: 900, name: 'Kabel Baru')]),
      ]).fetchSummary(ReportPeriod.last7Days);

      expect(summary.topProducts.length, 2);
      final a = summary.topProducts.first;
      expect(
        [a.itemId, a.itemName, a.sku, a.unit, a.quantity, a.revenue],
        ['a', 'Kabel Baru', 'SKU-A', 'pcs', 5, 2 * 1000 + 3 * 1200],
      );
      expect(summary.topProducts.last.itemId, 'b');
    });

    test('urutan: jumlah terbesar, lalu omzet, lalu nama; dibatasi 5', () async {
      final summary = await _repo([
        _sale(DateTime(2026, 11, 20), [
          _line('q10', quantity: 10, price: 1, name: 'Zeta'),
          _line('q5-rev-high', quantity: 5, price: 900, name: 'Beta'),
          _line('q5-rev-low', quantity: 5, price: 100, name: 'Alfa'),
          _line('q2-b', quantity: 2, price: 100, name: 'bravo'),
          _line('q2-a', quantity: 2, price: 100, name: 'Alpha'),
          _line('q1', quantity: 1, price: 99999, name: 'Mahal'),
        ]),
      ]).fetchSummary(ReportPeriod.last7Days);

      expect([for (final p in summary.topProducts) p.itemId], ['q10', 'q5-rev-high', 'q5-rev-low', 'q2-a', 'q2-b']);
      expect(summary.topProducts.length, 5);
      expect(() => summary.topProducts.removeAt(0), throwsUnsupportedError);
    });

    test('hanya transaksi dalam periode yang dihitung', () async {
      final summary = await _repo([
        _sale(DateTime(2026, 11, 10), [_line('a', quantity: 100)]),
        _sale(DateTime(2026, 11, 20), [_line('b', quantity: 2)]),
      ]).fetchSummary(ReportPeriod.last7Days);
      expect([for (final p in summary.topProducts) p.itemId], ['b']);
    });
  });

  group('riwayat transaksi', () {
    test('terbaru lebih dulu, dibatasi 10, hanya dalam periode', () async {
      final sales = [
        for (var h = 0; h < 12; h++) _sale(DateTime(2026, 11, 23, h), [_line('a')], id: 'h$h'),
        _sale(DateTime(2026, 11, 1), [_line('a')], id: 'old'),
      ]..shuffle(Random(7)); // urutan masukan acak namun dapat diulang
      final summary = await _repo(sales).fetchSummary(ReportPeriod.last7Days);

      expect(summary.transactionCount, 12);
      expect([for (final s in summary.recentSales) s.id], [for (var h = 11; h >= 2; h--) 'h$h']);
      expect(() => summary.recentSales.removeAt(0), throwsUnsupportedError);
    });

    test('waktu sama → mengikuti urutan dari repository (yang dicatat belakangan lebih dulu)', () async {
      final t = DateTime(2026, 11, 23, 10);
      final summary = await _repo([
        _sale(t, [_line('a')], id: 'later'),
        _sale(t, [_line('a')], id: 'earlier'),
      ]).fetchSummary(ReportPeriod.last7Days);
      expect([for (final s in summary.recentSales) s.id], ['later', 'earlier']);
    });
  });

  group('integrasi dengan repository penjualan & inventaris', () {
    late InMemoryInventoryRepository inventory;
    late InMemorySalesRepository sales;
    late SalesHistoryReportRepository report;

    setUp(() {
      inventory = InMemoryInventoryRepository(clock: () => _now, movementSeed: null);
      sales = InMemorySalesRepository(inventory: inventory, clock: () => _now);
      report = SalesHistoryReportRepository(sales: sales, clock: () => _now);
    });

    test('riwayat kosong di awal (tanpa data contoh)', () async {
      final summary = await report.fetchSummary(ReportPeriod.last30Days);
      expect(summary.isEmpty, isTrue);
      expect(summary.revenue, 0);
    });

    test('snapshot produk tetap ada walau barang diubah lalu dihapus dari inventaris', () async {
      final cable = (await inventory.fetchItem('demo-006'))!;
      await sales.checkout(const Cart().add(cable, quantity: 2));

      await inventory.update(
        cable.id,
        InventoryItemInput(
          name: 'Kabel Nama Baru',
          sku: 'SKU-BARU-001',
          category: cable.category,
          unit: 'pak',
          stock: cable.stock,
          minStock: cable.minStock,
          purchasePrice: cable.purchasePrice,
          unitPrice: 99000,
        ),
      );
      await inventory.delete(cable.id);

      final summary = await report.fetchSummary(ReportPeriod.last30Days);
      final product = summary.topProducts.single;
      expect(
        [product.itemId, product.itemName, product.sku, product.unit, product.quantity, product.revenue],
        [cable.id, cable.name, cable.sku, cable.unit, 2, 2 * cable.unitPrice],
      );
      expect(summary.revenue, 2 * cable.unitPrice);
      expect(summary.recentSales.single.lines.single.itemName, cable.name);
    });

    test('changes diteruskan dari repository penjualan', () async {
      var count = 0;
      report.changes.addListener(() => count++);
      await sales.checkout(const Cart().add((await inventory.fetchItem('demo-001'))!));
      expect(count, 1);
      expect((await report.fetchSummary(ReportPeriod.last7Days)).transactionCount, 1);
    });
  });

  test('changes adalah Listenable milik SalesRepository', () {
    final fake = _FakeSales();
    final repo = SalesHistoryReportRepository(sales: fake, clock: () => _now);
    expect(repo.changes, same(fake.notifier));
    var count = 0;
    repo.changes.addListener(() => count++);
    fake.notifier.notifyListeners();
    expect(count, 1);
  });
}
