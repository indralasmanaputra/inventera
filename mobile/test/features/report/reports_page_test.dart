import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/report/presentation/report_page.dart';
import 'package:mobile/features/report/presentation/reports_page.dart';
import 'package:mobile/features/report/presentation/sales_report_page.dart';
import 'package:mobile/features/report/presentation/widgets/report_tab_switcher.dart';
import 'package:mobile/features/shell/presentation/main_shell.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';

const _tall = Size(412, 2000);

Finder _tab(ReportTab tab) => find.byKey(Key('report-tab-${tab.name}'));

ReportTab _selectedTab(WidgetTester tester) =>
    tester.widget<ReportTabSwitcher>(find.byType(ReportTabSwitcher)).selected;

Future<void> _openTab(WidgetTester tester, ReportTab tab) async {
  await tester.tap(_tab(tab));
  await tester.pumpAndSettle();
}

/// Chip periode terpilih di dalam [page] (ReportPage atau SalesReportPage).
String _selectedPeriod(WidgetTester tester, Type page) => tester
    .widgetList<AppFilterChip>(find.descendant(of: find.byType(page), matching: find.byType(AppFilterChip)))
    .where((c) => c.selected)
    .single
    .label;

Future<void> _selectPeriod(WidgetTester tester, Type page, String label) =>
    tapVisible(tester, find.descendant(of: find.byType(page), matching: find.widgetWithText(AppFilterChip, label)));

Finder _navLabel(String label) => find.descendant(of: find.byType(MainBottomNav), matching: find.text(label));

void main() {
  testWidgets('tab Stok tampil sebagai bawaan; tab Penjualan belum dibangun', (tester) async {
    await pumpApp(tester, AppRoutes.reports, size: _tall);

    expect(find.byType(ReportsPage), findsOneWidget);
    expect(_selectedTab(tester), ReportTab.stock);
    expect(find.byType(ReportPage), findsOneWidget);
    expect(find.text('Laporan Stok'), findsOneWidget);
    expect(find.byType(SalesReportPage, skipOffstage: false), findsNothing);
    expect(find.text('Stok'), findsOneWidget);
    expect(find.text('Penjualan'), findsOneWidget);
  });

  testWidgets('tab Penjualan dapat dibuka, lalu kembali ke Stok tanpa merusak tampilannya', (tester) async {
    await pumpApp(tester, AppRoutes.reports, size: _tall);

    await _openTab(tester, ReportTab.sales);
    expect(_selectedTab(tester), ReportTab.sales);
    expect(find.byType(SalesReportPage), findsOneWidget);
    expect(find.text('Laporan Penjualan'), findsOneWidget);
    // Tab Stok tetap hidup di IndexedStack, tetapi tidak terlihat.
    expect(find.byType(ReportPage), findsNothing);
    expect(find.byType(ReportPage, skipOffstage: false), findsOneWidget);

    await _openTab(tester, ReportTab.stock);
    expect(_selectedTab(tester), ReportTab.stock);
    expect(find.text('Laporan Stok'), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const Key('report-inbound')), matching: find.text('+122 unit')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(const Key('report-outbound')), matching: find.text('-73 unit')),
      findsOneWidget,
    );
    expect(find.text('Laporan Stok Menipis'), findsOneWidget);
    expect(find.byType(SalesReportPage), findsNothing);
    expect(find.byType(SalesReportPage, skipOffstage: false), findsOneWidget);
  });

  testWidgets('periode tiap tab terjaga sendiri-sendiri saat berpindah tab', (tester) async {
    await pumpApp(tester, AppRoutes.reports, size: _tall);

    await _selectPeriod(tester, ReportPage, 'Tahun Ini');
    expect(_selectedPeriod(tester, ReportPage), 'Tahun Ini');

    await _openTab(tester, ReportTab.sales);
    expect(_selectedPeriod(tester, SalesReportPage), '30 Hari', reason: 'tab Penjualan punya periode sendiri');
    await _selectPeriod(tester, SalesReportPage, '7 Hari');
    expect(_selectedPeriod(tester, SalesReportPage), '7 Hari');

    await _openTab(tester, ReportTab.stock);
    expect(_selectedPeriod(tester, ReportPage), 'Tahun Ini');
    expect(
      find.descendant(of: find.byKey(const Key('report-inbound')), matching: find.text('+336 unit')),
      findsOneWidget,
    );

    await _openTab(tester, ReportTab.sales);
    expect(_selectedPeriod(tester, SalesReportPage), '7 Hari');
  });

  testWidgets('tab Penjualan tetap terpilih setelah pindah menu bottom nav lalu kembali', (tester) async {
    await pumpApp(tester, AppRoutes.reports, size: _tall);
    await _openTab(tester, ReportTab.sales);

    await tester.tap(_navLabel('Inventaris'));
    await tester.pumpAndSettle();
    expect(find.byType(ReportsPage), findsNothing);

    await tester.tap(_navLabel('Laporan'));
    await tester.pumpAndSettle();
    expect(_selectedTab(tester), ReportTab.sales);
    expect(find.byType(SalesReportPage), findsOneWidget);
    expect(find.text('Laporan Penjualan'), findsOneWidget);
  });

  testWidgets('bottom nav tetap 4 tab utama + tombol Pindai, Laporan aktif di kedua tab', (tester) async {
    await pumpApp(tester, AppRoutes.reports, size: _tall);

    expect(MainShell.branchTabs, [MainTab.beranda, MainTab.inventaris, MainTab.laporan, MainTab.pengaturan]);
    for (final label in ['Beranda', 'Inventaris', 'Pindai', 'Laporan', 'Pengaturan']) {
      expect(_navLabel(label), findsOneWidget);
    }
    expect(tester.widget<MainBottomNav>(find.byType(MainBottomNav)).currentTab, MainTab.laporan);

    await _openTab(tester, ReportTab.sales);
    expect(tester.widget<MainBottomNav>(find.byType(MainBottomNav)).currentTab, MainTab.laporan);
    expect(find.byType(MainBottomNav), findsOneWidget);
  });

  group('responsif', () {
    for (final size in const [Size(320, 568), Size(412, 915), Size(800, 360), Size(1024, 768)]) {
      testWidgets('tidak overflow pada ${size.width.toInt()}x${size.height.toInt()} (kedua tab)', (tester) async {
        await pumpApp(tester, AppRoutes.reports, size: size);
        await tester.drag(
          find.descendant(of: find.byType(ReportPage), matching: find.byType(ListView)),
          const Offset(0, -3000),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await _openTab(tester, ReportTab.sales);
        await tester.drag(
          find.descendant(of: find.byType(SalesReportPage), matching: find.byType(ListView)),
          const Offset(0, -3000),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Pemilih tab maks. 360 dan sejajar tepi kiri konten (maks. 960 di tengah).
        final switcher = tester.getRect(find.byType(ReportTabSwitcher));
        expect(switcher.width, lessThanOrEqualTo(360));
        final contentLeft = (size.width > 960 ? (size.width - 960) / 2 : 0.0) + 16;
        expect(switcher.left, moreOrLessEquals(contentLeft, epsilon: 0.5));
      });
    }
  });
}
