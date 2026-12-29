// Plik: packages/taskboard_server/lib/src/live/hub.dart
import 'dart:async';
import 'dart:convert';

import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../auth/sessions.dart';
import '../data/repository.dart';
import 'event_log.dart';
import 'live_handler.dart' show CloseCodes;

/// Jedno połączenie kanału na żywo i jego stan: WebSocket albo strumień
/// SSE (moduł 5.5). Centrum nie musi wiedzieć, którym z nich wysyła.
class _Connection {
  final void Function(ServerMessage) _send;
  final void Function(int code, String reason) _close;
  AuthUser? user;
  final projects = <int>{};
  Timer? authTimer;
  var _closed = false;

  /// Strumień SSE obserwuje jeden projekt: bez niego nie ma po co trwać.
  final bool endsWithLastProject;

  _Connection(this._send, this._close, {this.endsWithLastProject = false});

  _Connection.socket(WebSocketChannel socket)
    : this(
        (message) => socket.sink.add(jsonEncode(message.toJson())),
        (code, reason) => socket.sink.close(code, reason),
      );

  /// Po zamknięciu nic nie wysyła: `publish` mógł wybrać to połączenie,
  /// zanim zostało zamknięte, a zapis do zamkniętego ujścia rzuca błąd.
  void send(ServerMessage message) {
    if (!_closed) _send(message);
  }

  void close(int code, String reason) {
    if (_closed) return;
    _closed = true;
    authTimer?.cancel();
    _close(code, reason);
  }
}

/// Centrum kanału na żywo: połączenia, uwierzytelnianie, subskrypcje
/// projektów i rozsyłanie zmian.
class LiveHub {
  final TaskboardRepository _repo;
  final SessionService _sessions;
  final EventLog events;
  final Duration authTimeout;

  /// Najdłuższa przyjmowana wiadomość (w znakach). Wiadomości klienta mają
  /// po kilkaset; dłuższa to błąd albo próba zajęcia pamięci.
  static const maxMessageLength = 16 * 1024;

  /// Najstarsza obsługiwana wersja aplikacji (moduł 6.1).
  final AppVersion? minAppVersion;
  final _connections = <_Connection>{};

  LiveHub(
    this._repo,
    this._sessions,
    this.events, {
    this.authTimeout = const Duration(seconds: 5),
    this.minAppVersion,
  });

  int get connectionCount => _connections.length;

  /// Obsługuje nowe połączenie WebSocket.
  void accept(WebSocketChannel socket) {
    final connection = _Connection.socket(socket);
    _connections.add(connection);
    connection.send(const Welcome(liveProtocolVersion));
    // Kto nie przedstawi się w czasie, zostaje rozłączony: niezalogowane
    // połączenia nie mogą wisieć w nieskończoność.
    connection.authTimer = Timer(authTimeout, () {
      if (connection.user == null) {
        connection.close(CloseCodes.authTimeout, 'Brak uwierzytelnienia');
      }
    });
    socket.stream.listen(
      (data) => _onMessage(connection, data),
      onDone: () {
        connection.authTimer?.cancel();
        _connections.remove(connection);
      },
      onError: (Object _) {}, // zerwane połączenie: onDone posprząta
    );
  }

  Future<void> _onMessage(_Connection connection, Object? data) async {
    if (data is String && data.length > maxMessageLength) {
      connection.close(CloseCodes.invalidMessage, 'Za długa wiadomość');
      return;
    }
    final ClientMessage message;
    try {
      if (data is! String) throw const FormatException('Oczekiwano tekstu');
      message = ClientMessage.fromJson(jsonDecode(data));
    } on FormatException catch (e) {
      connection.send(LiveError('bad_message', e.message));
      return;
    }

    final user = connection.user;
    switch (message) {
      case Ping(:final id):
        connection.send(Pong(id));
      case Authenticate(:final accessToken, :final appVersion):
        if (!_versionAccepted(appVersion)) {
          connection.close(CloseCodes.upgradeRequired, 'Zaktualizuj aplikację');
          return;
        }
        final authenticated = _sessions.authenticate(accessToken);
        if (authenticated == null) {
          connection.close(CloseCodes.unauthorized, 'Nieprawidłowy token');
          return;
        }
        connection
          ..user = authenticated
          ..authTimer?.cancel();
        connection.send(Authenticated(authenticated.userId));
      case Subscribe() || Unsubscribe() when user == null:
        connection.close(CloseCodes.unauthorized, 'Najpierw authenticate');
      case Subscribe(:final projectId, :final since):
        if (await _repo.roleFor(projectId, user!.userId) == null) {
          // Jak w REST: cudzy projekt wygląda jak nieistniejący.
          connection.send(LiveError('not_found', 'Nie ma projektu $projectId'));
          return;
        }
        // Od tego miejsca do końca gałęzi nie ma `await`: nowe zdarzenie
        // nie wejdzie między odtworzenie zaległych a dopisanie subskrypcji,
        // więc nic nie zginie i nic nie przyjdzie dwa razy.
        connection.projects.add(projectId);
        if (since case final since?) _catchUp(connection, projectId, since);
        connection.send(
          Subscribed(projectId, lastSeq: events.lastSeq(projectId)),
        );
      case Unsubscribe(:final projectId):
        connection.projects.remove(projectId);
    }
  }

  /// Jak middleware `requireAppVersion`: brak wersji jest w porządku,
  /// wersja za stara (albo nieczytelna) nie.
  bool _versionAccepted(String? text) {
    final minimum = minAppVersion;
    if (minimum == null || text == null) return true;
    final version = AppVersion.tryParse(text);
    return version != null && !(version < minimum);
  }

  /// Zdarzenia projektu dla odbiorcy spoza WebSocketu (SSE, moduł 5.5).
  /// Rolę w projekcie sprawdza wywołujący. Jak przy `subscribe`: od
  /// dopisania odbiorcy do odtworzenia zaległości nie ma `await`.
  Stream<ServerMessage> watch(AuthUser user, int projectId, {int? since}) {
    final controller = StreamController<ServerMessage>();
    final connection =
        _Connection(
            controller.add,
            (_, _) => controller.close(),
            endsWithLastProject: true,
          )
          ..user = user
          ..projects.add(projectId);
    // Wywoływane po rozłączeniu klienta (shelf anuluje subskrypcję
    // strumienia) i po zamknięciu przez centrum (po zdarzeniu „koniec”).
    controller.onCancel = () => _connections.remove(connection);
    _connections.add(connection);
    if (since case final since?) _catchUp(connection, projectId, since);
    return controller.stream;
  }

  /// Najwięcej zaległych zdarzeń odtwarzanych przy subskrypcji. Przy
  /// większej zaległości taniej pobrać stan projektu przez REST.
  static const maxCatchUp = 500;

  /// Wysyła zdarzenia o numerach większych niż [since] albo prośbę
  /// o resynchronizację, gdy części z nich już nie ma w dzienniku.
  void _catchUp(_Connection connection, int projectId, int since) {
    final missed = events.since(projectId, since, limit: maxCatchUp + 1);
    // Część dziennika po `since` została usunięta (moduł 8.3): nie wiemy,
    // co klient przegapił.
    if (!events.isComplete(since) || missed.length > maxCatchUp) {
      connection.send(ResyncRequired(projectId));
      return;
    }
    missed.forEach(connection.send);
  }

  /// Zamyka wszystkie połączenia (np. przy wyłączaniu serwera, moduł 8.1).
  void closeAll(int code, String reason) {
    for (final connection in [..._connections]) {
      connection.close(code, reason);
    }
  }

  /// Zapisuje zmianę w dzienniku i rozsyła ją subskrybentom projektu.
  Future<void> publish(
    int projectId,
    TaskChange change,
    int taskId, {
    Task? task,
  }) async {
    final event = events.append(projectId, change, taskId, task: task);
    // Odbiorców wybieramy od razu po zapisie, przed pierwszym `await`.
    // Kto zasubskrybuje później, dostanie to zdarzenie w odtworzeniu
    // zaległości; gdyby trafił też tutaj, dostałby je dwa razy.
    final recipients = [
      for (final connection in _connections)
        if (connection.projects.contains(projectId)) connection,
    ];
    for (final connection in recipients) {
      final user = connection.user!; // subskrybuje tylko uwierzytelniony
      // Uprawnienia sprawdzamy przy KAŻDYM zdarzeniu: sesja mogła się
      // skończyć, a użytkownik mógł zostać usunięty z projektu.
      if (!_sessions.isActive(user.sessionId)) {
        connection.close(CloseCodes.unauthorized, 'Sesja wygasła');
      } else if (await _repo.roleFor(projectId, user.userId) == null) {
        connection.projects.remove(projectId);
        if (connection.projects.isEmpty && connection.endsWithLastProject) {
          connection.close(CloseCodes.forbidden, 'Brak dostępu do projektu');
        } else {
          // Klient musi się dowiedzieć, że zdarzeń więcej nie będzie.
          connection.send(
            LiveError(
              'not_found',
              'Nie masz już dostępu do projektu $projectId',
            ),
          );
        }
      } else {
        connection.send(event);
      }
    }
  }

  /// Zamyka połączenia sesji (wylogowanie z jednego urządzenia).
  void closeSession(int sessionId) =>
      _closeWhere((user) => user.sessionId == sessionId);

  /// Zamyka połączenia użytkownika (wylogowanie ze wszystkich urządzeń).
  void closeUser(int userId) => _closeWhere((user) => user.userId == userId);

  void _closeWhere(bool Function(AuthUser) test) {
    for (final connection in [..._connections]) {
      if (connection.user case final user? when test(user)) {
        connection.close(CloseCodes.unauthorized, 'Wylogowano');
      }
    }
  }
}
