// Plik: packages/taskboard_server/test/integration/process_test.dart
@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/io.dart';

/// Serwer uruchomiony tak jak w produkcji: osobny proces, konfiguracja
/// ze zmiennych środowiskowych, logi w JSON, adres odczytany z logu.
class ServerProcess {
  final Process process;
  final Uri url;

  /// Wszystkie linie logu, odczytane jako JSON (moduł 8.1).
  final List<Map<String, Object?>> log;

  ServerProcess._(this.process, this.url, this.log);

  static Future<ServerProcess> start(Map<String, String> environment) async {
    final process = await Process.start(
      Platform.resolvedExecutable, // ten sam `dart`, który uruchomił testy
      ['run', 'bin/server.dart'],
      environment: {...environment, 'LOG_FORMAT': 'json'},
    );
    addTearDown(process.kill); // także gdy test się wywróci
    final log = <Map<String, Object?>>[];
    final lines = process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .map(
          (line) => (log..add(jsonDecode(line) as Map<String, Object?>)).last,
        )
        .asBroadcastStream();
    final ready = await lines
        .firstWhere((entry) => entry['msg'] == 'listening')
        .timeout(const Duration(seconds: 60));
    lines.listen(null); // reszta wyjścia też trafia do `log`
    return ServerProcess._(process, Uri.parse(ready['url'] as String), log);
  }

  List<Map<String, Object?>> entries(String msg) => [
    for (final entry in log)
      if (entry['msg'] == msg) entry,
  ];
}

void main() {
  late Directory dataDir;

  setUp(() {
    dataDir = Directory.systemTemp.createTempSync('taskboard_process');
    addTearDown(() => dataDir.deleteSync(recursive: true));
  });

  Map<String, String> environment([Map<String, String> extra = const {}]) => {
    'PORT': '0', // system wybierze wolny port, serwer go wypisze
    'DATA_DIR': dataDir.path,
    'TOKEN_SECRET': 'sekret-testowy-' * 3,
    ...extra,
  };

  test('błędna konfiguracja: kod 78 i czytelny komunikat', () async {
    final result = await Process.run(Platform.resolvedExecutable, [
      'run',
      'bin/server.dart',
    ], environment: environment({'PORT': 'osiemdziesiąt'}));
    expect(result.exitCode, 78);
    expect(result.stderr, contains('PORT musi być liczbą'));
  });

  test('prawdziwy serwer: e-mail w pliku, logowanie, dane w bazie', () async {
    final server = await ServerProcess.start(environment());
    final api = TaskboardApi(server.url);
    addTearDown(api.close);

    expect((await api.health())['status'], 'ok');
    const credentials = Credentials(
      email: 'ala@example.com',
      password: 'hasło testowe 123',
    );
    await api.register(credentials);
    // FileMailer (moduł 4.2) zapisał wiadomość w DATA_DIR/outbox.
    final mail = Directory('${dataDir.path}/outbox').listSync().single as File;
    final token = RegExp(r'token=(\S+)').firstMatch(mail.readAsStringSync())!;
    await api.verifyEmail(token[1]!);
    await api.login(const LoginRequest(credentials));
    await api.createProject(const NewProject(name: 'Dom'));

    expect(File('${dataDir.path}/taskboard.db').existsSync(), isTrue);
    expect(File('${dataDir.path}/token.secret').existsSync(), isFalse);
    expect(server.entries('migrations').single['applied'], hasLength(11));

    // Log żądań: numer żądania i status, ale żadnych tokenów ani haseł.
    final requests = server.entries('request');
    expect(requests.first['requestId'], hasLength(32));
    expect(requests.map((r) => r['status']), containsAll([200, 201, 204]));
    expect(server.log.toString(), isNot(contains('hasło testowe')));
    expect(server.log.toString(), isNot(contains('Bearer')));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test(
    'SIGTERM: porządne zamknięcie, WebSocket dostaje 4503',
    () async {
      final server = await ServerProcess.start(environment());
      final ready = await HttpClient().getUrl(server.url.resolve('/ready'));
      expect((await ready.close()).statusCode, 200);

      final socket = IOWebSocketChannel.connect(
        server.url.replace(scheme: 'ws').resolve('/api/live'),
      );
      final closed = socket.stream.drain<void>();
      await socket.ready;

      server.process.kill(ProcessSignal.sigterm);
      await closed;
      expect(socket.closeCode, 4503);
      expect(await server.process.exitCode, 0);
      expect(server.entries('shutdown').single['signal'], 'SIGTERM');
      expect(server.log.last['msg'], 'stopped');
    },
    testOn: '!windows',
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
