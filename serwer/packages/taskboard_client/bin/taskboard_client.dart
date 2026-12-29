// Plik: packages/taskboard_client/bin/taskboard_client.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:taskboard_client/src/file_token_store.dart';
import 'package:taskboard_client/src/live.dart';
import 'package:taskboard_client/src/replica_file.dart';
import 'package:taskboard_client/src/sse.dart';
import 'package:taskboard_client/src/webhook_listener.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Wersja tego klienta, wysyłana w nagłówku `x-app-version` (moduł 6.1).
const clientVersion = '1.2.0';

const _usage = '''
Użycie: taskboard_client [--server URL] [--ca plik.crt]
                         [--app-version 1.0.0] <polecenie>

  health                       stan serwera
  register <e-mail>            załóż konto (hasło ze standardowego wejścia)
  verify-email <token>         potwierdź adres e-mail
  reset-request <e-mail>       poproś o link do resetu hasła
  reset-password <token>       ustaw nowe hasło (ze standardowego wejścia)
  login <e-mail> [--device=nazwa]
                               zaloguj (hasło ze standardowego wejścia)
  login-oidc <e-mail> [--idp=URL]
                               zaloguj przez lokalnego dostawcę tożsamości
  logout | logout-all          wyloguj to urządzenie | wszystkie
  sessions                     zalogowane urządzenia
  activity                     ostatnia aktywność na koncie (log audytowy)
  session-rm <sesja>           wyloguj wskazane urządzenie
  info                         wersja API i czas serwera
  projects                     lista projektów (z twoją rolą)
  members <projekt>            członkowie projektu
  member-add <projekt> <e-mail> viewer|editor|owner
                               dodaj członka albo zmień rolę
  member-rm <projekt> <użytkownik>
                               usuń członka (albo odejdź z projektu)
  project-add <nazwa>          nowy projekt
  tasks <projekt> [--done=true|false] [--q=słowa]
                               zadania projektu
  task-add <projekt> <tytuł> [--due=2026-12-24T18:00:00Z]
                               nowe zadanie
  task-done <zadanie>          oznacz jako zrobione
  task-title <zadanie> <tytuł> [--version=N]
                               zmień tytuł (z wersją: tylko jeśli aktualna)
  task-rm <zadanie>            usuń zadanie
  attachments <zadanie>        załączniki zadania
  attach <zadanie> <plik>      dołącz plik (obraz albo PDF)
  live-ping [liczba]           ping przez WebSocket i czas odpowiedzi
  watch <projekt>              zmiany zadań projektu na żywo (Ctrl+C kończy)
  events <projekt> [--since=N] to samo przez Server-Sent Events

Praca offline (lokalna kopia projektu, bez połączenia z serwerem):
  local <projekt>              zadania z kopii i liczba zmian w kolejce
  local-add <projekt> <tytuł>  nowe zadanie
  local-done <projekt> <zad.>  oznacz jako zrobione
  local-title <projekt> <zad.> <tytuł>
                               zmień tytuł
  local-rm <projekt> <zad.>    usuń zadanie
  sync <projekt>               wyślij kolejkę i pobierz zmiany innych
  Nowe zadania mają ujemne id; podawaj je po --, np. local-done 1 -- -1

Powiadomienia (moduł 6.4):
  devices                      zarejestrowane urządzenia
  device-add-file              powiadomienia do pliku na serwerze
  device-add-webhook <port>    webhook na http://localhost:<port>/hook
  device-rm <urządzenie>       wyrejestruj urządzenie
  webhook-listen <port> [--fail=N]
                               odbieraj webhooki (N pierwszych: błąd 500)''';

Future<void> main(List<String> arguments) async {
  final parser = ArgParser()
    ..addOption('server', defaultsTo: 'http://localhost:$defaultPort')
    ..addOption('ca', help: 'certyfikat CA, któremu ufamy (HTTPS)')
    // Do ćwiczeń: udajemy starszą (albo nowszą) wersję klienta.
    ..addOption('app-version', defaultsTo: clientVersion)
    ..addOption('done', allowed: ['true', 'false'])
    ..addOption('due')
    ..addOption('q')
    ..addOption('version')
    ..addOption('since')
    ..addOption('fail', defaultsTo: '0')
    ..addOption('idp', defaultsTo: 'https://localhost:9443')
    ..addOption('device', defaultsTo: 'CLI (${Platform.localHostname})');
  final ArgResults args;
  try {
    args = parser.parse(arguments);
  } on FormatException catch (e) {
    stderr.writeln('${e.message}\n\n$_usage');
    exitCode = 64; // EX_USAGE
    return;
  }

  final api = TaskboardApi(
    Uri.parse(args.option('server')!),
    client: httpClient(args.option('ca')),
    tokens: FileTokenStore.standard(),
    appVersion: args.option('app-version'),
  );
  try {
    exitCode = await run(api, args);
  } on ApiException catch (e) {
    stderr.writeln(
      e.upgradeRequired
          ? 'Ta wersja klienta (${api.appVersion}) jest za stara dla serwera. '
                'Zaktualizuj klienta.\n${e.problem.detail}'
          : 'Błąd API: $e',
    );
    exitCode = 1;
  } on FormatException catch (e) {
    stderr.writeln('Niepoprawny argument: ${e.message} (${e.source})');
    exitCode = 64; // EX_USAGE
  } on HandshakeException catch (e) {
    stderr.writeln('Błąd TLS: ${(e.osError?.message ?? e.message).trim()}');
    exitCode = 69; // EX_UNAVAILABLE
  } on WebSocketChannelException catch (e) {
    stderr.writeln('Błąd połączenia na żywo: ${e.message}');
    exitCode = 69; // EX_UNAVAILABLE
  } on http.ClientException catch (e) {
    stderr.writeln('Nie można połączyć się z serwerem: ${e.message}');
    exitCode = 69; // EX_UNAVAILABLE
  } finally {
    api.close();
  }
}

Future<int> run(TaskboardApi api, ArgResults args) async {
  switch (args.rest) {
    case ['health']:
      final health = await api.health();
      print('status=${health['status']} apiVersion=${health['apiVersion']}');
    case ['info']:
      final info = await api.info();
      final serverTime = dateFromJson(info['serverTime']);
      final skew = DateTime.now().difference(serverTime);
      print(
        'apiVersion=${info['apiVersion']} '
        'serverTime=${info['serverTime']} '
        'różnica zegarów=${skew.inMilliseconds} ms',
      );
      if (info['minAppVersion'] case final String minimum) {
        print('minimalna wersja klienta: $minimum (ta: ${api.appVersion})');
      }
    case ['register', final email]:
      final password = readPassword('Hasło: ');
      print(await api.register(Credentials(email: email, password: password)));
    case ['verify-email', final token]:
      await api.verifyEmail(token);
      print('Adres e-mail potwierdzony');
    case ['reset-request', final email]:
      await api.requestPasswordReset(email);
      print('Jeśli konto istnieje, link do resetu jest w drodze');
    case ['reset-password', final token]:
      await api.resetPassword(token, readPassword('Nowe hasło: '));
      print('Hasło zmienione');
    case ['login', final email]:
      final password = readPassword('Hasło: ');
      await api.login(
        LoginRequest(
          Credentials(email: email, password: password),
          device: args.option('device')!,
        ),
      );
      print('Zalogowano jako ${normalizeEmail(email)}');
    case ['login-oidc', final email]:
      // Prawdziwa aplikacja otworzyłaby stronę logowania dostawcy
      // (Authorization Code + PKCE). Lokalny dostawca ma skrót /dev/login.
      final idp = httpClient(args.option('ca'));
      final response = await idp.post(
        Uri.parse(args.option('idp')!).resolve('/dev/login'),
        body: jsonEncode({'email': email, 'audience': 'taskboard'}),
      );
      idp.close();
      final idToken = (jsonDecode(response.body) as Map)['id_token'] as String;
      await api.loginWithIdToken(
        OidcLoginRequest(idToken, device: args.option('device')!),
      );
      print('Zalogowano przez dostawcę tożsamości jako $email');
    case ['logout']:
      await api.logout();
      print('Wylogowano');
    case ['logout-all']:
      await api.logoutEverywhere();
      print('Wylogowano ze wszystkich urządzeń');
    case ['sessions']:
      for (final s in await api.listSessions()) {
        final mark = s.current ? '*' : ' ';
        print(
          '$mark ${s.id}\t${s.device}\tostatnio: ${dateToJson(s.lastUsedAt)}',
        );
      }
    case ['session-rm', final id]:
      await api.revokeSession(int.parse(id));
      print('Wylogowano sesję $id');
    case ['projects']:
      for (final project in await api.listProjects()) {
        print('${project.id}\t${project.name}\t(${project.role.name})');
      }
    case ['members', final projectId]:
      for (final m in await api.listMembers(int.parse(projectId))) {
        print('${m.userId}\t${m.email}\t${m.role.name}');
      }
    case ['member-add', final projectId, final email, final role]:
      final member = await api.setMember(
        int.parse(projectId),
        MemberRequest(email: email, role: ProjectRole.fromJson(role)),
      );
      print('${member.email} ma teraz rolę ${member.role.name}');
    case ['member-rm', final projectId, final userId]:
      await api.removeMember(int.parse(projectId), int.parse(userId));
      print('Usunięto użytkownika $userId z projektu $projectId');
    case ['project-add', final name]:
      final project = await api.createProject(NewProject(name: name));
      print('Utworzono projekt ${project.id}: ${project.name}');
    case ['tasks', final projectId]:
      String? cursor;
      do {
        final page = await api.listTasks(
          int.parse(projectId),
          done: switch (args.option('done')) {
            null => null,
            final done => done == 'true',
          },
          search: args.option('q'),
          cursor: cursor,
        );
        page.items.forEach(printTask);
        cursor = page.nextCursor;
      } while (cursor != null);
    case ['task-add', final projectId, final title]:
      final task = await api.createTask(
        int.parse(projectId),
        NewTask(
          title: title,
          due: switch (args.option('due')) {
            null => null,
            final due => dateFromJson(due),
          },
        ),
      );
      printTask(task);
    case ['task-done', final id]:
      printTask(
        await api.updateTask(int.parse(id), const TaskPatch(done: true)),
      );
    case ['task-title', final id, final title]:
      final version = switch (args.option('version')) {
        null => null,
        final v => int.parse(v),
      };
      printTask(
        await api.updateTask(
          int.parse(id),
          TaskPatch(title: title, version: version),
        ),
      );
    case ['task-rm', final id]:
      await api.deleteTask(int.parse(id));
      print('Usunięto zadanie $id');
    case ['attachments', final id]:
      for (final a in await api.listAttachments(int.parse(id))) {
        print('${a.name}\t${a.contentType}\t${a.size} B');
      }
    case ['attach', final id, final path]:
      final file = File(path);
      final attachment = await api.uploadAttachment(
        int.parse(id),
        file.uri.pathSegments.last,
        await file.readAsBytes(),
      );
      print('Dołączono ${attachment.name} (${attachment.size} B)');
    case ['watch', final id]:
      final projectId = int.parse(id);
      final watcher = LiveWatcher(
        api,
        projectId,
        connect: (uri) => connectLive(uri, caFile: args.option('ca')),
      );
      // Ctrl+C: zamykamy połączenie porządnie, kodem 1000.
      final sigint = ProcessSignal.sigint.watch().listen((_) => watcher.stop());
      await for (final update in watcher.updates) {
        switch (update) {
          case LiveConnected(:final lastSeq):
            print(
              'Obserwuję projekt $projectId (ostatnie zdarzenie: $lastSeq)',
            );
          case LiveTaskChanged(
            event: TaskChanged(
              :final seq,
              :final change,
              :final taskId,
              :final task,
            ),
          ):
            print(
              '#$seq ${change.name} zadanie $taskId'
              '${task == null ? '' : ': ${task.title} [${task.done ? 'x' : ' '}]'}',
            );
          case LiveResyncNeeded():
            print('Za dużo zaległości: pobieram zadania od nowa');
            final page = await api.listTasks(projectId);
            page.items.forEach(printTask);
          case LiveDisconnected(:final retryIn):
            print('Rozłączono; ponowna próba za ${retryIn.inMilliseconds} ms');
          case LiveSessionEnded():
            print('Sesja wygasła: zaloguj się ponownie');
            await sigint.cancel();
            return 1;
          case LiveAccessLost():
            print('Nie ma projektu $projectId albo nie masz do niego dostępu');
            await sigint.cancel();
            return 1;
          case LiveUpgradeRequired():
            print('Serwer wymaga nowszej wersji klienta: zaktualizuj go');
            await sigint.cancel();
            return 1;
        }
      }
      await sigint.cancel();
    case [
      'local' || 'local-add' || 'local-done' || 'local-title' || 'local-rm',
      final id,
      ...final rest,
    ]:
      final projectId = int.parse(id);
      final file = ReplicaFile(projectId);
      final replica = file.load(projectId);
      try {
        switch ([args.rest.first, ...rest]) {
          case ['local']:
            final tasks = replica.tasks.values.toList()
              ..sort((a, b) => a.id.compareTo(b.id));
            tasks.forEach(printTask);
            print(
              'W kolejce: ${replica.pending.length}, '
              'ostatnia zmiana z serwera: ${replica.lastSeq ?? '-'}',
            );
          case ['local-add', final title]:
            printTask(replica.add(NewTask(title: title)));
          case ['local-done', final task]:
            replica.update(int.parse(task), const TaskPatch(done: true));
          case ['local-title', final task, final title]:
            replica.update(int.parse(task), TaskPatch(title: title));
          case ['local-rm', final task]:
            replica.delete(int.parse(task));
          default:
            stderr.writeln(_usage);
            return 64;
        }
      } on ArgumentError catch (e) {
        stderr.writeln('Nie ma zadania ${e.invalidValue} w lokalnej kopii');
        return 1;
      }
      file.save(replica);
    case ['sync', final id]:
      final projectId = int.parse(id);
      final file = ReplicaFile(projectId);
      final replica = file.load(projectId);
      try {
        final report = await synchronize(api, replica);
        print(
          'Wysłano: ${report.pushed}, '
          '${report.snapshot ? 'pobrano pełny stan' : 'pobrano zmian: ${report.pulled}'}, '
          'ostatnia zmiana: ${replica.lastSeq}',
        );
        report.conflicts.forEach(print);
      } finally {
        file.save(replica); // także po błędzie: wysłane zmiany są już z kolejki
      }
    case ['activity']:
      for (final entry in await api.activity()) {
        print(
          '${entry['at']}  ${entry['action']}'
          '${entry['target'] == null ? '' : '  ${entry['target']}'}'
          '  z ${entry['ip'] ?? '?'}',
        );
      }
    case ['devices']:
      for (final d in await api.listDevices()) {
        print('${d.id}\t${d.kind.name}\t${d.address}');
      }
    case ['device-add-file']:
      final registered = await api.registerDevice(
        const NewDevice(kind: DeviceKind.file),
      );
      print('Zarejestrowano urządzenie ${registered.device.id} (plik)');
    case ['device-add-webhook', final port]:
      final registered = await api.registerDevice(
        NewDevice(
          kind: DeviceKind.webhook,
          address: 'http://localhost:$port/hook',
        ),
      );
      // Sekret serwer pokazuje tylko raz: zapisujemy go dla odbiornika.
      webhookSecretFile(int.parse(port)).writeAsStringSync(registered.secret);
      print(
        'Zarejestrowano urządzenie ${registered.device.id}: '
        '${registered.device.address}',
      );
    case ['device-rm', final id]:
      await api.removeDevice(int.parse(id));
      print('Usunięto urządzenie $id');
    case ['webhook-listen', final port]:
      final secretFile = webhookSecretFile(int.parse(port));
      if (!secretFile.existsSync()) {
        stderr.writeln('Brak sekretu: najpierw device-add-webhook $port');
        return 1;
      }
      await listenForWebhooks(
        int.parse(port),
        secretFile.readAsStringSync(),
        failFirst: int.parse(args.option('fail')!),
      );
    case ['events', final id]:
      final projectId = int.parse(id);
      await api.listTasks(projectId); // dostęp + ewentualne odświeżenie
      final tokens = await api.tokens.read();
      final client = httpClient(args.option('ca'));
      final request = http.Request(
        'GET',
        api.baseUrl.resolve('/api/projects/$projectId/events'),
      )..headers['authorization'] = 'Bearer ${tokens!.accessToken}';
      if (args.option('since') case final since?) {
        request.headers['last-event-id'] = since;
      }
      final response = await client.send(request);
      if (response.statusCode != 200) {
        stderr.writeln('Błąd: HTTP ${response.statusCode}');
        return 1;
      }
      print('Obserwuję projekt $projectId przez SSE');
      await for (final event in parseSse(response.stream)) {
        final message = ServerMessage.fromJson(jsonDecode(event.data));
        if (message case TaskChanged(
          :final seq,
          :final change,
          :final taskId,
        )) {
          print('#$seq ${change.name} zadanie $taskId');
        } else {
          print('${event.event}: ${event.data}');
        }
      }
      client.close();
    case ['live-ping', ...final rest]:
      final count = rest.isEmpty ? 3 : int.parse(rest.single);
      final socket = connectLive(
        liveUri(Uri.parse(args.option('server')!)),
        caFile: args.option('ca'),
      );
      final messages = StreamIterator(
        socket.stream.map(
          (m) => ServerMessage.fromJson(jsonDecode(m as String)),
        ),
      );
      await messages.moveNext();
      print('Połączono: ${messages.current.toJson()}');
      for (var id = 1; id <= count; id++) {
        final stopwatch = Stopwatch()..start();
        socket.sink.add(jsonEncode(Ping(id).toJson()));
        await messages.moveNext();
        if (messages.current case Pong(id: final pongId)) {
          print('pong $pongId: ${stopwatch.elapsedMicroseconds} µs');
        }
      }
      await socket.sink.close(1000, 'koniec');
    default:
      stderr.writeln(_usage);
      return 64; // EX_USAGE
  }
  return 0;
}

void printTask(Task task) {
  final due = task.due == null ? '' : '  (termin: ${dateToJson(task.due!)})';
  print(
    '${task.id}\t[${task.done ? 'x' : ' '}] ${task.title}$due  v${task.version}',
  );
}

/// Klient HTTP; z [caFile] ufa dodatkowo certyfikatom podpisanym przez to CA.
http.Client httpClient(String? caFile) {
  if (caFile == null) return http.Client();
  final context = SecurityContext(withTrustedRoots: true)
    ..setTrustedCertificates(caFile);
  return IOClient(HttpClient(context: context));
}

/// Czyta hasło ze standardowego wejścia. W terminalu bez echa, żeby nie
/// było widać go na ekranie ani w historii powłoki.
String readPassword(String prompt) {
  final terminal = stdin.hasTerminal;
  if (terminal) {
    stdout.write(prompt);
    stdin.echoMode = false;
  }
  try {
    return stdin.readLineSync() ?? '';
  } finally {
    if (terminal) {
      stdin.echoMode = true;
      stdout.writeln();
    }
  }
}
