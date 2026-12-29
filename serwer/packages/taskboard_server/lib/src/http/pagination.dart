// Plik: packages/taskboard_server/lib/src/http/pagination.dart
import 'dart:convert';

/// Domyślna i maksymalna liczba elementów na stronie.
const defaultPageSize = 20;
const maxPageSize = 100;

/// Kursor wskazuje ostatni element poprzedniej strony. Dla klienta to
/// nieprzezroczysty napis: może go tylko odesłać, nie powinien go budować.
String encodeCursor(int lastId) =>
    base64Url.encode(utf8.encode('id:$lastId')).replaceAll('=', '');

/// Same cyfry: `int.tryParse` przyjąłby też `-5` i `0x1F`. Osiemnaście cyfr
/// zawsze mieści się w `int`.
final _digits = RegExp(r'^[0-9]{1,18}$');

/// Odczytuje kursor; `null` oznacza brak kursora albo kursor niepoprawny.
int? decodeCursor(String? cursor) {
  if (cursor == null || cursor.isEmpty) return null;
  try {
    final text = utf8.decode(base64Url.decode(base64Url.normalize(cursor)));
    return switch (text.split(':')) {
      ['id', final id] when _digits.hasMatch(id) => int.parse(id),
      _ => null,
    };
  } on FormatException {
    return null;
  }
}

/// Liczba elementów na stronie z parametru `limit`, przycięta do zakresu.
int parseLimit(String? value) {
  final limit = int.tryParse(value ?? '') ?? defaultPageSize;
  return limit.clamp(1, maxPageSize);
}
