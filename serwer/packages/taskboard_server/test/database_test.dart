// Plik: packages/taskboard_server/test/database_test.dart
import 'dart:io';

import 'package:taskboard_server/src/data/database.dart';
import 'package:test/test.dart';

void main() {
  test('klucze obce są włączone', () {
    final db = openDatabase(':memory:');
    addTearDown(db.close);
    expect(db.select('PRAGMA foreign_keys').single['foreign_keys'], 1);
  });

  test('baza w pliku: WAL, synchronous NORMAL, busy_timeout', () {
    final dir = Directory.systemTemp.createTempSync('taskboard_db');
    addTearDown(() => dir.deleteSync(recursive: true));
    final db = openDatabase('${dir.path}/test.db');
    addTearDown(db.close);

    expect(db.select('PRAGMA journal_mode').single['journal_mode'], 'wal');
    expect(db.select('PRAGMA synchronous').single['synchronous'], 1);
    expect(db.select('PRAGMA busy_timeout').single['timeout'], 5000);
  });
}
