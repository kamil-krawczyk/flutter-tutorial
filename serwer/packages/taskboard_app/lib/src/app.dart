// Plik: packages/taskboard_app/lib/src/app.dart
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'login_screen.dart';

typedef Connect = WebSocketChannel Function(Uri);

class TaskboardApp extends StatelessWidget {
  final TaskboardApi api;
  final Connect connect;

  const TaskboardApp({super.key, required this.api, required this.connect});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Tablica zadań',
    theme: ThemeData(colorSchemeSeed: Colors.indigo),
    home: LoginScreen(api: api, connect: connect),
  );
}

/// Błąd API albo sieci jako komunikat dla użytkownika. Za stara wersja
/// aplikacji (moduł 6.1) dostaje okno z prośbą o aktualizację.
void showError(BuildContext context, Object error) {
  if (error is ApiException && error.upgradeRequired) {
    showUpgradeRequired(context);
    return;
  }
  final message = switch (error) {
    ApiException(:final problem) => problem.detail ?? problem.title,
    http.ClientException() => 'Brak połączenia z serwerem',
    _ => 'Coś poszło nie tak',
  };
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

void showUpgradeRequired(BuildContext context) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => const AlertDialog(
    title: Text('Wymagana aktualizacja'),
    content: Text('Ta wersja aplikacji nie jest już obsługiwana.'),
  ),
);
