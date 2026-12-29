// Plik: packages/taskboard_server/lib/src/live/event_log.dart
import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../data/transactions.dart';

/// Dziennik zmian zadań w bazie. Każde zdarzenie dostaje kolejny numer
/// `seq` (AUTOINCREMENT: numery nigdy się nie powtarzają, także po
/// usunięciu najnowszych wierszy).
class EventLog {
  final Database _db;
  final DateTime Function() _now;

  EventLog(this._db, {DateTime Function()? now})
    : _now = now ?? (() => DateTime.now().toUtc());

  TaskChanged append(
    int projectId,
    TaskChange change,
    int taskId, {
    Task? task,
  }) {
    final row = _db.select(
      'INSERT INTO task_events (project_id, change, task_id, task, created_at) '
      'VALUES (?, ?, ?, ?, ?) RETURNING seq',
      [
        projectId,
        change.name,
        taskId,
        task == null ? null : jsonEncode(task.toJson()),
        dateToJson(_now()),
      ],
    ).single;
    return TaskChanged(
      seq: row['seq'] as int,
      projectId: projectId,
      change: change,
      taskId: taskId,
      task: task,
    );
  }

  /// Numer, od którego klient z aktualnym stanem projektu może pytać
  /// o zmiany: ostatnie zdarzenie projektu, ale nie mniej niż znacznik.
  /// Mniejszy numer wyglądałby jak przegapienie usuniętych zdarzeń.
  int lastSeq(int projectId) =>
      _db.select(
            'SELECT max(pruned_through, coalesce((SELECT max(seq) '
            'FROM task_events WHERE project_id = ?), 0)) AS seq '
            'FROM event_log_state',
            [projectId],
          ).single['seq']
          as int;

  /// Zdarzenia projektu o numerach większych niż [afterSeq], rosnąco.
  List<TaskChanged> since(int projectId, int afterSeq, {int limit = 500}) => [
    for (final row in _db.select(
      'SELECT * FROM task_events WHERE project_id = ? AND seq > ? '
      'ORDER BY seq LIMIT ?',
      [projectId, afterSeq, limit],
    ))
      TaskChanged(
        seq: row['seq'] as int,
        projectId: projectId,
        change: TaskChange.values.byName(row['change'] as String),
        taskId: row['task_id'] as int,
        task: switch (row['task']) {
          final String json => Task.fromJson(
            jsonDecode(json) as Map<String, Object?>,
          ),
          _ => null,
        },
      ),
  ];

  /// Zdarzenia o numerach do tego włącznie zostały usunięte (0: nic).
  int get prunedThrough =>
      _db
              .select('SELECT pruned_through FROM event_log_state')
              .single
              .columnAt(0)
          as int;

  /// Czy zdarzenia po [since] są kompletne. Gdy klient zna numer
  /// starszy niż usunięta część dziennika, nie wiadomo, co przegapił.
  ///
  /// Znacznik jest wspólny dla wszystkich projektów. Wcześniejsze
  /// porównanie z najstarszym zdarzeniem *projektu* (moduł 5.4) nie
  /// zauważało dziury, gdy usunięto **wszystkie** zdarzenia projektu.
  bool isComplete(int since) => since >= prunedThrough;

  /// Usuwa zdarzenia o numerach do [seq] włącznie (moduł 8.3).
  void pruneThrough(int seq) => _db.transaction(() {
    _db.execute('DELETE FROM task_events WHERE seq <= ?', [seq]);
    _db.execute(
      'UPDATE event_log_state SET pruned_through = max(pruned_through, ?)',
      [seq],
    );
  });
}
