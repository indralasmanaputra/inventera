import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/constants/app_info.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/splash/presentation/splash_page.dart';
import 'package:mobile/shared/widgets/inventera_logo.dart';

Widget _wrap(Widget child) => MaterialApp(theme: AppTheme.light, home: child);

void main() {
  testWidgets('menampilkan logo, nama, tagline, versi, dan status memuat', (tester) async {
    await tester.pumpWidget(_wrap(const SplashPage()));

    expect(find.byType(InventeraLogo), findsOneWidget);
    expect(find.text('INVENTERA'), findsOneWidget);
    expect(find.text(AppInfo.tagline), findsOneWidget);
    expect(find.text('v2.4'), findsOneWidget);
    expect(find.text('Memuat data inventaris...'), findsOneWidget);
  });

  testWidgets('memanggil onFinished tepat setelah durasi selesai', (tester) async {
    var finished = 0;
    await tester.pumpWidget(_wrap(SplashPage(duration: const Duration(seconds: 2), onFinished: () => finished++)));

    await tester.pump(const Duration(milliseconds: 1900));
    expect(finished, 0);
    await tester.pump(const Duration(milliseconds: 200));
    expect(finished, 1);
  });

  for (final size in const [Size(320, 480), Size(360, 800), Size(800, 360)]) {
    testWidgets('tidak overflow pada layar ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_wrap(const SplashPage()));
      await tester.pump(const Duration(seconds: 1));

      expect(tester.takeException(), isNull);
    });
  }
}
