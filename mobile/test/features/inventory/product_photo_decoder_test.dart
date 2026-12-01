import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/inventory/data/product_photo_decoder.dart';
import 'package:mobile/features/inventory/domain/product_photo_validator.dart';

import '../../support/photo_fixtures.dart';

/// Decode berjalan di mesin Flutter (bukan jam palsu), jadi dijalankan dengan
/// `runAsync` di dalam binding pengujian.
Future<bool> _canDecode(WidgetTester tester, Uint8List bytes) async =>
    (await tester.runAsync(() => ProductPhotoDecoder.canDecode(bytes)))!;

/// Ukuran gambar hasil decode langsung (bukti bahwa fixture memang dapat dibuka).
Future<(int, int)> _decodedSize(WidgetTester tester, Uint8List bytes) async {
  return (await tester.runAsync(() async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final size = (frame.image.width, frame.image.height);
    frame.image.dispose();
    codec.dispose();
    return size;
  }))!;
}

void main() {
  group('fixture valid benar-benar dapat didekode', () {
    testWidgets('PNG 1×1 dan JPEG 2×2 asli', (tester) async {
      expect(await _decodedSize(tester, pngA), (1, 1));
      expect(await _decodedSize(tester, pngB), (1, 1));
      expect(await _decodedSize(tester, jpeg), (2, 2));
      expect(ProductPhotoValidator.detectFormat(jpeg), ProductPhotoFormat.jpeg);
    });
  });

  group('ProductPhotoDecoder.canDecode', () {
    testWidgets('PNG dan JPEG asli diterima', (tester) async {
      expect(await _canDecode(tester, pngA), isTrue);
      expect(await _canDecode(tester, jpeg), isTrue);
    });

    testWidgets('foto produk sungguhan dari aset aplikasi diterima', (tester) async {
      // Berkas aset asli (bukan fixture buatan); dibaca langsung dari disk saat pengujian.
      final photo = File('assets/images/product_kertas_thermal.png').readAsBytesSync();
      expect(ProductPhotoValidator.validate(photo), isNull);
      expect(await _canDecode(tester, photo), isTrue);
    });

    testWidgets('PNG dengan struktur benar tetapi data piksel rusak ditolak', (tester) async {
      expect(ProductPhotoValidator.validate(corruptPng), isNull, reason: 'lolos pemeriksaan struktur');
      expect(await _canDecode(tester, corruptPng), isFalse);
    });

    testWidgets('JPEG dengan penanda awal/akhir benar tetapi isi rusak ditolak', (tester) async {
      for (final (name, bytes) in [('isi nol', corruptJpegBody), ('tinggi 0', corruptJpegFrame)]) {
        expect(ProductPhotoValidator.validate(bytes), isNull, reason: '$name lolos pemeriksaan struktur');
        expect(await _canDecode(tester, bytes), isFalse, reason: name);
      }
    });

    testWidgets('bytes kosong ditolak tanpa mencoba decode', (tester) async {
      expect(await _canDecode(tester, Uint8List(0)), isFalse);
    });

    testWidgets('tidak ada ui.Image yang tertinggal, baik berhasil maupun gagal', (tester) async {
      var created = 0;
      var disposed = 0;
      final previousCreate = ui.Image.onCreate;
      final previousDispose = ui.Image.onDispose;
      ui.Image.onCreate = (_) => created++;
      ui.Image.onDispose = (_) => disposed++;
      addTearDown(() {
        ui.Image.onCreate = previousCreate;
        ui.Image.onDispose = previousDispose;
      });

      for (final bytes in [pngA, jpeg, corruptPng, corruptJpegBody, corruptJpegFrame, pngB]) {
        await _canDecode(tester, bytes);
      }
      expect(created, greaterThanOrEqualTo(3), reason: 'gambar valid memang didekode');
      expect(disposed, created, reason: 'setiap ui.Image hasil uji decode dibuang');
    });
  });
}
