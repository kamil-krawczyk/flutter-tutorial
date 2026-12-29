// Plik: packages/taskboard_client/lib/src/sse.dart
import 'dart:async';
import 'dart:convert';

/// Jedno zdarzenie Server-Sent Events.
typedef SseEvent = ({String? id, String event, String data});

/// Zamienia strumień bajtów odpowiedzi `text/event-stream` na zdarzenia,
/// według specyfikacji HTML: linie `pole: wartość`, pusta linia kończy
/// zdarzenie, linie od `:` to komentarze (np. heartbeat).
Stream<SseEvent> parseSse(Stream<List<int>> bytes) async* {
  String? id;
  var event = 'message';
  final data = <String>[];
  await for (final line
      in bytes.transform(utf8.decoder).transform(const LineSplitter())) {
    if (line.isEmpty) {
      if (data.isNotEmpty) {
        yield (id: id, event: event, data: data.join('\n'));
      }
      event = 'message';
      data.clear();
      continue;
    }
    if (line.startsWith(':')) continue;
    final colon = line.indexOf(':');
    final field = colon == -1 ? line : line.substring(0, colon);
    var value = colon == -1 ? '' : line.substring(colon + 1);
    if (value.startsWith(' ')) value = value.substring(1);
    switch (field) {
      case 'id':
        id = value; // zostaje do następnej zmiany: to „ostatnie id”
      case 'event':
        event = value;
      case 'data':
        data.add(value);
    }
  }
}
