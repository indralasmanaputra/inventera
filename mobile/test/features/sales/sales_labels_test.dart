import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/sales/domain/cart.dart';
import 'package:mobile/features/sales/domain/sale.dart';
import 'package:mobile/features/sales/domain/sales_repository.dart';
import 'package:mobile/features/sales/presentation/sales_labels.dart';

void main() {
  test('ringkasan keranjang dan pesan konfirmasi memakai format Indonesia', () {
    expect(SalesLabels.cartSummary(1248, 148500000), '1.248 barang • Rp 148.500.000');
    expect(
      SalesLabels.confirmMessage(3, 927000),
      '3 barang dengan total Rp 927.000. Stok barang akan dikurangi setelah transaksi disimpan.',
    );
  });

  test('pesan transaksi tersimpan berisi nomor dan total', () {
    final sale = Sale(
      id: 's1',
      number: 'TRX-20261124-0001',
      time: DateTime(2026, 11, 24),
      lines: const [SaleLine(itemId: 'a', itemName: 'A', sku: 'S', unit: 'pcs', unitPrice: 18500, quantity: 2)],
    );
    expect(SalesLabels.saved(sale), 'Transaksi TRX-20261124-0001 tersimpan • Rp 37.000.');
  });

  group('pesan galat checkout', () {
    test('keranjang kosong', () {
      expect(SalesLabels.checkoutError(const EmptyCartException()), contains('Keranjang masih kosong'));
    });

    test('barang dihapus menyebut nama barang', () {
      expect(
        SalesLabels.checkoutError(const SaleItemNotFoundException(itemId: 'a', itemName: 'Kabel USB')),
        'Kabel USB sudah dihapus dari inventaris dan dikeluarkan dari keranjang.',
      );
    });

    test('stok tidak cukup menyebut nama, jumlah diminta, dan stok tersedia', () {
      final message = SalesLabels.checkoutError(
        const SaleInsufficientStockException(itemId: 'a', itemName: 'Scanner', requested: 1200, available: 3),
      );
      expect(message, startsWith('Stok Scanner tidak mencukupi (diminta 1.200, tersedia 3).'));
    });

    test('galat lain memakai pesan umum', () {
      expect(SalesLabels.checkoutError(StateError('x')), 'Transaksi gagal disimpan. Periksa keranjang lalu coba lagi.');
    });
  });

  group('pesan penyesuaian keranjang', () {
    CartAdjustment adj(CartAdjustmentType type, {int? from, int? to}) =>
        CartAdjustment(itemId: 'a', itemName: 'Kabel USB', type: type, from: from, to: to);

    test('setiap jenis penyesuaian', () {
      expect(SalesLabels.adjustment(adj(CartAdjustmentType.removedDeleted)), contains('dihapus dari inventaris'));
      expect(
        SalesLabels.adjustment(adj(CartAdjustmentType.removedOutOfStock)),
        'Stok Kabel USB habis dan dikeluarkan dari keranjang.',
      );
      expect(
        SalesLabels.adjustment(adj(CartAdjustmentType.quantityReduced, from: 8, to: 3)),
        'Jumlah Kabel USB diturunkan menjadi 3 sesuai stok tersedia.',
      );
      expect(
        SalesLabels.adjustment(adj(CartAdjustmentType.priceChanged, from: 25000, to: 27500)),
        'Harga Kabel USB diperbarui menjadi Rp 27.500.',
      );
    });

    test('beberapa penyesuaian diringkas', () {
      expect(SalesLabels.adjustments(const []), '');
      expect(
        SalesLabels.adjustments([adj(CartAdjustmentType.removedOutOfStock), adj(CartAdjustmentType.removedDeleted)]),
        'Stok Kabel USB habis dan dikeluarkan dari keranjang. Ada 1 penyesuaian lain di keranjang.',
      );
    });

    test('batas stok', () {
      expect(SalesLabels.stockLimit('Scanner', 6, 'unit'), 'Jumlah Scanner di keranjang sudah mencapai stok (6 unit).');
    });
  });
}
