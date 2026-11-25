import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/scan/domain/scanned_code.dart';

void main() {
  group('ManualCodeValidator', () {
    test('kosong atau hanya spasi', () {
      expect(ManualCodeValidator.validate(''), ManualCodeValidator.required);
      expect(ManualCodeValidator.validate('   '), ManualCodeValidator.required);
    });

    test('barcode angka EAN-13, EAN-8, UPC-A valid', () {
      expect(ManualCodeValidator.validate('8991234567890'), isNull); // EAN-13
      expect(ManualCodeValidator.validate('96385074'), isNull); // EAN-8
      expect(ManualCodeValidator.validate('036000291452'), isNull); // UPC-A
    });

    test('SKU (Code 128/39) valid, termasuk huruf kecil dan spasi di tepi', () {
      expect(ManualCodeValidator.validate('SKU-PRT-080'), isNull);
      expect(ManualCodeValidator.validate('  sku-prt-080 '), isNull);
    });

    test('karakter tidak sah ditolak', () {
      for (final code in ['SKU PRT', 'SKU_PRT', '899/123', 'ABC.12', 'kode#1']) {
        expect(ManualCodeValidator.validate(code), ManualCodeValidator.invalidCharacters, reason: code);
      }
    });

    test('panjang 3–32 karakter', () {
      expect(ManualCodeValidator.validate('AB'), ManualCodeValidator.invalidLength);
      expect(ManualCodeValidator.validate('ABC'), isNull);
      expect(ManualCodeValidator.validate('A' * 32), isNull);
      expect(ManualCodeValidator.validate('A' * 33), ManualCodeValidator.invalidLength);
    });

    test('normalize memotong spasi dan menjadikan huruf besar', () {
      expect(ManualCodeValidator.normalize('  sku-prt-080 '), 'SKU-PRT-080');
      expect(ManualCodeValidator.normalize('8991234567890'), '8991234567890');
    });
  });

  test('ScannedCode membandingkan nilai dan sumber', () {
    const a = ScannedCode('8991234567890', ScanSource.camera);
    expect(a, const ScannedCode('8991234567890', ScanSource.camera));
    expect(a == const ScannedCode('8991234567890', ScanSource.manual), isFalse);
    expect(a.hashCode, const ScannedCode('8991234567890', ScanSource.camera).hashCode);
  });
}
