import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/inventory/domain/product_photo_validator.dart';

import '../../support/photo_fixtures.dart';

/// PNG 1×1 yang valid.
final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

/// HANYA penanda struktur JPEG (SOI + segmen APP0 + EOI) — BUKAN gambar yang
/// dapat dibuka. Dipakai untuk menguji pemeriksaan struktur saja; kemampuan
/// decode diuji di `product_photo_decoder_test.dart` dengan JPEG asli.
final Uint8List _jpeg = Uint8List.fromList([
  0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01, //
  0x01, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0xFF, 0xD9,
]);

/// [length] byte berawalan header [head] (sisanya nol).
Uint8List _sized(Uint8List head, int length, {Uint8List? tail}) {
  final b = Uint8List(length)..setRange(0, head.length, head);
  if (tail != null) b.setRange(length - tail.length, length, tail);
  return b;
}

void main() {
  group('format dari isi bytes', () {
    test('PNG valid diterima', () {
      expect(ProductPhotoValidator.detectFormat(_png), ProductPhotoFormat.png);
      expect(ProductPhotoValidator.validate(_png), isNull);
    });

    test('struktur JPG/JPEG (penanda SOI/EOI) dikenali — pemeriksaan struktur saja, bukan bukti dapat dibuka', () {
      expect(ProductPhotoValidator.detectFormat(_jpeg), ProductPhotoFormat.jpeg);
      expect(ProductPhotoValidator.validate(_jpeg), isNull);
    });

    test('JPEG asli lolos pemeriksaan struktur', () {
      expect(ProductPhotoValidator.detectFormat(jpeg), ProductPhotoFormat.jpeg);
      expect(ProductPhotoValidator.validate(jpeg), isNull);
    });

    test('bytes acak, teks, kosong, dan format lain ditolak', () {
      final rejected = <String, Uint8List>{
        'kosong': Uint8List(0),
        'teks': Uint8List.fromList(utf8.encode('ini bukan gambar sama sekali, hanya teks biasa')),
        'acak': Uint8List.fromList(List.generate(64, (i) => (i * 37 + 11) % 256)),
        'GIF': Uint8List.fromList([...utf8.encode('GIF89a'), ...List.filled(30, 0)]),
        'PDF': Uint8List.fromList([...utf8.encode('%PDF-1.7'), ...List.filled(30, 0)]),
        'WebP': Uint8List.fromList([
          ...utf8.encode('RIFF'),
          0,
          0,
          0,
          0,
          ...utf8.encode('WEBPVP8 '),
          ...List.filled(20, 0),
        ]),
      };
      for (final MapEntry(key: name, value: bytes) in rejected.entries) {
        expect(ProductPhotoValidator.detectFormat(bytes), isNull, reason: name);
        expect(ProductPhotoValidator.validate(bytes), ProductPhotoValidator.unsupportedFormat, reason: name);
      }
    });

    test('PNG rusak: hanya tanda tangan, tanpa IHDR, atau ukuran 0 ditolak', () {
      final signatureOnly = Uint8List.fromList(_png.sublist(0, 8));
      final noIhdr = Uint8List.fromList(_png)..[12] = 0x58; // "XHDR"
      final zeroWidth = Uint8List.fromList(_png)..setRange(16, 20, [0, 0, 0, 0]);
      for (final bytes in [signatureOnly, noIhdr, zeroWidth]) {
        expect(ProductPhotoValidator.validate(bytes), ProductPhotoValidator.unsupportedFormat);
      }
    });

    test('JPEG tanpa penanda akhir (terpotong) ditolak', () {
      final truncated = Uint8List.fromList(_jpeg.sublist(0, _jpeg.length - 2));
      expect(ProductPhotoValidator.validate(truncated), ProductPhotoValidator.unsupportedFormat);
    });
  });

  group('ukuran maks. 5 MB', () {
    test('tepat 5 MB diterima; lebih 1 byte ditolak', () {
      const max = ProductPhotoValidator.maxBytes;
      expect(max, 5 * 1024 * 1024);
      expect(ProductPhotoValidator.validate(_sized(_png.sublist(0, 24), max)), isNull);
      expect(ProductPhotoValidator.validate(_sized(_png.sublist(0, 24), max + 1)), ProductPhotoValidator.tooLarge);
    });

    test('JPEG lebih dari 5 MB ditolak', () {
      final big = _sized(
        _jpeg.sublist(0, 4),
        ProductPhotoValidator.maxBytes + 10,
        tail: Uint8List.fromList([0xFF, 0xD9]),
      );
      expect(ProductPhotoValidator.detectFormat(big), ProductPhotoFormat.jpeg);
      expect(ProductPhotoValidator.validate(big), ProductPhotoValidator.tooLarge);
    });

    test('bytes bukan gambar yang besar tetap dilaporkan sebagai format tidak didukung', () {
      expect(
        ProductPhotoValidator.validate(Uint8List(ProductPhotoValidator.maxBytes + 1)),
        ProductPhotoValidator.unsupportedFormat,
      );
    });
  });
}
