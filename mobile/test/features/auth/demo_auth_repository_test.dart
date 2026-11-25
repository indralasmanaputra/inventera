import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/auth/data/demo_auth_repository.dart';
import 'package:mobile/features/auth/domain/auth_repository.dart';
import 'package:mobile/features/inventory/data/in_memory_inventory_repository.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';

void main() {
  test('mode demo tanpa pengguna (tidak ada data akun tiruan)', () {
    const AuthRepository auth = DemoAuthRepository();
    expect(auth.isDemo, isTrue);
    expect(auth.currentUser, isNull);
  });

  test('signOut selesai tanpa error dan boleh dipanggil berulang', () async {
    const auth = DemoAuthRepository();
    await expectLater(auth.signOut(), completes);
    await expectLater(auth.signOut(), completes);
    expect(auth.currentUser, isNull);
  });

  test('signOut tidak menyentuh data inventaris', () async {
    final inventory = InMemoryInventoryRepository(clock: () => DateTime(2026, 11, 24, 9));
    await inventory.adjustStock('demo-001', type: StockAdjustment.inbound, quantity: 5);
    final before = await inventory.fetchItems();
    final movementsBefore = await inventory.fetchMovements();

    await const DemoAuthRepository().signOut();

    final after = await inventory.fetchItems();
    expect(after.length, before.length);
    expect((await inventory.fetchItem('demo-001'))!.stock, 125);
    expect((await inventory.fetchMovements()).length, movementsBefore.length);
  });
}
