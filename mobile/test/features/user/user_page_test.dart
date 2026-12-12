import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/user/domain/managed_user.dart';
import 'package:mobile/features/user/presentation/user_page.dart';
import 'package:mobile/features/user/presentation/widgets/reset_password_sheet.dart';
import 'package:mobile/features/user/presentation/widgets/user_form_sheet.dart';
import 'package:mobile/shared/widgets/widgets.dart';

/// Repository pengguna di memori dengan aturan seperti server (data uji saja).
class _FakeUserRepository extends ChangeNotifier implements UserRepository {
  _FakeUserRepository(this.items);

  List<ManagedUser> items;
  /// Akun yang sedang masuk (sama dengan currentUserId di [_pump]).
  static const String actorId = '1';

  /// Galat untuk pemuatan berikutnya (mis. jaringan putus).
  Object? fetchError;

  /// Galat untuk penulisan berikutnya.
  Object? writeError;

  int fetches = 0;
  final List<Map<String, Object?>> updates = [];
  final List<(String, String)> resets = [];
  int _nextId = 100;

  @override
  Listenable get changes => this;

  @override
  Future<List<ManagedUser>> fetchUsers() async {
    fetches++;
    if (fetchError case final error?) throw error;
    return List.of(items);
  }

  @override
  Future<ManagedUser> create(NewUserInput input) async {
    if (writeError case final error?) throw error;
    final email = input.email.trim().toLowerCase();
    if (items.any((u) => u.email.toLowerCase() == email)) throw DuplicateEmailException(email);
    final created = ManagedUser(
      id: '${_nextId++}',
      name: input.name.trim(),
      email: email,
      role: input.role,
      isActive: true,
    );
    items = [...items, created];
    notifyListeners();
    return created;
  }

  @override
  Future<ManagedUser> update(String id, {String? name, UserRole? role, bool? isActive}) async {
    updates.add({'id': id, 'name': ?name, 'role': ?role, 'isActive': ?isActive});
    if (writeError case final error?) throw error;
    final current = items.firstWhere((u) => u.id == id, orElse: () => throw UserNotFoundException(id));
    if (id == actorId && (isActive == false || role == UserRole.staff)) {
      throw SelfLockoutException(field: isActive == false ? 'isActive' : 'role');
    }
    final updated = ManagedUser(
      id: id,
      name: name ?? current.name,
      email: current.email,
      role: role ?? current.role,
      isActive: isActive ?? current.isActive,
    );
    items = [for (final u in items) u.id == id ? updated : u];
    notifyListeners();
    return updated;
  }

  @override
  Future<void> resetPassword(String id, String newPassword) async {
    if (writeError case final error?) throw error;
    resets.add((id, newPassword));
  }
}

List<ManagedUser> _seed() => const [
  ManagedUser(id: '1', name: 'Admin Gudang', email: 'admin@inventera.test', role: UserRole.admin, isActive: true),
  ManagedUser(id: '2', name: 'Budi Santoso', email: 'budi@inventera.test', role: UserRole.staff, isActive: true),
  ManagedUser(id: '3', name: 'Citra Lestari', email: 'citra@inventera.test', role: UserRole.staff, isActive: false),
];

Future<_FakeUserRepository> _pump(WidgetTester tester, [_FakeUserRepository? repository, double width = 412]) async {
  tester.view.physicalSize = Size(width, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = repository ?? _FakeUserRepository(_seed());
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: UserPage(repository: repo, currentUserId: '1'),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

Finder _field(String key) => find.descendant(of: find.byKey(Key(key)), matching: find.byType(EditableText));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _drainSnackBar(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

Finder _inRow(String id, Finder matching) => find.descendant(of: find.byKey(ValueKey('user-$id')), matching: matching);

void main() {
  testWidgets('daftar: nama, email, badge role & Nonaktif, penanda Anda, tombol per baris', (tester) async {
    await _pump(tester);

    expect(find.text('Kelola Pengguna'), findsOneWidget);
    expect(find.text('3 pengguna • 2 aktif'), findsOneWidget);
    expect(_inRow('1', find.text('Admin Gudang (Anda)')), findsOneWidget);
    expect(_inRow('2', find.text('budi@inventera.test')), findsOneWidget);

    String badge(String id) => tester.widget<StatusBadge>(find.byKey(ValueKey('user-role-badge-$id'))).label;
    expect([badge('1'), badge('2'), badge('3')], ['Admin', 'Staf Gudang', 'Staf Gudang']);
    expect(find.byKey(const ValueKey('user-inactive-badge-3')), findsOneWidget);
    expect(find.byKey(const ValueKey('user-inactive-badge-2')), findsNothing);

    // Foto profil: tanpa foto → ikon.
    expect(find.byKey(const ValueKey('user-photo-fallback-2')), findsOneWidget);

    expect(find.byKey(const Key('user-add')), findsOneWidget);
    expect(find.byKey(const ValueKey('user-edit-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('user-reset-2')), findsOneWidget);
    // Akun sendiri: ganti kata sandi lewat Pengaturan, bukan reset.
    expect(find.byKey(const ValueKey('user-edit-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('user-reset-1')), findsNothing);
  });

  testWidgets('tambah pengguna: validasi lokal, lalu tersimpan & pesan sukses', (tester) async {
    final repo = await _pump(tester);

    await _tap(tester, find.byKey(const Key('user-add')));
    expect(find.byType(UserFormSheet), findsOneWidget);

    // Kosong → semua pesan validasi, tanpa permintaan.
    await _tap(tester, find.byKey(const Key('user-save')));
    expect(find.text('Nama wajib diisi.'), findsOneWidget);
    expect(find.text('Alamat email wajib diisi.'), findsOneWidget);
    expect(find.text('Kata sandi wajib diisi.'), findsOneWidget);
    expect(repo.items, hasLength(3));

    await tester.enterText(_field('user-name-field'), '  Dewi Anggraini ');
    await tester.enterText(_field('user-email-field'), 'Dewi@Inventera.test');
    await tester.enterText(_field('user-password-field'), 'pendek');
    await _tap(tester, find.byKey(const Key('user-save')));
    expect(find.text('Kata sandi minimal 8 karakter.'), findsOneWidget);

    await tester.enterText(_field('user-password-field'), 'rahasia-awal');
    await _tap(tester, find.byKey(const Key('user-role-admin')));
    await _tap(tester, find.byKey(const Key('user-save')));

    expect(find.byType(UserFormSheet), findsNothing);
    final created = repo.items.last;
    expect((created.name, created.email, created.role), ('Dewi Anggraini', 'dewi@inventera.test', UserRole.admin));
    expect(find.text('Pengguna Dewi Anggraini ditambahkan.'), findsOneWidget);
    expect(find.text('Dewi Anggraini'), findsOneWidget); // daftar dimuat ulang
    await _drainSnackBar(tester);
  });

  testWidgets('tambah: email duplikat → pesan inline, sheet tetap terbuka', (tester) async {
    final repo = await _pump(tester);

    await _tap(tester, find.byKey(const Key('user-add')));
    await tester.enterText(_field('user-name-field'), 'Budi Lain');
    await tester.enterText(_field('user-email-field'), 'BUDI@inventera.test');
    await tester.enterText(_field('user-password-field'), 'rahasia-awal');
    await _tap(tester, find.byKey(const Key('user-save')));

    expect(find.byType(UserFormSheet), findsOneWidget);
    expect(find.text('Email budi@inventera.test sudah dipakai pengguna lain.'), findsOneWidget);
    expect(repo.items, hasLength(3));

    // Mengetik lagi menghapus pesan.
    await tester.enterText(_field('user-email-field'), 'budi2@inventera.test');
    await tester.pump();
    expect(find.textContaining('sudah dipakai'), findsNothing);
  });

  testWidgets('ubah: nama & role; hanya field yang berubah dikirim', (tester) async {
    final repo = await _pump(tester);

    await _tap(tester, find.byKey(const ValueKey('user-edit-2')));
    expect(find.text('Ubah Pengguna'), findsOneWidget);
    expect(find.text('budi@inventera.test'), findsWidgets); // email ditampilkan, tidak dapat diubah
    expect(find.byKey(const Key('user-email-field')), findsNothing);

    await tester.enterText(_field('user-name-field'), 'Budi S.');
    await _tap(tester, find.byKey(const Key('user-role-admin')));
    await _tap(tester, find.byKey(const Key('user-save')));

    expect(repo.updates.single, {'id': '2', 'name': 'Budi S.', 'role': UserRole.admin});
    expect(find.text('Data Budi S. disimpan.'), findsOneWidget);
    expect(tester.widget<StatusBadge>(find.byKey(const ValueKey('user-role-badge-2'))).label, 'Admin');
    await _drainSnackBar(tester);
  });

  testWidgets('ubah tanpa perubahan → tutup tanpa permintaan', (tester) async {
    final repo = await _pump(tester);
    await _tap(tester, find.byKey(const ValueKey('user-edit-2')));
    await _tap(tester, find.byKey(const Key('user-save')));
    expect(find.byType(UserFormSheet), findsNothing);
    expect(repo.updates, isEmpty);
  });

  testWidgets('nonaktifkan & aktifkan lagi', (tester) async {
    final repo = await _pump(tester);

    await _tap(tester, find.byKey(const ValueKey('user-edit-2')));
    await _tap(tester, find.byKey(const Key('user-status-inactive')));
    expect(find.byKey(const Key('user-inactive-note')), findsOneWidget);
    await _tap(tester, find.byKey(const Key('user-save')));

    expect(repo.updates.last, {'id': '2', 'isActive': false});
    expect(find.text('Pengguna Budi Santoso dinonaktifkan.'), findsOneWidget);
    expect(find.byKey(const ValueKey('user-inactive-badge-2')), findsOneWidget);
    await _drainSnackBar(tester);

    await _tap(tester, find.byKey(const ValueKey('user-edit-3')));
    await _tap(tester, find.byKey(const Key('user-status-active')));
    await _tap(tester, find.byKey(const Key('user-save')));
    expect(repo.updates.last, {'id': '3', 'isActive': true});
    expect(find.text('Pengguna Citra Lestari diaktifkan.'), findsOneWidget);
    await _drainSnackBar(tester);
  });

  testWidgets('akun sendiri: role & status terkunci, nama tetap bisa diubah', (tester) async {
    final repo = await _pump(tester);

    await _tap(tester, find.byKey(const ValueKey('user-edit-1')));
    expect(find.byKey(const Key('user-self-locked')), findsOneWidget);
    for (final key in ['user-role-staff', 'user-status-inactive']) {
      expect(tester.widget<AppFilterChip>(find.byKey(Key(key))).onPressed, isNull, reason: key);
    }

    await tester.enterText(_field('user-name-field'), 'Kepala Gudang');
    await _tap(tester, find.byKey(const Key('user-save')));
    expect(repo.updates.single, {'id': '1', 'name': 'Kepala Gudang'});
    await _drainSnackBar(tester);
  });

  testWidgets('galat server saat ubah (mis. SelfLockout dari server) → pesan inline', (tester) async {
    final repo = await _pump(tester);
    repo.writeError = const SelfLockoutException(message: 'Anda tidak dapat menonaktifkan akun Anda sendiri.');

    await _tap(tester, find.byKey(const ValueKey('user-edit-2')));
    await _tap(tester, find.byKey(const Key('user-status-inactive')));
    await _tap(tester, find.byKey(const Key('user-save')));

    expect(find.byType(UserFormSheet), findsOneWidget);
    expect(find.text('Anda tidak dapat menonaktifkan akun Anda sendiri.'), findsOneWidget);
  });

  testWidgets('reset kata sandi: validasi + konfirmasi, lalu berhasil', (tester) async {
    final repo = await _pump(tester);

    await _tap(tester, find.byKey(const ValueKey('user-reset-2')));
    expect(find.byType(ResetPasswordSheet), findsOneWidget);
    expect(find.textContaining('Budi Santoso harus masuk ulang'), findsOneWidget);

    await tester.enterText(_field('reset-password-new'), 'pendek');
    await _tap(tester, find.byKey(const Key('reset-password-save')));
    expect(find.text('Kata sandi minimal 8 karakter.'), findsOneWidget);

    await tester.enterText(_field('reset-password-new'), 'rahasia-baru');
    await tester.enterText(_field('reset-password-confirm'), 'rahasia-lain');
    await _tap(tester, find.byKey(const Key('reset-password-save')));
    expect(find.text(UserValidator.passwordMismatch), findsOneWidget);
    expect(repo.resets, isEmpty);

    await tester.enterText(_field('reset-password-confirm'), 'rahasia-baru');
    await _tap(tester, find.byKey(const Key('reset-password-save')));

    expect(repo.resets.single, ('2', 'rahasia-baru'));
    expect(find.byType(ResetPasswordSheet), findsNothing);
    expect(find.text('Kata sandi Budi Santoso direset.'), findsOneWidget);
    await _drainSnackBar(tester);
  });

  testWidgets('reset gagal (jaringan) → pesan inline, sheet tetap terbuka', (tester) async {
    final repo = await _pump(tester);
    repo.writeError = const NetworkException();

    await _tap(tester, find.byKey(const ValueKey('user-reset-2')));
    await tester.enterText(_field('reset-password-new'), 'rahasia-baru');
    await tester.enterText(_field('reset-password-confirm'), 'rahasia-baru');
    await _tap(tester, find.byKey(const Key('reset-password-save')));

    expect(find.byType(ResetPasswordSheet), findsOneWidget);
    expect(find.text('Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.'), findsOneWidget);
  });

  testWidgets('galat jaringan saat memuat → pesan + Coba Lagi', (tester) async {
    final repo = _FakeUserRepository(_seed())..fetchError = const NetworkException();
    await _pump(tester, repo);

    expect(find.byKey(const Key('user-load-error')), findsOneWidget);
    expect(find.text('Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.'), findsOneWidget);
    expect(find.byKey(const Key('user-add')), findsNothing);

    repo.fetchError = null;
    await _tap(tester, find.widgetWithText(AppButton, 'Coba Lagi'));
    expect(find.byKey(const Key('user-load-error')), findsNothing);
    expect(find.text('Budi Santoso'), findsOneWidget);
  });

  testWidgets('daftar kosong → Belum Ada Pengguna', (tester) async {
    await _pump(tester, _FakeUserRepository(const []));
    expect(find.byKey(const Key('user-empty')), findsOneWidget);
  });

  testWidgets('layar 320 px: nama & email panjang tidak overflow', (tester) async {
    await _pump(
      tester,
      _FakeUserRepository(const [
        ManagedUser(
          id: '9',
          name: 'Nama Pengguna yang Sangat Panjang Sekali untuk Diuji',
          email: 'alamat.email.yang.sangat.panjang.sekali@perusahaan-gudang.co.id',
          role: UserRole.staff,
          isActive: false,
        ),
      ]),
      320,
    );
    expect(tester.takeException(), isNull);
  });
}
