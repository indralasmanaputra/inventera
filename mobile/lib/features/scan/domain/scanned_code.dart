/// Kode hasil pindai dan validasi input kode manual.
library;

/// Asal kode.
enum ScanSource {
  /// Dibaca kamera.
  camera,

  /// Diketik pengguna di panel "Input Kode Manual".
  manual,
}

/// Kode barcode/SKU yang sudah dinormalisasi (dipotong & huruf besar).
class ScannedCode {
  const ScannedCode(this.value, this.source);

  final String value;
  final ScanSource source;

  @override
  bool operator ==(Object other) => other is ScannedCode && other.value == value && other.source == source;

  @override
  int get hashCode => Object.hash(value, source);

  @override
  String toString() => 'ScannedCode($value, $source)';
}

/// Validasi input kode manual.
///
/// Menerima barcode angka (EAN-13/8, UPC-A/E) maupun kode Code 128/39 berisi
/// SKU — keduanya cocok dengan pola huruf, angka, dan tanda hubung, sejalan
/// dengan aturan SKU (`A–Z 0–9 -`) dan barcode (angka) di form barang.
abstract final class ManualCodeValidator {
  static const int minLength = 3;
  static const int maxLength = 32;

  static final RegExp _allowed = RegExp(r'^[A-Z0-9-]+$');

  static const String required = 'Masukkan nomor barcode atau SKU.';
  static const String invalidCharacters = 'Kode hanya boleh berisi huruf, angka, dan tanda hubung (-).';
  static const String invalidLength = 'Kode harus $minLength–$maxLength karakter.';

  /// `'  sku-prt-080 '` → `'SKU-PRT-080'`
  static String normalize(String raw) => raw.trim().toUpperCase();

  /// Pesan error, atau `null` bila valid.
  static String? validate(String raw) {
    final code = normalize(raw);
    if (code.isEmpty) return required;
    if (!_allowed.hasMatch(code)) return invalidCharacters;
    if (code.length < minLength || code.length > maxLength) return invalidLength;
    return null;
  }
}
