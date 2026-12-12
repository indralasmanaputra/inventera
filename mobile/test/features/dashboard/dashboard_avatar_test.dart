import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/auth/domain/auth_repository.dart';
import 'package:mobile/features/dashboard/presentation/dashboard_page.dart';

import '../../support/app_harness.dart';

const _urlA = 'http://api.test/media/users/a.png';
const _urlB = 'http://api.test/media/users/b.png';

/// Sesi server palsu (data uji saja) yang profilnya bisa diubah.
class _Session extends ChangeNotifier implements SessionAuthRepository {
  _Session({String? photoUrl}) : _user = _userWith(photoUrl);

  AuthUser? _user;

  static AuthUser _userWith(String? photoUrl) =>
      AuthUser(id: '7', name: 'Budi Santoso', email: 'budi@inventera.id', photoUrl: photoUrl);

  /// Seperti setelah foto diganti/dihapus di Pengaturan.
  void setPhoto(String? photoUrl) {
    _user = _userWith(photoUrl);
    notifyListeners();
  }

  @override
  bool get isDemo => false;
  @override
  AuthUser? get currentUser => _user;
  @override
  bool get isSignedIn => _user != null;
  @override
  Listenable get changes => this;
  @override
  Future<AuthUser?> restoreSession() async => _user;
  @override
  Future<AuthUser> signIn({required String email, required String password, bool rememberMe = false}) =>
      throw UnimplementedError();
  @override
  Future<void> signOut() async {
    _user = null;
    notifyListeners();
  }
}

final _photo = find.byKey(const Key('dashboard-avatar-photo'));
final _fallback = find.byKey(const Key('dashboard-avatar-fallback'));

String _shownUrl(WidgetTester tester) {
  final provider = tester.widget<Image>(_photo).image;
  return ((provider is ResizeImage ? provider.imageProvider : provider) as NetworkImage).url;
}

/// Tidak ada lagi foto contoh dari aset di Beranda.
void _expectNoAssetAvatar(WidgetTester tester) {
  final assets = tester
      .widgetList<Image>(find.descendant(of: find.byType(DashboardPage), matching: find.byType(Image)))
      .map((i) => i.image)
      .whereType<AssetImage>()
      .map((a) => a.assetName);
  expect(assets.where((name) => name.contains('profile')), isEmpty);
}

void main() {
  testWidgets('ada photoUrl → Image.network dengan foto pengguna', (tester) async {
    await pumpApp(tester, AppRoutes.dashboard, authRepository: _Session(photoUrl: _urlA));

    expect(_photo, findsOneWidget);
    expect(_shownUrl(tester), _urlA);
    _expectNoAssetAvatar(tester);
  });

  testWidgets('belum ada foto → ikon akun (bukan foto contoh)', (tester) async {
    await pumpApp(tester, AppRoutes.dashboard, authRepository: _Session());

    expect(_fallback, findsOneWidget);
    expect(_photo, findsNothing);
    _expectNoAssetAvatar(tester);
  });

  testWidgets('foto gagal dimuat → ikon akun, tidak crash', (tester) async {
    await pumpApp(tester, AppRoutes.dashboard, authRepository: _Session(photoUrl: _urlA));
    // `flutter test` menolak semua permintaan HTTP → errorBuilder.
    for (var i = 0; i < 20 && _fallback.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    expect(_fallback, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('foto diganti/dihapus (mis. di Pengaturan) → Beranda langsung ikut berubah', (tester) async {
    final session = _Session();
    await pumpApp(tester, AppRoutes.dashboard, authRepository: session);
    expect(_fallback, findsOneWidget);

    session.setPhoto(_urlB);
    await tester.pump();
    expect(_shownUrl(tester), _urlB);

    session.setPhoto(null);
    await tester.pump();
    expect(_fallback, findsOneWidget);
    expect(_photo, findsNothing);
  });

  testWidgets('mode demo (tanpa akun) → ikon akun', (tester) async {
    await pumpApp(tester, AppRoutes.dashboard);

    expect(_fallback, findsOneWidget);
    expect(_photo, findsNothing);
    _expectNoAssetAvatar(tester);
  });
}
