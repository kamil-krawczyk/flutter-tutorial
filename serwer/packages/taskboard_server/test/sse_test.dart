// Plik: packages/taskboard_server/test/sse_test.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_server/taskboard_server.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late Database db;
  late SessionService sessions;
  late LiveHub hub;
  late HttpServer server;
  late String ala, olek;
  final client = HttpClient();

  Future<HttpClientResponse> send(
    String token,
    String method,
    String path, {
    Object? body,
    Map<String, String> headers = const {},
  }) async {
    final request = await client.openUrl(
      method,
      Uri.parse('http://localhost:${server.port}$path'),
    );
    request.headers.set('authorization', 'Bearer $token');
    headers.forEach(request.headers.set);
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    return request.close();
  }

  Future<void> rest(String token, String method, String path, [Object? body]) =>
      send(token, method, path, body: body).then((r) => r.drain<void>());

  /// Linie strumienia SSE, czytane po kolei.
  Future<StreamIterator<String>> events(
    String token, {
    String? lastEventId,
  }) async {
    final response = await send(
      token,
      'GET',
      '/api/projects/1/events',
      headers: {'last-event-id': ?lastEventId},
    );
    expect(response.statusCode, 200);
    expect(response.headers.contentType?.mimeType, 'text/event-stream');
    return StreamIterator(
      response.transform(utf8.decoder).transform(const LineSplitter()),
    );
  }

  /// Linie do najbliższej pustej (jedno zdarzenie); `null`: koniec strumienia.
  Future<List<String>?> nextEvent(StreamIterator<String> lines) async {
    final event = <String>[];
    while (await lines.moveNext().timeout(const Duration(seconds: 2))) {
      if (lines.current.isEmpty) return event;
      event.add(lines.current);
    }
    return null;
  }

  setUp(() async {
    db = testDatabase();
    sessions = testSessions(db);
    final repo = testRepository(db);
    hub = LiveHub(repo, sessions, EventLog(db));
    server = await shelf_io.serve(
      testHandler(db: db, repository: repo, sessions: sessions, live: hub),
      'localhost',
      0,
    );
    ala = await loginAs(db, sessions, email: 'ala@example.com');
    olek = await loginAs(db, sessions, email: 'olek@example.com');
    await rest(ala, 'POST', '/api/projects', {'name': 'Dom'});
    await rest(ala, 'POST', '/api/projects/1/tasks', {'title': 'Mleko'});
  });
  tearDown(() => server.close(force: true));

  test('zdarzenia: odtworzenie od Last-Event-ID, potem na żywo', () async {
    await rest(ala, 'PATCH', '/api/tasks/1', {'done': true}); // seq 2
    final lines = await events(ala, lastEventId: '1');
    expect(await nextEvent(lines), ['retry: 3000', 'id: 1']);

    final replayed = await nextEvent(lines);
    expect(replayed!.take(2), ['id: 2', 'event: taskChanged']);
    final data = jsonDecode(replayed[2].substring('data: '.length));
    expect(data, containsPair('change', 'updated'));

    await rest(ala, 'POST', '/api/projects/1/tasks', {'title': 'Chleb'});
    expect((await nextEvent(lines))!.first, 'id: 3');
    await lines.cancel();
  });

  test('bez Last-Event-ID strumień zaczyna się od aktualnego numeru', () async {
    final lines = await events(ala);
    expect(await nextEvent(lines), ['retry: 3000', 'id: 1']);
    await lines.cancel();
  });

  test('rozłączenie klienta usuwa go z centrum', () async {
    final lines = await events(ala);
    await nextEvent(lines);
    expect(hub.connectionCount, 1);
    await lines.cancel(); // zamyka połączenie
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(hub.connectionCount, 1); // serwer jeszcze nie wie
    // Dowie się przy najbliższym zapisie: zdarzeniu albo heartbeacie.
    await rest(ala, 'PATCH', '/api/tasks/1', {'done': true});
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(hub.connectionCount, 0);
  });

  test('wylogowanie kończy strumień', () async {
    final lines = await events(ala);
    await nextEvent(lines);
    await rest(ala, 'POST', '/api/auth/logout');
    expect(await nextEvent(lines), isNull);
    expect(hub.connectionCount, 0);
  });

  test('cudzy projekt: 404, zły Last-Event-ID: 400', () async {
    final foreign = await send(olek, 'GET', '/api/projects/1/events');
    expect(foreign.statusCode, 404);
    await foreign.drain<void>();
    final bad = await send(
      ala,
      'GET',
      '/api/projects/1/events',
      headers: {'last-event-id': 'abc'},
    );
    expect(bad.statusCode, 400);
    await bad.drain<void>();
    expect(hub.connectionCount, 0);
  });
}
