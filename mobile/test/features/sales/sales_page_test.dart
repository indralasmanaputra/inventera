import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/dashboard/presentation/dashboard_page.dart';
import 'package:mobile/features/inventory/data/in_memory_inventory_repository.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/inventory/domain/stock_movement.dart';
import 'package:mobile/features/sales/domain/cart.dart';
import 'package:mobile/features/sales/domain/sale.dart';
import 'package:mobile/features/sales/domain/sales_repository.dart';
import 'package:mobile/features/sales/presentation/sales_page.dart';
import 'package:mobile/features/sales/presentation/widgets/cart_sheet.dart';
import 'package:mobile/features/sales/presentation/widgets/sale_product_tile.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';

const _tall = Size(412, 2400);

Finder _tile(String id) => find.byWidgetPredicate((w) => w is SaleProductTile && w.item.id == id);

/// Tombol "+" pada baris barang di daftar (bukan di sheet).
Finder _addButton(String id) => find.descendant(of: _tile(id), matching: find.byIcon(Symbols.add));

Finder _inSheet(Finder finder) => find.descendant(of: find.byType(CartSheet), matching: finder);

Text _summaryTotal(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('cart-summary-total')));

Future<void> _add(WidgetTester tester, String id, {int times = 1}) async {
  for (var i = 0; i < times; i++) {
    await tapVisible(tester, _addButton(id));
  }
}

Future<void> _openCart(WidgetTester tester) async {
  await tester.tap(find.text('Lihat Keranjang'));
  await tester.pumpAndSettle();
  expect(find.byType(CartSheet), findsOneWidget);
}

/// Repository penjualan yang selalu gagal saat checkout.
class _FailingSales implements SalesRepository {
  _FailingSales(this.error);
  final Object error;
  final _changes = ChangeNotifier();

  @override
  bool get isDemo => true;
  @override
  Listenable get changes => _changes;
  @override
  Future<List<Sale>> fetchSales() async => const [];
  @override
  Future<Sale?> fetchSale(String id) async => null;
  @override
  Future<Sale> checkout(Cart cart, {String? note}) async => throw error;
}

/// Repository penjualan yang checkout-nya menunggu [complete] — mensimulasikan API lambat.
class _PendingSales implements SalesRepository {
  final _changes = ChangeNotifier();
  final _completer = Completer<Sale>();
  Cart? lastCart;

  void complete() => _completer.complete(
    Sale(id: 'sale-1', number: 'TRX-20261124-0001', time: testNow(), lines: lastCart!.toSaleLines()),
  );

  @override
  bool get isDemo => true;
  @override
  Listenable get changes => _changes;
  @override
  Future<List<Sale>> fetchSales() async => const [];
  @override
  Future<Sale?> fetchSale(String id) async => null;
  @override
  Future<Sale> checkout(Cart cart, {String? note}) {
    lastCart = cart;
    return _completer.future;
  }
}

/// Inventaris memori yang `fetchItems`-nya bisa dibuat gagal (mis. jaringan putus).
class _FlakyInventory implements InventoryRepository {
  _FlakyInventory(this.inner);
  final InMemoryInventoryRepository inner;
  bool failFetch = false;

  @override
  bool get isDemo => inner.isDemo;
  @override
  Listenable get changes => inner.changes;
  @override
  Future<List<InventoryItem>> fetchItems() async {
    if (failFetch) throw StateError('jaringan putus');
    return inner.fetchItems();
  }

  @override
  Future<InventoryItem?> fetchItem(String id) => inner.fetchItem(id);
  @override
  Future<InventoryItem> create(InventoryItemInput input) => inner.create(input);
  @override
  Future<InventoryItem> update(String id, InventoryItemInput input) => inner.update(id, input);
  @override
  Future<void> delete(String id) => inner.delete(id);
  @override
  Future<List<StockMovement>> fetchMovements({String? itemId}) => inner.fetchMovements(itemId: itemId);
  @override
  Future<InventoryItem> adjustStock(String id, {required StockAdjustment type, required int quantity, String? note}) =>
      inner.adjustStock(id, type: type, quantity: quantity, note: note);
}

/// Memasang aplikasi di `/penjualan` dengan repository pilihan.
Future<void> _pumpSales(
  WidgetTester tester, {
  required InventoryRepository inventory,
  required SalesRepository sales,
}) async {
  tester.view.physicalSize = _tall;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = createAppRouter(
    initialLocation: AppRoutes.sales,
    inventoryRepository: inventory,
    salesRepository: sales,
    clock: testNow,
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(theme: AppTheme.light, routerConfig: router));
  await tester.pumpAndSettle();
}

/// Simpan Transaksi → Ya, Simpan, tanpa menunggu animasi (spinner berulang).
Future<void> _confirmCheckout(WidgetTester tester) async {
  await tester.tap(find.text('Simpan Transaksi'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ya, Simpan'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

const _stockError = SaleInsufficientStockException(
  itemId: 'demo-003',
  itemName: 'Scanner Barcode Wireless 2D',
  requested: 1,
  available: 0,
);

Finder _errorText(String text) =>
    find.descendant(of: find.byKey(const Key('cart-error')), matching: find.textContaining(text));

void main() {
  group('tampilan awal', () {
    testWidgets('judul, banner demo, tanpa bottom nav, pencarian tanpa tombol filter, keranjang kosong', (
      tester,
    ) async {
      await pumpApp(tester, AppRoutes.sales, size: _tall);

      expect(find.byType(SalesPage), findsOneWidget);
      expect(find.text('Penjualan Baru'), findsOneWidget);
      expect(find.byKey(const Key('sales-demo-banner')), findsOneWidget);
      expect(find.byType(MainBottomNav), findsNothing);
      expect(find.byType(AppSearchBar), findsOneWidget);
      expect(find.byIcon(Symbols.tune), findsNothing);
      expect(find.byType(SaleProductTile), findsNWidgets(10));
      expect(find.text('Keranjang kosong'), findsOneWidget);
      expect(_summaryTotal(tester).data, 'Rp 0');
      // Tombol keranjang nonaktif saat kosong.
      await tester.tap(find.text('Lihat Keranjang'));
      await tester.pumpAndSettle();
      expect(find.byType(CartSheet), findsNothing);
    });

    testWidgets('barang stok habis bertanda Habis dan tidak bisa ditambahkan', (tester) async {
      await pumpApp(tester, AppRoutes.sales, size: _tall);
      expect(find.descendant(of: _tile('demo-005'), matching: find.text('Habis')), findsOneWidget);
      await tapVisible(tester, _addButton('demo-005'));
      expect(find.text('Keranjang kosong'), findsOneWidget);
    });
  });

  group('pencarian & kategori', () {
    testWidgets('mencari nama/SKU, tanpa hasil, lalu reset', (tester) async {
      await pumpApp(tester, AppRoutes.sales, size: _tall);

      await tester.enterText(find.byType(EditableText), 'scanner');
      await tester.pumpAndSettle();
      expect(find.byType(SaleProductTile), findsOneWidget);
      expect(_tile('demo-003'), findsOneWidget);

      await tester.enterText(find.byType(EditableText), 'sku-prt');
      await tester.pumpAndSettle();
      expect(_tile('demo-002'), findsOneWidget);
      expect(find.byType(SaleProductTile), findsOneWidget);

      await tester.enterText(find.byType(EditableText), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('Barang Tidak Ditemukan'), findsOneWidget);
      await tapVisible(tester, find.text('Reset Pencarian'));
      expect(find.byType(SaleProductTile), findsNWidgets(10));
    });

    testWidgets('chip kategori menyaring daftar', (tester) async {
      await pumpApp(tester, AppRoutes.sales, size: _tall);
      await tapVisible(tester, find.text('Aksesori'));
      expect(find.byType(SaleProductTile), findsNWidgets(2));
      expect(_tile('demo-006'), findsOneWidget);
    });
  });

  group('keranjang', () {
    testWidgets('menambah barang memperbarui badge jumlah, ringkasan, dan total', (tester) async {
      await pumpApp(tester, AppRoutes.sales, size: _tall);
      await _add(tester, 'demo-001', times: 2); // Rp 18.500
      await _add(tester, 'demo-002'); // Rp 1.450.000

      expect(find.byKey(const Key('in-cart-demo-001')), findsOneWidget);
      expect(find.descendant(of: _tile('demo-001'), matching: find.text('×2')), findsOneWidget);
      expect(find.text('3 barang'), findsOneWidget);
      expect(_summaryTotal(tester).data, 'Rp 1.487.000');
    });

    testWidgets('tidak bisa menambah melebihi stok; pengguna diberi pesan', (tester) async {
      await pumpApp(tester, AppRoutes.sales, size: _tall);
      await _add(tester, 'demo-008', times: 4); // stok 3

      expect(find.descendant(of: _tile('demo-008'), matching: find.text('×3')), findsOneWidget);
      expect(find.text('Jumlah Mesin Kasir Android 15" di keranjang sudah mencapai stok (3 unit).'), findsOneWidget);
      await drainSnackBar(tester);
    });

    testWidgets('sheet: ubah jumlah, hapus baris, total diperbarui, lalu keranjang kosong', (tester) async {
      await pumpApp(tester, AppRoutes.sales, size: _tall);
      await _add(tester, 'demo-001');
      await _add(tester, 'demo-002');
      await _openCart(tester);

      expect(tester.widget<Text>(find.byKey(const Key('cart-total'))).data, 'Rp 1.468.500');

      // Tombol tambah pertama di sheet = stepper baris pertama (Kertas Thermal).
      await tester.tap(_inSheet(find.byIcon(Symbols.add)).first);
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(const Key('cart-subtotal-demo-001'))).data, 'Rp 37.000');
      expect(tester.widget<Text>(find.byKey(const Key('cart-total'))).data, 'Rp 1.487.000');

      // Hapus Printer (baris kedua).
      await tester.tap(_inSheet(find.byIcon(Symbols.delete)).last);
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(const Key('cart-total'))).data, 'Rp 37.000');

      await tester.tap(_inSheet(find.byIcon(Symbols.delete)));
      await tester.pumpAndSettle();
      expect(find.text('Keranjang Kosong'), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('cart-total'))).data, 'Rp 0');

      await tester.tap(find.text('Pilih Barang'));
      await tester.pumpAndSettle();
      expect(find.byType(CartSheet), findsNothing);
      expect(find.text('Keranjang kosong'), findsOneWidget);
    });
  });

  group('checkout', () {
    testWidgets('konfirmasi → stok berkurang, transaksi tersimpan, keranjang kosong', (tester) async {
      final app = await pumpApp(tester, AppRoutes.sales, size: _tall);
      await _add(tester, 'demo-001', times: 2);
      await _add(tester, 'demo-003');
      await _openCart(tester);

      await tester.tap(find.text('Simpan Transaksi'));
      await tester.pumpAndSettle();
      expect(find.text('Simpan Transaksi?'), findsOneWidget);
      expect(find.textContaining('total Rp 927.000'), findsOneWidget);

      await tester.tap(find.text('Ya, Simpan'));
      await tester.pumpAndSettle();

      expect(find.byType(CartSheet), findsNothing);
      expect(find.text('Transaksi TRX-20261124-0001 tersimpan • Rp 927.000.'), findsOneWidget);
      expect(find.text('Keranjang kosong'), findsOneWidget);
      expect((await app.repository.fetchItem('demo-001'))!.stock, 118);
      expect((await app.repository.fetchItem('demo-003'))!.stock, 5);
      final sales = await app.sales.fetchSales();
      expect(sales.single.total, 927000);
      // Daftar menampilkan stok terbaru.
      expect(find.descendant(of: _tile('demo-001'), matching: find.textContaining('Stok 118 rol')), findsOneWidget);
      await drainSnackBar(tester);
    });

    testWidgets('Periksa Lagi membatalkan tanpa menyimpan', (tester) async {
      final app = await pumpApp(tester, AppRoutes.sales, size: _tall);
      await _add(tester, 'demo-001');
      await _openCart(tester);
      await tester.tap(find.text('Simpan Transaksi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Periksa Lagi'));
      await tester.pumpAndSettle();

      expect(find.byType(CartSheet), findsOneWidget);
      expect(await app.sales.fetchSales(), isEmpty);
      expect((await app.repository.fetchItem('demo-001'))!.stock, 120);
    });

    testWidgets('checkout gagal menampilkan pesan jelas dan keranjang tetap', (tester) async {
      tester.view.physicalSize = _tall;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final inventory = InMemoryInventoryRepository(clock: testNow);
      final router = createAppRouter(
        initialLocation: AppRoutes.sales,
        inventoryRepository: inventory,
        salesRepository: _FailingSales(
          const SaleInsufficientStockException(
            itemId: 'demo-003',
            itemName: 'Scanner Barcode Wireless 2D',
            requested: 1,
            available: 0,
          ),
        ),
        clock: testNow,
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(theme: AppTheme.light, routerConfig: router));
      await tester.pumpAndSettle();

      await _add(tester, 'demo-003');
      await _openCart(tester);
      await tester.tap(find.text('Simpan Transaksi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya, Simpan'));
      await tester.pumpAndSettle();

      expect(find.byType(CartSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('cart-error')),
          matching: find.textContaining('Stok Scanner Barcode Wireless 2D tidak mencukupi (diminta 1, tersedia 0)'),
        ),
        findsOneWidget,
      );
      expect(tester.widget<Text>(find.byKey(const Key('cart-total'))).data, 'Rp 890.000');
      expect((await inventory.fetchItem('demo-003'))!.stock, 6);
    });
  });

  group('selama menyimpan (P1)', () {
    testWidgets(
      'sheet tidak bisa ditutup lewat tombol kembali, ketukan di luar, atau geser; sukses tetap diberi tahu',
      (tester) async {
        final sales = _PendingSales();
        await _pumpSales(
          tester,
          inventory: InMemoryInventoryRepository(clock: testNow),
          sales: sales,
        );
        await _add(tester, 'demo-001', times: 2);
        await _openCart(tester);
        await _confirmCheckout(tester);
        expect(sales.lastCart, isNotNull, reason: 'checkout sedang berjalan');

        // Tombol kembali Android.
        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(CartSheet), findsOneWidget);

        // Ketuk latar di atas sheet.
        await tester.tapAt(const Offset(206, 20));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(CartSheet), findsOneWidget);

        // Geser sheet ke bawah.
        await tester.drag(find.text('Keranjang'), const Offset(0, 800));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(CartSheet), findsOneWidget);
        expect(find.byType(SalesPage), findsOneWidget);

        // Transaksi selesai → sheet tertutup dan halaman memberi umpan balik.
        sales.complete();
        await tester.pumpAndSettle();
        expect(find.byType(CartSheet), findsNothing);
        expect(find.text('Transaksi TRX-20261124-0001 tersimpan • Rp 37.000.'), findsOneWidget);
        expect(find.text('Keranjang kosong'), findsOneWidget);
        await drainSnackBar(tester);
      },
    );

    testWidgets('saat tidak menyimpan, geser turun tetap menutup sheet', (tester) async {
      await pumpApp(tester, AppRoutes.sales, size: _tall);
      await _add(tester, 'demo-001');
      await _openCart(tester);
      await tester.drag(find.text('Keranjang'), const Offset(0, 800));
      await tester.pumpAndSettle();
      expect(find.byType(CartSheet), findsNothing);
      expect(find.text('1 barang'), findsOneWidget, reason: 'keranjang tetap utuh');
    });
  });

  group('checkout gagal (P2 & P3)', () {
    testWidgets('pemuatan ulang yang ikut gagal tidak menggantikan galat checkout asli', (tester) async {
      final inventory = _FlakyInventory(InMemoryInventoryRepository(clock: testNow));
      await _pumpSales(tester, inventory: inventory, sales: _FailingSales(_stockError));
      await _add(tester, 'demo-003');
      await _openCart(tester);

      inventory.failFetch = true;
      await _confirmCheckout(tester);
      await tester.pumpAndSettle();

      expect(_errorText('Stok Scanner Barcode Wireless 2D tidak mencukupi (diminta 1, tersedia 0)'), findsOneWidget);
      expect(_errorText('Transaksi gagal disimpan'), findsNothing);
      expect(find.byType(CartSheet), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('cart-total'))).data, 'Rp 890.000');
    });

    testWidgets('pesan galat hilang setelah jumlah diubah, dan setelah barang dihapus', (tester) async {
      await _pumpSales(
        tester,
        inventory: InMemoryInventoryRepository(clock: testNow),
        sales: _FailingSales(_stockError),
      );
      await _add(tester, 'demo-001');
      await _add(tester, 'demo-003');
      await _openCart(tester);

      // Gagal → pesan tampil → ubah jumlah → pesan hilang.
      await _confirmCheckout(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cart-error')), findsOneWidget);
      await tester.tap(_inSheet(find.byIcon(Symbols.add)).first);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cart-error')), findsNothing);
      expect(tester.widget<Text>(find.byKey(const Key('cart-subtotal-demo-001'))).data, 'Rp 37.000');

      // Gagal lagi → pesan tampil → hapus barang → pesan hilang.
      await _confirmCheckout(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cart-error')), findsOneWidget);
      await tester.tap(_inSheet(find.byIcon(Symbols.delete)).last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cart-error')), findsNothing);
      expect(tester.widget<Text>(find.byKey(const Key('cart-total'))).data, 'Rp 37.000');
    });

    testWidgets('pesan galat tetap tampil bila keranjang hanya diselaraskan tanpa perubahan', (tester) async {
      final inventory = InMemoryInventoryRepository(clock: testNow);
      await _pumpSales(tester, inventory: inventory, sales: _FailingSales(_stockError));
      await _add(tester, 'demo-003');
      await _openCart(tester);
      await _confirmCheckout(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cart-error')), findsOneWidget);

      // Perubahan inventaris pada barang lain → keranjang diselaraskan, isinya sama.
      await tester.runAsync(() => inventory.adjustStock('demo-001', type: StockAdjustment.inbound, quantity: 1));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cart-error')), findsOneWidget);
    });
  });

  group('selaras dengan inventaris', () {
    testWidgets('harga diubah di luar → total mengikuti harga baru dan sama dengan total transaksi', (tester) async {
      final app = await pumpApp(tester, AppRoutes.sales, size: _tall);
      await _add(tester, 'demo-006', times: 2); // Kabel Rp 25.000
      expect(_summaryTotal(tester).data, 'Rp 50.000');

      final cable = (await app.repository.fetchItem('demo-006'))!;
      await tester.runAsync(
        () => app.repository.update(
          'demo-006',
          InventoryItemInput(
            name: cable.name,
            sku: cable.sku,
            category: cable.category,
            unit: cable.unit,
            stock: cable.stock,
            minStock: cable.minStock,
            purchasePrice: cable.purchasePrice,
            unitPrice: 27500,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(_summaryTotal(tester).data, 'Rp 55.000');
      expect(find.text('Harga Kabel USB Type-C 1 m diperbarui menjadi Rp 27.500.'), findsOneWidget);

      await _openCart(tester);
      expect(tester.widget<Text>(find.byKey(const Key('cart-total'))).data, 'Rp 55.000');
      await tester.tap(find.text('Simpan Transaksi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya, Simpan'));
      await tester.pumpAndSettle();
      expect((await app.sales.fetchSales()).single.total, 55000);
      await drainSnackBar(tester);
    });

    testWidgets('stok berkurang di luar → jumlah keranjang diturunkan dengan pesan', (tester) async {
      final app = await pumpApp(tester, AppRoutes.sales, size: _tall);
      await _add(tester, 'demo-003', times: 4); // Scanner stok 6

      await tester.runAsync(() => app.repository.adjustStock('demo-003', type: StockAdjustment.outbound, quantity: 4));
      await tester.pumpAndSettle();

      expect(find.descendant(of: _tile('demo-003'), matching: find.text('×2')), findsOneWidget);
      expect(find.text('2 barang'), findsOneWidget);
      expect(
        find.text('Jumlah Scanner Barcode Wireless 2D diturunkan menjadi 2 sesuai stok tersedia.'),
        findsOneWidget,
      );
      await drainSnackBar(tester);
    });

    testWidgets('barang dihapus saat sheet terbuka → dikeluarkan dan pesan tampil di sheet', (tester) async {
      final app = await pumpApp(tester, AppRoutes.sales, size: _tall);
      await _add(tester, 'demo-001');
      await _add(tester, 'demo-002');
      await _openCart(tester);

      await tester.runAsync(() => app.repository.delete('demo-001'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('cart-notice')),
          matching: find.text('Kertas Thermal 80x80mm dihapus dari inventaris dan dikeluarkan dari keranjang.'),
        ),
        findsOneWidget,
      );
      expect(tester.widget<Text>(find.byKey(const Key('cart-total'))).data, 'Rp 1.450.000');
      await drainSnackBar(tester);
    });
  });

  group('kembali', () {
    testWidgets('keranjang berisi → konfirmasi; Lanjut Belanja tetap, Ya, Kosongkan keluar tanpa ubah stok', (
      tester,
    ) async {
      final app = await pumpApp(tester, AppRoutes.sales, size: _tall);
      await _add(tester, 'demo-001');

      await tester.tap(find.byIcon(Symbols.arrow_back));
      await tester.pumpAndSettle();
      expect(find.text('Kosongkan Keranjang?'), findsOneWidget);
      await tester.tap(find.text('Lanjut Belanja'));
      await tester.pumpAndSettle();
      expect(find.byType(SalesPage), findsOneWidget);

      // Tombol kembali sistem juga meminta konfirmasi.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Kosongkan Keranjang?'), findsOneWidget);
      await tester.tap(find.text('Ya, Kosongkan'));
      await tester.pumpAndSettle();

      expect(find.byType(SalesPage), findsNothing);
      expect(find.byType(DashboardPage), findsOneWidget);
      expect((await app.repository.fetchItem('demo-001'))!.stock, 120);
    });
  });

  group('responsif', () {
    for (final size in const [Size(320, 568), Size(412, 915), Size(800, 360), Size(1024, 768)]) {
      testWidgets('tidak overflow pada ${size.width.toInt()}x${size.height.toInt()} (daftar & keranjang)', (
        tester,
      ) async {
        await pumpApp(tester, AppRoutes.sales, size: size);
        await _add(tester, 'demo-002');
        await _add(tester, 'demo-008');
        await tester.drag(find.byType(ListView), const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await _openCart(tester);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
