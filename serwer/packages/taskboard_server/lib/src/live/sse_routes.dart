// Plik: packages/taskboard_server/lib/src/live/sse_routes.dart
import 'dart:async';
import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../auth/access.dart';
import '../data/repository.dart';
import '../http/authentication.dart';
import '../http/errors.dart';
import '../http/routing.dart';
import 'hub.dart';

/// `GET /projects/{id}/events`: zmiany zadań projektu jako Server-Sent
/// Events. Zwykłe żądanie HTTP z nagłówkiem `Authorization`, odpowiedź
/// bez końca. Wznowienie od numeru: nagłówek `Last-Event-ID` (wysyła go
/// przeglądarka po zerwaniu połączenia) albo parametr `since`.
void addSseRoutes(
  Router api,
  TaskboardRepository repo,
  LiveHub hub, {
  Duration heartbeat = const Duration(seconds: 15),
}) {
  api.methods('/projects/<id|[0-9]{1,18}>/events', {
    'GET': (Request request, String id) async {
      final projectId = int.parse(id);
      final user = request.requiredUser;
      await requireProjectRole(repo, projectId, user, ProjectRole.viewer);
      final since = _since(request);

      final messages = hub.watch(user, projectId, since: since);
      final lastSeq = hub.events.lastSeq(projectId);
      final out = StreamController<List<int>>();
      void write(String text) => out.add(utf8.encode(text));
      // Komentarz (linia od „:”) co [heartbeat]: proxy nie zamknie
      // „bezczynnego” połączenia, a serwer szybciej zauważy rozłączenie.
      final timer = Timer.periodic(heartbeat, (_) => write(': ping\n\n'));
      final subscription = messages.listen(
        (message) => write(_format(message, lastSeq)),
        onDone: () {
          timer.cancel();
          out.close();
        },
      );
      // Klient się rozłączył: shelf anuluje naszą odpowiedź.
      out.onCancel = () {
        timer.cancel();
        return subscription.cancel();
      };
      // Po zerwaniu: ponowna próba za 3 s, od tego numeru. Bez `id` klient,
      // który nie zdążył dostać żadnego zdarzenia, nie wiedziałby, od czego
      // nadrabiać.
      write('retry: 3000\nid: ${since ?? lastSeq}\n\n');

      return Response.ok(
        out.stream,
        headers: {
          'content-type': 'text/event-stream; charset=utf-8',
          'cache-control': 'no-store',
        },
        // Bez tego dart:io trzymałby małe porcje w buforze.
        context: {'shelf.io.buffer_output': false},
      );
    },
  });
}

int? _since(Request request) {
  final raw =
      request.headers['last-event-id'] ?? request.url.queryParameters['since'];
  if (raw == null) return null;
  return int.tryParse(raw) ??
      (throw const BadRequest('Last-Event-ID / since: oczekiwano liczby'));
}

/// Jedno zdarzenie w formacie SSE: pola `id`, `event`, `data`, pusta
/// linia na końcu. `data` to JSON w jednej linii (`jsonEncode` nie
/// wstawia znaków nowej linii), taki sam jak w kanale WebSocket.
/// [lastSeq]: numer, od którego klient wznawia po resynchronizacji.
String _format(ServerMessage message, int lastSeq) {
  final id = switch (message) {
    TaskChanged(:final seq) => 'id: $seq\n',
    ResyncRequired() => 'id: $lastSeq\n',
    _ => '',
  };
  final type = message.toJson()['type'];
  return '${id}event: $type\ndata: ${jsonEncode(message.toJson())}\n\n';
}
