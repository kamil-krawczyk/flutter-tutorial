// Plik: packages/taskboard_app/test/app_test.dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
// `Page` z Fluttera (nawigacja) koliduje z naszym `Page` (stronicowanie).
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:stream_channel/stream_channel.dart';
import 'package:taskboard_app/src/app.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Kanał na żywo w pamięci, który odgrywa serwer: welcome, authenticated,
/// subscribed. Test dokłada zdarzenia przez [serverSends].
class FakeLiveServer
    with StreamChannelMixin<dynamic>
    implements WebSocketChannel {
  final _toClient = StreamController<dynamic>();
  late final WebSocketSink _sink = _Sink(this);

  FakeLiveServer() {
    serverSends(const Welcome(liveProtocolVersion));
  }

  void serverSends(ServerMessage message) =>
      _toClient.add(jsonEncode(message.toJson()));

  void _fromClient(ClientMessage message) => switch (message) {
    Authenticate() => serverSends(const Authenticated(1)),
    Subscribe(:final projectId) => serverSends(
      Subscribed(projectId, lastSeq: 1),
    ),
    _ => null,
  };

  @override
  Stream<dynamic> get stream => _toClient.stream;
  @override
  WebSocketSink get sink => _sink;
  @override
  Future<void> get ready => Future.value();
  @override
  int? get closeCode => null;
  @override
  String? get closeReason => null;
  @override
  String? get protocol => null;
}

class _Sink implements WebSocketSink {
  final FakeLiveServer server;
  _Sink(this.server);

  @override
  void add(Object? data) => server._fromClient(
    ClientMessage.fromJson(jsonDecode(data as String) as Map<String, Object?>),
  );
  @override
  Future<void> close([int? code, String? reason]) async =>
      server._toClient.close();
  @override
  void addError(Object error, [StackTrace? stack]) {}
  @override
  Future<void> addStream(Stream<dynamic> stream) => stream.forEach(add);
  @override
  Future<void> get done => Future.value();
}

final _created = DateTime.utc(2026, 12, 3);
Task _task(int id, String title, {bool done = false, int version = 1}) => Task(
  id: id,
  projectId: 1,
  title: title,
  done: done,
  due: null,
  version: version,
  updatedAt: _created,
);

/// Serwer HTTP w pamięci z kilkoma endpointami i licznikiem wersji.
/// [beforeTasks] pozwala zatrzymać odpowiedź z listą zadań.
http.Client fakeServer({int? statusForEverything, Future<void>? beforeTasks}) {
  var milk = _task(1, 'Mleko');
  return MockClient((request) async {
    http.Response json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    http.Response problem(
      int status,
      String title, {
      String type = 'about:blank',
    }) => http.Response(
      jsonEncode(Problem(type: type, title: title, status: status).toJson()),
      status,
      // Jak prawdziwy serwer: z charset. Bez niego http.Response koduje
      // treść jako Latin-1 i „ł” kończy się wyjątkiem.
      headers: {'content-type': '$problemContentType; charset=utf-8'},
    );
    if (statusForEverything == 426) {
      return problem(
        426,
        'Wymagana aktualizacja aplikacji',
        type: upgradeRequiredType,
      );
    }
    return switch ((request.method, request.url.path)) {
      ('POST', '/api/auth/login') =>
        (jsonDecode(request.body) as Map)['password'] == 'dobre hasło 123'
            ? json(
                const TokenPair(
                  accessToken: 'a',
                  refreshToken: 'r',
                  expiresIn: 900,
                ).toJson(),
              )
            : problem(401, 'Zły e-mail lub hasło'),
      ('GET', '/api/projects') => json([
        Project(
          id: 1,
          name: 'Dom',
          createdAt: _created,
          role: ProjectRole.owner,
        ).toJson(),
      ]),
      ('GET', '/api/projects/1/tasks') => await () async {
        final page = Page(items: [milk], nextCursor: null);
        await beforeTasks;
        return json(page.toJson((t) => t.toJson()));
      }(),
      ('PATCH', '/api/tasks/1') =>
        (jsonDecode(request.body) as Map)['version'] == milk.version
            ? json((milk = _task(1, 'Mleko', done: true, version: 2)).toJson())
            : problem(409, 'Konflikt wersji'),
      _ => problem(404, 'Nie ma'),
    };
  });
}

void main() {
  late FakeLiveServer live;

  Widget app(http.Client client, {String? appVersion}) => TaskboardApp(
    api: TaskboardApi(
      Uri.parse('https://localhost:8443'),
      client: client,
      appVersion: appVersion,
    ),
    connect: (_) => live = FakeLiveServer(),
  );

  Future<void> logIn(WidgetTester tester, String password) async {
    await tester.enterText(find.byKey(const Key('email')), 'ala@example.com');
    await tester.enterText(find.byKey(const Key('password')), password);
    await tester.tap(find.text('Zaloguj'));
    await tester.pumpAndSettle();
  }

  testWidgets('logowanie, projekty, zadania i zmiana na żywo', (tester) async {
    await tester.pumpWidget(app(fakeServer()));
    await logIn(tester, 'złe hasło 123');
    expect(find.text('Zły e-mail lub hasło'), findsOneWidget);

    await logIn(tester, 'dobre hasło 123');
    expect(find.text('Dom'), findsOneWidget);
    expect(find.text('rola: owner'), findsOneWidget);

    await tester.tap(find.text('Dom'));
    await tester.pumpAndSettle();
    expect(find.text('Mleko'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_done), findsOneWidget); // na żywo

    // Olek dodaje zadanie na innym urządzeniu: przychodzi przez kanał.
    live.serverSends(
      TaskChanged(
        seq: 2,
        projectId: 1,
        change: TaskChange.created,
        taskId: 2,
        task: _task(2, 'Chleb'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Chleb'), findsOneWidget);

    // Odznaczenie z wersją (moduł 3.4).
    await tester.tap(find.text('Mleko'));
    await tester.pumpAndSettle();
    final milk = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, 'Mleko'),
    );
    expect(milk.value, isTrue);

    await tester.pumpWidget(const SizedBox()); // zamyka ekran i kanał
  });

  testWidgets('starsza wersja z kanału nie nadpisuje nowszej', (tester) async {
    await tester.pumpWidget(app(fakeServer()));
    await logIn(tester, 'dobre hasło 123');
    await tester.tap(find.text('Dom'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mleko')); // v2, zrobione
    await tester.pumpAndSettle();

    // Spóźnione zdarzenie z wersją 1 (np. z nadrabiania).
    live.serverSends(
      TaskChanged(
        seq: 2,
        projectId: 1,
        change: TaskChange.updated,
        taskId: 1,
        task: _task(1, 'Mleko'),
      ),
    );
    await tester.pumpAndSettle();
    final milk = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, 'Mleko'),
    );
    expect(milk.value, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('zmiana w trakcie pobierania listy nie ginie', (tester) async {
    final answer = Completer<void>();
    await tester.pumpWidget(app(fakeServer(beforeTasks: answer.future)));
    await logIn(tester, 'dobre hasło 123');
    await tester.tap(find.text('Dom'));
    await tester.pumpAndSettle();
    live.serverSends(
      TaskChanged(
        seq: 2,
        projectId: 1,
        change: TaskChange.created,
        taskId: 2,
        task: _task(2, 'Chleb'),
      ),
    );
    await tester.pump();
    answer.complete(); // lista powstała przed dodaniem „Chleba”
    await tester.pumpAndSettle();
    expect(find.text('Mleko'), findsOneWidget);
    expect(find.text('Chleb'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('utrata dostępu: powrót do listy projektów', (tester) async {
    await tester.pumpWidget(app(fakeServer()));
    await logIn(tester, 'dobre hasło 123');
    await tester.tap(find.text('Dom'));
    await tester.pumpAndSettle();
    live.serverSends(const LiveError('not_found', 'Nie ma projektu 1'));
    await tester.pumpAndSettle();
    expect(find.text('Nie masz dostępu do tego projektu'), findsOneWidget);
    expect(find.text('Mleko'), findsNothing);
  });

  testWidgets('za stara aplikacja: okno z prośbą o aktualizację', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(fakeServer(statusForEverything: 426), appVersion: '1.0.0'),
    );
    await logIn(tester, 'dobre hasło 123');
    expect(find.text('Wymagana aktualizacja'), findsOneWidget);
  });
}
