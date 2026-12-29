// Plik: packages/taskboard_server/test/integration/scenario_test.dart
@Tags(['integration'])
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:taskboard_server/src/http/chaos.dart';
import 'package:taskboard_server/taskboard_server.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

import '../helpers.dart';

/// Czeka, aż [condition] będzie prawdziwe (sprawdza co 20 ms).
Future<void> eventually(bool Function() condition, {String? reason}) async {
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) fail('Nie doczekano się: $reason');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  test('dwie osoby: na żywo i offline przez zawodną sieć', () async {
    // Ziarno w logu: nieudany przebieg da się powtórzyć z tym samym chaosem.
    final seed =
        int.tryParse(Platform.environment['CHAOS_SEED'] ?? '') ??
        Random().nextInt(1 << 32);
    printOnFailure('CHAOS_SEED=$seed');

    // --- serwer: prawdziwe składniki, baza w pamięci, chaos na żądanie ---
    final db = testDatabase();
    final mailer = MemoryMailer();
    final sessions = testSessions(db);
    final repository = testRepository(db);
    final events = EventLog(db);
    final dir = Directory.systemTemp.createTempSync('taskboard_scenario');
    addTearDown(() => dir.deleteSync(recursive: true));
    final outbox = NotificationOutbox(db);
    final dispatcher = NotificationDispatcher(outbox, {
      DeviceKind.file: FileNotifier('${dir.path}/notifications'),
    });
    final handler = testHandler(
      db: db,
      repository: repository,
      sessions: sessions,
      live: LiveHub(repository, sessions, events),
      mailer: mailer,
      notifications: outbox,
    );
    final unreliable = chaos(
      failRate: 0.1,
      dropRate: 0.2,
      random: Random(seed),
    )(handler);
    var networkIsBad = false;
    final server = await shelf_io.serve(
      (request) => (networkIsBad ? unreliable : handler)(request),
      'localhost',
      0,
    );
    addTearDown(() => server.close(force: true));
    final url = Uri.parse('http://localhost:${server.port}');

    // --- konta: rejestracja, link z e-maila, logowanie ---
    Future<TaskboardApi> signUp(String email) async {
      final api = TaskboardApi(
        url,
        retryDelay: const Duration(milliseconds: 5),
      );
      addTearDown(api.close);
      final credentials = Credentials(
        email: email,
        password: 'hasło testowe 123',
      );
      await api.register(credentials);
      final link = RegExp(r'token=(\S+)').firstMatch(mailer.sent.last.body)!;
      await api.verifyEmail(link[1]!);
      await api.login(LoginRequest(credentials));
      return api;
    }

    final ala = await signUp('ala@example.com');
    final olek = await signUp('olek@example.com');
    await ala.createProject(const NewProject(name: 'Dom'));
    await ala.setMember(
      1,
      const MemberRequest(email: 'olek@example.com', role: ProjectRole.editor),
    );
    await ala.registerDevice(const NewDevice(kind: DeviceKind.file));

    // --- Ala obserwuje projekt na żywo ---
    final watcher = LiveWatcher(
      ala,
      1,
      initialBackoff: const Duration(milliseconds: 10),
      maxBackoff: const Duration(milliseconds: 100),
    );
    addTearDown(watcher.stop);
    final seen = <TaskChanged>[];
    watcher.updates.listen((update) {
      if (update case LiveTaskChanged(:final event)) seen.add(event);
    });
    await eventually(() => watcher.lastSeq != null, reason: 'subskrypcja');

    // --- Olek pracuje offline i synchronizuje się przez zawodną sieć ---
    final replica = ProjectReplica(1);
    await synchronize(olek, replica);
    var failedSyncs = 0;
    Future<void> syncUntilDone() async {
      networkIsBad = true;
      while (true) {
        try {
          await synchronize(olek, replica);
          if (replica.pending.isEmpty) break;
        } on http.ClientException {
          failedSyncs++; // zgubiona odpowiedź: kolejka czeka na następną próbę
        } on ApiException catch (e) {
          if (e.status != 503) rethrow;
          failedSyncs++;
        }
      }
      networkIsBad = false;
    }

    for (var i = 1; i <= 15; i++) {
      replica.add(NewTask(title: 'Zadanie $i'));
    }
    await syncUntilDone();
    // Zgubione odpowiedzi na POST nie mogą dać duplikatów (moduł 6.3).
    expect((await olek.listTasks(1, limit: 100)).items, hasLength(15));
    final ids = replica.tasks.keys.toList()..sort();
    for (final id in ids.take(5)) {
      replica.update(id, const TaskPatch(done: true));
    }
    for (final id in ids.skip(10)) {
      replica.delete(id);
    }
    await syncUntilDone();
    await synchronize(olek, replica); // ostatnie pobranie, już bez chaosu
    printOnFailure('nieudanych synchronizacji: $failedSyncs');

    // --- 1. Serwer ma dokładnie stan z kopii Olka: bez duplikatów ---
    Map<int, (String, bool)> state(Iterable<Task> tasks) => {
      for (final t in tasks) t.id: (t.title, t.done),
    };
    final onServer = (await olek.listTasks(1, limit: 100)).items;
    expect(onServer, hasLength(10));
    expect(state(onServer), state(replica.tasks.values));

    // --- 2. Ala, przez kanał na żywo (z nadrabianiem), widzi to samo ---
    final lastSeq = events.lastSeq(1);
    await eventually(() => watcher.lastSeq == lastSeq, reason: 'zdarzenia');
    final aliceView = ProjectReplica(1);
    seen.forEach(aliceView.apply);
    expect(state(aliceView.tasks.values), state(onServer));

    // --- 3. Powiadomienia: każde utworzenie i usunięcie dokładnie raz ---
    await eventually(() => outbox.due().isEmpty, reason: 'powiadomienia');
    await dispatcher.stop();
    final lines = File('${dir.path}/notifications/user-1.jsonl')
        .readAsLinesSync();
    int count(String event) => lines.where((l) => l.contains(event)).length;
    expect(count('"task.created"'), 15); // idempotencja: bez duplikatów
    expect(count('"task.deleted"'), 5);
  }, timeout: const Timeout(Duration(minutes: 1)));
}
