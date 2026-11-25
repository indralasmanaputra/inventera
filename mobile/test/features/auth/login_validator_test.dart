import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/auth/domain/login_validator.dart';

void main() {
  group('email', () {
    test('kosong ditolak', () {
      expect(LoginValidator.email(''), LoginValidator.emailRequired);
      expect(LoginValidator.email('   '), LoginValidator.emailRequired);
    });

    test('format tidak valid ditolak', () {
      for (final v in [
        'budi',
        'budi@',
        'budi@inventera',
        '@inventera.id',
        'budi santoso@inventera.id',
        'budi@inventera.i',
      ]) {
        expect(LoginValidator.email(v), LoginValidator.emailInvalid, reason: v);
      }
    });

    test('format valid diterima (spasi di tepi diabaikan)', () {
      expect(LoginValidator.email('budi.santoso@inventera.id'), isNull);
      expect(LoginValidator.email('  admin@gudang.co.id '), isNull);
    });
  });

  group('kata sandi', () {
    test('kosong ditolak', () {
      expect(LoginValidator.password(''), LoginValidator.passwordRequired);
      expect(LoginValidator.password('    '), LoginValidator.passwordRequired);
    });

    test('kurang dari 8 karakter ditolak', () {
      expect(LoginValidator.password('1234567'), LoginValidator.passwordTooShort);
    });

    test('8 karakter atau lebih diterima', () {
      expect(LoginValidator.password('12345678'), isNull);
    });
  });

  test('validate mengumpulkan semua error berurutan', () {
    expect(LoginValidator.validate(email: '', password: ''), [
      LoginValidator.emailRequired,
      LoginValidator.passwordRequired,
    ]);
    expect(LoginValidator.validate(email: 'a@b.co', password: 'rahasia123'), isEmpty);
  });
}
