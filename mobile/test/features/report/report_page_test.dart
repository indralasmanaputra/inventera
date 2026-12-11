import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/inventory/presentation/item_detail_page.dart';
import 'package:mobile/features/report/domain/report_summary.dart';
import 'package:mobile/features/report/presentation/report_page.dart';
import 'package:mobile/features/report/presentation/widgets/inventory_value_card.dart';
import 'package:mobile/features/report/presentation/widgets/low_stock_report_card.dart';
import 'package:mobile/features/report/presentation/widgets/movement_total_card.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';

Finder _inCard(Key card, String text) => find.descendant(of: find.byKey(card), matching: find.text(text));

/// Memastikan pil rentang di header (yang ikut tergulir) menampilkan [text].
Future<void> _expectRange(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.byKey(const Key('report-period-range'), skipOffstage: false));
  await tester.pumpAndSettle();
  expect(_inCard(const Key('report-period-range'), text), findsOneWidget);
}

/// Deretan chip dapat digeser horizontal; font uji lebih lebar dari Inter,
/// jadi chip digulir ke dalam layar sebelum diketuk.
Future<void> _selectPeriod(WidgetTester tester, String label) =>
    tapVisible(tester, find.widgetWithText(AppFilterChip, label));

class _FailingReportRepository implements ReportRepository {
  @override
  Listenable get changes => const AlwaysStoppedAnimation<double>(0);

  @override
  Future<ReportSummary> fetchSummary(ReportPeriod period) => Future.error(StateError('gagal'));
}

void main() {
  testWidgets('Laporan tampil dengan semua bagian dari data Inventaris', (tester) async {
    await pumpApp(tester, AppRoutes.reports);

    expect(find.byType(ReportPage), findsOneWidget);
    expect(find.text('Laporan Stok'), findsOneWidget);
    expect(find.text('Ringkasan pergerakan & valuasi aset'), findsOneWidget);
    expect(find.byKey(const Key('report-demo-banner')), findsOneWidget);

    // Pil periode: 30 Hari terpilih bawaan.
    final chips = tester.widgetList<AppFilterChip>(find.byType(AppFilterChip)).toList();
    expect(chips.map((c) => c.label), ['30 Hari', '7 Hari', 'Bulan Ini', 'Tahun Ini', 'Pilih Tanggal']);
    expect(chips.where((c) => c.selected).single.label, '30 Hari');
    await _expectRange(tester, '26 Okt – 24 Nov');

    // Kartu masuk/keluar.
    expect(find.byType(MovementTotalCard), findsNWidgets(2));
    expect(_inCard(const Key('report-inbound'), '+122 unit'), findsOneWidget);
    expect(_inCard(const Key('report-inbound'), '8 transaksi masuk'), findsOneWidget);
    expect(_inCard(const Key('report-outbound'), '-73 unit'), findsOneWidget);
    expect(_inCard(const Key('report-outbound'), '7 transaksi keluar'), findsOneWidget);

    // Nilai inventaris + grafik estimasi.
    expect(find.text('Rp 70.273.000'), findsOneWidget);
    expect(find.text('-11,0%'), findsOneWidget);
    for (final w in ['Mgg 1', 'Mgg 2', 'Mgg 3', 'Mgg 4']) {
      expect(find.text(w), findsOneWidget);
    }
    expect(find.byType(InventoryValueChart), findsOneWidget);
    expect(find.byKey(const Key('report-estimate-note')), findsOneWidget);
    expect(find.textContaining('estimasi'), findsOneWidget);
    expect(find.textContaining('Bukan nilai historis akuntansi'), findsOneWidget);

    // Stok menipis.
    await tester.ensureVisible(find.byType(LowStockReportCard));
    await tester.pumpAndSettle();
    expect(find.text('Laporan Stok Menipis'), findsOneWidget);
    expect(find.text('5 barang'), findsOneWidget);
    expect(find.text('Rak Besi Modular 5 Susun'), findsOneWidget);
    expect(find.text('SKU-RAK-005 • Min. 5 unit'), findsOneWidget);
    expect(find.text('Label Stiker Barcode 50x30'), findsOneWidget);
    expect(find.text('4 rol'), findsOneWidget);

    // Tab Laporan aktif di bottom nav.
    expect(tester.widget<MainBottomNav>(find.byType(MainBottomNav)).currentTab, MainTab.laporan);
  });

  testWidgets('pil periode mengubah total dan rentang tanggal', (tester) async {
    await pumpApp(tester, AppRoutes.reports);

    await _selectPeriod(tester, 'Tahun Ini');
    expect(_inCard(const Key('report-inbound'), '+336 unit'), findsOneWidget);
    expect(_inCard(const Key('report-inbound'), '17 transaksi masuk'), findsOneWidget);
    expect(_inCard(const Key('report-outbound'), '-73 unit'), findsOneWidget);
    await _expectRange(tester, '2026');
    expect(
      tester.widgetList<AppFilterChip>(find.byType(AppFilterChip)).where((c) => c.selected).single.label,
      'Tahun Ini',
    );

    await _selectPeriod(tester, 'Bulan Ini');
    await _expectRange(tester, 'Nov 2026');
    expect(_inCard(const Key('report-inbound'), '+122 unit'), findsOneWidget);

    await _selectPeriod(tester, '7 Hari');
    await _expectRange(tester, '18–24 Nov');
  });

  testWidgets('baris stok menipis membuka Detail; periode bertahan setelah kembali', (tester) async {
    final app = await pumpApp(tester, AppRoutes.reports);
    await _selectPeriod(tester, 'Tahun Ini');

    await tapVisible(tester, find.byKey(const ValueKey('low-stock-demo-005')));
    expect(find.byType(ItemDetailPage), findsOneWidget);
    expect(app.path, AppRoutes.itemDetail('demo-005'));

    await tester.tap(find.bySemanticsLabel('Kembali'));
    await tester.pumpAndSettle();
    expect(app.path, AppRoutes.reports);
    expect(_inCard(const Key('report-inbound'), '+336 unit'), findsOneWidget);
  });

  testWidgets('dimuat ulang otomatis saat stok berubah di tempat lain', (tester) async {
    final app = await pumpApp(tester, AppRoutes.reports);

    await app.repository.adjustStock('demo-001', type: StockAdjustment.inbound, quantity: 10);
    await app.repository.adjustStock('demo-004', type: StockAdjustment.inbound, quantity: 20);
    await tester.pumpAndSettle();

    expect(_inCard(const Key('report-inbound'), '+152 unit'), findsOneWidget);
    expect(_inCard(const Key('report-inbound'), '10 transaksi masuk'), findsOneWidget);
    expect(find.text('Rp 71.043.000'), findsOneWidget);
    expect(find.text('4 barang'), findsOneWidget);
    expect(find.text('Label Stiker Barcode 50x30'), findsNothing);
  });

  testWidgets('menampilkan pesan dan tombol Coba Lagi bila laporan gagal dimuat', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ReportPage(repository: _FailingReportRepository()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Laporan gagal dimuat.'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);
  });

  for (final size in const [Size(320, 568), Size(360, 640), Size(800, 360)]) {
    testWidgets('tidak overflow pada ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await pumpApp(tester, AppRoutes.reports, size: size);
      for (final period in ['7 Hari', 'Tahun Ini']) {
        await _selectPeriod(tester, period);
      }
      await tester.drag(
        find.descendant(of: find.byType(ReportPage), matching: find.byType(ListView)),
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
