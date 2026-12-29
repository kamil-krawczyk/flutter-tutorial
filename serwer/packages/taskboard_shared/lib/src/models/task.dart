// Plik: packages/taskboard_shared/lib/src/models/task.dart
import 'json.dart';

/// Zadanie w projekcie.
final class Task {
  final int id;
  final int projectId;
  final String title;
  final bool done;
  final DateTime? due;
  final int version;
  final DateTime updatedAt;

  const Task({
    required this.id,
    required this.projectId,
    required this.title,
    required this.done,
    required this.due,
    required this.version,
    required this.updatedAt,
  });

  factory Task.fromJson(Map<String, Object?> json) => switch (json) {
    {
      'id': int id,
      'projectId': int projectId,
      'title': String title,
      'done': bool done,
      'due': final Object? due,
      'version': int version,
      'updatedAt': Object updatedAt,
    } =>
      Task(
        id: id,
        projectId: projectId,
        title: title,
        done: done,
        due: nullableDateFromJson(due),
        version: version,
        updatedAt: dateFromJson(updatedAt),
      ),
    _ => throw FormatException('Niepoprawne zadanie', json),
  };

  Map<String, Object?> toJson() => {
    'id': id,
    'projectId': projectId,
    'title': title,
    'done': done,
    'due': due == null ? null : dateToJson(due!),
    'version': version,
    'updatedAt': dateToJson(updatedAt),
  };
}

/// Dane nowego zadania, wysyłane przez klienta.
final class NewTask {
  final String title;
  final DateTime? due;

  const NewTask({required this.title, this.due});

  factory NewTask.fromJson(Map<String, Object?> json) => switch (json) {
    {'title': String title} => NewTask(
      title: title,
      due: nullableDateFromJson(json['due']),
    ),
    _ => throw FormatException('Oczekiwano {"title": "..."}', json),
  };

  Map<String, Object?> toJson() => {
    'title': title,
    if (due != null) 'due': dateToJson(due!),
  };
}

/// Częściowa zmiana zadania (`PATCH`). Pole `null` oznacza „bez zmian”.
///
/// Termin jest wyjątkiem, bo `null` to też poprawna nowa wartość („usuń
/// termin”). Dlatego [due] jest rekordem: `null` = bez zmian,
/// `(value: null)` = usuń termin, `(value: data)` = ustaw termin.
final class TaskPatch {
  final String? title;
  final bool? done;
  final ({DateTime? value})? due;

  /// Wersja zadania, którą klient widział przed zmianą. Gdy jest podana,
  /// a zadanie ma już inną wersję, serwer odrzuca zmianę (`409`).
  final int? version;

  const TaskPatch({this.title, this.done, this.due, this.version});

  /// Czy zmiana niczego nie zmienia (sama [version] to nie zmiana).
  bool get isEmpty => title == null && done == null && due == null;

  factory TaskPatch.fromJson(Map<String, Object?> json) => TaskPatch(
    title: switch (json['title']) {
      null => null,
      String title => title,
      final other => throw FormatException('title musi być napisem', other),
    },
    done: switch (json['done']) {
      null => null,
      bool done => done,
      final other => throw FormatException('done musi być true/false', other),
    },
    due: json.containsKey('due')
        ? (value: nullableDateFromJson(json['due']))
        : null,
    version: switch (json['version']) {
      null => null,
      int version => version,
      final other => throw FormatException('version musi być liczbą', other),
    },
  );

  Map<String, Object?> toJson() => {
    if (title != null) 'title': title,
    if (done != null) 'done': done,
    if (due case (:final value))
      'due': value == null ? null : dateToJson(value),
    'version': ?version,
  };
}
