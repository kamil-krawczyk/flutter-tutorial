// Plik: packages/taskboard_shared/lib/src/models/sync.dart
import '../live/messages.dart';
import 'task.dart';

/// Odpowiedź `GET /projects/{id}/changes`: zmiany od numeru `since`
/// albo, gdy nie da się ich odtworzyć, pełny stan projektu ([snapshot]).
final class ProjectChanges {
  /// Numer, od którego klient zacznie następną synchronizację.
  final int lastSeq;

  /// Wszystkie zadania projektu; `null`, gdy odpowiedź zawiera zmiany.
  final List<Task>? snapshot;

  /// Zmiany po kolei. Usunięcie zadania to zmiana `deleted` bez zadania:
  /// ślad usunięcia (*tombstone*), bez którego klient nie wiedziałby, że
  /// zadanie zniknęło.
  final List<ServerMessage> changes;

  /// Są dalsze zmiany: zapytaj ponownie z `since` równym [lastSeq].
  final bool hasMore;

  const ProjectChanges({
    required this.lastSeq,
    this.snapshot,
    this.changes = const [],
    this.hasMore = false,
  });

  factory ProjectChanges.fromJson(Map<String, Object?> json) => switch (json) {
    {'lastSeq': int lastSeq, 'snapshot': List<Object?> tasks} => ProjectChanges(
      lastSeq: lastSeq,
      snapshot: [
        for (final t in tasks) Task.fromJson(t as Map<String, Object?>),
      ],
    ),
    {
      'lastSeq': int lastSeq,
      'changes': List<Object?> changes,
      'hasMore': bool hasMore,
    } =>
      ProjectChanges(
        lastSeq: lastSeq,
        // Ten sam format co w kanale na żywo; nieznana zmiana (nowszy
        // serwer) to UnknownServerMessage, nie błąd (moduł 6.1).
        changes: [for (final c in changes) ServerMessage.fromJson(c)],
        hasMore: hasMore,
      ),
    _ => throw FormatException('Niepoprawna odpowiedź synchronizacji', json),
  };

  Map<String, Object?> toJson() => {
    'lastSeq': lastSeq,
    if (snapshot case final tasks?)
      'snapshot': [for (final t in tasks) t.toJson()]
    else ...{
      'changes': [for (final c in changes) c.toJson()],
      'hasMore': hasMore,
    },
  };
}
