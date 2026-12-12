import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/auth/domain/auth_repository.dart';
import 'package:mobile/features/auth/domain/password_change_validator.dart';
import 'package:mobile/features/inventory/data/product_photo_picker.dart';
import 'package:mobile/features/inventory/domain/product_photo_validator.dart';
import 'package:mobile/features/settings/presentation/settings_page.dart';
import 'package:mobile/features/settings/presentation/widgets/change_password_sheet.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';
import '../../support/fake_product_photo_picker.dart';
import '../../support/photo_fixtures.dart';

const _photoUrl = 'http://api.test/media/users/a.png';

/// Akun server palsu (data uji saja): mencatat panggilan, galat bisa disiapkan.
class _FakeAccount extends ChangeNotifier implements AccountRepository, SessionAuthRepository {
  _FakeAccount({String? photoUrl}) : _user = AuthUser(id: '7', name: 'Budi Santoso', email: 'budi@inventera.id', role: 'Staf Gudang', photoUrl: photoUrl);

  AuthUser? _user;

  /// Galat untuk panggilan berikutnya (dipakai sekali).
  Object? nextError;
  final List<Uint8List> uploads = [];
  int removeCalls = 0;
  final List<(String, String)> passwordChanges = [];

  void _throwIfQueued() {
    final error = nextError;
    nextError = null;
    if (error != null) throw error;
  }

  AuthUser _withPhoto(String? url) =>
      AuthUser(id: '7', name: 'Budi Santoso', email: 'budi@inventera.id', role: 'Staf Gudang', photoUrl: url);

  @override
  bool get isDemo => false;

  @override
  AuthUser? get currentUser => _user;

  @override
  bool get isSignedIn => _user != null;

  @override
  Listenable get changes => this;

  @override
  Future<void> signOut() async {
    _user = null;
    notifyListeners();
  }

  @override
  Future<AuthUser> signIn({required String email, required String password, bool rememberMe = false}) =>
      throw UnimplementedError();

  @override
  Future<AuthUser?> restoreSession() async => _user;

  @override
  Future<void> changePassword({required String currentPassword, required String newPassword}) async {
    _throwIfQueued();
    passwordChanges.add((currentPassword, newPassword));
  }

  @override
  Future<AuthUser> updatePhoto(Uint8List bytes) async {
    _throwIfQueued();
    uploads.add(bytes);
    _user = _withPhoto(_photoUrl);
    notifyListeners();
    return _user!;
  }

  @override
  Future<AuthUser> removePhoto() async {
    _throwIfQueued();
    removeCalls++;
    _user = _withPhoto(null);
    notifyListeners();
    return _user!;
  }
}

/// Akun demo (tanpa AccountRepository).
class _DemoAuth implements AuthRepository {
  @override
  bool get isDemo => true;
  @override
  AuthUser? get currentUser => null;
  @override
  Future<void> signOut() async {}
}

Future<void> _pump(WidgetTester tester, AuthRepository auth, {ProductPhotoPicker? picker}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: SettingsPage(
        auth: auth,
        onSignedOut: () {},
        photoPicker: picker ?? const UnavailableProductPhotoPicker(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

final _avatar = find.byKey(const Key('account-avatar'));
final _photoError = find.byKey(const Key('profile-photo-error'));
final _photoRetry = find.byKey(const Key('profile-photo-retry'));

/// Ketuk avatar lalu pilih [key] di sheet; tunggu decode foto (berjalan di
/// mesin Flutter, di luar jam palsu) sampai [done].
Future<void> _choose(WidgetTester tester, String key, {bool Function()? done}) async {
  await tapVisible(tester, _avatar);
  expect(find.text('Foto Profil'), findsWidgets);
  await tester.tap(find.byKey(Key(key)));
  await tester.pump();
  for (var i = 0; i < 200 && !(done?.call() ?? true); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Finder _passwordField(String key) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.byType(EditableText));

Future<void> _openPasswordSheet(WidgetTester tester) async {
  await tapVisible(tester, find.byKey(const Key('settings-change-password')));
  expect(find.byType(ChangePasswordSheet), findsOneWidget);
}

Future<void> _fillPassword(WidgetTester tester, String current, String next, String confirm) async {
  await tester.enterText(_passwordField('password-current'), current);
  await tester.enterText(_passwordField('password-new'), next);
  await tester.enterText(_passwordField('password-confirm'), confirm);
  await tapVisible(tester, find.byKey(const Key('password-save')));
}

void main() {
  group('tampilan', () {
    testWidgets('mode server: Edit Profil tampil; avatar fallback ikon tanpa foto', (tester) async {
      await _pump(tester, _FakeAccount());

      expect(find.text('Edit Profil'), findsOneWidget);
      expect(find.byKey(const Key('settings-profile-photo')), findsOneWidget);
      expect(find.byKey(const Key('settings-change-password')), findsOneWidget);
      expect(_avatar, findsOneWidget);
      expect(find.byKey(const Key('account-avatar-fallback')), findsOneWidget);
      expect(find.byKey(const Key('account-avatar-photo')), findsNothing);
    });

    testWidgets('photoUrl ada → Image.network; gagal dimuat → fallback ikon (tidak crash)', (tester) async {
      await _pump(tester, _FakeAccount(photoUrl: _photoUrl));

      final image = tester.widget<Image>(find.byKey(const Key('account-avatar-photo')));
      final provider = image.image;
      expect(((provider is ResizeImage ? provider.imageProvider : provider) as NetworkImage).url, _photoUrl);

      // `flutter test` menolak semua permintaan HTTP → errorBuilder menampilkan ikon.
      for (var i = 0; i < 20 && find.byKey(const Key('account-avatar-fallback')).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump();
      }
      expect(find.byKey(const Key('account-avatar-fallback')), findsOneWidget);
    });

    testWidgets('mode demo: tanpa Edit Profil dan avatar tidak bisa diketuk', (tester) async {
      await _pump(tester, _DemoAuth());
      expect(find.text('Edit Profil'), findsNothing);
      expect(_avatar, findsNothing);
    });
  });

  group('foto profil', () {
    testWidgets('pilih dari galeri → diunggah, avatar memakai foto baru, pesan sukses', (tester) async {
      final account = _FakeAccount();
      final picker = FakeProductPhotoPicker([pngA]);
      await _pump(tester, account, picker: picker);

      await _choose(tester, 'profile-photo-gallery', done: () => account.uploads.isNotEmpty);

      expect(picker.requests, [PhotoSource.gallery]);
      expect(account.uploads.single, pngA);
      expect(find.byKey(const Key('account-avatar-photo')), findsOneWidget);
      expect(find.text('Foto profil diperbarui.'), findsOneWidget);
      // Tanpa foto sebelumnya, sheet tidak menawarkan Hapus Foto — diperiksa di tes hapus.
      await drainSnackBar(tester);
    });

    testWidgets('hapus foto hanya ditawarkan bila ada foto', (tester) async {
      final account = _FakeAccount(photoUrl: _photoUrl);
      await _pump(tester, account);

      await _choose(tester, 'profile-photo-remove');

      expect(account.removeCalls, 1);
      expect(account.currentUser?.photoUrl, isNull);
      expect(find.byKey(const Key('account-avatar-fallback')), findsOneWidget);
      expect(find.text('Foto profil dihapus.'), findsOneWidget);
      await drainSnackBar(tester);

      await tapVisible(tester, _avatar);
      expect(find.byKey(const Key('profile-photo-remove')), findsNothing);
    });

    testWidgets('unggah gagal (jaringan) → pesan + Coba Lagi mengulang dengan foto yang sama', (tester) async {
      final account = _FakeAccount()..nextError = const NetworkException();
      await _pump(tester, account, picker: FakeProductPhotoPicker([pngA]));

      await _choose(tester, 'profile-photo-gallery', done: () => _photoError.evaluate().isNotEmpty);

      expect(_photoError, findsOneWidget);
      expect(find.textContaining(const NetworkException().message), findsOneWidget);
      expect(_photoRetry, findsOneWidget);
      expect(account.uploads, isEmpty);

      await tapVisible(tester, _photoRetry);

      expect(account.uploads.single, pngA);
      expect(_photoError, findsNothing);
      expect(_photoRetry, findsNothing);
      await drainSnackBar(tester);
    });

    testWidgets('foto rusak/format salah ditolak di aplikasi tanpa unggah dan tanpa Coba Lagi', (tester) async {
      final account = _FakeAccount();
      await _pump(tester, account, picker: FakeProductPhotoPicker([Uint8List.fromList([1, 2, 3, 4, 5])]));

      await _choose(tester, 'profile-photo-gallery', done: () => _photoError.evaluate().isNotEmpty);

      expect(find.text(ProductPhotoValidator.unsupportedFormat), findsOneWidget);
      expect(_photoRetry, findsNothing);
      expect(account.uploads, isEmpty);
    });

    testWidgets('kamera belum tersedia → pesan jujur, tidak crash', (tester) async {
      await _pump(tester, _FakeAccount());
      await _choose(tester, 'profile-photo-camera');
      expect(find.text('Kamera belum tersedia di versi ini.'), findsOneWidget);
    });

    testWidgets('batal memilih foto tidak mengubah apa pun', (tester) async {
      final account = _FakeAccount();
      await _pump(tester, account, picker: FakeProductPhotoPicker([null]));
      await _choose(tester, 'profile-photo-gallery');
      expect(account.uploads, isEmpty);
      expect(_photoError, findsNothing);
    });
  });

  group('ganti kata sandi', () {
    testWidgets('validasi lokal: konfirmasi tidak sama → pesan, server tidak dipanggil', (tester) async {
      final account = _FakeAccount();
      await _pump(tester, account);
      await _openPasswordSheet(tester);

      await _fillPassword(tester, 'lama12345', 'baru12345', 'beda12345');

      expect(find.text(PasswordChangeValidator.confirmMismatch), findsOneWidget);
      expect(account.passwordChanges, isEmpty);
    });

    testWidgets('kata sandi lama salah → pesan di sheet, sheet tetap terbuka', (tester) async {
      final account = _FakeAccount()..nextError = const WrongPasswordException();
      await _pump(tester, account);
      await _openPasswordSheet(tester);

      await _fillPassword(tester, 'salah1234', 'baru12345', 'baru12345');

      expect(find.text('Kata sandi lama salah.'), findsOneWidget);
      expect(find.byType(ChangePasswordSheet), findsOneWidget);
      expect(find.widgetWithText(AppButton, 'Simpan'), findsOneWidget);
    });

    testWidgets('galat jaringan → pesan + tombol Coba Lagi, lalu berhasil', (tester) async {
      final account = _FakeAccount()..nextError = const NetworkException();
      await _pump(tester, account);
      await _openPasswordSheet(tester);

      await _fillPassword(tester, 'lama12345', 'baru12345', 'baru12345');

      expect(find.text(const NetworkException().message), findsOneWidget);
      expect(find.widgetWithText(AppButton, 'Coba Lagi'), findsOneWidget);

      await tapVisible(tester, find.byKey(const Key('password-save')));

      expect(account.passwordChanges, [('lama12345', 'baru12345')]);
      expect(find.byType(ChangePasswordSheet), findsNothing);
      expect(find.text('Kata sandi berhasil diganti.'), findsOneWidget);
      await drainSnackBar(tester);
    });

    testWidgets('galat validasi server (422) → rincian pertama ditampilkan', (tester) async {
      final account = _FakeAccount()
        ..nextError = const ApiException(
          statusCode: 422,
          code: 'VALIDATION_ERROR',
          message: 'Kata sandi baru minimal 8 karakter.',
          details: [ApiFieldError(field: 'newPassword', message: 'Kata sandi baru minimal 8 karakter.')],
        );
      await _pump(tester, account);
      await _openPasswordSheet(tester);

      await _fillPassword(tester, 'lama12345', 'baru12345', 'baru12345');

      expect(find.text('Kata sandi baru minimal 8 karakter.'), findsOneWidget);
      expect(find.widgetWithText(AppButton, 'Simpan'), findsOneWidget);
    });
  });
}
