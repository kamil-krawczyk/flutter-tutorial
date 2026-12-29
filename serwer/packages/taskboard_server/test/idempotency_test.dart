// Plik: packages/taskboard_server/test/idempotency_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_server/src/http/chaos.dart';
import 'package:taskboard_server/taskboard_server.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// „Losowość” z góry ustalona: kolejne wyniki `nextDouble`.
class ScriptedRandom implements Random {
  final List<double> values;
  ScriptedRandom(this.values);

  @override
  double nextDouble() => values.isEmpty ? 1 : values.removeAt(0);

  @override
  bool nextBool() => throw UnimplementedError();

  @override
  int nextInt(int max) => throw UnimplementedError();
}

void main() {
  late Database db;
  late SessionService sessions;
  late Handler handler;
  late String ala;

  setUp(() async {
    db = testDatabase();
    sessions = testSessions(db);
    handler = testHandler(db: db, sessions: sessions);
    ala = await loginAs(db, sessions, email: 'ala@example.com');
    await handler(_post(ala, '/api/projects', {'name': 'Dom'}));
  });

  int taskCount() =>
      db.select('SELECT count(*) AS n FROM tasks').single['n'] as int;

  test(
    'powtórzenie z tym samym kluczem: ta sama odpowiedź, jedno zadanie',
    () async {
      Request request() =>
          _post(ala, '/api/projects/1/tasks', {'title': 'Mleko'}, key: 'k-1');
      final first = await handler(request());
      final again = await handler(request());

      expect((first.statusCode, again.statusCode), (201, 201));
      expect(await again.readAsString(), await first.readAsString());
      expect(again.headers['location'], first.headers['location']);
      expect(again.headers['idempotent-replayed'], 'true');
      expect(taskCount(), 1);
    },
  );

  test('ten sam klucz z innym żądaniem: 422', () async {
    await handler(
      _post(ala, '/api/projects/1/tasks', {'title': 'Mleko'}, key: 'k-1'),
    );
    final other = await handler(
      _post(ala, '/api/projects/1/tasks', {'title': 'Chleb'}, key: 'k-1'),
    );
    expect(other.statusCode, 422);
    expect(taskCount(), 1);
  });

  test('błąd walidacji nie zajmuje klucza', () async {
    final invalid = await handler(
      _post(ala, '/api/projects/1/tasks', {'title': ''}, key: 'k-1'),
    );
    expect(invalid.statusCode, 422);
    final fixed = await handler(
      _post(ala, '/api/projects/1/tasks', {'title': 'Mleko'}, key: 'k-1'),
    );
    expect(fixed.statusCode, 201); // poprawione dane, ten sam klucz
  });

  test('klucze są osobne dla każdego użytkownika', () async {
    final olek = await loginAs(db, sessions, email: 'olek@example.com');
    await handler(
      _post(ala, '/api/projects/1/tasks', {'title': 'Mleko'}, key: 'k-1'),
    );
    final response = await handler(
      _post(olek, '/api/projects', {'name': 'Praca'}, key: 'k-1'),
    );
    expect(response.statusCode, 201); // nie odpowiedź Ali sprzed chwili
    expect(response.headers['idempotent-replayed'], isNull);
  });

  test(
    'żądanie w trakcie: 409; porzucone (po minucie): wykonuje się',
    () async {
      void reserve(DateTime at) => db.execute(
        'INSERT OR REPLACE INTO idempotency_keys '
        '(user_id, key, request_hash, created_at) VALUES (1, ?, ?, ?)',
        [
          'k-1',
          _hash('/api/projects/1/tasks', {'title': 'Mleko'}),
          at.toIso8601String(),
        ],
      );
      Request request() =>
          _post(ala, '/api/projects/1/tasks', {'title': 'Mleko'}, key: 'k-1');

      reserve(DateTime.now().toUtc());
      expect((await handler(request())).statusCode, 409);

      reserve(DateTime.now().toUtc().subtract(const Duration(minutes: 2)));
      expect((await handler(request())).statusCode, 201);
      expect(taskCount(), 1);
    },
  );

  group('zawodna sieć (chaos)', () {
    late HttpServer server;

    Future<void> serve(List<double> script) async {
      server = await shelf_io.serve(
        chaos(dropRate: 0.5, random: ScriptedRandom(script))(handler),
        'localhost',
        0,
      );
      addTearDown(() => server.close(force: true));
    }

    test('zgubiona odpowiedź + ponowienie z kluczem: jedno zadanie', () async {
      await serve([0.0]); // pierwsza odpowiedź ginie, następne dochodzą
      final api = TaskboardApi(
        Uri.parse('http://localhost:${server.port}'),
        retryDelay: const Duration(milliseconds: 10),
      );
      await api.tokens.write(
        TokenPair(accessToken: ala, refreshToken: '-', expiresIn: 900),
      );
      final task = await api.createTask(1, const NewTask(title: 'Mleko'));
      expect(task.id, 1);
      expect(taskCount(), 1);
      api.close();
    });

    test('bez klucza ponowienie tworzy duplikat', () async {
      await serve([0.0]);
      final url = Uri.parse(
        'http://localhost:${server.port}/api/projects/1/tasks',
      );
      final headers = {
        'authorization': 'Bearer $ala',
        'content-type': 'application/json',
      };
      final body = jsonEncode({'title': 'Mleko'});
      await expectLater(
        http.post(url, headers: headers, body: body),
        throwsA(isA<http.ClientException>()),
      );
      final retry = await http.post(url, headers: headers, body: body);
      expect(retry.statusCode, 201);
      expect(taskCount(), 2); // „Mleko” dwa razy
    });
  });
}

Request _post(String token, String path, Object body, {String? key}) => Request(
  'POST',
  Uri.parse('http://localhost$path'),
  headers: {
    'authorization': 'Bearer $token',
    'content-type': 'application/json',
    idempotencyKeyHeader: ?key,
  },
  body: jsonEncode(body),
);

/// Skrót, jaki middleware liczy dla żądania (do ręcznej rezerwacji klucza).
String _hash(String path, Object body) =>
    sha256.convert(utf8.encode('POST $path\n${jsonEncode(body)}')).toString();
