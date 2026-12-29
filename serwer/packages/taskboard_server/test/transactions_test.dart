// Plik: packages/taskboard_server/test/transactions_test.dart
import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_server/src/data/transactions.dart';
import 'package:test/test.dart';

void main() {
  late Database db;

  setUp(() {
    db = sqlite3.openInMemory()..execute('CREATE TABLE t (x INTEGER) STRICT');
  });
  tearDown(() => db.close());

  int count() => db.select('SELECT count(*) AS n FROM t').single['n'] as int;

  test('udana transakcja zapisuje wszystko', () {
    db.transaction(() {
      db.execute('INSERT INTO t VALUES (1)');
      db.execute('INSERT INTO t VALUES (2)');
    });
    expect(count(), 2);
  });

  test('wyjątek wycofuje wszystko', () {
    expect(
      () => db.transaction(() {
        db.execute('INSERT INTO t VALUES (1)');
        throw StateError('bum');
      }),
      throwsStateError,
    );
    expect(count(), 0);
    expect(db.autocommit, isTrue); // transakcja zamknięta
  });

  test('kod async jest odrzucany', () {
    expect(
      () => db.transaction(() async => db.execute('INSERT INTO t VALUES (1)')),
      throwsArgumentError,
    );
    expect(count(), 0);
  });
}
