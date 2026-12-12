import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/auth/data/api_auth_repository.dart';
import 'package:mobile/features/auth/domain/auth_repository.dart';
import 'package:mobile/features/category/domain/category.dart';
import 'package:mobile/features/category/presentation/category_page.dart';
import 'package:mobile/features/inventory/data/in_memory_inventory_repository.dart';
import 'package:mobile/features/settings/presentation/settings_page.dart';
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

class _StaticCategoryRepository extends ChangeNotifier implements CategoryRepository {
  @override
  Listenable get changes => this;

  @override
  Future<List<ProductCategory>> fetchCategories() async => const [ProductCategory(id: '1', name: 'Perlengkapan')];

  @override
  Future<ProductCategory> create(String name) => throw UnimplementedError();

  @override
  Future<ProductCategory> rename(String id, String name) => throw UnimplementedError();

  @override
  Future<void> delete(String id) => throw UnimplementedError();
}

const _admin = AuthUser(id: '1', name: 'Admin Gudang', email: 'admin@inventera.test', role: 'Admin', isAdmin: true);
const _staff = AuthUser(id: '2', name: 'Staf Gudang', email: 'staf@inventera.test', role: 'Staf Gudang');

final _menu = find.byKey(const Key('settings-categories'));

Future<GoRouter> _pumpRouter(
  WidgetTester tester, {
  required AuthRepository auth,
  CategoryRepository? categories,
  String location = AppRoutes.settings,
}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = createAppRouter(
    initialLocation: location,
    inventoryRepository: InMemoryInventoryRepository(clock: testNow),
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
  test('isAdmin diisi dari role server', () {
    AuthUser parse(String role) =>
        ApiAuthRepository.parseUser({'id': 1, 'name': 'A', 'email': 'a@b.c', 'role': role});
    expect(parse('admin').isAdmin, isTrue);
    expect(parse('admin').role, 'Admin');
    expect(parse('staff').isAdmin, isFalse);
    expect(ApiAuthRepository.parseUser({'id': 1, 'name': 'A', 'email': 'a@b.c'}).isAdmin, isFalse);
  });

  testWidgets('admin: Pengaturan menampilkan Kelola Kategori dan membukanya', (tester) async {
    final router = await _pumpRouter(tester, auth: const _SignedInAuth(_admin), categories: _StaticCategoryRepository());

    expect(find.text('Data Master'), findsOneWidget);
    await tapVisible(tester, _menu);

    expect(find.byType(CategoryPage), findsOneWidget);
    expect(_location(router), AppRoutes.categories);
    expect(find.text('Perlengkapan'), findsOneWidget);

    // Kembali ke Pengaturan.
    await tapVisible(
      tester,
      find.byWidgetPredicate((w) => w is IconCircleButton && w.semanticLabel == 'Kembali'),
    );
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('staf: menu tidak tampil dan /kategori diarahkan ke Pengaturan', (tester) async {
    final router = await _pumpRouter(tester, auth: const _SignedInAuth(_staff), categories: _StaticCategoryRepository());

    expect(find.byType(SettingsPage), findsOneWidget);
    expect(_menu, findsNothing);
    expect(find.text('Data Master'), findsNothing);

    router.go(AppRoutes.categories);
    await tester.pumpAndSettle();
    expect(find.byType(CategoryPage), findsNothing);
    expect(_location(router), AppRoutes.settings);
  });

  testWidgets('mode demo (tanpa repository kategori): menu tidak tampil', (tester) async {
    await pumpApp(tester, AppRoutes.settings);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(_menu, findsNothing);
  });

  testWidgets('admin tanpa repository kategori: menu tidak tampil', (tester) async {
    await _pumpRouter(tester, auth: const _SignedInAuth(_admin));
    expect(_menu, findsNothing);
  });
}
