// Plik: packages/taskboard_server/test/hub_test.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_server/src/live/live_handler.dart';
import 'package:taskboard_server/taskboard_server.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'helpers.dart';

/// Klient kanału na żywo do testów: wiadomości czytane po kolei.
class LiveClient {
  final IOWebSocketChannel socket;
  final StreamIterator<ServerMessage> _messages;

  LiveClient(this.socket)
    : _messages = StreamIterator(
        socket.stream.map(
          (m) => ServerMessage.fromJson(jsonDecode(m as String)),
        ),
      );

  void send(ClientMessage message) =>
      socket.sink.add(jsonEncode(message.toJson()));

  /// Następna wiadomość albo `null`, gdy połączenie się zamknęło.
  Future<ServerMessage?> next() async =>
      await _messages.moveNext().timeout(const Duration(seconds: 2))
      ? _messages.current
      : null;

  Future<void> close() => socket.sink.close(CloseCodes.normal);
}

void main() {
  late Database db;
  late SessionService sessions;
  late LiveHub hub;
  late HttpServer server;
  late String ala, olek;

  Future<void> rest(
    String token,
    String method,
    String path, [
    Object? body,
  ]) async {
    final client = HttpClient();
    final request = await client.openUrl(
      method,
      Uri.parse('http://localhost:${server.port}$path'),
    );
    request.headers.set('authorization', 'Bearer $token');
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    await (await request.close()).drain<void>();
    client.close();
  }

  Future<LiveClient> connect({String? token, String? origin}) async {
    final client = LiveClient(
      IOWebSocketChannel.connect(
        'ws://localhost:${server.port}/api/live',
        headers: {'origin': ?origin},
      ),
    );
    expect(await client.next(), isA<Welcome>());
    if (token != null) {
      client.send(Authenticate(token));
      expect(await client.next(), isA<Authenticated>());
    }
    return client;
  }

  setUp(() async {
    db = testDatabase();
    sessions = testSessions(db);
    final repo = testRepository(db);
    hub = LiveHub(
      repo,
      sessions,
      EventLog(db),
      authTimeout: const Duration(milliseconds: 300),
    );
    server = await shelf_io.serve(
      testHandler(
        db: db,
        repository: repo,
        sessions: sessions,
        live: hub,
        corsOrigins: {'http://localhost:5000'},
      ),
      'localhost',
      0,
    );
    ala = await loginAs(db, sessions, email: 'ala@example.com');
    olek = await loginAs(db, sessions, email: 'olek@example.com');
    await rest(ala, 'POST', '/api/projects', {'name': 'Dom'});
    await rest(ala, 'POST', '/api/projects/1/members', {
      'email': 'olek@example.com',
      'role': 'editor',
    });
    await rest(ala, 'POST', '/api/projects/1/tasks', {'title': 'Mleko'});
  });
  tearDown(() => server.close(force: true));

  test('brak uwierzytelnienia w czasie: 4408', () async {
    final client = await connect();
    expect(await client.next(), isNull);
    expect(client.socket.closeCode, CloseCodes.authTimeout);
  });

  test('zły token: 4401', () async {
    final client = await connect();
    client.send(const Authenticate('śmieci'));
    expect(await client.next(), isNull);
    expect(client.socket.closeCode, CloseCodes.unauthorized);
  });

  test('za długa wiadomość: 4400', () async {
    final client = await connect();
    client.send(Authenticate('x' * LiveHub.maxMessageLength));
    expect(await client.next(), isNull);
    expect(client.socket.closeCode, CloseCodes.invalidMessage);
  });

  test('pole opcjonalne złego typu: bad_message', () async {
    final client = await connect(token: ala);
    client.socket.sink.add('{"type":"subscribe","projectId":1,"since":"x"}');
    expect(
      await client.next(),
      isA<LiveError>().having((e) => e.code, 'code', 'bad_message'),
    );
    await client.close();
  });

  test('subskrypcja przed uwierzytelnieniem: 4401', () async {
    final client = await connect();
    client.send(const Subscribe(1));
    expect(await client.next(), isNull);
    expect(client.socket.closeCode, CloseCodes.unauthorized);
  });

  test('zmiana przez REST trafia do subskrybentów projektu', () async {
    final watcher = await connect(token: ala);
    watcher.send(const Subscribe(1));
    final subscribed = await watcher.next() as Subscribed;
    expect(subscribed.lastSeq, 1); // utworzenie „Mleko” w setUp

    await rest(olek, 'PATCH', '/api/tasks/1', {'done': true});
    final event = await watcher.next() as TaskChanged;
    expect(event.change, TaskChange.updated);
    expect(event.seq, 2);
    expect(event.task?.done, isTrue);

    await rest(olek, 'DELETE', '/api/tasks/1');
    final deleted = await watcher.next() as TaskChanged;
    expect((deleted.change, deleted.task), (TaskChange.deleted, null));
    await watcher.close();
  });

  test('cudzy projekt: not_found', () async {
    final eve = await loginAs(db, sessions, email: 'ewa@example.com');
    final client = await connect(token: eve);
    client.send(const Subscribe(1));
    expect(
      await client.next(),
      isA<LiveError>().having((e) => e.code, 'code', 'not_found'),
    );
    await client.close();
  });

  test('wylogowanie zamyka połączenie tej sesji', () async {
    final client = await connect(token: ala);
    await rest(ala, 'POST', '/api/auth/logout');
    expect(await client.next(), isNull);
    expect(client.socket.closeCode, CloseCodes.unauthorized);
    expect(client.socket.closeReason, 'Wylogowano');
  });

  test('usunięty z projektu przestaje dostawać zdarzenia', () async {
    final watcher = await connect(token: olek);
    watcher.send(const Subscribe(1));
    expect(await watcher.next(), isA<Subscribed>());
    await rest(ala, 'DELETE', '/api/projects/1/members/2');
    await rest(ala, 'PATCH', '/api/tasks/1', {'title': 'Ser'});
    watcher.send(const Ping(1));
    // Zamiast TaskChanged: informacja o utracie dostępu, potem już nic.
    expect(
      await watcher.next(),
      isA<LiveError>().having((e) => e.code, 'code', 'not_found'),
    );
    expect(await watcher.next(), isA<Pong>());
    await watcher.close();
  });

  test('połączenie z obcego originu jest odrzucane', () async {
    final foreign = IOWebSocketChannel.connect(
      'ws://localhost:${server.port}/api/live',
      headers: {'origin': 'https://zla-strona.example'},
    );
    await expectLater(
      foreign.ready,
      throwsA(
        isA<WebSocketChannelException>().having(
          (e) => e.message,
          'message',
          contains('403'),
        ),
      ),
    );
    final allowed = await connect(origin: 'http://localhost:5000');
    await allowed.close();
  });
  test('po ponownym połączeniu nadrabia przegapione zdarzenia', () async {
    var watcher = await connect(token: ala);
    watcher.send(const Subscribe(1));
    final seen = (await watcher.next() as Subscribed).lastSeq;

    hub.closeAll(CloseCodes.serverShutdown, 'Restart');
    expect(await watcher.next(), isNull);
    await rest(olek, 'PATCH', '/api/tasks/1', {'done': true});
    await rest(olek, 'POST', '/api/projects/1/tasks', {'title': 'Chleb'});

    watcher = await connect(token: ala);
    watcher.send(Subscribe(1, since: seen));
    final missed = [await watcher.next(), await watcher.next()];
    expect(
      [for (final e in missed.cast<TaskChanged>()) (e.seq, e.change)],
      [(2, TaskChange.updated), (3, TaskChange.created)],
    );
    expect(
      await watcher.next(),
      isA<Subscribed>().having((s) => s.lastSeq, 'lastSeq', 3),
    );
    await watcher.close();
  });

  test('usunięte zdarzenia: resync_required zamiast dziury', () async {
    await rest(ala, 'PATCH', '/api/tasks/1', {'done': true}); // seq 2
    await rest(ala, 'PATCH', '/api/tasks/1', {'done': false}); // seq 3
    EventLog(db).pruneThrough(2);

    final watcher = await connect(token: ala);
    watcher.send(const Subscribe(1, since: 1)); // klient zna tylko seq 1
    expect(await watcher.next(), isA<ResyncRequired>());
    expect(await watcher.next(), isA<Subscribed>());

    watcher.send(const Subscribe(1, since: 2)); // tu niczego nie brakuje
    final event = await watcher.next() as TaskChanged;
    expect(event.seq, 3);
    await watcher.close();
  });

  test('LiveWatcher łączy się ponownie i nadrabia zaległości', () async {
    final api = TaskboardApi(
      Uri.parse('http://localhost:${server.port}'),
      tokens: MemoryTokenStore(),
    );
    await api.tokens.write(
      TokenPair(accessToken: ala, refreshToken: '-', expiresIn: 900),
    );
    final watcher = LiveWatcher(api, 1);
    final updates = StreamIterator(watcher.updates);
    Future<LiveUpdate> next() async {
      expect(
        await updates.moveNext().timeout(const Duration(seconds: 3)),
        isTrue,
      );
      return updates.current;
    }

    expect(await next(), isA<LiveConnected>());
    hub.closeAll(CloseCodes.serverShutdown, 'Restart');
    // Pierwsza próba najwcześniej za 250 ms: zmiana trafi w przerwę.
    expect(await next(), isA<LiveDisconnected>());
    await rest(olek, 'PATCH', '/api/tasks/1', {'done': true});

    final missed = await next() as LiveTaskChanged;
    expect(missed.event.seq, 2);
    expect(await next(), isA<LiveConnected>());
    expect(watcher.lastSeq, 2);
    await watcher.stop();
    api.close();
  });
}
