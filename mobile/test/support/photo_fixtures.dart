import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// Fixture foto untuk pengujian — tanpa berkas eksternal maupun dependency.
///
/// - [pngA], [pngB]: PNG 1×1 asli yang dapat didekode (isi berbeda).
/// - [jpeg]: JPEG 2×2 asli (691 byte), dibuat dengan encoder JPEG bawaan .NET
///   `System.Drawing` di Windows lalu disematkan sebagai base64.
/// - Varian rusak: lolos pemeriksaan struktur `ProductPhotoValidator`, tetapi
///   tidak dapat dibuka oleh Flutter.
final Uint8List pngA = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

final Uint8List pngB = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

final Uint8List jpeg = base64Decode(
  '/9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAMCAgMCAgMDAwMEAwMEBQgFBQQEBQoHBwYIDAoMDAsKCwsNDhIQDQ4RDgsLEBYQERMUFRUVDA8X'
  'GBYUGBIUFRT/2wBDAQMEBAUEBQkFBQkUDQsNFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBT/wAAR'
  'CAACAAIDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEG'
  'E1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWG'
  'h4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEB'
  'AQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYk'
  'NOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0'
  'tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwDwL49/Hv4m+Evjp8RdD0P4i+LNF0TTPEeo'
  '2Vjpun65dQW1pbx3UiRwxRo4VERVVVVQAAAAABRRRXqVv4kvVnLHZH//2Q==',
);

/// PNG dengan tanda tangan & IHDR benar, tetapi data piksel (chunk IDAT) rusak.
final Uint8List corruptPng = () {
  final b = Uint8List.fromList(pngA);
  // Tanda tangan (8) + chunk IHDR (25) = 33; data IDAT dimulai setelah panjang (4) + "IDAT" (4).
  expect(String.fromCharCodes(b.sublist(37, 41)), 'IDAT', reason: 'tata letak fixture PNG');
  for (var i = 41; i < 41 + 13; i++) {
    b[i] ^= 0x5A;
  }
  return b;
}();

/// JPEG dengan penanda awal (FF D8 FF) dan akhir (FF D9) benar, tetapi seluruh
/// segmen di antaranya (tabel, header frame, data scan) diganti nol.
final Uint8List corruptJpegBody = () {
  final b = Uint8List.fromList(jpeg);
  b.fillRange(3, b.length - 2, 0);
  return b;
}();

/// JPEG asli yang tinggi gambarnya di header frame (SOF0) dibuat 0.
final Uint8List corruptJpegFrame = () {
  final b = Uint8List.fromList(jpeg);
  var sof = -1;
  for (var i = 0; i < b.length - 1; i++) {
    if (b[i] == 0xFF && b[i + 1] == 0xC0) {
      sof = i;
      break;
    }
  }
  expect(sof, greaterThan(0), reason: 'fixture JPEG memiliki SOF0');
  // FF C0 | panjang (2) | presisi (1) | tinggi (2) | lebar (2) …
  b[sof + 5] = 0;
  b[sof + 6] = 0;
  return b;
}();
