import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/app.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/utils/formatters.dart';

void main() {
  testWidgets('InventeraApp memakai tema INVENTERA', (tester) async {
    await tester.pumpWidget(const InventeraApp());

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme?.colorScheme.primary, AppColors.primary);
    expect(app.theme?.scaffoldBackgroundColor, AppColors.background);
  });

  test('Format angka & tanggal Indonesia', () {
    expect(AppFormatters.number(1248), '1.248');
    expect(AppFormatters.rupiah(148500000), 'Rp 148.500.000');
    expect(AppFormatters.rupiahCompact(148500000), 'Rp 148,5 Jt');
    expect(AppFormatters.rupiahCompact(1450000), 'Rp 1,45 Jt');
    expect(AppFormatters.date(DateTime(2026, 11, 24)), '24 Nov 2026');
    expect(AppFormatters.quantity(20, 'unit', signed: true), '+20 unit');
    expect(AppFormatters.quantity(-15, 'rol', signed: true), '-15 rol');
  });
}
