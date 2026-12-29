// Plik: packages/taskboard_client/lib/src/replica_file.dart
import 'dart:convert';
import 'dart:io';

import 'package:taskboard_shared/taskboard_shared.dart';

/// Lokalna kopia projektu w pliku JSON: `TASKBOARD_REPLICA_DIR`
/// (domyślnie katalog domowy) / `.taskboard_replica_<projekt>.json`.
class ReplicaFile {
  final File file;

  ReplicaFile(int projectId)
    : file = File('${_directory()}/.taskboard_replica_$projectId.json');

  static String _directory() {
    final env = Platform.environment;
    return env['TASKBOARD_REPLICA_DIR'] ??
        env['HOME'] ??
        env['USERPROFILE'] ??
        '.';
  }

  ProjectReplica load(int projectId) => file.existsSync()
      ? ProjectReplica.fromJson(
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>,
        )
      : ProjectReplica(projectId);

  /// Zapis przez plik tymczasowy i `rename`: przerwany zapis (awaria,
  /// Ctrl+C) zostawia starą kopię, a nie pół pliku, którego nie da się
  /// odczytać. `rename` w obrębie jednego katalogu jest niepodzielny.
  void save(ProjectReplica replica) {
    final temporary = File('${file.path}.tmp')
      ..writeAsStringSync(jsonEncode(replica.toJson()), flush: true);
    temporary.renameSync(file.path);
  }
}
