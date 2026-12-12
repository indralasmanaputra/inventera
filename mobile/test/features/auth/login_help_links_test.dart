import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/router/app_router.dart';

import '../../support/app_harness.dart';

void main() {
  testWidgets('"Lupa kata sandi?" bisa diketuk → pesan hubungi admin', (tester) async {
    await pumpApp(tester, AppRoutes.login);

    final link = find.byKey(const Key('login-forgot-password'));
    expect(find.descendant(of: link, matching: find.text('Lupa kata sandi?')), findsOneWidget);
    await tapVisible(tester, link);

    expect(find.text('Hubungi admin untuk reset kata sandi.'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    await drainSnackBar(tester);
  });

  testWidgets('"Hubungi Admin" bisa diketuk → pesan info akun', (tester) async {
    await pumpApp(tester, AppRoutes.login);

    final link = find.byKey(const Key('login-contact-admin'));
    expect(find.descendant(of: link, matching: find.text('Hubungi Admin')), findsOneWidget);
    expect(find.text('Butuh akun tim gudang?'), findsOneWidget);
    await tapVisible(tester, link);

    expect(find.text('Hubungi admin gudang Anda untuk dibuatkan akun.'), findsOneWidget);
    await drainSnackBar(tester);
  });

  testWidgets('kedua tautan bertanda tombol untuk pembaca layar', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpApp(tester, AppRoutes.login);

    for (final label in ['Lupa kata sandi?', 'Hubungi Admin']) {
      expect(
        tester.getSemantics(find.text(label)),
        matchesSemantics(label: label, isButton: true, hasTapAction: true),
        reason: label,
      );
    }
    semantics.dispose();
  });
}
