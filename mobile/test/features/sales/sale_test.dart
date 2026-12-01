import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/sales/domain/sale.dart';

InventoryItem _item({String name = 'Kertas Thermal 80x80mm', int unitPrice = 18500}) => InventoryItem(
  id: 'demo-001',
  name: name,
  sku: 'SKU-KRT-080',
  category: 'Perlengkapan',
  stock: 120,
  unit: 'rol',
  minStock: 30,
  unitPrice: unitPrice,
  purchasePrice: 13000,
);

SaleLine _line({int unitPrice = 1000, int quantity = 1}) =>
    SaleLine(itemId: 'x', itemName: 'X', sku: 'SKU-X', unit: 'pcs', unitPrice: unitPrice, quantity: quantity);

void main() {
  group('SaleLine', () {
    test('snapshot nama, SKU, satuan, dan harga jual dari barang', () {
      final line = SaleLine.fromItem(_item(), 3);
      expect(line.itemId, 'demo-001');
      expect(line.itemName, 'Kertas Thermal 80x80mm');
      expect(line.sku, 'SKU-KRT-080');
      expect(line.unit, 'rol');
      expect(line.unitPrice, 18500);
      expect(line.quantity, 3);
    });

    test('snapshot tidak berubah walau barang kemudian diubah', () {
      final line = SaleLine.fromItem(_item(), 2);
      // Barang "diubah": nama & harga baru (InventoryItem immutable → objek baru).
      final edited = _item(name: 'Kertas Thermal 80mm (Baru)', unitPrice: 25000);
      expect(edited.unitPrice, 25000);
      expect(line.itemName, 'Kertas Thermal 80x80mm');
      expect(line.unitPrice, 18500);
      expect(line.subtotal, 37000);
    });

    test('subtotal = harga × jumlah', () {
      expect(_line(unitPrice: 18500, quantity: 4).subtotal, 74000);
    });

    test('jumlah kurang dari 1 ditolak', () {
      expect(() => SaleLine.fromItem(_item(), 0), throwsArgumentError);
      expect(() => SaleLine.fromItem(_item(), -2), throwsArgumentError);
    });
  });

  group('Sale', () {
    final time = DateTime(2026, 11, 24, 10, 15);

    test('total & jumlah barang dari semua baris', () {
      final sale = Sale(
        id: 'sale-1',
        number: 'TRX-20261124-0001',
        time: time,
        lines: [_line(unitPrice: 18500, quantity: 2), _line(unitPrice: 1450000, quantity: 1)],
      );
      expect(sale.total, 1487000);
      expect(sale.totalQuantity, 3);
      expect(sale.time, time);
      expect(sale.note, isNull);
    });

    test('baris tidak bisa diubah, termasuk lewat list sumber', () {
      final source = [_line()];
      final sale = Sale(id: 'sale-1', number: 'TRX-20261124-0001', time: time, lines: source);
      source.add(_line(unitPrice: 5000));
      expect(sale.lines.length, 1);
      expect(sale.total, 1000);
      expect(() => sale.lines.add(_line()), throwsUnsupportedError);
    });

    test('transaksi tanpa barang ditolak', () {
      expect(() => Sale(id: 'sale-1', number: 'TRX-20261124-0001', time: time, lines: const []), throwsArgumentError);
    });
  });

  group('nomor transaksi', () {
    test('format TRX-YYYYMMDD-NNNN', () {
      expect(Sale.formatNumber(DateTime(2026, 11, 24, 23, 59), 1), 'TRX-20261124-0001');
      expect(Sale.formatNumber(DateTime(2026, 1, 5), 42), 'TRX-20260105-0042');
      expect(Sale.formatNumber(DateTime(2026, 1, 5), 12345), 'TRX-20260105-12345');
    });

    test('urutan kurang dari 1 ditolak', () {
      expect(() => Sale.formatNumber(DateTime(2026, 11, 24), 0), throwsArgumentError);
    });
  });
}
