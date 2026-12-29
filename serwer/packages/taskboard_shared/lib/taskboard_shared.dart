// Plik: packages/taskboard_shared/lib/taskboard_shared.dart
/// Kod wspólny serwera i klientów tablicy zadań.
///
/// Ten pakiet nie może importować `dart:io` ani Fluttera — musi się
/// kompilować wszędzie: na serwerze, w CLI, w aplikacji mobilnej i w webie.
library;

export 'src/api.dart';
export 'src/app_version.dart';
export 'src/auth.dart';
export 'src/client/idempotency_key.dart';
export 'src/client/live_watcher.dart';
export 'src/client/project_replica.dart';
export 'src/client/taskboard_api.dart';
export 'src/live/messages.dart';
export 'src/models/attachment.dart';
export 'src/models/device.dart';
export 'src/models/json.dart' show dateFromJson, dateToJson;
export 'src/models/page.dart';
export 'src/models/project.dart';
export 'src/models/sync.dart';
export 'src/models/task.dart';
export 'src/problem.dart';
export 'src/validation.dart';
export 'src/webhook_signature.dart';
