import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/auth/domain/auth_repository.dart';
import 'package:mobile/features/auth/presentation/login_page.dart';
import 'package:mobile/features/dashboard/presentation/dashboard_page.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/settings/presentation/settings_page.dart';
import 'package:mobile/features/settings/presentation/widgets/account_status_card.dart';
import 'package:mobile/features/settings/presentation/widgets/app_info_card.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';

/// Mencatat panggilan signOut; dapat dibuat gagal atau memiliki pengguna (data uji saja).
class _SpyAuth implements AuthRepository {
  _SpyAuth({this.user, this.fail = false});

  final AuthUser? user;
  final bool fail;
  int signOutCalls = 0;

  @override
  bool get isDemo => user == null;

  @override
  AuthUser? get currentUser => user;

  @override
  Future<void> signOut() async {
    signOutCalls++;
    if (fail) throw StateError('jaringan');
  }
}

final _signOut = find.byKey(const Key('settings-sign-out'));

Future<void> _openSignOutDialog(WidgetTester tester) => tapVisible(tester, _signOut);

void main() {
  testWidgets('Pengaturan mode demo: status akun, info aplikasi, dan tombol Keluar', (tester) async {
    await pumpApp(tester, AppRoutes.settings);

    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('Pengaturan'), findsWidgets); // judul + label tab
    expect(tester.widget<MainBottomNav>(find.byType(MainBottomNav)).currentTab, MainTab.pengaturan);

    // Status akun: tanpa data akun tiruan, keterbatasan dijelaskan.
    expect(find.text('Akun'), findsOneWidget);
    expect(find.text(AccountStatusCard.demoTitle), findsOneWidget);
    expect(find.text(AccountStatusCard.demoSubtitle), findsOneWidget);
    expect(find.widgetWithText(StatusBadge, 'Demo'), findsOneWidget);
    expect(find.byKey(const Key('account-limitation')), findsOneWidget);
    expect(find.text('Budi Santoso'), findsNothing);
    expect(find.textContaining('@'), findsNothing);

    // Item akun yang belum didukung tidak tampil sebagai tombol/baris.
    for (final label in ['Informasi Akun', 'Keamanan & Kata Sandi', 'Gudang Aktif', 'Tampilan', 'Ubah Profil']) {
      expect(find.text(label), findsNothing, reason: label);
    }
    expect(find.byType(AppCheckbox), findsNothing);
    expect(find.text('Terbaru'), findsNothing);

    // Info aplikasi sesuai pubspec.
    expect(find.text('Tentang Aplikasi'), findsOneWidget);
    expect(find.text('INVENTERA Mobile'), findsOneWidget);
    expect(find.text('Versi 1.0.0 (Build 1)'), findsOneWidget);
    expect(AppInfoCard.versionLabel, 'Versi 1.0.0 (Build 1)');

    // Tombol yang ada hanya Keluar.
    expect(find.descendant(of: find.byType(SettingsPage), matching: find.byType(AppButton)), findsOneWidget);
    expect(find.widgetWithText(AppButton, 'Keluar'), findsOneWidget);
  });

  testWidgets('Keluar → Batal: dialog menjelaskan mode demo dan tetap di Pengaturan', (tester) async {
    final auth = _SpyAuth();
    final app = await pumpApp(tester, AppRoutes.settings, authRepository: auth);

    await _openSignOutDialog(tester);
    expect(find.byType(ConfirmDialog), findsOneWidget);
    expect(find.text('Keluar dari Mode Demo?'), findsOneWidget);
    expect(find.textContaining('Data inventaris demo tidak dihapus'), findsOneWidget);

    // Dialog berada di navigator utama: latarnya menutupi bottom nav. Mengetuk tab
    // hanya mengenai latar (menutup dialog), bukan berpindah tab.
    await tester.tap(
      find.descendant(of: find.byType(MainBottomNav), matching: find.text('Laporan')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmDialog), findsNothing);
    expect(app.path, AppRoutes.settings);
    expect(auth.signOutCalls, 0);

    await _openSignOutDialog(tester);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    expect(find.byType(ConfirmDialog), findsNothing);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(app.path, AppRoutes.settings);
    expect(auth.signOutCalls, 0);
  });

  testWidgets('Keluar → Konfirmasi: sesi diakhiri, kembali ke Masuk, data inventaris tetap ada', (tester) async {
    final auth = _SpyAuth();
    final app = await pumpApp(tester, AppRoutes.settings, authRepository: auth);

    // Ubah data sebelum keluar.
    await app.repository.adjustStock('demo-001', type: StockAdjustment.inbound, quantity: 5);
    final created = await app.repository.create(
      const InventoryItemInput(
        name: 'Timbangan Paket 40kg',
        sku: 'SKU-TMB-040',
        category: 'Kemasan',
        unit: 'unit',
        stock: 3,
        minStock: 1,
        purchasePrice: 300000,
        unitPrice: 450000,
      ),
    );
    await tester.pumpAndSettle();
    final countBefore = (await app.repository.fetchItems()).length;

    await _openSignOutDialog(tester);
    await tester.tap(find.text('Ya, Keluar'));
    await tester.pumpAndSettle();

    expect(auth.signOutCalls, 1);
    expect(app.path, AppRoutes.login);
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(MainBottomNav), findsNothing);

    // Data tetap utuh di repository yang sama…
    expect((await app.repository.fetchItems()).length, countBefore);
    expect((await app.repository.fetchItem('demo-001'))!.stock, 125);
    expect(await app.repository.fetchItem(created.id), isNotNull);

    // …dan terlihat lagi setelah masuk demo kembali.
    await tapVisible(tester, find.byKey(const Key('login-demo-link')));
    expect(find.byType(DashboardPage), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(MainBottomNav), matching: find.text('Inventaris')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'Timbangan');
    await tester.pumpAndSettle();
    expect(find.text('Timbangan Paket 40kg'), findsOneWidget);
  });

  testWidgets('Keluar gagal: pesan tampil dan tetap di Pengaturan', (tester) async {
    final auth = _SpyAuth(fail: true);
    final app = await pumpApp(tester, AppRoutes.settings, authRepository: auth);

    await _openSignOutDialog(tester);
    await tester.tap(find.text('Ya, Keluar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(auth.signOutCalls, 1);
    expect(find.text('Gagal keluar. Coba lagi.'), findsOneWidget);
    expect(app.path, AppRoutes.settings);
    await drainSnackBar(tester);
  });

  testWidgets('pengguna yang sudah masuk: nama, email, dan peran dari AuthRepository', (tester) async {
    // Data uji — aplikasi sendiri tidak pernah membuat pengguna tiruan.
    final auth = _SpyAuth(
      user: const AuthUser(id: 'u-1', name: 'Pengguna Uji', email: 'uji@contoh.test', role: 'Staf Gudang'),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SettingsPage(auth: auth, onSignedOut: () {}),
      ),
    );

    expect(find.text('Pengguna Uji'), findsOneWidget);
    expect(find.text('uji@contoh.test'), findsOneWidget);
    expect(find.widgetWithText(StatusBadge, 'Staf Gudang'), findsOneWidget);
    expect(find.text(AccountStatusCard.demoTitle), findsNothing);
    expect(find.byKey(const Key('account-limitation')), findsNothing);

    await tester.tap(_signOut);
    await tester.pumpAndSettle();
    expect(find.text('Keluar dari Akun?'), findsOneWidget);
  });

  for (final size in const [Size(320, 568), Size(360, 640), Size(800, 360)]) {
    testWidgets('tidak overflow pada ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await pumpApp(tester, AppRoutes.settings, size: size);
      await tester.drag(
        find.descendant(of: find.byType(SettingsPage), matching: find.byType(ListView)),
        const Offset(0, -2000),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Dialog konfirmasi juga muat.
      await _openSignOutDialog(tester);
      expect(find.byType(ConfirmDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
