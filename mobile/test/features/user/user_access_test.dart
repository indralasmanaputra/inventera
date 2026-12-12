import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/auth/domain/auth_repository.dart';
import 'package:mobile/features/category/domain/category.dart';
import 'package:mobile/features/inventory/data/in_memory_inventory_repository.dart';
import 'package:mobile/features/settings/presentation/settings_page.dart';
import 'package:mobile/features/user/domain/managed_user.dart';
import 'package:mobile/features/user/presentation/user_page.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';

/// Pengguna yang sudah masuk (tanpa penjaga sesi router; data uji saja).
class _SignedInAuth implements AuthRepository {
  const _SignedInAuth(this.user);

  final AuthUser user;

  @override
  bool get isDemo => false;

  @override
  AuthUser? get currentUser => user;

  @override
  Future<void> signOut() async {}
}

class _StaticUserRepository extends ChangeNotifier implements UserRepository {
  @override
  Listenable get changes => this;

  @override
  Future<List<ManagedUser>> fetchUsers() async => const [
    ManagedUser(id: '1', name: 'Admin Gudang', email: 'admin@inventera.test', role: UserRole.admin, isActive: true),
    ManagedUser(id: '2', name: 'Staf Gudang', email: 'staf@inventera.test', role: UserRole.staff, isActive: true),
  ];

  @override
  Future<ManagedUser> create(NewUserInput input) => throw UnimplementedError();

  @override
  Future<ManagedUser> update(String id, {String? name, UserRole? role, bool? isActive}) => throw UnimplementedError();

  @override
  Future<void> resetPassword(String id, String newPassword) => throw UnimplementedError();
}

class _StaticCategoryRepository extends ChangeNotifier implements CategoryRepository {
  @override
  Listenable get changes => this;

  @override
  Future<List<ProductCategory>> fetchCategories() async => const [];

  @override
  Future<ProductCategory> create(String name) => throw UnimplementedError();

  @override
  Future<ProductCategory> rename(String id, String name) => throw UnimplementedError();

  @override
  Future<void> delete(String id) => throw UnimplementedError();
}

const _admin = AuthUser(id: '1', name: 'Admin Gudang', email: 'admin@inventera.test', role: 'Admin', isAdmin: true);
const _staff = AuthUser(id: '2', name: 'Staf Gudang', email: 'staf@inventera.test', role: 'Staf Gudang');

final _menu = find.byKey(const Key('settings-users'));

Future<GoRouter> _pumpRouter(
  WidgetTester tester, {
  required AuthRepository auth,
  UserRepository? users,
  CategoryRepository? categories,
  String location = AppRoutes.settings,
}) async {
  tester.view.physicalSize = const Size(412, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = createAppRouter(
    initialLocation: location,
    inventoryRepository: InMemoryInventoryRepository(clock: testNow),
    userRepository: users,
    categoryRepository: categories,
    authRepository: auth,
    clock: testNow,
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(theme: AppTheme.light, routerConfig: router));
  await tester.pumpAndSettle();
  return router;
}

String _location(GoRouter router) => router.routerDelegate.currentConfiguration.last.matchedLocation;

void main() {
  testWidgets('admin: Data Master menampilkan Kelola Pengguna; membuka /pengguna lalu kembali', (tester) async {
    final router = await _pumpRouter(tester, auth: const _SignedInAuth(_admin), users: _StaticUserRepository());

    expect(find.text('Data Master'), findsOneWidget);
    expect(find.byKey(const Key('settings-categories')), findsNothing); // tanpa repository kategori
    await tapVisible(tester, _menu);

    expect(_location(router), AppRoutes.users);
    expect(find.byType(UserPage), findsOneWidget);
    expect(find.byType(MainBottomNav), findsNothing); // layar penuh
    // Akun yang sedang masuk ditandai dan tidak punya tombol reset.
    expect(find.text('Admin Gudang (Anda)'), findsOneWidget);
    expect(find.byKey(const ValueKey('user-reset-1')), findsNothing);
    expect(find.byKey(const ValueKey('user-reset-2')), findsOneWidget);

    await tapVisible(tester, find.byWidgetPredicate((w) => w is IconCircleButton && w.semanticLabel == 'Kembali'));
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('admin dengan kategori & pengguna: keduanya di Data Master', (tester) async {
    await _pumpRouter(
      tester,
      auth: const _SignedInAuth(_admin),
      users: _StaticUserRepository(),
      categories: _StaticCategoryRepository(),
    );
    expect(find.text('Data Master'), findsOneWidget);
    expect(find.byKey(const Key('settings-categories')), findsOneWidget);
    expect(_menu, findsOneWidget);
  });

  testWidgets('staf: menu tidak tampil dan /pengguna dialihkan ke Pengaturan', (tester) async {
    final router = await _pumpRouter(tester, auth: const _SignedInAuth(_staff), users: _StaticUserRepository());

    expect(find.byType(SettingsPage), findsOneWidget);
    expect(_menu, findsNothing);
    expect(find.text('Data Master'), findsNothing);

    router.go(AppRoutes.users);
    await tester.pumpAndSettle();
    expect(find.byType(UserPage), findsNothing);
    expect(_location(router), AppRoutes.settings);
  });

  testWidgets('staf membuka /pengguna langsung sebagai lokasi awal → Pengaturan', (tester) async {
    final router = await _pumpRouter(
      tester,
      auth: const _SignedInAuth(_staff),
      users: _StaticUserRepository(),
      location: AppRoutes.users,
    );
    expect(find.byType(UserPage), findsNothing);
    expect(_location(router), AppRoutes.settings);
  });

  testWidgets('mode demo (tanpa repository pengguna): menu tidak tampil', (tester) async {
    await pumpApp(tester, AppRoutes.settings);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(_menu, findsNothing);
  });
}
