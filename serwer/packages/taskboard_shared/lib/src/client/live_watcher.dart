// Plik: packages/taskboard_shared/lib/src/client/live_watcher.dart
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../live/messages.dart';
import 'taskboard_api.dart';

/// Adres kanału na żywo dla adresu serwera: http → ws, https → wss.
/// [server] to sam początek adresu (`https://host:port`): ścieżka
/// zaczynająca się od `/` zastępuje każdą, która byłaby w [server].
Uri liveUri(Uri server) => server
    .replace(scheme: server.scheme == 'https' ? 'wss' : 'ws')
    .resolve('/api/live');

/// Co obserwator projektu zgłasza aplikacji.
sealed class LiveUpdate {
  const LiveUpdate();
}

/// Połączono i nadrobiono zaległości: dane są aktualne.
final class LiveConnected extends LiveUpdate {
  final int lastSeq;
  const LiveConnected(this.lastSeq);
}

final class LiveTaskChanged extends LiveUpdate {
  final TaskChanged event;
  const LiveTaskChanged(this.event);
}

/// Zaległości są za duże albo usunięte: pobierz stan projektu przez REST.
final class LiveResyncNeeded extends LiveUpdate {
  const LiveResyncNeeded();
}

/// Połączenie zerwane; następna próba za [retryIn].
final class LiveDisconnected extends LiveUpdate {
  final Duration retryIn;
  const LiveDisconnected(this.retryIn);
}

/// Sesja się skończyła: obserwator przestaje działać, trzeba się zalogować.
final class LiveSessionEnded extends LiveUpdate {
  const LiveSessionEnded();
}

/// Serwer nie obsługuje już tej wersji aplikacji (moduł 6.1): obserwator
/// przestaje działać, trzeba zaktualizować aplikację.
final class LiveUpgradeRequired extends LiveUpdate {
  const LiveUpgradeRequired();
}

/// Projekt nie istnieje albo użytkownik nie ma (już) do niego dostępu:
/// obserwator przestaje działać.
final class LiveAccessLost extends LiveUpdate {
  const LiveAccessLost();
}

/// Obserwuje projekt na żywo: łączy się ponownie po zerwaniu połączenia
/// (z rosnącym, losowo rozrzuconym odstępem) i nadrabia przegapione
/// zdarzenia od ostatniego znanego numeru.
class LiveWatcher {
  final TaskboardApi api;
  final int projectId;
  final WebSocketChannel Function(Uri) _connect;
  final Duration initialBackoff;
  final Duration maxBackoff;
  final _random = Random();
  final _updates = StreamController<LiveUpdate>();

  /// Numer ostatniego zdarzenia, które dotarło do aplikacji.
  int? lastSeq;

  WebSocketChannel? _socket;
  var _stopped = false;
  Timer? _retryTimer;
  Completer<void>? _retry;

  LiveWatcher(
    this.api,
    this.projectId, {
    WebSocketChannel Function(Uri)? connect,
    this.initialBackoff = const Duration(milliseconds: 500),
    this.maxBackoff = const Duration(seconds: 30),
    this.lastSeq,
  }) : _connect = connect ?? WebSocketChannel.connect;

  /// Zdarzenia dla aplikacji. Obserwacja zaczyna się przy subskrypcji.
  Stream<LiveUpdate> get updates {
    if (!_updates.hasListener) unawaited(_run());
    return _updates.stream;
  }

  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    // Przerywamy czekanie na ponowną próbę: aktywny Timer nie pozwoliłby
    // programowi się zakończyć.
    _retryTimer?.cancel();
    if (_retry case final retry? when !retry.isCompleted) retry.complete();
    // Zamknięcie czeka na odpowiedź serwera, której może nie być.
    await _socket?.sink
        .close(1000)
        .timeout(const Duration(seconds: 1), onTimeout: () {});
    // Bez `await`: przyszłość z close() kończy się dopiero, gdy słuchacz
    // odbierze koniec strumienia, a wstrzymany słuchacz nie odbierze go nigdy.
    unawaited(_updates.close());
  }

  Future<void> _run() async {
    var attempt = 0;
    while (!_stopped) {
      final socket = _socket = _connect(liveUri(api.baseUrl));
      void send(ClientMessage m) => socket.sink.add(jsonEncode(m.toJson()));
      try {
        // Bez `await ready` błąd połączenia byłby nieobsłużonym wyjątkiem.
        await socket.ready;
        await for (final data in socket.stream) {
          final ServerMessage message;
          try {
            message = ServerMessage.fromJson(jsonDecode(data as String));
          } on FormatException {
            continue; // uszkodzona wiadomość nie może zatrzymać obserwacji
          }
          switch (message) {
            case Welcome():
              final tokens = await api.tokens.read();
              if (tokens == null) return _end(const LiveSessionEnded());
              send(
                Authenticate(tokens.accessToken, appVersion: api.appVersion),
              );
            case Authenticated():
              send(Subscribe(projectId, since: lastSeq));
            // Zdarzenie, które już znamy (np. z odtworzenia), pomijamy.
            case TaskChanged event when event.seq <= (lastSeq ?? 0):
              break;
            case TaskChanged event:
              lastSeq = event.seq;
              _updates.add(LiveTaskChanged(event));
            case ResyncRequired():
              _updates.add(const LiveResyncNeeded());
            case Subscribed(lastSeq: final seq):
              attempt = 0; // udane połączenie zeruje odstęp
              lastSeq = seq;
              _updates.add(LiveConnected(seq));
            case LiveError(code: 'not_found'):
              return _end(const LiveAccessLost());
            case Pong() || LiveError() || UnknownServerMessage():
              break;
          }
        }
      } on WebSocketChannelException {
        // nie udało się połączyć: spróbujemy ponownie
      }
      if (_stopped) return;
      // Ponowne łączenie nic nie da: ta wersja aplikacji jest za stara.
      if (socket.closeCode == 4426) return _end(const LiveUpgradeRequired());
      if (socket.closeCode == 4401 && !await _refreshSession()) {
        // Token odrzucony, a odświeżenie się nie udało.
        return _end(const LiveSessionEnded());
      }
      final delay = _backoff(attempt++);
      _updates.add(LiveDisconnected(delay));
      final retry = _retry = Completer<void>();
      _retryTimer = Timer(delay, retry.complete);
      await retry.future;
    }
  }

  /// Odstęp rośnie dwukrotnie z każdą próbą, do [maxBackoff], z losowym
  /// rozrzutem 50–100%: po awarii serwera tysiące telefonów nie połączą
  /// się ponownie w tej samej milisekundzie.
  Duration _backoff(int attempt) {
    final base = initialBackoff * pow(2, min(attempt, 16));
    final capped = base > maxBackoff ? maxBackoff : base;
    return capped * (0.5 + _random.nextDouble() * 0.5);
  }

  /// `false`: sesja się skończyła. Błąd sieci przy odświeżaniu jej nie
  /// kończy: obserwator spróbuje ponownie po zwykłym odstępie.
  Future<bool> _refreshSession() async {
    try {
      return await api.refreshSession();
    } on Exception {
      return true;
    }
  }

  void _end(LiveUpdate reason) {
    _updates.add(reason);
    unawaited(stop());
  }
}
