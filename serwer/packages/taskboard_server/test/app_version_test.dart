// Plik: packages/taskboard_server/test/app_version_test.dart
import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:taskboard_server/src/live/live_handler.dart';
import 'package:taskboard_server/taskboard_server.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/io.dart';

import 'client_test.dart' show clientFor;
import 'helpers.dart';

void main() {
  const minimum = AppVersion(1, 2, 0);
  late Handler handler;

  setUp(() => handler = testHandler(minAppVersion: minimum));

  Future<Response> get(String path, {String? version}) async => handler(
    Request(
      'GET',
      Uri.parse('http://localhost$path'),
      headers: {appVersionHeader: ?version},
    ),
  );

  test('za stara wersja: 426 z typem upgrade-required', () async {
    final response = await get('/api/projects', version: '1.1.9');
    expect(response.statusCode, 426);
    final problem = Problem.fromJson(jsonDecode(await response.readAsString()));
    expect(problem.type, upgradeRequiredType);
    expect(problem.detail, contains('1.2.0'));
  });

  test('wersja minimalna i nowsza przechodzą dalej (tu: do 401)', () async {
    for (final version in ['1.2.0', '1.10.0', '2.0.0+99']) {
      expect((await get('/api/projects', version: version)).statusCode, 401);
    }
  });

  test('bez nagłówka przechodzi, nieczytelna wersja: 400', () async {
    expect((await get('/api/projects')).statusCode, 401);
    expect((await get('/api/projects', version: 'jutro')).statusCode, 400);
  });

  test('health i info działają dla każdej wersji', () async {
    expect((await get('/health', version: '0.1.0')).statusCode, 200);
    final info = await get('/api/info', version: '0.1.0');
    expect(jsonDecode(await info.readAsString()), {
      'apiVersion': apiVersion,
      'serverTime': isA<String>(),
      'minAppVersion': '1.2.0',
    });
  });

  test('klient z shared: nagłówek i upgradeRequired', () async {
    final old = TaskboardApi(
      Uri.parse('http://localhost'),
      client: clientFor(handler),
      appVersion: '1.0.0',
    );
    await expectLater(
      old.listProjects(),
      throwsA(
        isA<ApiException>().having((e) => e.upgradeRequired, 'upgrade', true),
      ),
    );
    final info = await old.info(); // info działa: można pokazać wymaganą wersję
    expect(info['minAppVersion'], '1.2.0');
  });

  test('kanał na żywo: za stara wersja zamyka połączenie kodem 4426', () async {
    final db = testDatabase();
    final sessions = testSessions(db);
    final repo = testRepository(db);
    final hub = LiveHub(repo, sessions, EventLog(db), minAppVersion: minimum);
    final server = await shelf_io.serve(
      testHandler(db: db, repository: repo, sessions: sessions, live: hub),
      'localhost',
      0,
    );
    addTearDown(() => server.close(force: true));
    final token = await loginAs(db, sessions);

    Future<IOWebSocketChannel> authenticate(String version) async {
      final socket = IOWebSocketChannel.connect(
        'ws://localhost:${server.port}/api/live',
      );
      socket.sink.add(
        jsonEncode(Authenticate(token, appVersion: version).toJson()),
      );
      await socket.stream.take(2).drain<void>().catchError((_) {});
      return socket;
    }

    final old = await authenticate('1.0.0');
    await old.sink.done;
    expect(old.closeCode, CloseCodes.upgradeRequired);

    final current = await authenticate('1.2.0'); // welcome + authenticated
    expect(current.closeCode, isNull);
    await current.sink.close();
  });
}
