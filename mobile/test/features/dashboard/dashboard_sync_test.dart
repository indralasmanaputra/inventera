import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/dashboard/presentation/dashboard_page.dart';
import 'package:mobile/features/dashboard/presentation/widgets/kpi_card.dart';
import 'package:mobile/features/inventory/presentation/item_form_page.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';

Finder _kpi(String label, String value) =>
    find.descendant(of: find.widgetWithText(KpiCard, label), matching: find.text(value));

Finder _nav(String label) => find.descendant(of: find.byType(MainBottomNav), matching: find.text(label));

void main() {
  testWidgets('Aksi Cepat Tambah → simpan → Beranda langsung ter-update', (tester) async {
    await pumpApp(tester, AppRoutes.dashboard, size: const Size(412, 2200));
    expect(_kpi('Total Barang', '10'), findsOneWidget);

    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    expect(find.byType(ItemFormPage), findsOneWidget);

    await tester.enterText(fieldByLabel('Nama Barang *'), 'Timbangan Paket 40kg');
    await tester.enterText(fieldByLabel('Kode SKU *'), 'SKU-TMB-040');
    await tester.enterText(fieldByLabel('Harga Beli (Rp) *'), '300000');
    await tester.enterText(fieldByLabel('Harga Jual (Rp) *'), '450000');
    await tapVisible(tester, find.text('Simpan Barang'));

    expect(find.byType(DashboardPage), findsOneWidget);
    expect(_kpi('Total Barang', '11'), findsOneWidget);
    expect(_kpi('Total Barang', '+2 baru bulan ini'), findsOneWidget);
    expect(_kpi('Stok Menipis', '6'), findsOneWidget); // stok 0 → habis
    expect(find.text('Timbangan Paket 40kg'), findsOneWidget); // aktivitas terbaru
    expect(find.text('Barang baru • 09:00 WIB'), findsOneWidget);
    await drainSnackBar(tester);
  });

  testWidgets('hapus di Inventaris → Beranda ikut berubah (tab tetap hidup)', (tester) async {
    await pumpApp(tester, AppRoutes.dashboard, size: const Size(412, 2200));
    expect(_kpi('Total Barang', '10'), findsOneWidget);

    await tester.tap(_nav('Inventaris'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Mesin Kasir Android 15"'));
    await tester.tap(find.bySemanticsLabel('Hapus Barang'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, Hapus'));
    await tester.pumpAndSettle();

    await tester.tap(_nav('Beranda'));
    await tester.pumpAndSettle();
    expect(_kpi('Total Barang', '9'), findsOneWidget);
    expect(_kpi('Nilai Aset', 'Rp 58,87 Jt'), findsOneWidget); // 70,273 − 3 × 3,8 Jt
    expect(find.text('Barang dihapus • 09:00 WIB'), findsOneWidget);
    expect(find.text('Dihapus'), findsOneWidget);
    await drainSnackBar(tester);
  });
}
