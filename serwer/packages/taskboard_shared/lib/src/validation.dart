// Plik: packages/taskboard_shared/lib/src/validation.dart
import 'models/project.dart';
import 'models/task.dart';

const maxProjectNameLength = 100;
const maxTaskTitleLength = 200;

/// Błąd jednego pola, np. do pokazania przy polu formularza.
final class FieldError {
  final String field;
  final String message;

  const FieldError(this.field, this.message);

  factory FieldError.fromJson(Map<String, Object?> json) => switch (json) {
    {'field': String field, 'message': String message} => FieldError(
      field,
      message,
    ),
    _ => throw FormatException('Niepoprawny błąd pola', json),
  };

  Map<String, Object?> toJson() => {'field': field, 'message': message};

  @override
  String toString() => '$field: $message';
}

FieldError? _text(String field, String value, int max) {
  final length = value.trim().runes.length;
  if (length == 0) return FieldError(field, 'nie może być puste');
  if (length > max) return FieldError(field, 'może mieć najwyżej $max znaków');
  return null;
}

List<FieldError> validateNewProject(NewProject input) => [
  ?_text('name', input.name, maxProjectNameLength),
];

List<FieldError> validateNewTask(NewTask input) => [
  ?_text('title', input.title, maxTaskTitleLength),
];

List<FieldError> validateTaskPatch(TaskPatch patch) => [
  if (patch.isEmpty) const FieldError('', 'brak pól do zmiany'),
  if (patch.title case final title?) ?_text('title', title, maxTaskTitleLength),
];
