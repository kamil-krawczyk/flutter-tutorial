// Plik: packages/taskboard_server/test/migrations_test.dart
import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_server/src/data/database.dart';
import 'package:taskboard_server/src/data/migrations.dart';
import 'package:test/test.dart';

void main() {
  late Database db;

  setUp(() => db = openDatabase(':memory:'));
  tearDown(() => db.close());

  test('pusta baza dostaje wszystkie kroki', () {
    expect(migrate(db), [for (var v = 1; v <= migrations.length; v++) v]);
    expect(db.userVersion, migrations.length);
  });

  test('ponowne uruchomienie niczego nie robi', () {
    migrate(db);
    expect(migrate(db), isEmpty);
  });

  test('nieudany krok cofa się razem z wersją', () {
    final steps = [
      'CREATE TABLE a (x INTEGER) STRICT',
      'CREATE TABLE b (y INTEGER) STRICT; CREATE TABLE a (z INTEGER) STRICT',
    ];
    expect(() => migrate(db, steps: steps), throwsA(isA<SqliteException>()));
    expect(db.userVersion, 1);
    final tables = db.select(
      "SELECT name FROM sqlite_schema WHERE type = 'table'",
    );
    expect([for (final t in tables) t['name']], ['a']); // tabeli b nie ma
  });

  test('baza nowsza niż program to błąd', () {
    db.userVersion = migrations.length + 1;
    expect(() => migrate(db), throwsStateError);
  });

  test('usunięcie projektu usuwa jego zadania', () {
    migrate(db);
    db.execute('''
      INSERT INTO projects (id, name, created_at) VALUES (1, 'Dom', 'x');
      INSERT INTO tasks (project_id, title, updated_at) VALUES (1, 'Mleko', 'x');
      DELETE FROM projects WHERE id = 1;
    ''');
    expect(db.select('SELECT count(*) AS n FROM tasks').single['n'], 0);
  });

  test('ograniczenia CHECK chronią dane niezależnie od kodu', () {
    migrate(db);
    db.execute(
      "INSERT INTO projects (id, name, created_at) VALUES (1, 'Dom', 'x')",
    );
    expect(
      () => db.execute(
        "INSERT INTO tasks (project_id, title, updated_at) VALUES (1, '  ', 'x')",
      ),
      throwsA(isA<SqliteException>()),
    );
    expect(
      () => db.execute(
        "INSERT INTO tasks (project_id, title, updated_at) VALUES (2, 'x', 'x')",
      ),
      throwsA(isA<SqliteException>()), // nie ma projektu 2
    );
  });

  test('przebudowa tabeli nadrzędnej nie uruchamia kaskady', () {
    final steps = [
      migrations.first,
      '''
      CREATE TABLE projects_new (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL,
        created_at TEXT NOT NULL,
        archived INTEGER NOT NULL DEFAULT 0
      ) STRICT;
      INSERT INTO projects_new (id, name, created_at)
        SELECT id, name, created_at FROM projects;
      DROP TABLE projects;
      ALTER TABLE projects_new RENAME TO projects;
      ''',
    ];
    migrate(db, steps: steps.sublist(0, 1));
    db.execute('''
      INSERT INTO projects (id, name, created_at) VALUES (1, 'Dom', 'x');
      INSERT INTO tasks (project_id, title, updated_at) VALUES (1, 'Mleko', 'x');
    ''');
    migrate(db, steps: steps);
    expect(db.select('SELECT count(*) AS n FROM tasks').single['n'], 1);
    expect(db.select('PRAGMA foreign_keys').single['foreign_keys'], 1);
  });

  test('krok naruszający klucze obce jest cofany', () {
    final steps = [
      migrations.first,
      "INSERT INTO tasks (project_id, title, updated_at) VALUES (99, 'x', 'x')",
    ];
    expect(() => migrate(db, steps: steps), throwsStateError);
    expect(db.userVersion, 1);
    expect(db.select('SELECT count(*) AS n FROM tasks').single['n'], 0);
  });

  test('lista zadań projektu korzysta z indeksu', () {
    migrate(db);
    final plan = db
        .select(
          'EXPLAIN QUERY PLAN '
          'SELECT * FROM tasks WHERE project_id = ? AND id > ? ORDER BY id',
          [1, 0],
        )
        .map((row) => row['detail'])
        .join('\n');
    expect(plan, contains('USING INDEX tasks_by_project'));
  });

  test('kaskadowe usunięcie czyści indeks wyszukiwania', () {
    migrate(db);
    db.execute('''
      INSERT INTO projects (id, name, created_at) VALUES (1, 'Dom', 'x');
      INSERT INTO tasks (project_id, title, updated_at) VALUES (1, 'Mleko', 'x');
      DELETE FROM projects WHERE id = 1;
    ''');
    expect(db.select('SELECT count(*) AS n FROM tasks_fts').single['n'], 0);
  });
}
