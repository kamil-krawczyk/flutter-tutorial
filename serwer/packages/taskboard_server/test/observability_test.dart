// Plik: packages/taskboard_server/test/observability_test.dart
import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_server/taskboard_server.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  group('Logger', () {
    final time = DateTime.utc(2026, 12, 3, 12);
    late List<String> lines;
    Logger logger({bool json = false, Level minimum = Level.info}) =>
        Logger(json: json, minimum: minimum, write: lines.add, now: () => time);
    setUp(() => lines = []);

    test('tekst dla ludzi, JSON dla maszyn', () {
      logger().info('request', {'status': 200, 'path': '/health'});
      logger(json: true).info('request', {'status': 200, 'skip': null});
      expect(
        lines[0],
        '2026-12-03T12:00:00.000Z INFO    request status=200 path=/health',
      );
      expect(jsonDecode(lines[1]), {
        'time': '2026-12-03T12:00:00.000Z',
        'level': 'info',
        'msg': 'request',
        'status': 200, // liczba, nie tekst: da się po niej filtrować
      });
    });

    test('poziomy poniżej minimum są pomijane', () {
      logger(minimum: Level.warning)
        ..info('cisza')
        ..warning('głośno');
      expect(lines, hasLength(1));
    });

    test('wyjątek i lista w JSON', () {
      logger(json: true).error('unhandled', {
        'error': StateError('ups'),
        'applied': [1, 2],
      });
      final entry = jsonDecode(lines.single) as Map;
      expect(entry['error'], 'Bad state: ups');
      expect(entry['applied'], [1, 2]);
    });
  });

  group('z serwerem', () {
    late Database db;
    late Handler handler;
    late List<String> log;

    Future<Response> send(
      String method,
      String path, {
      String? token,
      Object? body,
    }) async => handler(
      Request(
        method,
        Uri.parse('http://localhost$path'),
        headers: {
          'authorization': ?(token == null ? null : 'Bearer $token'),
          'content-type': 'application/json',
        },
        body: body == null ? null : jsonEncode(body),
      ),
    );

    setUp(() {
      db = testDatabase();
      log = [];
      handler = testHandler(
        db: db,
        logger: Logger(json: true, write: log.add),
        readiness: Readiness(db),
      );
    });

    List<String> actions() => [
      for (final row in db.select('SELECT action FROM audit_log ORDER BY id'))
        row['action'] as String,
    ];

    test('log żądań: jedna linia JSON, bez tokenu', () async {
      final token = await loginAs(db, testSessions(db));
      await send('GET', '/api/projects', token: token);
      final entry = jsonDecode(log.single) as Map;
      expect(entry, containsPair('path', '/api/projects'));
      expect(entry, containsPair('status', 200));
      expect(entry['requestId'], hasLength(32));
      expect(log.single, isNot(contains(token)));
    });

    test('audyt logowań: udane i nieudane, z adresem e-mail i IP', () async {
      await testAccounts(db).register(
        const Credentials(
          email: 'ala@example.com',
          password: 'hasło testowe 123',
        ),
      );
      db.execute('UPDATE users SET email_verified = 1');
      Future<int> login(String password) async => (await send(
        'POST',
        '/api/auth/login',
        body: {'email': 'ala@example.com', 'password': password},
      )).statusCode;

      expect(await login('złe hasło 123'), 401);
      expect(await login('hasło testowe 123'), 200);
      final rows = db.select('SELECT * FROM audit_log ORDER BY id');
      expect(
        [for (final r in rows) r['action']],
        ['login.failed', 'login.succeeded'],
      );
      expect(rows[0]['user_id'], 1); // konto, na które próbowano

      expect(jsonDecode(rows[0]['details'] as String), {
        'email': 'ala@example.com',
      });
      expect(rows[1]['user_id'], 1);
      expect(rows[1]['request_id'], hasLength(32));
    });

    test('nieudane logowanie ze starym tokenem innego konta', () async {
      final olek = await loginAs(
        db,
        testSessions(db),
        email: 'olek@example.com',
      );
      final response = await send(
        'POST',
        '/api/auth/login',
        token: olek, // klient wysłał przy logowaniu stary token Olka
        body: {'email': 'nikt@example.com', 'password': 'hasło testowe 123'},
      );
      expect(response.statusCode, 401);
      final row = db.select('SELECT user_id, action FROM audit_log').single;
      expect((row['action'], row['user_id']), ('login.failed', null));
    });

    test('zmiany członków; GET /audit pokazuje tylko własne wpisy', () async {
      final ala = await loginAs(db, testSessions(db), email: 'ala@example.com');
      final olek = await loginAs(
        db,
        testSessions(db),
        email: 'olek@example.com',
      );
      await send('POST', '/api/projects', token: ala, body: {'name': 'Dom'});
      await send(
        'POST',
        '/api/projects/1/members',
        token: ala,
        body: {'email': 'olek@example.com', 'role': 'viewer'},
      );
      await send(
        'DELETE',
        '/api/projects/1/members/2',
        token: olek,
      ); // odchodzi
      expect(actions(), ['member.set', 'member.removed']);

      final own = await send('GET', '/api/audit', token: olek);
      final entries = jsonDecode(await own.readAsString()) as List;
      expect(entries.single, containsPair('action', 'member.removed'));
    });

    test('/ready: 200, a w trakcie zamykania 503', () async {
      final readiness = Readiness(db);
      handler = testHandler(db: db, readiness: readiness);
      expect((await send('GET', '/ready')).statusCode, 200);
      readiness.shuttingDown = true;
      final response = await send('GET', '/ready');
      expect(response.statusCode, 503);
      expect(jsonDecode(await response.readAsString()), {
        'status': 'shutting_down',
      });
      expect((await send('GET', '/health')).statusCode, 200); // proces żyje
    });
  });
}
