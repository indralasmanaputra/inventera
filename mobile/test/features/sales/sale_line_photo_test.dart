import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/theme.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/inventory/presentation/widgets/item_photo.dart';
import 'package:mobile/features/sales/data/api_sales_repository.dart';
import 'package:mobile/features/sales/domain/cart.dart';
import 'package:mobile/features/sales/domain/sale.dart';
import 'package:mobile/features/sales/domain/sales_repository.dart';
import 'package:mobile/features/sales/presentation/sale_detail_page.dart';

const _url = 'http://api.test/media/products/kabel.jpg';

/// JSON baris transaksi seperti `sale.mapper.js`.
Map<String, Object?> _lineJson({Object? photoUrl = _url}) => {
  'itemId': '7',
  'itemName': 'Kabel LAN Cat6 305m',
  'sku': 'KBL-C6-305',
  'unit': 'rol',
  'unitPrice': 1450000,
  'quantity': 2,
  'subtotal': 2900000,
  'photoUrl': photoUrl,
};

class _FakeSales extends ChangeNotifier implements SalesRepository {
  _FakeSales(this.sale);

  final Sale sale;

  @override
  bool get isDemo => false;

  @override
  Listenable get changes => this;

  @override
  Future<List<Sale>> fetchSales() async => [sale];

  @override
  Future<Sale?> fetchSale(String id) async => sale;

  @override
  Future<Sale> checkout(Cart cart, {String? note}) => throw UnimplementedError();
}

Future<void> _pumpDetail(WidgetTester tester, Sale sale) async {
  tester.view.physicalSize = const Size(412, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: SaleDetailPage(repository: _FakeSales(sale), saleId: sale.id),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  group('parsing baris dari server', () {
    test('photoUrl dibaca bila ada', () {
      final line = ApiSalesRepository.parseLine(_lineJson());
      expect(line.photoUrl, _url);
      // Snapshot lain tetap.
      expect(
        (line.itemName, line.sku, line.unitPrice, line.quantity),
        ('Kabel LAN Cat6 305m', 'KBL-C6-305', 1450000, 2),
      );
    });

    test('null, kosong, bukan string, atau tidak dikirim (server lama) → null', () {
      expect(ApiSalesRepository.parseLine(_lineJson(photoUrl: null)).photoUrl, isNull);
      expect(ApiSalesRepository.parseLine(_lineJson(photoUrl: '')).photoUrl, isNull);
      expect(ApiSalesRepository.parseLine(_lineJson(photoUrl: 42)).photoUrl, isNull);
      expect(ApiSalesRepository.parseLine({..._lineJson()}..remove('photoUrl')).photoUrl, isNull);
    });
  });

  test('SaleLine.fromItem menyalin foto barang; tanpa foto → null', () {
    InventoryItem item({String? photoUrl}) => InventoryItem(
      id: '7',
      name: 'Kabel LAN Cat6 305m',
      sku: 'KBL-C6-305',
      category: 'Perangkat',
      stock: 3,
      unit: 'rol',
      minStock: 1,
      unitPrice: 1450000,
      purchasePrice: 1100000,
      photoUrl: photoUrl,
    );
    expect(SaleLine.fromItem(item(photoUrl: _url), 1).photoUrl, _url);
    expect(SaleLine.fromItem(item(), 1).photoUrl, isNull);
  });

  group('Detail Transaksi', () {
    final sale = Sale(
      id: '41',
      number: 'TRX-20261124-0007',
      time: DateTime(2026, 11, 24, 9, 5),
      lines: const [
        SaleLine(
          itemId: 'a',
          itemName: 'Kabel USB-C',
          sku: 'KBL-001',
          unit: 'pcs',
          unitPrice: 18500,
          quantity: 2,
          photoUrl: _url,
        ),
        // Barang sudah dihapus / tanpa foto.
        SaleLine(itemId: 'b', itemName: 'Router WiFi', sku: 'RTR-002', unit: 'unit', unitPrice: 1450000, quantity: 1),
      ],
    );

    testWidgets('tiap baris punya foto 40px (ukuran baku compact)', (tester) async {
      await _pumpDetail(tester, sale);

      for (final id in ['a', 'b']) {
        final photo = tester.widget<ItemPhoto>(find.byKey(Key('sale-line-photo-$id')));
        expect((photo.width, photo.height), (ItemPhotoSize.compact, ItemPhotoSize.compact), reason: id);
        // Foto berada di dalam baris barangnya.
        expect(
          find.descendant(of: find.byKey(Key('sale-line-$id')), matching: find.byKey(Key('sale-line-photo-$id'))),
          findsOneWidget,
        );
      }
    });

    testWidgets('barang berfoto → Image.network dari photoUrl', (tester) async {
      await _pumpDetail(tester, sale);

      final row = find.byKey(const Key('sale-line-photo-a'));
      expect(tester.widget<ItemPhoto>(row).photoUrl, _url);
      final network = find.descendant(of: row, matching: find.byKey(const Key('item-photo-network')));
      expect(network, findsOneWidget);
      final provider = tester.widget<Image>(network).image;
      expect(((provider is ResizeImage ? provider.imageProvider : provider) as NetworkImage).url, _url);
    });

    testWidgets('tanpa foto → ikon, teks snapshot tetap tampil', (tester) async {
      await _pumpDetail(tester, sale);

      final row = find.byKey(const Key('sale-line-photo-b'));
      expect(find.descendant(of: row, matching: find.byKey(const Key('item-photo-placeholder'))), findsOneWidget);
      expect(find.descendant(of: row, matching: find.byKey(const Key('item-photo-network'))), findsNothing);
      expect(find.text('Router WiFi'), findsOneWidget);
      expect(find.text('RTR-002'), findsOneWidget);
    });

    testWidgets('foto gagal diunduh → ikon, tidak crash', (tester) async {
      await _pumpDetail(tester, sale);
      final row = find.byKey(const Key('sale-line-photo-a'));
      final placeholder = find.descendant(of: row, matching: find.byKey(const Key('item-photo-placeholder')));
      for (var i = 0; i < 20 && placeholder.evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump();
      }
      expect(placeholder, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
