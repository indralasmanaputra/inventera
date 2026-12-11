import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/auth/domain/auth_repository.dart';
import 'package:mobile/features/auth/presentation/login_page.dart';
import 'package:mobile/features/dashboard/presentation/dashboard_page.dart';
import 'package:mobile/features/settings/presentation/widgets/account_status_card.dart';

import '../../support/app_harness.dart';

const _budi = AuthUser(id: '1', name: 'Budi Santoso', email: 'budi@inventera.id', role: 'Admin');

/// Sesi server palsu (tanpa jaringan).
class _FakeSession extends ChangeNotifier implements SessionAuthRepository {
  _FakeSession({this.restored, this.signInError});

  /// Pengguna yang dipulihkan saat aplikasi dibuka.
  final AuthUser? restored;
  final Exception? signInError;
  AuthUser? _user;
  final List<(String, String, bool)> signIns = [];

  @override
  bool get isDemo => false;

  @override
  AuthUser? get currentUser => _user;

  @override
  bool get isSignedIn => _user != null;

  @override
  Listenable get changes => this;

  @override
  Future<AuthUser?> restoreSession() async {
    _set(restored ?? _user);
    return _user;
  }

  @override
  Future<AuthUser> signIn({required String email, required String password, bool rememberMe = false}) async {
    signIns.add((email, password, rememberMe));
    if (signInError case final error?) throw error;
    _set(_budi);
    return _budi;
  }

  @override
  Future<void> signOut() async => _set(null);

  /// Meniru ApiClient yang mengakhiri sesi karena refresh gagal.
  void expire() => _set(null);

  void _set(AuthUser? user) {
    _user = user;
    notifyListeners();
  }
}

Future<void> _submitLogin(WidgetTester tester) async {
  await tester.enterText(fieldByLabel('Alamat Email'), 'budi@inventera.id');
  await tester.enterText(fieldByLabel('Kata Sandi'), 'rahasia123');
  await tapVisible(tester, find.text('Masuk ke Dasbor'));
}

void main() {
  testWidgets('belum masuk: halaman terlindungi dialihkan ke Masuk tanpa tautan demo', (tester) async {
    final app = await pumpApp(tester, AppRoutes.inventory, authRepository: _FakeSession());

    expect(app.path, AppRoutes.login);
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.text('Lihat Demo'), findsNothing);
  });

  testWidgets('Splash: sesi tersimpan valid → Beranda', (tester) async {
    final app = await pumpApp(tester, AppRoutes.splash, authRepository: _FakeSession(restored: _budi));
    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pumpAndSettle();

    expect(app.path, AppRoutes.dashboard);
    expect(find.byType(DashboardPage), findsOneWidget);
  });

  testWidgets('Splash: tanpa sesi → Masuk', (tester) async {
    final app = await pumpApp(tester, AppRoutes.splash, authRepository: _FakeSession());
    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pumpAndSettle();

    expect(app.path, AppRoutes.login);
  });

  testWidgets('masuk berhasil → Beranda, dan Pengaturan menampilkan akun', (tester) async {
    final auth = _FakeSession();
    final app = await pumpApp(tester, AppRoutes.login, authRepository: auth);

    await _submitLogin(tester);

    expect(auth.signIns.single, ('budi@inventera.id', 'rahasia123', true));
    expect(app.path, AppRoutes.dashboard);

    app.router.go(AppRoutes.settings);
    await tester.pumpAndSettle();
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text(AccountStatusCard.demoTitle), findsNothing);
  });

  testWidgets('masuk gagal → pesan server tampil dan tetap di Masuk', (tester) async {
    final auth = _FakeSession(
      signInError: const ApiException(
        statusCode: 401,
        code: ApiErrorCodes.invalidCredentials,
        message: 'Email atau kata sandi salah.',
      ),
    );
    final app = await pumpApp(tester, AppRoutes.login, authRepository: auth);

    await _submitLogin(tester);

    expect(find.text('Email atau kata sandi salah.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(app.path, AppRoutes.login);
  });

  testWidgets('server tidak terjangkau → pesan jaringan', (tester) async {
    await pumpApp(tester, AppRoutes.login, authRepository: _FakeSession(signInError: const NetworkException()));

    await _submitLogin(tester);

    expect(find.text(const NetworkException().message), findsOneWidget);
  });

  testWidgets('sudah masuk: Masuk tidak bisa dibuka lagi', (tester) async {
    final auth = _FakeSession();
    await auth.signIn(email: 'x', password: 'y');
    final app = await pumpApp(tester, AppRoutes.dashboard, authRepository: auth);

    app.router.go(AppRoutes.login);
    await tester.pumpAndSettle();

    expect(app.path, AppRoutes.dashboard);
  });

  testWidgets('sesi berakhir paksa → kembali ke Masuk', (tester) async {
    final auth = _FakeSession();
    await auth.signIn(email: 'x', password: 'y');
    final app = await pumpApp(tester, AppRoutes.inventory, authRepository: auth);
    expect(app.path, AppRoutes.inventory);

    auth.expire();
    await tester.pumpAndSettle();

    expect(app.path, AppRoutes.login);
  });
}
