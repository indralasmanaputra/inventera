import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/inventory/domain/inventory_validator.dart';

InventoryFormValues _values({
  String name = 'Timbangan Paket Digital 40kg',
  String sku = 'SKU-TMB-040',
  String barcode = '',
  String? category = 'Gudang',
  String? unit = 'unit',
  int stock = 15,
  int minStock = 3,
  String purchase = '320000',
  String selling = '450000',
  String description = '',
}) => InventoryFormValues(
  name: name,
  sku: sku,
  barcode: barcode,
  category: category,
  unit: unit,
  stock: stock,
  minStock: minStock,
  purchasePrice: purchase,
  sellingPrice: selling,
  description: description,
);

List<String> _errors(InventoryFormValues v, {List<String> skus = const []}) =>
    InventoryValidator.validate(v, existingSkus: skus);

void main() {
  test('nilai valid tanpa error', () => expect(_errors(_values()), isEmpty));

  test('nama wajib dan 3–80 karakter', () {
    expect(_errors(_values(name: '  ')), [InventoryValidator.nameRequired]);
    expect(_errors(_values(name: 'AB')), [InventoryValidator.nameLength]);
    expect(_errors(_values(name: 'A' * 81)), [InventoryValidator.nameLength]);
  });

  test('SKU wajib, format, panjang, dan unik', () {
    expect(_errors(_values(sku: '')), [InventoryValidator.skuRequired]);
    expect(_errors(_values(sku: 'SKU 01')), [InventoryValidator.skuFormat]);
    expect(_errors(_values(sku: 'AB')), [InventoryValidator.skuLength]);
    expect(_errors(_values(sku: 'sku-prt-080'), skus: ['SKU-PRT-080']), [InventoryValidator.skuDuplicate]);
  });

  test('barcode opsional, bila diisi 8–14 digit', () {
    expect(_errors(_values(barcode: '')), isEmpty);
    expect(_errors(_values(barcode: '8991234567890')), isEmpty);
    expect(_errors(_values(barcode: '12345')), [InventoryValidator.barcodeFormat]);
    expect(_errors(_values(barcode: '89912345ABC')), [InventoryValidator.barcodeFormat]);
  });

  test('kategori dan satuan wajib dipilih', () {
    expect(_errors(_values(category: null, unit: null)), [
      InventoryValidator.categoryRequired,
      InventoryValidator.unitRequired,
    ]);
  });

  test('stok dan batas minimum dalam rentang', () {
    expect(_errors(_values(stock: -1)), [InventoryValidator.stockRange]);
    expect(_errors(_values(minStock: 1000000)), [InventoryValidator.minStockRange]);
  });

  test('harga wajib dan berupa angka bulat', () {
    expect(_errors(_values(purchase: '', selling: '')), [
      InventoryValidator.purchaseRequired,
      InventoryValidator.sellingRequired,
    ]);
    expect(_errors(_values(purchase: '320.000')), [InventoryValidator.priceFormat]);
  });

  test('harga jual boleh lebih rendah dari harga beli', () {
    expect(_errors(_values(purchase: '500000', selling: '450000')), isEmpty);
  });

  test('deskripsi maksimal 500 karakter', () {
    expect(_errors(_values(description: 'a' * 501)), [InventoryValidator.descriptionLength]);
  });

  test('toInput merapikan nilai', () {
    final input = InventoryValidator.toInput(
      _values(name: '  Timbangan  ', sku: ' sku-tmb-040 ', barcode: ' ', description: ' Rak A3 '),
    );
    expect(input.name, 'Timbangan');
    expect(input.sku, 'SKU-TMB-040');
    expect(input.barcode, isNull);
    expect(input.description, 'Rak A3');
    expect(input.purchasePrice, 320000);
    expect(input.unitPrice, 450000);
  });
}
