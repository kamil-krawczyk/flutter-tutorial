// Plik: packages/taskboard_server/test/api_test.dart
import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late Handler handler;

  setUp(() async => handler = await loggedInHandler());

  Future<(int, Object?, Map<String, String>)> call(
    String method,
    String path, [
    Object? body,
  ]) async {
    final response = await handler(
      Request(
        method,
        Uri.parse('http://localhost$path'),
        body: body == null ? null : jsonEncode(body),
        headers: {if (body != null) 'content-type': 'application/json'},
      ),
    );
    final text = await response.readAsString();
    return (
      response.statusCode,
      text.isEmpty ? null : jsonDecode(text),
      response.headers,
    );
  }

  test('projekt: utworzenie, odczyt, usunięcie', () async {
    final (status, body, headers) = await call('POST', '/api/projects', {
      'name': 'Dom',
    });
    expect(status, 201);
    expect(headers['location'], '/api/projects/1');
    expect(body, containsPair('name', 'Dom'));

    expect((await call('GET', '/api/projects/1')).$1, 200);
    expect((await call('DELETE', '/api/projects/1')).$1, 204);
    expect((await call('GET', '/api/projects/1')).$1, 404);
  });

  test('zadanie: utworzenie, PATCH, usunięcie', () async {
    await call('POST', '/api/projects', {'name': 'Dom'});
    final (status, created, headers) = await call(
      'POST',
      '/api/projects/1/tasks',
      {'title': 'Kupić mleko', 'due': '2026-12-24T18:00:00Z'},
    );
    expect(status, 201);
    expect(headers['location'], '/api/tasks/1');
    expect(created, containsPair('version', 1));

    final (_, patched, _) = await call('PATCH', '/api/tasks/1', {
      'done': true,
      'due': null,
    });
    expect(patched, containsPair('done', true));
    expect(patched, containsPair('due', null));
    expect(patched, containsPair('title', 'Kupić mleko'));
    expect(patched, containsPair('version', 2));

    expect((await call('DELETE', '/api/tasks/1')).$1, 204);
    expect((await call('DELETE', '/api/tasks/1')).$1, 404);
  });

  test('lista zadań: filtr done i stronicowanie kursorem', () async {
    await call('POST', '/api/projects', {'name': 'Dom'});
    for (var i = 1; i <= 5; i++) {
      await call('POST', '/api/projects/1/tasks', {'title': 'Zadanie $i'});
    }
    await call('PATCH', '/api/tasks/2', {'done': true});

    final (_, page1, _) = await call('GET', '/api/projects/1/tasks?limit=2');
    page1 as Map<String, Object?>;
    expect([for (final t in page1['items'] as List) (t as Map)['id']], [1, 2]);

    final cursor = page1['nextCursor'];
    final (_, page2, _) = await call(
      'GET',
      '/api/projects/1/tasks?limit=2&done=false&cursor=$cursor',
    );
    page2 as Map<String, Object?>;
    expect([for (final t in page2['items'] as List) (t as Map)['id']], [3, 4]);
    expect(page2['nextCursor'], isNotNull);
  });

  test('błędne parametry listy to 400', () async {
    await call('POST', '/api/projects', {'name': 'Dom'});
    expect((await call('GET', '/api/projects/1/tasks?done=tak')).$1, 400);
    expect((await call('GET', '/api/projects/1/tasks?cursor=xyz')).$1, 400);
  });

  test('zadania nieistniejącego projektu to 404', () async {
    expect((await call('GET', '/api/projects/9/tasks')).$1, 404);
    expect(
      (await call('POST', '/api/projects/9/tasks', {'title': 'x'})).$1,
      404,
    );
  });

  test('równoczesna edycja: druga zmiana z tą samą wersją to 409', () async {
    await call('POST', '/api/projects', {'name': 'Dom'});
    await call('POST', '/api/projects/1/tasks', {'title': 'Mleko'});

    // Ala i Olek pobrali zadanie w wersji 1 i edytują je jednocześnie.
    final (alaStatus, ala, _) = await call('PATCH', '/api/tasks/1', {
      'title': 'Mleko 2%',
      'version': 1,
    });
    expect(alaStatus, 200);
    expect(ala, containsPair('version', 2));

    final (olekStatus, olek, _) = await call('PATCH', '/api/tasks/1', {
      'title': 'Mleko owsiane',
      'version': 1,
    });
    expect(olekStatus, 409);
    expect(olek, containsPair('type', 'conflict'));

    final (_, current, _) = await call('GET', '/api/tasks/1');
    expect(current, containsPair('title', 'Mleko 2%'));
  });
}
