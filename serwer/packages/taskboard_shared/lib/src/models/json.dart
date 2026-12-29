// Plik: packages/taskboard_shared/lib/src/models/json.dart
/// Data w JSON-ie: zawsze UTC, ISO 8601, z `Z` na końcu.
String dateToJson(DateTime date) => date.toUtc().toIso8601String();

/// Odczytuje datę z JSON-a. Odrzuca daty bez strefy czasowej, bo nie
/// wiadomo, czy to czas lokalny klienta, czy serwera, i daty, których nie
/// ma w kalendarzu.
DateTime dateFromJson(Object? value) {
  if (value case String text) {
    final date = DateTime.tryParse(text);
    if (date != null && date.isUtc && _inCalendar(text)) return date;
  }
  throw FormatException('Oczekiwano daty ISO 8601 w UTC', value);
}

final _parts = RegExp(r'^(\d{4})-(\d\d)-(\d\d)[Tt ](\d\d):(\d\d)(?::(\d\d))?');

/// `DateTime.tryParse` nie odrzuca 30 lutego ani godziny 25, tylko przelicza
/// nadmiar na następny miesiąc albo dzień. Porównujemy więc składniki.
bool _inCalendar(String text) {
  final match = _parts.firstMatch(text);
  if (match == null) return false;
  final [year, month, day, hour, minute, second] = [
    for (var i = 1; i <= 6; i++) int.parse(match[i] ?? '0'),
  ];
  final date = DateTime.utc(year, month, day);
  return date.month == month &&
      date.day == day &&
      hour < 24 &&
      minute < 60 &&
      second < 60;
}

/// Pole, którego może nie być. Zły typ to [FormatException], tak jak przy
/// polach wymaganych; rzutowanie `as T?` rzuciłoby `TypeError`.
T? optionalField<T extends Object>(Map<Object?, Object?> json, String name) =>
    switch (json[name]) {
      null => null,
      final T value => value,
      final other => throw FormatException('$name: niepoprawny typ', other),
    };

/// Jak [dateFromJson], ale dopuszcza `null`.
DateTime? nullableDateFromJson(Object? value) =>
    value == null ? null : dateFromJson(value);
