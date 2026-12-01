import 'dart:typed_data';

/// Format foto produk yang didukung.
enum ProductPhotoFormat { png, jpeg }

/// Validasi foto produk sebelum diterapkan ke form: PNG/JPG/JPEG, maks. 5 MB.
///
/// Format ditentukan dari ISI bytes (struktur berkas), bukan nama file atau
/// ekstensi, sehingga bytes acak yang bukan gambar ditolak:
/// - PNG: tanda tangan 8 byte, lalu chunk `IHDR` dengan lebar & tinggi > 0.
/// - JPEG/JPG: diawali penanda SOI `FF D8 FF` dan diakhiri penanda EOI `FF D9`.
abstract final class ProductPhotoValidator {
  /// 5 MB.
  static const int maxBytes = 5 * 1024 * 1024;

  static const String unsupportedFormat = 'Format foto tidak didukung. Gunakan foto PNG atau JPG.';
  static const String tooLarge = 'Ukuran foto melebihi 5 MB. Pilih foto yang lebih kecil.';

  static const List<int> _pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

  /// Format foto, atau `null` bila bukan PNG/JPEG yang valid strukturnya.
  static ProductPhotoFormat? detectFormat(Uint8List bytes) {
    if (_isPng(bytes)) return ProductPhotoFormat.png;
    if (_isJpeg(bytes)) return ProductPhotoFormat.jpeg;
    return null;
  }

  /// Pesan galat, atau `null` bila foto valid.
  static String? validate(Uint8List bytes) {
    if (detectFormat(bytes) == null) return unsupportedFormat;
    if (bytes.length > maxBytes) return tooLarge;
    return null;
  }

  static bool _isPng(Uint8List b) {
    // Tanda tangan (8) + panjang chunk (4) + tipe "IHDR" (4) + lebar (4) + tinggi (4).
    if (b.length < 24) return false;
    for (var i = 0; i < _pngSignature.length; i++) {
      if (b[i] != _pngSignature[i]) return false;
    }
    final isIhdr = b[12] == 0x49 && b[13] == 0x48 && b[14] == 0x44 && b[15] == 0x52;
    if (!isIhdr) return false;
    int readUint32(int offset) => (b[offset] << 24) | (b[offset + 1] << 16) | (b[offset + 2] << 8) | b[offset + 3];
    return readUint32(16) > 0 && readUint32(20) > 0;
  }

  static bool _isJpeg(Uint8List b) {
    if (b.length < 4) return false;
    final soi = b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF;
    final eoi = b[b.length - 2] == 0xFF && b[b.length - 1] == 0xD9;
    return soi && eoi;
  }
}
