// Plik: packages/taskboard_server/tool/backup.dart
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_server/src/maintenance/maintenance.dart';
import 'package:taskboard_server/taskboard_server.dart';

/// Kopia zapasowa na żądanie, także przy działającym serwerze (np. z crona):
///
///     DATA_DIR=/var/lib/taskboard BACKUP_DIR=/var/backups/taskboard \
///       dart run tool/backup.dart
///
/// Na koniec sprawdza kopię: otwiera ją i wykonuje `PRAGMA integrity_check`.
void main() {
  final config = ServerConfig.fromEnvironment(Platform.environment);
  final directory = config.backupDir;
  if (directory == null) {
    stderr.writeln('Ustaw BACKUP_DIR');
    exitCode = 78;
    return;
  }
  final db = openDatabase(config.databasePath);
  final path = Maintenance(
    db,
    EventLog(db),
  ).backup(directory, keep: config.backupKeep);
  db.close();

  // Tylko do odczytu: openDatabase przełączyłby kopię w tryb WAL.
  final copy = sqlite3.open(path, mode: OpenMode.readOnly);
  final check = copy.select('PRAGMA integrity_check').single.columnAt(0);
  final tasks = copy.select('SELECT count(*) FROM tasks').single.columnAt(0);
  copy.close();
  print('$path: integrity_check=$check, zadań: $tasks');
  if (check != 'ok') exitCode = 1;
}
