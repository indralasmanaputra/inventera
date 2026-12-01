import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/inventory/data/product_photo_picker.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';
import 'package:mobile/features/inventory/domain/product_photo_validator.dart';
import 'package:mobile/features/inventory/presentation/item_detail_page.dart';
import 'package:mobile/features/inventory/presentation/item_form_page.dart';
import 'package:mobile/features/inventory/presentation/widgets/inventory_item_card.dart';
import 'package:mobile/shared/widgets/widgets.dart';

import '../../support/app_harness.dart';
import '../../support/fake_product_photo_picker.dart';
import '../../support/photo_fixtures.dart';

const _tall = Size(412, 2200);

/// Fixture asli yang dapat didekode (lihat `test/support/photo_fixtures.dart`).
final Uint8List _pngA = pngA;
final Uint8List _pngB = pngB;
final Uint8List _jpeg = jpeg;

final Uint8List _notImage = Uint8List.fromList(utf8.encode('ini bukan gambar'));

/// PNG berheader valid tetapi lebih dari 5 MB.
final Uint8List _tooBig = Uint8List(ProductPhotoValidator.maxBytes + 1)..setRange(0, 24, _pngA);

const _uploadBox = Key('form-photo-upload');
const _preview = Key('form-photo-preview');
const _photoError = Key('form-photo-error');

Finder get _previewBytes =>
    find.descendant(of: find.byKey(_preview), matching: find.byKey(const Key('item-photo-bytes')));
Finder get _previewAsset =>
    find.descendant(of: find.byKey(_preview), matching: find.byKey(const Key('item-photo-asset')));

Uint8List _shownBytes(WidgetTester tester, [Finder? finder]) {
  final provider = tester.widget<Image>(finder ?? _previewBytes).image;
  return ((provider is ResizeImage ? provider.imageProvider : provider) as MemoryImage).bytes;
}

String? _errorText(WidgetTester tester) {
  final f = find.byKey(_photoError);
  if (f.evaluate().isEmpty) return null;
  return tester.widget<Text>(find.descendant(of: f, matching: find.byType(Text))).data;
}

/// Ketuk kotak unggah atau "Ganti Foto", lalu pilih [source] di sheet.
///
/// Form menguji decode foto sungguhan (`ProductPhotoDecoder`). Decode berjalan
/// di mesin Flutter, di luar jam palsu pengujian, dan terdiri dari beberapa
/// langkah asinkron berurutan; jadi waktu nyata (`runAsync`) dan `pump`
/// diselang-seling sampai prosesnya selesai.
Future<void> _pick(WidgetTester tester, {PhotoSource source = PhotoSource.gallery}) async {
  final trigger = find.byKey(_uploadBox).evaluate().isNotEmpty ? find.byKey(_uploadBox) : find.text('Ganti Foto');
  await tapVisible(tester, trigger);
  expect(find.text('Pilih Sumber Foto'), findsOneWidget);
  await tester.tap(find.byKey(Key('photo-source-${source.name}')));
  await tester.pump();
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Menunggu sampai [done] terpenuhi (mis. decode foto di mesin Flutter selesai).
///
/// Berbasis kondisi, bukan durasi tetap: waktu nyata diberikan sedikit demi
/// sedikit dan dihentikan begitu kondisinya tercapai (gagal setelah [maxTries]).
Future<void> _waitUntil(WidgetTester tester, bool Function() done, {int maxTries = 200}) async {
  for (var i = 0; i < maxTries && !done(); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await tester.pump();
  }
  expect(done(), isTrue, reason: 'kondisi tidak tercapai');
  await tester.pumpAndSettle();
}

/// Pemilih foto yang menahan setiap permintaan sampai pengujian menyelesaikannya.
class _HoldingPhotoPicker implements ProductPhotoPicker {
  Completer<Uint8List?>? _current;
  final List<PhotoSource> requests = [];

  bool get pending => _current != null && !_current!.isCompleted;

  @override
  Future<Uint8List?> pick(PhotoSource source) {
    requests.add(source);
    return (_current = Completer<Uint8List?>()).future;
  }

  void complete(Uint8List? bytes) => _current!.complete(bytes);
  void fail(Object error) => _current!.completeError(error);
}

/// Kembali tanpa konfirmasi = form tidak dianggap berubah.
Future<void> _expectNotDirty(WidgetTester tester) async {
  await tester.tap(find.byIcon(Symbols.arrow_back));
  await tester.pumpAndSettle();
  expect(find.text('Buang Perubahan?'), findsNothing);
  expect(find.byType(ItemFormPage), findsNothing, reason: 'langsung kembali tanpa konfirmasi');
}

InventoryItemInput _input({String sku = 'SKU-FOTO-300', PhotoChange photo = const PhotoChange.keep()}) =>
    InventoryItemInput(
      name: 'Barang Berfoto',
      sku: sku,
      category: 'Perlengkapan',
      unit: 'pcs',
      stock: 5,
      minStock: 1,
      purchasePrice: 1000,
      unitPrice: 1500,
      photo: photo,
    );

/// Membuka form Ubah untuk barang baru yang sudah punya foto unggahan [photo].
Future<(AppHarness, InventoryItem)> _openEditUploaded(WidgetTester tester, ProductPhotoPicker picker) async {
  final app = await pumpApp(tester, AppRoutes.inventory, size: _tall, photoPicker: picker);
  final item = await app.repository.create(_input(photo: PhotoChange.replace(_pngA)));
  app.router.push(AppRoutes.itemEdit(item.id));
  await tester.pumpAndSettle();
  expect(find.byType(ItemFormPage), findsOneWidget);
  return (app, item);
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byIcon(Symbols.arrow_back));
  await tester.pumpAndSettle();
}

void main() {
  group('tampilan awal', () {
    testWidgets('form tambah: placeholder kotak unggah, tanpa pratinjau', (tester) async {
      await pumpApp(tester, AppRoutes.inventoryNew, size: _tall);
      expect(find.byKey(_uploadBox), findsOneWidget);
      expect(find.byKey(_preview), findsNothing);
      expect(find.text('Unggah Foto Produk'), findsOneWidget);
      expect(find.text('PNG atau JPG, maks. 5 MB'), findsOneWidget);
    });

    testWidgets('form ubah menampilkan foto unggahan yang tersimpan', (tester) async {
      await _openEditUploaded(tester, FakeProductPhotoPicker());
      expect(_previewBytes, findsOneWidget);
      expect(_shownBytes(tester), _pngA);
      expect(find.text('Ganti Foto'), findsOneWidget);
      expect(find.text('Hapus Foto'), findsOneWidget);
    });

    testWidgets('form ubah tetap menampilkan foto demo berbasis aset', (tester) async {
      await pumpApp(tester, AppRoutes.itemEdit('demo-002'), size: _tall);
      expect(_previewAsset, findsOneWidget);
      expect(find.byKey(_uploadBox), findsNothing);
    });
  });

  group('pilih, ganti, hapus', () {
    testWidgets('memilih foto dari galeri menampilkan pratinjau', (tester) async {
      final picker = FakeProductPhotoPicker([_pngA]);
      await pumpApp(tester, AppRoutes.inventoryNew, size: _tall, photoPicker: picker);

      await _pick(tester);
      expect(picker.requests, [PhotoSource.gallery]);
      expect(_shownBytes(tester), _pngA);
      expect(find.byKey(_uploadBox), findsNothing);
      expect(_errorText(tester), isNull);
    });

    testWidgets('Ganti Foto (kamera) memperbarui pratinjau', (tester) async {
      final picker = FakeProductPhotoPicker([_pngA, _pngB]);
      await pumpApp(tester, AppRoutes.inventoryNew, size: _tall, photoPicker: picker);

      await _pick(tester);
      await _pick(tester, source: PhotoSource.camera);
      expect(picker.requests, [PhotoSource.gallery, PhotoSource.camera]);
      expect(_shownBytes(tester), _pngB);
    });

    testWidgets('Hapus Foto mengembalikan placeholder', (tester) async {
      await pumpApp(tester, AppRoutes.inventoryNew, size: _tall, photoPicker: FakeProductPhotoPicker([_pngA]));
      await _pick(tester);

      await tapVisible(tester, find.text('Hapus Foto'));
      expect(find.byKey(_preview), findsNothing);
      expect(find.byKey(_uploadBox), findsOneWidget);
    });

    testWidgets('JPEG asli (dapat didekode) diterima dan pratinjaunya tampil, bukan placeholder', (tester) async {
      await pumpApp(tester, AppRoutes.inventoryNew, size: _tall, photoPicker: FakeProductPhotoPicker([_jpeg]));
      await _pick(tester);
      expect(find.byKey(_preview), findsOneWidget);
      expect(_shownBytes(tester), _jpeg);
      expect(_errorText(tester), isNull);

      // Beri waktu Image.memory mendekode untuk ditampilkan: tidak jatuh ke placeholder.
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
      expect(
        find.descendant(of: find.byKey(_preview), matching: find.byKey(const Key('item-photo-placeholder'))),
        findsNothing,
      );
    });

    testWidgets('batal di sheet sumber tidak memanggil pemilih dan tidak mengubah apa pun', (tester) async {
      final picker = FakeProductPhotoPicker();
      await pumpApp(tester, AppRoutes.inventoryNew, size: _tall, photoPicker: picker);

      await tapVisible(tester, find.byKey(_uploadBox));
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(picker.requests, isEmpty);
      expect(find.byKey(_uploadBox), findsOneWidget);
    });
  });

  group('validasi & kegagalan', () {
    testWidgets('lebih dari 5 MB ditolak dengan pesan, foto tidak berubah', (tester) async {
      await pumpApp(tester, AppRoutes.inventoryNew, size: _tall, photoPicker: FakeProductPhotoPicker([_tooBig]));
      await _pick(tester);
      expect(_errorText(tester), ProductPhotoValidator.tooLarge);
      expect(find.byKey(_preview), findsNothing);
    });

    testWidgets('bytes bukan gambar ditolak dengan pesan format', (tester) async {
      await pumpApp(tester, AppRoutes.inventoryNew, size: _tall, photoPicker: FakeProductPhotoPicker([_notImage]));
      await _pick(tester);
      expect(_errorText(tester), ProductPhotoValidator.unsupportedFormat);
      expect(find.byKey(_preview), findsNothing);
    });

    testWidgets('pembatalan pemilih (null) tidak mengubah foto', (tester) async {
      final picker = FakeProductPhotoPicker([_pngA, null]);
      await pumpApp(tester, AppRoutes.inventoryNew, size: _tall, photoPicker: picker);
      await _pick(tester);
      await _pick(tester);
      expect(picker.requests.length, 2);
      expect(_shownBytes(tester), _pngA);
      expect(_errorText(tester), isNull);
    });

    testWidgets('validasi gagal tidak menghapus foto yang sudah dipilih; pesan hilang setelah berhasil', (
      tester,
    ) async {
      await pumpApp(
        tester,
        AppRoutes.inventoryNew,
        size: _tall,
        photoPicker: FakeProductPhotoPicker([_pngA, _notImage, _pngB]),
      );
      await _pick(tester);
      await _pick(tester);
      expect(_shownBytes(tester), _pngA, reason: 'foto sebelumnya tetap');
      expect(_errorText(tester), ProductPhotoValidator.unsupportedFormat);

      await _pick(tester);
      expect(_shownBytes(tester), _pngB);
      expect(_errorText(tester), isNull);
    });

    testWidgets('pemilih belum tersedia (bawaan) → pesan jujur, tanpa foto palsu', (tester) async {
      await pumpApp(tester, AppRoutes.inventoryNew, size: _tall);
      await _pick(tester);
      expect(_errorText(tester), 'Galeri belum tersedia di versi ini.');
      await _pick(tester, source: PhotoSource.camera);
      expect(_errorText(tester), 'Kamera belum tersedia di versi ini.');
      expect(find.byKey(_preview), findsNothing);
    });

    testWidgets('galat foto tidak menghapus isian field lain', (tester) async {
      await pumpApp(tester, AppRoutes.inventoryNew, size: _tall, photoPicker: FakeProductPhotoPicker([_notImage]));
      await tester.enterText(fieldByLabel('Nama Barang *'), 'Timbangan Paket 40kg');
      await _pick(tester);
      expect(_errorText(tester), isNotNull);
      expect(find.text('Timbangan Paket 40kg'), findsOneWidget);
    });
  });

  group('foto yang tidak dapat didekode (F3.1 P2-1)', () {
    testWidgets('PNG/JPEG berstruktur benar tetapi rusak ditolak: pesan jelas, foto lama tetap', (tester) async {
      final picker = FakeProductPhotoPicker([corruptPng, corruptJpegBody, corruptJpegFrame]);
      final (_, _) = await _openEditUploaded(tester, picker);
      expect(_shownBytes(tester), _pngA);

      for (var i = 0; i < 3; i++) {
        await _pick(tester);
        expect(_errorText(tester), 'Foto rusak atau tidak dapat dibaca.', reason: 'percobaan ${i + 1}');
        expect(_shownBytes(tester), _pngA, reason: 'foto tersimpan tidak diganti/dihapus');
      }
      expect(picker.requests.length, 3);
    });

    testWidgets('gagal decode tidak menghapus foto yang baru dipilih dan tidak membuat form berubah', (tester) async {
      // Barang tanpa foto: pilih foto rusak dulu → form tetap tidak berubah.
      final picker = FakeProductPhotoPicker([corruptPng]);
      final app = await pumpApp(tester, AppRoutes.inventory, size: _tall, photoPicker: picker);
      app.router.push(AppRoutes.itemEdit('demo-006')); // barang demo tanpa foto
      await tester.pumpAndSettle();
      final nameBefore = (await app.repository.fetchItem('demo-006'))!.name;

      await _pick(tester);
      expect(_errorText(tester), 'Foto rusak atau tidak dapat dibaca.');
      expect(find.byKey(_uploadBox), findsOneWidget);
      expect(find.text(nameBefore), findsOneWidget, reason: 'field lain tidak berubah');
      await _expectNotDirty(tester);
    });

    testWidgets('foto valid yang sudah dipilih tetap ada setelah percobaan foto rusak', (tester) async {
      await pumpApp(
        tester,
        AppRoutes.inventoryNew,
        size: _tall,
        photoPicker: FakeProductPhotoPicker([_pngB, corruptJpegBody]),
      );
      await _pick(tester);
      await _pick(tester);
      expect(_shownBytes(tester), _pngB);
      expect(_errorText(tester), 'Foto rusak atau tidak dapat dibaca.');
    });
  });

  testWidgets('picker melempar exception umum → pesan, foto & field tetap, tidak berubah, tanpa crash (P2-3)', (
    tester,
  ) async {
    final picker = FakeProductPhotoPicker([Exception('layanan kamera bermasalah')]);
    final (_, item) = await _openEditUploaded(tester, picker);

    await _pick(tester, source: PhotoSource.camera);
    expect(picker.requests, [PhotoSource.camera]);
    expect(_errorText(tester), 'Foto gagal diambil. Coba lagi.');
    expect(_shownBytes(tester), _pngA, reason: 'foto awal tetap tampil');
    expect(find.text(item.name), findsOneWidget, reason: 'field yang sudah terisi tidak berubah');
    expect(find.text(item.sku), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _expectNotDirty(tester);
  });

  group('Simpan diblokir selama foto diproses (F3.2 P2-A)', () {
    Finder saveFinder() => find.widgetWithText(AppButton, 'Simpan Perubahan');
    AppButton saveButton(WidgetTester tester) => tester.widget<AppButton>(saveFinder());

    /// Pilih Kamera lewat "Ganti Foto"; picker penahan belum mengembalikan hasil.
    Future<void> startHeldPick(WidgetTester tester, _HoldingPhotoPicker picker) async {
      await tapVisible(tester, find.text('Ganti Foto'));
      await tester.tap(find.byKey(const Key('photo-source-camera')));
      await tester.pumpAndSettle();
      expect(picker.pending, isTrue, reason: 'picker masih tertahan');
    }

    testWidgets('selama foto diproses Simpan nonaktif dan tidak menyimpan; setelah selesai foto baru tersimpan', (
      tester,
    ) async {
      final picker = _HoldingPhotoPicker();
      final (app, item) = await _openEditUploaded(tester, picker);
      await tester.enterText(fieldByLabel('Nama Barang *'), 'Nama Saat Foto Diproses');
      expect(saveButton(tester).onPressed, isNotNull);

      await startHeldPick(tester, picker);
      expect(picker.requests, [PhotoSource.camera]);
      expect(saveButton(tester).onPressed, isNull, reason: 'Simpan nonaktif selama foto diproses');
      expect(saveButton(tester).loading, isFalse, reason: 'bukan sedang menyimpan');

      // Mencoba menyimpan selama picker tertahan: tidak ada penyimpanan, form tetap terbuka.
      await tester.ensureVisible(saveFinder());
      await tester.tap(saveFinder(), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(ItemFormPage), findsOneWidget);
      final duringPick = (await app.repository.fetchItem(item.id))!;
      expect(duringPick.name, item.name, reason: 'repository belum menerima update');
      expect(duringPick.photoBytes, _pngA);

      // Picker selesai dengan foto valid → decode → Simpan aktif kembali.
      picker.complete(_pngB);
      await _waitUntil(tester, () => saveButton(tester).onPressed != null);
      expect(_shownBytes(tester), _pngB);
      expect(_errorText(tester), isNull);

      await tapVisible(tester, saveFinder());
      final saved = (await app.repository.fetchItem(item.id))!;
      expect(saved.photoBytes, _pngB, reason: 'foto baru benar-benar tersimpan');
      expect(saved.name, 'Nama Saat Foto Diproses');
      await drainSnackBar(tester);
    });

    testWidgets('picker dibatalkan atau gagal: Simpan aktif kembali dan menyimpan tanpa mengubah foto', (tester) async {
      final picker = _HoldingPhotoPicker();
      final (app, item) = await _openEditUploaded(tester, picker);

      // 1) Dibatalkan.
      await startHeldPick(tester, picker);
      expect(saveButton(tester).onPressed, isNull);
      picker.complete(null);
      await _waitUntil(tester, () => saveButton(tester).onPressed != null);
      expect(_errorText(tester), isNull);

      // 2) Gagal dengan exception umum.
      await startHeldPick(tester, picker);
      expect(saveButton(tester).onPressed, isNull);
      picker.fail(Exception('kamera bermasalah'));
      await _waitUntil(tester, () => saveButton(tester).onPressed != null);
      expect(_errorText(tester), 'Foto gagal diambil. Coba lagi.');
      expect(_shownBytes(tester), _pngA);

      // Form tidak terkunci: tetap bisa disimpan, foto lama dipertahankan (Keep).
      await tapVisible(tester, saveFinder());
      expect(find.byType(ItemFormPage), findsNothing);
      expect((await app.repository.fetchItem(item.id))!.photoBytes, _pngA);
      await drainSnackBar(tester);
    });
  });

  group('dirty state', () {
    testWidgets('memilih foto membuat form berubah → kembali meminta konfirmasi', (tester) async {
      await pumpApp(tester, AppRoutes.inventory, size: _tall, photoPicker: FakeProductPhotoPicker([_pngA]));
      await tester.tap(find.text('Tambah'));
      await tester.pumpAndSettle();
      await _pick(tester);

      await _back(tester);
      expect(find.text('Buang Perubahan?'), findsOneWidget);
    });

    testWidgets('menghapus foto membuat form berubah', (tester) async {
      final (_, _) = await _openEditUploaded(tester, FakeProductPhotoPicker());
      await tapVisible(tester, find.text('Hapus Foto'));
      await _back(tester);
      expect(find.text('Buang Perubahan?'), findsOneWidget);
    });

    testWidgets('pemilih dibatalkan atau validasi gagal tidak membuat form berubah', (tester) async {
      await pumpApp(tester, AppRoutes.inventory, size: _tall, photoPicker: FakeProductPhotoPicker([null, _notImage]));
      await tester.tap(find.text('Tambah'));
      await tester.pumpAndSettle();
      await _pick(tester); // dibatalkan
      await _pick(tester); // tidak valid

      await _back(tester);
      expect(find.text('Buang Perubahan?'), findsNothing);
      expect(find.byType(ItemFormPage), findsNothing, reason: 'langsung kembali tanpa konfirmasi');
    });
  });

  group('simpan', () {
    testWidgets('Keep: ubah data lain tanpa menyentuh foto → foto unggahan tetap', (tester) async {
      final (app, item) = await _openEditUploaded(tester, FakeProductPhotoPicker());
      await tester.enterText(fieldByLabel('Nama Barang *'), 'Barang Berfoto Baru');
      await tapVisible(tester, find.text('Simpan Perubahan'));

      final saved = (await app.repository.fetchItem(item.id))!;
      expect(saved.name, 'Barang Berfoto Baru');
      expect(saved.photoBytes, _pngA);
      await drainSnackBar(tester);
    });

    testWidgets('Keep: barang demo disimpan tanpa mengubah foto → imagePath tetap', (tester) async {
      final app = await pumpApp(tester, AppRoutes.itemEdit('demo-002'), size: _tall);
      final before = (await app.repository.fetchItem('demo-002'))!.imagePath;
      await tapVisible(tester, find.text('Simpan Perubahan'));

      final saved = (await app.repository.fetchItem('demo-002'))!;
      expect(saved.imagePath, before);
      expect(saved.imagePath, isNotNull);
      expect(saved.photoBytes, isNull);
      await drainSnackBar(tester);
    });

    testWidgets('Replace: simpan menyimpan bytes baru (tambah & ubah)', (tester) async {
      final picker = FakeProductPhotoPicker([_pngB]);
      final (app, item) = await _openEditUploaded(tester, picker);
      await _pick(tester, source: PhotoSource.camera);
      await tapVisible(tester, find.text('Simpan Perubahan'));
      expect((await app.repository.fetchItem(item.id))!.photoBytes, _pngB);
      await drainSnackBar(tester);

      // Tambah barang baru dengan foto.
      picker.enqueue(_pngA);
      app.router.push(AppRoutes.inventoryNew);
      await tester.pumpAndSettle();
      await tester.enterText(fieldByLabel('Nama Barang *'), 'Timbangan Paket 40kg');
      await tester.enterText(fieldByLabel('Kode SKU *'), 'SKU-TMB-040');
      await tester.enterText(fieldByLabel('Harga Beli (Rp) *'), '320000');
      await tester.enterText(fieldByLabel('Harga Jual (Rp) *'), '450000');
      await _pick(tester);
      await tapVisible(tester, find.text('Simpan Barang'));
      final created = (await app.repository.fetchItems()).firstWhere((i) => i.sku == 'SKU-TMB-040');
      expect(created.photoBytes, _pngA);
      expect(created.imagePath, isNull);
      await drainSnackBar(tester);
    });

    testWidgets('Remove: simpan menghapus foto unggahan maupun foto demo', (tester) async {
      final (app, item) = await _openEditUploaded(tester, FakeProductPhotoPicker());
      await tapVisible(tester, find.text('Hapus Foto'));
      await tapVisible(tester, find.text('Simpan Perubahan'));
      final saved = (await app.repository.fetchItem(item.id))!;
      expect(saved.photoBytes, isNull);
      expect(saved.imagePath, isNull);
      await drainSnackBar(tester);

      app.router.push(AppRoutes.itemEdit('demo-001'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Hapus Foto'));
      await tapVisible(tester, find.text('Simpan Perubahan'));
      final demo = (await app.repository.fetchItem('demo-001'))!;
      expect(demo.imagePath, isNull);
      expect(demo.photoBytes, isNull);
      await drainSnackBar(tester);
    });
  });

  testWidgets('barang yang sudah tampil diganti fotonya → Detail dan kartu Inventaris ikut berubah', (tester) async {
    final picker = FakeProductPhotoPicker([_pngB]);
    final app = await pumpApp(tester, AppRoutes.inventory, size: _tall, photoPicker: picker);
    final item = await app.repository.create(_input(photo: PhotoChange.replace(_pngA)));
    await tester.pumpAndSettle();

    final card = find.byWidgetPredicate((w) => w is InventoryItemCard && w.item.id == item.id);
    Finder cardBytes() => find.descendant(of: card, matching: find.byKey(const Key('item-photo-bytes')));
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    expect(_shownBytes(tester, cardBytes()), _pngA);

    // Kartu → Detail (foto lama) → Ubah Data → ganti foto → simpan → kembali ke Detail.
    await tapVisible(tester, card);
    Finder detailBytes() =>
        find.descendant(of: find.byType(ItemDetailPage), matching: find.byKey(const Key('item-photo-bytes')));
    expect(_shownBytes(tester, detailBytes()), _pngA);
    await tapVisible(tester, find.text('Ubah Data'));
    await _pick(tester);
    await tapVisible(tester, find.text('Simpan Perubahan'));

    expect(find.byType(ItemDetailPage), findsOneWidget);
    expect(_shownBytes(tester, detailBytes()), _pngB);

    await _back(tester);
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    expect(_shownBytes(tester, cardBytes()), _pngB);
    await drainSnackBar(tester);
  });
}
