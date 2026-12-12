import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/dashboard/presentation/activity_history_page.dart';
import 'package:mobile/features/dashboard/presentation/dashboard_page.dart';
import 'package:mobile/features/dashboard/presentation/widgets/activity_tile.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/inventory/domain/stock_movement.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';

StockMovement _m(
  String id, {
  StockMovementType type = StockMovementType.inbound,
  int quantity = 3,
  String name = 'Kabel LAN Cat6 305m',
  String? note,
  int? stockAfter,
  DateTime? time,
}) => StockMovement(
  id: id,
  itemId: 'i$id',
  itemName: name,
  unit: 'rol',
  type: type,
  quantity: quantity,
  time: time ?? DateTime(2026, 11, 24, 8, 5),
  note: note,
  stockAfter: stockAfter,
);

/// Feed palsu: setiap permintaan menunggu [respond] (atau langsung dijawab [auto]).
class _FakeFeed implements StockMovementFeed {
  final ValueNotifier<int> _changes = ValueNotifier(0);
  final List<({String? cursor, int limit, Completer<StockMovementPage> completer})> calls = [];

  /// Bila diisi, permintaan langsung dijawab dari sini (kunci = cursor, `null` = halaman pertama).
  Map<String?, StockMovementPage>? auto;

  @override
  Listenable get changes => _changes;

  void notify() => _changes.value++;

  @override
  Future<StockMovementPage> fetchMovementPage({String? cursor, int limit = 30}) {
    final completer = Completer<StockMovementPage>();
    calls.add((cursor: cursor, limit: limit, completer: completer));
    final page = auto?[cursor];
    if (page != null) completer.complete(page);
    return completer.future;
  }

  void respond(StockMovementPage page) => calls.last.completer.complete(page);
  void fail() => calls.last.completer.completeError(Exception('offline'));
}

Future<void> _pumpPage(WidgetTester tester, _FakeFeed feed, {int pageSize = 30}) async {
  tester.view.physicalSize = const Size(412, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: ActivityHistoryPage(feed: feed, clock: testNow, pageSize: pageSize),
    ),
  );
}

Finder get _tiles => find.byType(ActivityTile);
final _more = find.byKey(const Key('activity-history-more'));

void main() {
  group('label', () {
    test('waktu lengkap WIB & stok akhir', () {
      expect(ActivityTile.fullTime(DateTime(2026, 11, 24, 8, 5)), '24 Nov 2026 • 08:05 WIB');
      expect(ActivityTile.stockAfterLabel(12, 'rol'), 'Stok akhir 12 rol');
    });
  });

  testWidgets('loading → daftar lengkap dengan jenis, nama, jumlah, waktu, catatan, stok akhir', (tester) async {
    final feed = _FakeFeed();
    await _pumpPage(tester, feed);

    expect(find.byKey(const Key('activity-history-loading')), findsOneWidget);
    expect(find.text('Riwayat Aktivitas'), findsOneWidget);
    expect(feed.calls.single.cursor, isNull);
    expect(feed.calls.single.limit, 30);

    feed.respond(
      StockMovementPage(
        items: [
          _m(
            '4',
            type: StockMovementType.removed,
            quantity: 2,
            name: 'Rak Besi',
            note: 'Barang dihapus',
            stockAfter: 0,
          ),
          _m('3', type: StockMovementType.outbound, quantity: 5, note: 'Penjualan PJ-0001', stockAfter: 10),
          _m('2', type: StockMovementType.inbound, quantity: 3, note: 'Restok supplier', stockAfter: 15),
          _m(
            '1',
            type: StockMovementType.created,
            quantity: 12,
            name: 'Kertas Struk',
            time: DateTime(2026, 11, 20, 14),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('activity-history-loading')), findsNothing);
    expect(_tiles, findsNWidgets(4));
    expect(tester.widgetList<ActivityTile>(_tiles).every((t) => t.showDetails), isTrue);

    Finder inTile(String id, String text) =>
        find.descendant(of: find.byKey(ValueKey('activity-$id')), matching: find.text(text));

    // Jenis • waktu lengkap (WIB)
    expect(inTile('2', 'Stok masuk • 24 Nov 2026 • 08:05 WIB'), findsOneWidget);
    expect(inTile('3', 'Stok keluar • 24 Nov 2026 • 08:05 WIB'), findsOneWidget);
    expect(inTile('1', 'Barang baru • 20 Nov 2026 • 14:00 WIB'), findsOneWidget);
    expect(inTile('4', 'Barang dihapus • 24 Nov 2026 • 08:05 WIB'), findsOneWidget);
    // Nama barang
    expect(inTile('1', 'Kertas Struk'), findsOneWidget);
    expect(inTile('4', 'Rak Besi'), findsOneWidget);
    // Jumlah bertanda (± sesuai jenis); penghapusan tanpa angka
    expect(inTile('2', '+3 rol'), findsOneWidget);
    expect(inTile('3', '-5 rol'), findsOneWidget);
    expect(inTile('1', '+12 rol'), findsOneWidget);
    expect(inTile('4', 'Dihapus'), findsOneWidget);
    // Catatan & stok akhir
    expect(inTile('2', 'Restok supplier'), findsOneWidget);
    expect(inTile('3', 'Stok akhir 10 rol'), findsOneWidget);
    expect(inTile('4', 'Stok akhir 0 rol'), findsOneWidget);
    // Tanpa catatan/stok akhir → barisnya tidak ada
    final tile1 = find.byKey(const ValueKey('activity-1'));
    expect(find.descendant(of: tile1, matching: find.byKey(const Key('activity-note'))), findsNothing);
    expect(find.descendant(of: tile1, matching: find.byKey(const Key('activity-stock-after'))), findsNothing);

    // Halaman terakhir → tanpa tombol muat
    expect(_more, findsNothing);
    expect(find.byKey(const Key('activity-history-end')), findsOneWidget);
  });

  testWidgets('kosong → "Belum Ada Aktivitas"', (tester) async {
    final feed = _FakeFeed()..auto = {null: const StockMovementPage(items: [])};
    await _pumpPage(tester, feed);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('activity-history-empty')), findsOneWidget);
    expect(find.text('Belum Ada Aktivitas'), findsOneWidget);
    expect(_more, findsNothing);
  });

  testWidgets('gagal → pesan + Coba Lagi memuat ulang', (tester) async {
    final feed = _FakeFeed();
    await _pumpPage(tester, feed);
    feed.fail();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('activity-history-error')), findsOneWidget);
    expect(find.text('Gagal Memuat Aktivitas'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.widgetWithText(AppButton, 'Coba Lagi'));
    await tester.pump();
    expect(find.byKey(const Key('activity-history-loading')), findsOneWidget);
    expect(feed.calls, hasLength(2));

    feed.respond(StockMovementPage(items: [_m('1')]));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('activity-history-error')), findsNothing);
    expect(_tiles, findsOneWidget);
  });

  testWidgets('Muat Lebih Banyak memakai cursor dan menambah baris', (tester) async {
    final feed = _FakeFeed();
    await _pumpPage(tester, feed, pageSize: 2);
    feed.respond(StockMovementPage(items: [_m('5'), _m('4')], nextCursor: 'c1'));
    await tester.pumpAndSettle();

    expect(_tiles, findsNWidgets(2));
    expect(_more, findsOneWidget);
    expect(find.text('Muat Lebih Banyak'), findsOneWidget);

    await tester.ensureVisible(_more);
    await tester.tap(_more);
    await tester.pump();
    expect(feed.calls.last.cursor, 'c1');
    expect(feed.calls.last.limit, 2);
    expect(tester.widget<AppButton>(_more).loading, isTrue);

    // Baris ganda (mis. data baru masuk di antara halaman) tidak ditampilkan dua kali.
    feed.respond(StockMovementPage(items: [_m('4'), _m('3'), _m('2')], nextCursor: 'c2'));
    await tester.pumpAndSettle();
    expect(tester.widgetList<ActivityTile>(_tiles).map((t) => (t.key! as ValueKey<String>).value), [
      'activity-5',
      'activity-4',
      'activity-3',
      'activity-2',
    ]);

    await tester.tap(_more);
    await tester.pump();
    expect(feed.calls.last.cursor, 'c2');
    feed.respond(StockMovementPage(items: [_m('1')]));
    await tester.pumpAndSettle();

    expect(_tiles, findsNWidgets(5));
    expect(_more, findsNothing);
    expect(find.byKey(const Key('activity-history-end')), findsOneWidget);
  });

  testWidgets('Muat Lebih Banyak gagal → pesan, daftar tetap, Coba Lagi', (tester) async {
    final feed = _FakeFeed();
    await _pumpPage(tester, feed, pageSize: 1);
    feed.respond(StockMovementPage(items: [_m('2')], nextCursor: 'c1'));
    await tester.pumpAndSettle();

    await tester.tap(_more);
    await tester.pump();
    feed.fail();
    await tester.pumpAndSettle();

    expect(_tiles, findsOneWidget);
    expect(find.text(ActivityHistoryPage.loadMoreFailed), findsOneWidget);
    expect(find.descendant(of: _more, matching: find.text('Coba Lagi')), findsOneWidget);

    await tester.tap(_more);
    await tester.pump();
    expect(feed.calls.last.cursor, 'c1');
    feed.respond(StockMovementPage(items: [_m('1')]));
    await tester.pumpAndSettle();

    expect(_tiles, findsNWidgets(2));
    expect(find.text(ActivityHistoryPage.loadMoreFailed), findsNothing);
  });

  testWidgets('data berubah → dimuat ulang dari halaman pertama tanpa skeleton', (tester) async {
    final feed = _FakeFeed();
    await _pumpPage(tester, feed);
    feed.respond(StockMovementPage(items: [_m('1')]));
    await tester.pumpAndSettle();

    feed.notify();
    await tester.pump();
    expect(find.byKey(const Key('activity-history-loading')), findsNothing);
    expect(feed.calls.last.cursor, isNull);

    feed.respond(
      StockMovementPage(
        items: [
          _m('2', note: 'Baru'),
          _m('1'),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(_tiles, findsNWidgets(2));
    expect(find.text('Baru'), findsOneWidget);
  });

  group('lewat aplikasi (mode demo)', () {
    testWidgets('"Lihat Semua" di Beranda membuka Riwayat Aktivitas; kembali → Beranda', (tester) async {
      final app = await pumpApp(tester, AppRoutes.dashboard, size: const Size(412, 2400));

      await tapVisible(tester, find.text('Lihat Semua'));

      expect(app.path, AppRoutes.activities);
      expect(find.byType(ActivityHistoryPage), findsOneWidget);
      expect(find.byType(MainBottomNav), findsNothing); // layar penuh
      expect(find.text('Riwayat aktivitas belum tersedia di versi ini.'), findsNothing);
      final all = await app.repository.fetchMovements();
      expect(_tiles, findsNWidgets(all.length.clamp(0, ActivityHistoryPage.defaultPageSize)));

      await tapVisible(tester, find.byWidgetPredicate((w) => w is IconCircleButton && w.semanticLabel == 'Kembali'));
      expect(app.path, AppRoutes.dashboard);
      expect(find.byType(DashboardPage), findsOneWidget);
    });

    testWidgets('penyesuaian stok baru tampil paling atas dengan catatan & stok akhir', (tester) async {
      final app = await pumpApp(tester, AppRoutes.activities, size: const Size(412, 2400));
      final item = (await app.repository.fetchItems()).first;

      await app.repository.adjustStock(item.id, type: StockAdjustment.inbound, quantity: 4, note: 'Restok pagi');
      await tester.pumpAndSettle();

      final first = tester.widgetList<ActivityTile>(_tiles).first;
      expect(first.activity.itemName, item.name);
      expect(first.activity.note, 'Restok pagi');
      expect(first.activity.stockAfter, item.stock + 4);
      expect(find.text(ActivityTile.stockAfterLabel(item.stock + 4, item.unit)), findsOneWidget);
    });
  });
}
