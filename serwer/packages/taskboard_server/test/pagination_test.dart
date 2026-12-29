// Plik: packages/taskboard_server/test/pagination_test.dart
import 'package:taskboard_server/src/http/pagination.dart';
import 'package:test/test.dart';

void main() {
  test('kursor koduje i dekoduje identyfikator', () {
    final cursor = encodeCursor(42);
    expect(cursor, isNot(contains('42')));
    expect(decodeCursor(cursor), 42);
  });

  test('niepoprawny kursor to null', () {
    for (final bad in [
      '',
      '!!!',
      'aWQ6eA',
      encodeCursor(1).substring(1),
      encodeCursor(-5),
    ]) {
      expect(decodeCursor(bad), isNull, reason: bad);
    }
    expect(decodeCursor(null), isNull);
  });

  test('limit: domyślny, przycięty, odporny na śmieci', () {
    expect(parseLimit(null), defaultPageSize);
    expect(parseLimit('5'), 5);
    expect(parseLimit('0'), 1);
    expect(parseLimit('100000'), maxPageSize);
    expect(parseLimit('abc'), defaultPageSize);
  });
}
