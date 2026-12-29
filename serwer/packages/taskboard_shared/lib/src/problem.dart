// Plik: packages/taskboard_shared/lib/src/problem.dart
import 'models/json.dart';
import 'validation.dart';

/// Typ treści błędów API (RFC 9457).
const problemContentType = 'application/problem+json';

/// Opis błędu API w formacie Problem Details (RFC 9457).
final class Problem {
  /// Identyfikator rodzaju błędu, np. `validation`; `about:blank`, gdy
  /// wystarcza sam status.
  final String type;
  final String title;
  final int status;
  final String? detail;
  final List<FieldError> errors;
  final String? requestId;

  const Problem({
    this.type = 'about:blank',
    required this.title,
    required this.status,
    this.detail,
    this.errors = const [],
    this.requestId,
  });

  factory Problem.fromJson(Map<String, Object?> json) => switch (json) {
    {'title': String title, 'status': int status} => Problem(
      type: optionalField<String>(json, 'type') ?? 'about:blank',
      title: title,
      status: status,
      detail: optionalField(json, 'detail'),
      errors: [
        for (final e
            in optionalField<List<Object?>>(json, 'errors') ?? const [])
          if (e case final Map<String, Object?> error)
            FieldError.fromJson(error)
          else
            throw FormatException('errors: oczekiwano obiektów', e),
      ],
      requestId: optionalField(json, 'requestId'),
    ),
    _ => throw FormatException('Niepoprawny opis błędu', json),
  };

  Map<String, Object?> toJson() => {
    'type': type,
    'title': title,
    'status': status,
    'detail': ?detail,
    if (errors.isNotEmpty) 'errors': [for (final e in errors) e.toJson()],
    'requestId': ?requestId,
  };

  @override
  String toString() => [
    '$status $title',
    ?detail,
    for (final e in errors) '  - $e',
    if (requestId != null) '(id żądania: $requestId)',
  ].join('\n');
}
