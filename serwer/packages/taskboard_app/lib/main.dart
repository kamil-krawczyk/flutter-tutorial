// Plik: packages/taskboard_app/lib/main.dart
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import 'src/app.dart';
import 'src/connection.dart';

/// Adres serwera i certyfikat lokalnego CA (PEM zakodowany w base64,
/// w jednej linii) przekazywane przy budowaniu z pliku local.json:
///   flutter run -d macos --dart-define-from-file=local.json
const server = String.fromEnvironment(
  'TASKBOARD_SERVER',
  defaultValue: 'https://localhost:8443',
);
const trustedCaBase64 = String.fromEnvironment('TASKBOARD_CA');

/// Wersja aplikacji dla nagłówka x-app-version (moduł 6.1): ta sama co
/// `version` w pubspec.yaml, bez numeru kompilacji.
const appVersion = '1.2.0';

void main() {
  final connection = createConnection(
    trustedCa: utf8.decode(base64.decode(trustedCaBase64)),
  );
  final api = TaskboardApi(
    Uri.parse(server),
    client: connection.client,
    appVersion: appVersion,
  );
  runApp(TaskboardApp(api: api, connect: connection.connect));
}
