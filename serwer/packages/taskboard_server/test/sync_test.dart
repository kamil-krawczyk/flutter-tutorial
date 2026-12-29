// Plik: packages/taskboard_server/test/sync_test.dart
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shelf/shelf.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_server/taskboard_server.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

import 'client_test.dart' show clientFor;
import 'helpers.dart';

/// Klient, któremu można „wyłączyć sieć”.
class FlakyClient extends http.BaseClient {
  final http.Client inner;
  var offline = false;

  FlakyClient(this.inner);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (offline) throw http.ClientException('Brak sieci', request.url);
    return inner.send(request);
  }
}

void main() {
  late Database db;
  late TaskboardApi ala, olek;
  late FlakyClient alaNetwork;

  Future<TaskboardApi> apiFor(
    Handler handler,
    String email, {
    http.Client? client,
  }) async {
    final sessions = testSessions(db);
    final token = await loginAs(db, sessions, email: email);
    final api = TaskboardApi(
      Uri.parse('http://localhost'),
      client: client ?? clientFor(handler),
    );
    await api.tokens.write(
      TokenPair(accessToken: token, refreshToken: '-', expiresIn: 900),
    );
    return api;
  }

  setUp(() async {
    db = testDatabase();
    final handler = testHandler(db: db);
    alaNetwork = FlakyClient(clientFor(handler));
    ala = await apiFor(handler, 'ala@example.com', client: alaNetwork);
    olek = await apiFor(handler, 'olek@example.com');
    await ala.createProject(const NewProject(name: 'Dom'));
    await ala.setMember(
      1,
      const MemberRequest(email: 'olek@example.com', role: ProjectRole.editor),
    );
    await ala.createTask(1, const NewTask(title: 'Mleko')); // seq 1
  });

  Map<int, String> titles(ProjectReplica replica) => {
    for (final t in replica.tasks.values) t.id: t.title,
  };

  test('pierwsza synchronizacja: pełny stan projektu', () async {
    final replica = ProjectReplica(1);
    final report = await synchronize(ala, replica);
    expect(report.snapshot, isTrue);
    expect(titles(replica), {1: 'Mleko'});
    expect(replica.lastSeq, 1);
  });

  test('potem tylko zmiany, a usunięcie zostawia ślad', () async {
    final replica = ProjectReplica(1);
    await synchronize(ala, replica);
    await olek.createTask(1, const NewTask(title: 'Chleb')); // seq 2
    await olek.deleteTask(1); // seq 3: tombstone

    final report = await synchronize(ala, replica);
    expect((report.snapshot, report.pulled), (false, 2));
    expect(titles(replica), {2: 'Chleb'});
    expect(replica.lastSeq, 3);
  });

  test('zmiany offline trafiają na serwer po synchronizacji', () async {
    final replica = ProjectReplica(1);
    await synchronize(ala, replica);
    alaNetwork.offline = true;

    final local = replica.add(const NewTask(title: 'Ser'));
    expect(local.id, -1); // lokalny identyfikator
    replica.update(local.id, const TaskPatch(done: true));
    replica.update(1, const TaskPatch(title: 'Mleko 2%'));
    replica.update(1, const TaskPatch(done: true)); // łączy się z poprzednią
    expect(replica.pending, hasLength(3));

    await expectLater(
      synchronize(ala, replica),
      throwsA(isA<http.ClientException>()),
    );
    expect(replica.pending, hasLength(3)); // nic nie zginęło

    alaNetwork.offline = false;
    final report = await synchronize(ala, replica);
    expect(report.pushed, 3);
    expect(replica.pending, isEmpty);
    final server = (await olek.listTasks(1)).items;
    expect(
      [for (final t in server) (t.id, t.title, t.done)],
      [(1, 'Mleko 2%', true), (2, 'Ser', true)],
    );
    expect(titles(replica), {1: 'Mleko 2%', 2: 'Ser'}); // -1 zamienione na 2
  });

  test('konflikt: różne pola łączą się, to samo pole jest zgłaszane', () async {
    final replica = ProjectReplica(1);
    await synchronize(ala, replica);
    await olek.createTask(1, const NewTask(title: 'Chleb'));
    await synchronize(ala, replica);

    replica.update(1, const TaskPatch(done: true)); // Ala offline: done
    replica.update(2, const TaskPatch(title: 'Chleb razowy')); // i tytuł
    await olek.updateTask(1, const TaskPatch(title: 'Mleko owsiane'));
    await olek.updateTask(2, const TaskPatch(title: 'Bułki'));

    final report = await synchronize(ala, replica);
    expect(report.conflicts, [
      'Zadanie 2: title zmienione też przez kogoś innego; zostaje twoja wersja',
    ]);
    final server = {for (final t in (await olek.listTasks(1)).items) t.id: t};
    expect((server[1]!.title, server[1]!.done), ('Mleko owsiane', true));
    expect(server[2]!.title, 'Chleb razowy');
    expect(replica.tasks[1]!.title, 'Mleko owsiane');
  });

  test('zadanie usunięte na serwerze: zmiana przepada z komunikatem', () async {
    final replica = ProjectReplica(1);
    await synchronize(ala, replica);
    replica.update(1, const TaskPatch(done: true));
    await olek.deleteTask(1);

    final report = await synchronize(ala, replica);
    expect(report.conflicts.single, contains('usunięto na serwerze'));
    expect(replica.tasks, isEmpty);
  });

  test('usunięty dziennik: pełny stan zamiast dziury', () async {
    final replica = ProjectReplica(1);
    await synchronize(ala, replica); // lastSeq 1, widzi „Mleko”
    await olek.createTask(1, const NewTask(title: 'Chleb')); // seq 2
    await olek.deleteTask(1); // seq 3: „Mleko” usunięte
    EventLog(db).pruneThrough(3); // dziennik projektu jest teraz pusty

    final report = await synchronize(ala, replica);
    // Bez pełnego stanu Ala dalej widziałaby usunięte „Mleko”, a „Chleb”
    // nigdy by się nie pojawił.
    expect(report.snapshot, isTrue);
    expect(titles(replica), {2: 'Chleb'});
    // Następna synchronizacja jest już przyrostowa.
    expect((await synchronize(ala, replica)).snapshot, isFalse);
  });

  group('zmiany w trakcie synchronizacji', () {
    late ProjectReplica replica;
    late void Function() duringRequest;

    /// Wykonuje [duringRequest], gdy pierwsze żądanie [method] jest w drodze.
    TaskboardApi interrupted(String method) {
      var done = false;
      return TaskboardApi(
        Uri.parse('http://localhost'),
        tokens: ala.tokens,
        client: MockClient((request) async {
          if (!done && request.method == method) {
            done = true;
            duringRequest();
          }
          final copy = http.Request(request.method, request.url)
            ..headers.addAll(request.headers)
            ..bodyBytes = request.bodyBytes;
          return http.Response.fromStream(await alaNetwork.send(copy));
        }),
      );
    }

    setUp(() async {
      replica = ProjectReplica(1);
      await synchronize(ala, replica);
    });

    test('druga zmiana wysyłanego zadania nie ginie', () async {
      replica.update(1, const TaskPatch(done: true));
      duringRequest = () =>
          replica.update(1, const TaskPatch(title: 'Mleko 2%'));
      final report = await synchronize(interrupted('PATCH'), replica);
      expect(report.pushed, 2);
      expect(report.conflicts, isEmpty);
      final server = (await olek.listTasks(1)).items.single;
      expect((server.title, server.done), ('Mleko 2%', true));
      expect(replica.tasks[1]!.title, 'Mleko 2%');
    });

    test('nowe zadanie usunięte w trakcie wysyłania znika z serwera', () async {
      final local = replica.add(const NewTask(title: 'Ser'));
      duringRequest = () => replica.delete(local.id);
      await synchronize(interrupted('POST'), replica);
      expect(titles(replica), {1: 'Mleko'});
      expect((await olek.listTasks(1)).items, hasLength(1));
    });

    test('zmiana w trakcie pobierania zostaje w kopii i w kolejce', () async {
      duringRequest = () => replica
        ..add(const NewTask(title: 'Ser'))
        ..update(1, const TaskPatch(done: true));
      replica.lastSeq = null; // pełny stan zastępuje całą kopię
      await synchronize(interrupted('GET'), replica);
      expect(titles(replica), {1: 'Mleko', -1: 'Ser'});
      expect(replica.tasks[1]!.done, isTrue);
      expect(replica.pending, hasLength(2));
    });

    test('dwa wywołania naraz to jedna synchronizacja', () async {
      replica.add(const NewTask(title: 'Ser'));
      await Future.wait([synchronize(ala, replica), synchronize(ala, replica)]);
      expect((await olek.listTasks(1)).items, hasLength(2));
    });
  });

  test('odrzucone nowe zadanie nie blokuje kolejki', () async {
    final replica = ProjectReplica(1);
    await synchronize(ala, replica);
    final bad = replica.add(NewTask(title: 'x' * 1000));
    replica
      ..update(bad.id, const TaskPatch(done: true))
      ..update(1, const TaskPatch(done: true));

    final report = await synchronize(ala, replica);
    expect(report.conflicts.single, contains('serwer odrzucił nowe zadanie'));
    expect(titles(replica), {1: 'Mleko'});
    expect(replica.pending, isEmpty);
    expect((await olek.listTasks(1)).items.single.done, isTrue);
  });

  test('wiele zmian: kilka stron (hasMore)', () async {
    final replica = ProjectReplica(1);
    await synchronize(ala, replica);
    for (var i = 0; i < 520; i++) {
      await olek.createTask(1, NewTask(title: 'Zadanie $i'));
    }
    final report = await synchronize(ala, replica);
    expect(report.pulled, 520); // dwie strony: 500 + 20
    expect(replica.tasks, hasLength(521));
  });

  test('replika z kolejką przeżywa zapis do JSON', () async {
    final replica = ProjectReplica(1);
    await synchronize(ala, replica);
    replica
      ..add(const NewTask(title: 'Ser'))
      ..update(1, const TaskPatch(done: true))
      ..delete(1);
    final copy = ProjectReplica.fromJson(
      jsonDecode(jsonEncode(replica.toJson())) as Map<String, Object?>,
    );
    expect(jsonEncode(copy.toJson()), jsonEncode(replica.toJson()));
    expect(copy.add(const NewTask(title: 'Jajka')).id, -2);
  });
}
