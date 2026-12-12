import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/category/domain/category.dart';
import 'package:mobile/features/category/presentation/category_page.dart';
import 'package:mobile/features/category/presentation/widgets/category_form_sheet.dart';
import 'package:mobile/shared/widgets/widgets.dart';

/// Repository kategori di memori dengan aturan seperti server (data uji saja).
class _FakeCategoryRepository extends ChangeNotifier implements CategoryRepository {
  _FakeCategoryRepository(this.items);

  List<ProductCategory> items;

  /// Galat untuk pemuatan berikutnya (mis. jaringan putus).
  Object? fetchError;

  /// Galat untuk penulisan berikutnya.
  Object? writeError;

  /// Id kategori yang "masih dipakai" barang aktif.
  final Set<String> inUse = {};
  int writes = 0;
  int _nextId = 100;

  @override
  Listenable get changes => this;

  @override
  Future<List<ProductCategory>> fetchCategories() async {
    if (fetchError case final error?) throw error;
    return List.of(items);
  }

  void _guard(String name, {String? exceptId}) {
    writes++;
    if (writeError case final error?) throw error;
    final lower = name.trim().toLowerCase();
    if (items.any((c) => c.id != exceptId && c.name.toLowerCase() == lower)) {
      throw DuplicateCategoryException(name.trim());
    }
  }

  @override
  Future<ProductCategory> create(String name) async {
    _guard(name);
    final created = ProductCategory(id: '${_nextId++}', name: name.trim());
    items = [...items, created];
    notifyListeners();
    return created;
  }

  @override
  Future<ProductCategory> rename(String id, String name) async {
    _guard(name, exceptId: id);
    if (!items.any((c) => c.id == id)) throw CategoryNotFoundException(id);
    final renamed = ProductCategory(id: id, name: name.trim());
    items = [for (final c in items) c.id == id ? renamed : c];
    notifyListeners();
    return renamed;
  }

  @override
  Future<void> delete(String id) async {
    writes++;
    if (writeError case final error?) throw error;
    if (inUse.contains(id)) {
      throw const CategoryInUseException(
        message: 'Kategori "Aksesori" masih dipakai 1 barang. Pindahkan barang tersebut ke kategori lain sebelum menghapus.',
        productCount: 1,
      );
    }
    if (!items.any((c) => c.id == id)) throw CategoryNotFoundException(id);
    items = [for (final c in items) if (c.id != id) c];
    notifyListeners();
  }
}

List<ProductCategory> _seed() => const [
  ProductCategory(id: '1', name: 'Perlengkapan'),
  ProductCategory(id: '2', name: 'Perangkat'),
  ProductCategory(id: '3', name: 'Aksesori'),
];

Future<_FakeCategoryRepository> _pump(WidgetTester tester, [_FakeCategoryRepository? repository]) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = repository ?? _FakeCategoryRepository(_seed());
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: CategoryPage(repository: repo),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

final _nameField = find.descendant(
  of: find.byKey(const Key('category-name-field')),
  matching: find.byType(EditableText),
);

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

void main() {
  testWidgets('menampilkan daftar kategori dengan tombol Tambah, Ubah, dan Hapus', (tester) async {
    await _pump(tester);

    expect(find.text('Kelola Kategori'), findsOneWidget);
    for (final name in ['Perlengkapan', 'Perangkat', 'Aksesori']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.textContaining('3 kategori'), findsOneWidget);
    expect(find.byKey(const Key('category-add')), findsOneWidget);
    expect(find.byKey(const ValueKey('category-edit-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('category-delete-3')), findsOneWidget);
  });

  testWidgets('tambah kategori: nama di-trim, daftar diperbarui, pesan sukses', (tester) async {
    final repo = await _pump(tester);

    await _tap(tester, find.byKey(const Key('category-add')));
    expect(find.text('Tambah Kategori'), findsWidgets); // judul sheet + label tombol
    await tester.enterText(_nameField, '  Elektronik  ');
    await _tap(tester, find.byKey(const Key('category-save')));

    expect(repo.items.last.name, 'Elektronik');
    expect(find.byType(CategoryFormSheet), findsNothing);
    expect(find.text('Elektronik'), findsOneWidget);
    expect(find.text('Kategori Elektronik ditambahkan.'), findsOneWidget);
    await _drainSnackBar(tester);
  });

  testWidgets('nama kosong ditolak di aplikasi tanpa memanggil server', (tester) async {
    final repo = await _pump(tester);

    await _tap(tester, find.byKey(const Key('category-add')));
    await tester.enterText(_nameField, '   ');
    await _tap(tester, find.byKey(const Key('category-save')));

    expect(find.text('Nama kategori wajib diisi.'), findsOneWidget);
    expect(find.byType(CategoryFormSheet), findsOneWidget);
    expect(repo.writes, 0);
  });

  testWidgets('nama duplikat (beda huruf besar/kecil) → pesan inline, sheet tetap terbuka', (tester) async {
    final repo = await _pump(tester);

    await _tap(tester, find.byKey(const Key('category-add')));
    await tester.enterText(_nameField, 'perangkat');
    await _tap(tester, find.byKey(const Key('category-save')));

    expect(find.text('Kategori "perangkat" sudah ada.'), findsOneWidget);
    expect(find.byType(CategoryFormSheet), findsOneWidget);
    expect(repo.items, hasLength(3));

    // Mengetik ulang menghapus pesan galat.
    await tester.enterText(_nameField, 'Perangkat Jaringan');
    await tester.pump();
    expect(find.text('Kategori "perangkat" sudah ada.'), findsNothing);
  });

  testWidgets('ubah nama: kolom terisi nama lama, daftar diperbarui', (tester) async {
    final repo = await _pump(tester);

    await _tap(tester, find.byKey(const ValueKey('category-edit-1')));
    expect(find.text('Ubah Kategori'), findsOneWidget);
    expect(tester.widget<EditableText>(_nameField).controller.text, 'Perlengkapan');

    await tester.enterText(_nameField, 'Perlengkapan Kantor');
    await _tap(tester, find.byKey(const Key('category-save')));

    expect(repo.items.first, const ProductCategory(id: '1', name: 'Perlengkapan Kantor'));
    expect(find.text('Perlengkapan Kantor'), findsOneWidget);
    expect(find.text('Kategori diubah menjadi Perlengkapan Kantor.'), findsOneWidget);
    await _drainSnackBar(tester);
  });

  testWidgets('galat jaringan saat menyimpan → pesan inline, tidak crash', (tester) async {
    final repo = await _pump(tester)
      ..writeError = const NetworkException();

    await _tap(tester, find.byKey(const Key('category-add')));
    await tester.enterText(_nameField, 'Elektronik');
    await _tap(tester, find.byKey(const Key('category-save')));

    expect(find.text(const NetworkException().message), findsOneWidget);
    expect(find.byType(CategoryFormSheet), findsOneWidget);

    // Setelah jaringan pulih, simpan ulang berhasil.
    repo.writeError = null;
    await _tap(tester, find.byKey(const Key('category-save')));
    expect(find.byType(CategoryFormSheet), findsNothing);
    expect(find.text('Elektronik'), findsOneWidget);
    await _drainSnackBar(tester);
  });

  testWidgets('hapus dengan konfirmasi', (tester) async {
    final repo = await _pump(tester);

    await _tap(tester, find.byKey(const ValueKey('category-delete-2')));
    expect(find.text('Hapus Kategori Ini?'), findsOneWidget);
    await _tap(tester, find.widgetWithText(AppButton, 'Ya, Hapus'));

    expect(repo.items.map((c) => c.id), ['1', '3']);
    expect(find.text('Perangkat'), findsNothing);
    expect(find.text('Kategori Perangkat dihapus.'), findsOneWidget);
    await _drainSnackBar(tester);
  });

  testWidgets('batal hapus tidak memanggil server', (tester) async {
    final repo = await _pump(tester);

    await _tap(tester, find.byKey(const ValueKey('category-delete-2')));
    await _tap(tester, find.widgetWithText(AppButton, 'Batal'));

    expect(repo.writes, 0);
    expect(find.text('Perangkat'), findsOneWidget);
  });

  testWidgets('hapus kategori yang masih dipakai barang → pesan jelas, kategori tetap ada', (tester) async {
    final repo = await _pump(tester);
    repo.inUse.add('3');

    await _tap(tester, find.byKey(const ValueKey('category-delete-3')));
    await _tap(tester, find.widgetWithText(AppButton, 'Ya, Hapus'));

    expect(find.textContaining('masih dipakai 1 barang'), findsOneWidget);
    expect(find.text('Aksesori'), findsOneWidget);
    expect(repo.items, hasLength(3));
    await _drainSnackBar(tester);
  });

  testWidgets('galat jaringan saat memuat → pesan + Coba Lagi memuat ulang', (tester) async {
    final repo = _FakeCategoryRepository(_seed())..fetchError = const NetworkException();
    await _pump(tester, repo);

    expect(find.text('Gagal Memuat Kategori'), findsOneWidget);
    expect(find.text(const NetworkException().message), findsOneWidget);
    expect(find.byKey(const Key('category-add')), findsNothing);

    repo.fetchError = null;
    await _tap(tester, find.widgetWithText(AppButton, 'Coba Lagi'));

    expect(find.text('Gagal Memuat Kategori'), findsNothing);
    expect(find.text('Perlengkapan'), findsOneWidget);
    expect(find.byKey(const Key('category-add')), findsOneWidget);
  });

  testWidgets('daftar kosong menampilkan status kosong', (tester) async {
    await _pump(tester, _FakeCategoryRepository([]));
    expect(find.text('Belum Ada Kategori'), findsOneWidget);
    expect(find.byKey(const Key('category-add')), findsOneWidget);
  });
}
