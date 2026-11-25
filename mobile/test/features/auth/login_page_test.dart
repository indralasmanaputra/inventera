import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/auth/domain/login_validator.dart';
import 'package:mobile/features/auth/presentation/login_page.dart';
import 'package:mobile/shared/widgets/widgets.dart';

late GoRouter _router;

Future<void> _pumpLogin(WidgetTester tester) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _router = createAppRouter(initialLocation: AppRoutes.login);
  addTearDown(_router.dispose);
  await tester.pumpWidget(MaterialApp.router(theme: AppTheme.light, routerConfig: _router));
  await tester.pumpAndSettle();
}

Finder _field(String label) =>
    find.descendant(of: find.widgetWithText(AppTextField, label), matching: find.byType(EditableText));

Future<void> _fill(WidgetTester tester, {required String email, required String password}) async {
  await tester.enterText(_field('Alamat Email'), email);
  await tester.enterText(_field('Kata Sandi'), password);
}

Future<void> _tapLogin(WidgetTester tester) async {
  final button = find.text('Masuk ke Dasbor');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pump();
}

void main() {
  testWidgets('menampilkan seluruh elemen Masuk', (tester) async {
    await _pumpLogin(tester);

    expect(find.byType(InventeraLogoBadge), findsOneWidget);
    expect(find.text('INVENTERA'), findsOneWidget);
    expect(find.text('Selamat Datang'), findsOneWidget);
    expect(find.text('Masuk untuk memantau stok barang dan laporan gudang Anda.'), findsOneWidget);
    expect(find.text('Alamat Email'), findsOneWidget);
    expect(find.text('Kata Sandi'), findsOneWidget);
    expect(find.byIcon(Symbols.visibility_off), findsOneWidget);
    expect(find.text('Masuk ke Dasbor'), findsOneWidget);
    expect(find.text('Ingat saya'), findsOneWidget);
    expect(find.text('Lupa kata sandi?'), findsOneWidget);
    expect(find.byType(InlineMessage), findsNothing);
  });

  testWidgets('email kosong ditolak', (tester) async {
    await _pumpLogin(tester);
    await _fill(tester, email: '', password: 'rahasia123');
    await _tapLogin(tester);

    expect(find.textContaining(LoginValidator.emailRequired), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('email tidak valid ditolak', (tester) async {
    await _pumpLogin(tester);
    await _fill(tester, email: 'budi@inventera', password: 'rahasia123');
    await _tapLogin(tester);

    expect(find.textContaining(LoginValidator.emailInvalid), findsOneWidget);
  });

  testWidgets('kata sandi kosong ditolak', (tester) async {
    await _pumpLogin(tester);
    await _fill(tester, email: 'budi@inventera.id', password: '');
    await _tapLogin(tester);

    expect(find.textContaining(LoginValidator.passwordRequired), findsOneWidget);
  });

  testWidgets('kata sandi kurang dari 8 karakter ditolak', (tester) async {
    await _pumpLogin(tester);
    await _fill(tester, email: 'budi@inventera.id', password: '1234567');
    await _tapLogin(tester);

    expect(find.textContaining(LoginValidator.passwordTooShort), findsOneWidget);
  });

  testWidgets('pesan validasi hilang setelah input diperbaiki', (tester) async {
    await _pumpLogin(tester);
    await _tapLogin(tester);
    expect(find.byType(InlineMessage), findsOneWidget);

    await _fill(tester, email: 'budi@inventera.id', password: 'rahasia123');
    await tester.pump();
    expect(find.byType(InlineMessage), findsNothing);
  });

  testWidgets('tombol mata menampilkan dan menyembunyikan kata sandi', (tester) async {
    await _pumpLogin(tester);
    bool obscured() => tester.widget<EditableText>(_field('Kata Sandi')).obscureText;

    expect(obscured(), isTrue);
    await tester.tap(find.byIcon(Symbols.visibility_off));
    await tester.pump();
    expect(obscured(), isFalse);
    expect(find.byIcon(Symbols.visibility), findsOneWidget);

    await tester.tap(find.byIcon(Symbols.visibility));
    await tester.pump();
    expect(obscured(), isTrue);
  });

  testWidgets('form valid memuat lalu menyatakan backend belum tersedia, tanpa masuk', (tester) async {
    await _pumpLogin(tester);
    await _fill(tester, email: 'budi@inventera.id', password: 'rahasia123');
    await _tapLogin(tester);

    // Loading state.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.text('Masuk ke Dasbor')); // ditekan ulang saat loading → diabaikan
    await tester.pump(const Duration(milliseconds: 1200));

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('Autentikasi server belum tersedia'), findsOneWidget);
    expect(find.textContaining('berhasil'), findsNothing);
    // Tetap di halaman Masuk.
    expect(find.byType(LoginPage), findsOneWidget);
    expect(_router.routerDelegate.currentConfiguration.uri.path, AppRoutes.login);
  });

  for (final (size, inset) in const [
    (Size(320, 568), 0.0),
    (Size(412, 915), 0.0),
    (Size(412, 915), 320.0), // keyboard terbuka
    (Size(800, 360), 0.0),
  ]) {
    testWidgets('tidak overflow pada ${size.width.toInt()}x${size.height.toInt()} (keyboard ${inset.toInt()})', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const LoginPage()));
      await tester.pumpAndSettle();
      // Tampilkan pesan validasi multi-baris juga.
      final button = find.text('Masuk ke Dasbor');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();

      expect(tester.takeException(), isNull);
    });
  }
}
