// Plik: packages/taskboard_server/lib/src/maintenance/maintenance.dart
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../live/event_log.dart';

/// Zadania porządkowe: usuwanie danych, które przestały być potrzebne,
/// i kopie zapasowe bazy. Uruchamiane w tle co godzinę (moduł 8.3).
class Maintenance {
  final Database _db;
  final EventLog _events;
  final DateTime Function() _now;

  /// Jak długo trzymamy dziennik zmian. Klient offline dłużej niż tyle
  /// dostanie przy synchronizacji pełny stan projektu (moduł 6.2).
  final Duration keepEvents;
  final Duration keepSentNotifications;
  final Duration keepDeadNotifications;

  Maintenance(
    this._db,
    this._events, {
    DateTime Function()? now,
    this.keepEvents = const Duration(days: 30),
    this.keepSentNotifications = const Duration(days: 7),
    this.keepDeadNotifications = const Duration(days: 30),
  }) : _now = now ?? (() => DateTime.now().toUtc());

  /// Jedno przejście; zwraca liczbę usuniętych wierszy w każdej tabeli.
  Map<String, int> runOnce() {
    final now = _now();
    String before(Duration age) => dateToJson(now.subtract(age));
    int delete(String sql, List<Object?> args) {
      _db.execute(sql, args);
      return _db.updatedRows;
    }

    // Dziennik: przez znacznik (moduł 6.2), żeby klienci z `since`
    // sprzed usuniętej części dostali pełny stan zamiast dziury.
    final oldSeq =
        _db.select(
              'SELECT max(seq) AS seq FROM task_events WHERE created_at < ?',
              [before(keepEvents)],
            ).single['seq']
            as int?;
    var events = 0;
    if (oldSeq != null) {
      final before = _db.select('SELECT count(*) FROM task_events').single;
      _events.pruneThrough(oldSeq);
      final after = _db.select('SELECT count(*) FROM task_events').single;
      events = (before.columnAt(0) as int) - (after.columnAt(0) as int);
    }

    return {
      'task_events': events,
      'idempotency_keys': delete(
        'DELETE FROM idempotency_keys WHERE created_at < ?',
        [before(const Duration(hours: 24))],
      ),
      'notification_outbox': delete(
        'DELETE FROM notification_outbox WHERE sent_at < ? OR failed_at < ?',
        [before(keepSentNotifications), before(keepDeadNotifications)],
      ),
      'account_tokens': delete(
        'DELETE FROM account_tokens WHERE expires_at < ?',
        [dateToJson(now)],
      ),
    };
  }

  /// Kopia bazy w [directory] i usunięcie kopii ponad [keep] najnowszych.
  ///
  /// `VACUUM INTO` zapisuje spójną migawkę bazy, także w trakcie pracy
  /// serwera i w trybie WAL. Zwykłe skopiowanie pliku mogłoby złapać
  /// bazę w połowie zapisu albo pominąć zmiany z pliku `-wal`.
  String backup(String directory, {int keep = 7}) {
    Directory(directory).createSync(recursive: true);
    final stamp = dateToJson(_now()).replaceAll(':', '').split('.').first;
    final path = '$directory/taskboard-${stamp}Z.db';
    // Najpierw plik `.part`: przerwana kopia (np. brak miejsca na dysku)
    // nie może wyglądać jak udana.
    final part = File('$path.part');
    if (part.existsSync()) part.deleteSync();
    _db.execute('VACUUM INTO ?', [part.path]);
    part.renameSync(path);

    for (final old in _backups(directory).skip(keep)) {
      old.deleteSync();
    }
    return path;
  }

  /// Czy najnowsza kopia w [directory] ma co najmniej [every] (albo nie ma
  /// żadnej). Decyduje data z nazwy pliku, więc restart serwera nie
  /// przesuwa terminu następnej kopii.
  bool backupDue(String directory, {Duration every = const Duration(days: 1)}) {
    if (!Directory(directory).existsSync()) return true;
    final newest = _backups(directory).firstOrNull;
    if (newest == null) return true;
    final stamp = _backupName.firstMatch(newest.path)!.group(1)!;
    return !_now().isBefore(DateTime.parse(stamp).add(every));
  }

  static final _backupName = RegExp(r'taskboard-(\d{4}-\d\d-\d\dT\d{6}Z)\.db$');

  /// Kopie w [directory], najnowsze najpierw.
  static List<File> _backups(String directory) =>
      Directory(directory)
          .listSync()
          .whereType<File>()
          .where((f) => _backupName.hasMatch(f.path))
          .toList()
        ..sort((a, b) => b.path.compareTo(a.path));
}
