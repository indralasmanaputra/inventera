import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/inventory/data/image_picker_product_photo_picker.dart';
import 'package:mobile/features/inventory/data/product_photo_picker.dart';
import 'package:mobile/features/inventory/domain/inventory_item.dart';

import '../../support/app_harness.dart';
import '../../support/photo_fixtures.dart';

/// Satu panggilan `pickImage` yang tercatat.
typedef _PickCall = ({
  ImageSource source,
  double? maxWidth,
  double? maxHeight,
  int? imageQuality,
  bool requestFullMetadata,
});

/// `ImagePicker` palsu: tidak menyentuh platform channel; mencatat argumen dan
/// mengembalikan [result] (atau melempar [error]).
class _FakeImagePicker extends ImagePicker {
  _FakeImagePicker({this.result, this.error});

  XFile? result;
  Object? error;
  final List<_PickCall> calls = [];

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    calls.add((
      source: source,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
      requestFullMetadata: requestFullMetadata,
    ));
    if (error != null) throw error!;
    return result;
  }
}

void main() {
  group('pemetaan sumber & parameter', () {
    test('Galeri → ImageSource.gallery', () async {
      final fake = _FakeImagePicker(result: XFile.fromData(pngA));
      await ImagePickerProductPhotoPicker(picker: fake).pick(PhotoSource.gallery);
      expect(fake.calls.single.source, ImageSource.gallery);
    });

    test('Kamera → ImageSource.camera', () async {
      final fake = _FakeImagePicker(result: XFile.fromData(pngA));
      await ImagePickerProductPhotoPicker(picker: fake).pick(PhotoSource.camera);
      expect(fake.calls.single.source, ImageSource.camera);
    });

    test('foto diperkecil saat dipilih: maks. 1024×1024, kualitas 85, tanpa metadata lengkap', () async {
      final fake = _FakeImagePicker(result: XFile.fromData(pngA));
      await ImagePickerProductPhotoPicker(picker: fake).pick(PhotoSource.gallery);
      final call = fake.calls.single;
      expect([call.maxWidth, call.maxHeight, call.imageQuality], [1024, 1024, 85]);
      expect(call.requestFullMetadata, isFalse);
      expect(ImagePickerProductPhotoPicker.maxDimension, 1024);
      expect(ImagePickerProductPhotoPicker.imageQuality, 85);
    });
  });

  group('hasil', () {
    test('bytes dari XFile dikembalikan apa adanya', () async {
      for (final bytes in [pngA, jpeg]) {
        final fake = _FakeImagePicker(result: XFile.fromData(bytes, name: 'foto'));
        expect(await ImagePickerProductPhotoPicker(picker: fake).pick(PhotoSource.gallery), bytes);
      }
    });

    test('pembatalan (XFile null) → null', () async {
      final fake = _FakeImagePicker();
      expect(await ImagePickerProductPhotoPicker(picker: fake).pick(PhotoSource.camera), isNull);
      expect(fake.calls, hasLength(1));
    });

    test('galat plugin diteruskan, tidak disamarkan menjadi pembatalan', () async {
      for (final code in ['camera_access_denied', 'no_available_camera']) {
        final fake = _FakeImagePicker(error: PlatformException(code: code));
        await expectLater(
          ImagePickerProductPhotoPicker(picker: fake).pick(PhotoSource.camera),
          throwsA(isA<PlatformException>().having((e) => e.code, 'code', code)),
        );
      }
    });

    test('tanpa picker yang disuntikkan, adapter tetap dapat dibuat (ImagePicker bawaan)', () {
      expect(ImagePickerProductPhotoPicker(), isA<ProductPhotoPicker>());
    });
  });

  group('injeksi ke aplikasi', () {
    testWidgets('form memakai adapter yang disuntikkan: Galeri → foto tampil → tersimpan', (tester) async {
      final fake = _FakeImagePicker(result: XFile.fromData(pngB));
      final app = await pumpApp(
        tester,
        AppRoutes.inventory,
        size: const Size(412, 2200),
        photoPicker: ImagePickerProductPhotoPicker(picker: fake),
      );
      final item = await app.repository.create(
        InventoryItemInput(
          name: 'Barang Berfoto',
          sku: 'SKU-FOTO-400',
          category: 'Perlengkapan',
          unit: 'pcs',
          stock: 5,
          minStock: 1,
          purchasePrice: 1000,
          unitPrice: 1500,
          photo: PhotoChange.replace(pngA),
        ),
      );
      app.router.push(AppRoutes.itemEdit(item.id));
      await tester.pumpAndSettle();

      Uint8List? previewBytes() {
        final preview = find.descendant(
          of: find.byKey(const Key('form-photo-preview')),
          matching: find.byKey(const Key('item-photo-bytes')),
        );
        if (preview.evaluate().isEmpty) return null;
        final image = tester.widget<Image>(preview).image;
        return ((image is ResizeImage ? image.imageProvider : image) as MemoryImage).bytes;
      }

      await tapVisible(tester, find.text('Ganti Foto'));
      await tester.tap(find.byKey(const Key('photo-source-gallery')));
      await tester.pump();
      // Decode foto di mesin Flutter (di luar jam palsu): tunggu sampai pratinjau
      // menampilkan foto baru, berbasis kondisi dengan batas maksimum.
      // listEquals: bandingkan isi (form menyimpan salinan, bukan objek yang sama).
      for (var i = 0; i < 200 && !listEquals(previewBytes(), pngB); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(previewBytes(), pngB);
      expect(fake.calls.single.source, ImageSource.gallery);

      await tapVisible(tester, find.text('Simpan Perubahan'));
      expect((await app.repository.fetchItem(item.id))!.photoBytes, pngB);
      await drainSnackBar(tester);
    });
  });
}
