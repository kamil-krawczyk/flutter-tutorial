// Plik: packages/taskboard_shared/test/app_version_test.dart
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

void main() {
  test('porównanie liczbowe, nie napisów', () {
    expect(AppVersion.parse('1.9.0') < AppVersion.parse('1.10.0'), isTrue);
    expect('1.9.0'.compareTo('1.10.0'), greaterThan(0)); // napisy: odwrotnie
    expect(AppVersion.parse('2.0.0') < AppVersion.parse('1.99.99'), isFalse);
  });

  test('numer kompilacji po + nie ma znaczenia', () {
    expect(AppVersion.parse('1.4.2+57'), AppVersion.parse('1.4.2'));
  });

  test('niepoprawne wersje', () {
    for (final bad in ['1.4', 'v1.4.2', '1.4.2-beta', '', '1.2.3.4']) {
      expect(AppVersion.tryParse(bad), isNull, reason: bad);
    }
  });
}
