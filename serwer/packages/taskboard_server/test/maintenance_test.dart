// Plik: packages/taskboard_server/test/maintenance_test.dart
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_server/src/maintenance/maintenance.dart';
import 'package:taskboard_server/taskboard_server.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

void main() {
  late Database db;
  late EventLog events;
  var now = DateTime.utc(2026, 12, 3, 12);

  setUp(() {
    now = DateTime.utc(2026, 12, 3, 12);
    db = testDatabaseFile();
    events = EventLog(db, now: () => now);
  });

  Maintenance maintenance() => Maintenance(db, events, now: () => now);

  test('stary dziennik: usunięty przez znacznik, nowy zostaje', () {
    events.append(1, TaskChange.created, 1); // seq 1, 3 grudnia
    now = now.add(const Duration(days: 40));
    events.append(1, TaskChange.updated, 1); // seq 2, 12 stycznia

    final removed = maintenance().runOnce();
    expect(removed['task_events'], 1);
    expect(events.prunedThrough, 1); // klient z since=0 dostanie pełny stan
    expect(events.since(1, 0).single.seq, 2);
  });

  test('kopia: spójna, z rotacją, czytelna jako baza', () {
    final dir = Directory.systemTemp.createTempSync('taskboard_backup');
    addTearDown(() => dir.deleteSync(recursive: true));
    db.execute(
      "INSERT INTO users (email, password_hash, created_at) VALUES ('a@b.c', '!', 'x')",
    );

    final paths = <String>[];
    for (var i = 0; i < 4; i++) {
      paths.add(maintenance().backup(dir.path, keep: 2));
      now = now.add(const Duration(days: 1));
    }
    expect(paths.first, endsWith('taskboard-2026-12-03T120000Z.db'));
    final kept = dir.listSync().map((f) => f.uri.pathSegments.last).toList()
      ..sort();
    expect(kept, [
      'taskboard-2026-12-05T120000Z.db',
      'taskboard-2026-12-06T120000Z.db',
    ]);

    // Termin liczymy od najnowszej kopii, także po restarcie serwera.
    now = DateTime.utc(2026, 12, 7, 11);
    expect(maintenance().backupDue(dir.path), isFalse);
    now = DateTime.utc(2026, 12, 7, 12);
    expect(maintenance().backupDue(dir.path), isTrue);
    expect(maintenance().backupDue('${dir.path}/brak'), isTrue);

    final copy = sqlite3.open(paths.last, mode: OpenMode.readOnly);
    addTearDown(copy.close);
    expect(copy.select('PRAGMA integrity_check').single.columnAt(0), 'ok');
    expect(copy.select('SELECT email FROM users').single['email'], 'a@b.c');
  });
}

/// Baza w pliku tymczasowym: `VACUUM INTO` działa też z bazą w pamięci,
/// ale test ma odpowiadać temu, co robi serwer.
Database testDatabaseFile() {
  final dir = Directory.systemTemp.createTempSync('taskboard_db');
  addTearDown(() => dir.deleteSync(recursive: true));
  final db = openDatabase('${dir.path}/taskboard.db');
  addTearDown(db.close);
  migrate(db);
  return db;
}
