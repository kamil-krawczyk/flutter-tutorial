// Plik: packages/taskboard_server/test/authorization_test.dart
import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late Handler handler;
  late String ala, olek;

  /// Żądanie w imieniu użytkownika z tokenem [token].
  Future<Response> call(
    String token,
    String method,
    String path, [
    Map<String, Object?>? body,
  ]) async => handler(
    Request(
      method,
      Uri.parse('http://localhost$path'),
      headers: {
        'authorization': 'Bearer $token',
        if (body != null) 'content-type': 'application/json',
      },
      body: body == null ? null : jsonEncode(body),
    ),
  );

  setUp(() async {
    final db = testDatabase();
    final sessions = testSessions(db);
    handler = testHandler(db: db, sessions: sessions);
    ala = await loginAs(db, sessions, email: 'ala@example.com');
    olek = await loginAs(db, sessions, email: 'olek@example.com');
    // Ala: projekt 1 z zadaniem 1.
    await call(ala, 'POST', '/api/projects', {'name': 'Zakupy Ali'});
    await call(ala, 'POST', '/api/projects/1/tasks', {'title': 'Mleko'});
  });

  Future<int> status(
    String token,
    String method,
    String path, [
    Map<String, Object?>? body,
  ]) async => (await call(token, method, path, body)).statusCode;

  test('obcy: cudzy projekt wygląda jak nieistniejący', () async {
    for (final (method, path) in [
      ('GET', '/api/projects/1'),
      ('GET', '/api/projects/1/tasks'),
      ('GET', '/api/tasks/1'),
      ('DELETE', '/api/tasks/1'),
      ('GET', '/api/tasks/1/attachments'),
      ('GET', '/api/projects/1/members'),
    ]) {
      expect(await status(olek, method, path), 404, reason: '$method $path');
    }
    expect(await status(olek, 'PATCH', '/api/tasks/1', {'done': true}), 404);
    // Dokładnie tak samo jak projekt, który nie istnieje.
    final foreign = await call(olek, 'GET', '/api/projects/1');
    final missing = await call(olek, 'GET', '/api/projects/999');
    expect(
      (jsonDecode(await foreign.readAsString()) as Map)['title'],
      (jsonDecode(await missing.readAsString()) as Map)['title'],
    );
    final list = await call(olek, 'GET', '/api/projects');
    expect(jsonDecode(await list.readAsString()), isEmpty);
  });

  test('przeglądający czyta, ale nie zmienia', () async {
    await call(ala, 'POST', '/api/projects/1/members', {
      'email': 'olek@example.com',
      'role': 'viewer',
    });
    expect(await status(olek, 'GET', '/api/tasks/1'), 200);
    expect(await status(olek, 'PATCH', '/api/tasks/1', {'done': true}), 403);
    expect(
      await status(olek, 'POST', '/api/projects/1/tasks', {'title': 'x'}),
      403,
    );
    expect(await status(olek, 'DELETE', '/api/projects/1'), 403);
    expect(
      await status(olek, 'POST', '/api/projects/1/members', {
        'email': 'olek@example.com',
        'role': 'owner',
      }),
      403, // nie nada sobie uprawnień
    );
  });

  test('edytor zmienia zadania, ale nie usuwa projektu', () async {
    await call(ala, 'POST', '/api/projects/1/members', {
      'email': 'olek@example.com',
      'role': 'editor',
    });
    expect(await status(olek, 'PATCH', '/api/tasks/1', {'done': true}), 200);
    expect(await status(olek, 'DELETE', '/api/projects/1'), 403);
    final project = await call(olek, 'GET', '/api/projects/1');
    expect(
      jsonDecode(await project.readAsString()),
      containsPair('role', 'editor'),
    );
  });

  test('odejście z projektu i ochrona ostatniego właściciela', () async {
    await call(ala, 'POST', '/api/projects/1/members', {
      'email': 'olek@example.com',
      'role': 'viewer',
    });
    expect(await status(olek, 'DELETE', '/api/projects/1/members/2'), 204);
    expect(await status(olek, 'GET', '/api/projects/1'), 404);
    expect(await status(ala, 'DELETE', '/api/projects/1/members/1'), 409);
  });

  test('nieznany adres członka to 422', () async {
    expect(
      await status(ala, 'POST', '/api/projects/1/members', {
        'email': 'nikt@example.com',
        'role': 'viewer',
      }),
      422,
    );
  });
}
