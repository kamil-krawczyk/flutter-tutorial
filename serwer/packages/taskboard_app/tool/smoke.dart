// Plik: packages/taskboard_app/tool/smoke.dart
// Narzędzie wiersza poleceń: print jest tu właściwym wyjściem.
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';

import 'package:taskboard_app/src/connection.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

/// Sprawdzenie połączenia aplikacji bez okna: ta sama konfiguracja
/// (local.json) i ten sam kod połączenia co w aplikacji desktopowej.
///   dart run tool/smoke.dart E-MAIL HASŁO
Future<void> main(List<String> args) async {
  final config =
      jsonDecode(File('local.json').readAsStringSync()) as Map<String, Object?>;
  final connection = createConnection(
    trustedCa: utf8.decode(base64.decode(config['TASKBOARD_CA'] as String)),
  );
  final api = TaskboardApi(
    Uri.parse(config['TASKBOARD_SERVER'] as String),
    client: connection.client,
    appVersion: '1.2.0',
  );
  await api.login(LoginRequest(Credentials(email: args[0], password: args[1])));
  final projects = await api.listProjects();
  print('REST: ${projects.map((p) => p.name).join(', ')}');

  final watcher = LiveWatcher(
    api,
    projects.first.id,
    connect: connection.connect,
  );
  final connected = await watcher.updates
      .firstWhere((u) => u is LiveConnected)
      .timeout(const Duration(seconds: 5));
  print('Na żywo: ${(connected as LiveConnected).lastSeq}');
  await watcher.stop();
  api.close();
}
