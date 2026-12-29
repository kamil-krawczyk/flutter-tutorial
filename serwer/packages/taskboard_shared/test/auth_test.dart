// Plik: packages/taskboard_shared/test/auth_test.dart
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

void main() {
  test('e-mail: normalizacja i podstawowy format', () {
    expect(normalizeEmail('  Ala@Example.COM '), 'ala@example.com');
    expect(validateEmail('ala@example.com'), isNull);
    for (final bad in ['ala', 'ala@', '@example.com', 'a b@example.com']) {
      expect(validateEmail(bad), isNotNull, reason: bad);
    }
  });

  test('hasło: liczy się długość w znakach, spacje są dozwolone', () {
    expect(validatePassword('krótkie'), isNotNull);
    expect(validatePassword('to jest hasło'), isNull);
    expect(validatePassword('🔑' * minPasswordLength), isNull);
    expect(validatePassword('x' * (maxPasswordLength + 1)), isNotNull);
  });

  test('Credentials: JSON i walidacja obu pól naraz', () {
    final c = Credentials.fromJson({'email': 'x', 'password': 'y'});
    expect([for (final e in c.validate()) e.field], ['email', 'password']);
    expect(() => Credentials.fromJson({'email': 'x'}), throwsFormatException);
  });
}
