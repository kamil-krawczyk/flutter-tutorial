// Plik: packages/taskboard_shared/test/live_watcher_test.dart
import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stream_channel/stream_channel.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Gniazdo WebSocket w pamięci: test decyduje, co „przysyła serwer”
/// i kiedy połączenie się zamyka.
class FakeSocket with StreamChannelMixin<dynamic> implements WebSocketChannel {
  final _incoming = StreamController<dynamic>();
  final sent = <ClientMessage>[];
  late final _FakeSink _sink = _FakeSink(this);

  @override
  int? closeCode;
  @override
  String? closeReason;

  void serverSends(ServerMessage message) =>
      _incoming.add(jsonEncode(message.toJson()));

  void serverCloses([int? code]) {
    closeCode = code;
    unawaited(_incoming.close());
  }

  @override
  Stream<dynamic> get stream => _incoming.stream;
  @override
  WebSocketSink get sink => _sink;
  @override
  Future<void> get ready => Future.value();
  @override
  String? get protocol => null;
}

class _FakeSink implements WebSocketSink {
  final FakeSocket socket;
  _FakeSink(this.socket);

  @override
  void add(Object? data) => socket.sent.add(
    ClientMessage.fromJson(jsonDecode(data as String) as Map<String, Object?>),
  );
  @override
  Future<void> close([int? code, String? reason]) async =>
      socket.serverCloses(code);
  @override
  void addError(Object error, [StackTrace? stack]) {}
  @override
  Future<void> addStream(Stream<dynamic> stream) => stream.forEach(add);
  @override
  Future<void> get done => Future.value();
}

void main() {
  late List<FakeSocket> sockets;
  late void Function(FakeSocket) onConnect;

  LiveWatcher watcher({http.Client? client}) {
    final api = TaskboardApi(
      Uri.parse('http://localhost'),
      client: client ?? MockClient((_) async => http.Response('', 401)),
    );
    unawaited(
      api.tokens.write(
        const TokenPair(accessToken: 'a', refreshToken: 'r', expiresIn: 900),
      ),
    );
    return LiveWatcher(
      api,
      1,
      connect: (uri) {
        final socket = FakeSocket();
        sockets.add(socket);
        scheduleMicrotask(() => onConnect(socket));
        return socket;
      },
    );
  }

  setUp(() {
    sockets = [];
    onConnect = (socket) => socket.serverCloses(); // serwer leży
  });

  test('przerwy rosną dwukrotnie, z rozrzutem, do 30 s', () {
    fakeAsync((time) {
      final delays = <Duration>[];
      watcher().updates.listen((update) {
        if (update case LiveDisconnected(:final retryIn)) delays.add(retryIn);
      });
      time.elapse(const Duration(minutes: 3)); // wirtualne 3 minuty
      expect(delays.length, greaterThan(8));
      for (final (i, delay) in delays.indexed) {
        final base = Duration(milliseconds: 500) * (1 << i);
        final cap = base > const Duration(seconds: 30)
            ? const Duration(seconds: 30)
            : base;
        expect(
          delay.inMicroseconds,
          inInclusiveRange(cap.inMicroseconds ~/ 2, cap.inMicroseconds),
          reason: 'próba $i',
        );
      }
      // Po każdej nieudanej próbie przerwa; ostatnia jeszcze trwa.
      expect(sockets.length, delays.length);
    });
  });

  test('udane połączenie zeruje licznik prób', () {
    fakeAsync((time) {
      final delays = <Duration>[];
      watcher().updates.listen((update) {
        if (update case LiveDisconnected(:final retryIn)) delays.add(retryIn);
      });
      time.elapse(const Duration(seconds: 20)); // kilka nieudanych prób
      onConnect = (socket) {
        socket
          ..serverSends(const Welcome(liveProtocolVersion))
          ..serverSends(const Authenticated(1))
          ..serverSends(const Subscribed(1, lastSeq: 0))
          ..serverCloses(1000);
      };
      final before = delays.length;
      time.elapse(const Duration(seconds: 40));
      // Po udanej subskrypcji pierwsza przerwa znów ma 250–500 ms.
      expect(
        delays[before],
        lessThanOrEqualTo(const Duration(milliseconds: 500)),
      );
    });
  });

  test('4426: koniec obserwacji z prośbą o aktualizację', () {
    fakeAsync((time) {
      onConnect = (socket) {
        socket.serverSends(const Welcome(liveProtocolVersion));
        socket.serverCloses(4426);
      };
      final updates = <LiveUpdate>[];
      watcher().updates.listen(updates.add);
      time.elapse(const Duration(minutes: 1));
      expect(updates, [isA<LiveUpgradeRequired>()]);
      expect(sockets, hasLength(1)); // bez ponownych prób
    });
  });

  test('utrata dostępu do projektu: koniec obserwacji', () {
    fakeAsync((time) {
      onConnect = (socket) {
        socket
          ..serverSends(const Welcome(liveProtocolVersion))
          ..serverSends(const Authenticated(1))
          ..serverSends(const LiveError('not_found', 'Nie ma projektu 1'));
      };
      final updates = <LiveUpdate>[];
      watcher().updates.listen(updates.add);
      time.elapse(const Duration(minutes: 1));
      expect(updates, [isA<LiveAccessLost>()]);
      expect(sockets, hasLength(1));
    });
  });

  test('4401 i nieudane odświeżenie: koniec sesji', () {
    fakeAsync((time) {
      onConnect = (socket) => socket.serverCloses(4401);
      final updates = <LiveUpdate>[];
      watcher().updates.listen(updates.add);
      time.elapse(const Duration(minutes: 1));
      expect(updates, [isA<LiveSessionEnded>()]);
    });
  });

  test('4401 i brak sieci przy odświeżaniu: obserwacja trwa dalej', () {
    fakeAsync((time) {
      onConnect = (socket) => socket.serverCloses(4401);
      final updates = <LiveUpdate>[];
      watcher(
        client: MockClient((_) => throw http.ClientException('brak sieci')),
      ).updates.listen(updates.add);
      time.elapse(const Duration(seconds: 5));
      expect(updates, isNotEmpty);
      expect(updates, everyElement(isA<LiveDisconnected>()));
      expect(sockets.length, greaterThan(1));
    });
  });
}
