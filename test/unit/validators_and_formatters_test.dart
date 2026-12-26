import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/config/environment.dart';
import 'package:my_app/core/utils/currency_formatter.dart';
import 'package:my_app/core/utils/date_formatter.dart';
import 'package:my_app/core/utils/validators.dart';
import 'package:my_app/shared/models/user_role.dart';

void main() {
  group('Validators', () {
    test('requiredName validates empty and >50 chars', () {
      expect(Validators.requiredName('', fieldName: 'First name'), isNotNull);
      expect(
        Validators.requiredName('a' * 51, fieldName: 'First name'),
        isNotNull,
      );
      expect(Validators.requiredName('ສົມຊາຍ', fieldName: 'First name'), isNull);
    });

    test('password enforces beta policy (6-10 alphanumeric, letter + number)', () {
      expect(Validators.password('abc12', PasswordPolicy.beta), isNotNull);
      expect(Validators.password('abcdefgh', PasswordPolicy.beta), isNotNull);
      expect(Validators.password('1234567', PasswordPolicy.beta), isNotNull);
      expect(Validators.password('abc123!', PasswordPolicy.beta), isNotNull);
      expect(Validators.password('abc123', PasswordPolicy.beta), isNull);
      expect(Validators.password('Abcdef1234', PasswordPolicy.beta), isNull);
    });

    test('toE164 normalizes leading zero with +856', () {
      expect(Validators.toE164('+856', '020 5555 1234'), '+8562055551234');
      expect(Validators.toE164('+856', '2055551234'), '+8562055551234');
    });
  });

  group('Formatters & Roles', () {
    test('CurrencyFormatter formats integer LAK amounts', () {
      expect(CurrencyFormatter.formatLak(600000), '600,000 ₭');
      expect(CurrencyFormatter.formatLak(0), '0 ₭');
    });

    test('DateFormatter formats time ranges', () {
      expect(
        DateFormatter.formatTimeRange('08:30:00', '10:00:00'),
        '08:30 – 10:00',
      );
    });

    test('UserRole maps database values', () {
      expect(UserRole.fromString('admin'), UserRole.admin);
      expect(UserRole.fromString('teacher'), UserRole.teacher);
      expect(UserRole.fromString('student'), UserRole.student);
      expect(UserRole.fromString(null), UserRole.student);
    });
  });
}
