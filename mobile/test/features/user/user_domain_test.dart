import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/features/user/domain/managed_user.dart';

void main() {
  group('UserRole', () {
    test('nilai mesin = ENUM server; label tampilan', () {
      expect(UserRole.values.map((r) => r.value), ['admin', 'staff']);
      expect(UserRole.admin.label, 'Admin');
      expect(UserRole.staff.label, 'Staf Gudang');
      expect(UserRole.fromValue('staff'), UserRole.staff);
      expect(UserRole.fromValue('owner'), isNull);
      expect(UserRole.fromValue(null), isNull);
    });
  });

  group('UserValidator (aturan = user.validator.js)', () {
    test('nama wajib, di-trim, maksimal 100 karakter (per rune)', () {
      expect(UserValidator.name('   '), UserValidator.nameRequired);
      expect(UserValidator.name('  Budi  '), isNull);
      expect(UserValidator.name('x' * 100), isNull);
      expect(UserValidator.name('x' * 101), UserValidator.nameTooLong);
      expect(UserValidator.name('😀' * 100), isNull);
    });

    test('email & kata sandi memakai aturan Masuk (min 8)', () {
      expect(UserValidator.email(''), 'Alamat email wajib diisi.');
      expect(UserValidator.email('bukan-email'), 'Format alamat email tidak valid.');
      expect(UserValidator.email(' budi@gudang.co.id '), isNull);
      expect(UserValidator.password('1234567'), 'Kata sandi minimal 8 karakter.');
      expect(UserValidator.password('        '), 'Kata sandi wajib diisi.');
      expect(UserValidator.password('12345678'), isNull);
      expect(UserValidator.passwordMin, 8);
    });

    test('konfirmasi harus sama persis', () {
      expect(UserValidator.confirm('rahasia123', 'rahasia123'), isNull);
      expect(UserValidator.confirm('rahasia123', 'rahasia124'), UserValidator.passwordMismatch);
    });
  });

  group('pemetaan galat server', () {
    Map<String, Object?> body(String code, [Map<String, Object?> extra = const {}]) => {
      'status': 'error',
      'error': {'code': code, 'message': 'pesan server $code', ...extra},
    };

    test('EMAIL_DUPLICATE → DuplicateEmailException', () {
      final e = mapApiError(409, body('EMAIL_DUPLICATE', {'email': 'budi@gudang.co.id'}));
      expect(e, isA<DuplicateEmailException>());
      expect(e.toString(), 'Email budi@gudang.co.id sudah dipakai pengguna lain.');
    });

    test('USER_NOT_FOUND → UserNotFoundException', () {
      final e = mapApiError(404, body('USER_NOT_FOUND', {'id': '9'}));
      expect(e, isA<UserNotFoundException>().having((x) => x.id, 'id', '9'));
      expect(e.toString(), 'Pengguna tidak ditemukan.');
    });

    test('USER_SELF_LOCKOUT → SelfLockoutException dengan pesan server', () {
      final e = mapApiError(409, body('USER_SELF_LOCKOUT', {'field': 'role'}));
      expect(e, isA<SelfLockoutException>().having((x) => x.field, 'field', 'role'));
      expect(e.toString(), 'pesan server USER_SELF_LOCKOUT');
    });

    test('pesan bawaan exception', () {
      expect(const DuplicateEmailException('').toString(), 'Email sudah dipakai pengguna lain.');
      expect(
        const SelfLockoutException(field: 'isActive').toString(),
        'Anda tidak dapat menonaktifkan akun Anda sendiri.',
      );
      expect(
        const SelfLockoutException(field: 'role').toString(),
        'Anda tidak dapat menurunkan role akun Anda sendiri.',
      );
    });
  });
}
