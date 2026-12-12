import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/auth/domain/auth_repository.dart';
import 'package:mobile/features/auth/domain/password_change_validator.dart';
import 'package:mobile/features/settings/presentation/widgets/change_password_sheet.dart';
import 'package:mobile/features/settings/presentation/widgets/profile_photo_sheet.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';

/// Akun server palsu minimal (data uji saja) — hanya untuk membuka sheet.
class _Account extends ChangeNotifier implements AccountRepository {
  @override
  bool get isDemo => false;

  @override
  AuthUser? get currentUser =>
      const AuthUser(id: '7', name: 'Budi Santoso', email: 'budi@inventera.id', photoUrl: 'http://api.test/a.png');

  @override
  Future<void> signOut() async {}

  @override
  Future<void> changePassword({required String currentPassword, required String newPassword}) async {}

  @override
  Future<AuthUser> updatePhoto(Uint8List bytes) async => currentUser!;

  @override
  Future<AuthUser> removePhoto() async => currentUser!;
}

const _sizes = [Size(360, 380), Size(380, 640), Size(412, 915)];
const _keyboard = 160.0;

/// Menyimulasikan keyboard setinggi [_keyboard] (viewInsets bawah).
Future<void> _showKeyboard(WidgetTester tester) async {
  tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard);
  addTearDown(tester.view.resetViewInsets);
  await tester.pumpAndSettle();
}

/// Menggulir isi sheet sampai [button] tampil, lalu memastikan tombolnya
/// benar-benar dapat diketuk: di dalam layar, di atas keyboard, dan tidak
/// tertutup apa pun (mis. bottom navigation).
Future<void> _expectReachable(WidgetTester tester, Finder button, {double keyboard = 0}) async {
  final scrollable = find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first;
  await tester.scrollUntilVisible(button, 40, scrollable: scrollable);
  await tester.pumpAndSettle();

  final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
  final rect = tester.getRect(button);
  expect(rect.top, greaterThanOrEqualTo(0), reason: 'tombol di atas layar: $rect');
  expect(rect.bottom, lessThanOrEqualTo(screen.height - keyboard), reason: 'tombol di bawah layar/keyboard: $rect');
  expect(button.hitTestable(), findsOneWidget, reason: 'tombol tertutup widget lain: $rect');
  expect(tester.takeException(), isNull);
}

Future<void> _openSettingsSheet(WidgetTester tester, Size size, String tileKey) async {
  await pumpApp(tester, AppRoutes.settings, size: size, authRepository: _Account());
  await tapVisible(tester, find.byKey(Key(tileKey)));
}

void main() {
  for (final size in _sizes) {
    final label = '${size.width.toInt()}×${size.height.toInt()}';

    group('layar $label', () {
      testWidgets('Ganti Kata Sandi: Simpan terjangkau di atas bottom nav dan berfungsi', (tester) async {
        await _openSettingsSheet(tester, size, 'settings-change-password');
        expect(find.byType(ChangePasswordSheet), findsOneWidget);

        final save = find.byKey(const Key('password-save'));
        await _expectReachable(tester, save);
        // Logika tidak berubah: form kosong → pesan validasi.
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(find.text(PasswordChangeValidator.currentRequired), findsOneWidget);
      });

      testWidgets('Ganti Kata Sandi + keyboard: sheet naik, Simpan & Batal tetap terjangkau', (tester) async {
        await _openSettingsSheet(tester, size, 'settings-change-password');
        await _showKeyboard(tester);

        await _expectReachable(tester, find.byKey(const Key('password-save')), keyboard: _keyboard);
        final cancel = find.descendant(
          of: find.byType(ChangePasswordSheet),
          matching: find.widgetWithText(AppButton, 'Batal'),
        );
        await _expectReachable(tester, cancel, keyboard: _keyboard);
        await tester.tap(cancel);
        await tester.pumpAndSettle();
        expect(find.byType(ChangePasswordSheet), findsNothing);
      });

      testWidgets('Foto Profil: semua pilihan & Batal terjangkau di atas bottom nav', (tester) async {
        await _openSettingsSheet(tester, size, 'settings-profile-photo');
        expect(find.byType(ProfilePhotoSheet), findsOneWidget);

        for (final key in ['profile-photo-gallery', 'profile-photo-camera', 'profile-photo-remove']) {
          await _expectReachable(tester, find.byKey(Key(key)));
        }
        final cancel = find.descendant(of: find.byType(ProfilePhotoSheet), matching: find.widgetWithText(AppButton, 'Batal'));
        await _expectReachable(tester, cancel);
        await tester.tap(cancel);
        await tester.pumpAndSettle();
        expect(find.byType(ProfilePhotoSheet), findsNothing);
      });

      testWidgets('Foto Profil + keyboard: Batal tetap di atas keyboard', (tester) async {
        await _openSettingsSheet(tester, size, 'settings-profile-photo');
        await _showKeyboard(tester);
        final cancel = find.descendant(of: find.byType(ProfilePhotoSheet), matching: find.widgetWithText(AppButton, 'Batal'));
        await _expectReachable(tester, cancel, keyboard: _keyboard);
      });

      testWidgets('Pilih Sumber Foto (form barang) + keyboard: Batal tetap terjangkau', (tester) async {
        await pumpApp(tester, AppRoutes.inventoryNew, size: size);
        await tapVisible(tester, find.byKey(const Key('form-photo-upload')));
        expect(find.text('Pilih Sumber Foto'), findsOneWidget);
        await _showKeyboard(tester);

        final cancel = find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(AppButton, 'Batal'));
        await _expectReachable(tester, cancel, keyboard: _keyboard);
        await tester.tap(cancel);
        await tester.pumpAndSettle();
        expect(find.text('Pilih Sumber Foto'), findsNothing);
      });
    });
  }
}
