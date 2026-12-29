// Plik: packages/taskboard_server/test/live_test.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:taskboard_server/src/live/live_handler.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/io.dart';

import 'helpers.dart';

void main() {
  late HttpServer server;
  late Uri live;

  // WebSocket wymaga prawdziwego połączenia: serwer na porcie 0.
  setUp(() async {
    server = await shelf_io.serve(testHandler(), 'localhost', 0);
    live = Uri.parse('ws://localhost:${server.port}/api/live');
  });
  tearDown(() => server.close(force: true));

  test('powitanie i ping aplikacyjny', () async {
    final socket = IOWebSocketChannel.connect(live);
    final messages = socket.stream.map((m) => jsonDecode(m as String));
    final queue = StreamIterator(messages);

    expect(await queue.moveNext(), isTrue);
    expect(queue.current, {'type': 'welcome', 'protocolVersion': 1});
    socket.sink.add(jsonEncode({'type': 'ping', 'id': 7}));
    expect(await queue.moveNext(), isTrue);
    expect(queue.current, {'type': 'pong', 'id': 7});

    await socket.sink.close(CloseCodes.normal);
  });

  test('zła wiadomość: błąd, ale połączenie trwa', () async {
    final socket = IOWebSocketChannel.connect(live);
    final queue = StreamIterator(
      socket.stream.map((m) => jsonDecode(m as String)),
    );
    await queue.moveNext(); // welcome
    for (final bad in ['{to nie json', '{"type": "teleport"}', '[1, 2]']) {
      socket.sink.add(bad);
      await queue.moveNext();
      expect(queue.current, containsPair('code', 'bad_message'), reason: bad);
    }
    socket.sink.add(jsonEncode(const Ping(1).toJson()));
    await queue.moveNext();
    expect(queue.current, {'type': 'pong', 'id': 1});
    await socket.sink.close(CloseCodes.normal);
  });

  test('zwykłe żądanie HTTP pod adres WebSocket to 400 w JSON-ie', () async {
    final response = await http.get(
      Uri.parse('http://localhost:${server.port}/api/live'),
    );
    expect(response.statusCode, 400);
    expect(response.headers['content-type'], startsWith('application/problem'));
  });
}
