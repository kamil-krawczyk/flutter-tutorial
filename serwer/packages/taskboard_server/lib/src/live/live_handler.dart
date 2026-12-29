// Plik: packages/taskboard_server/lib/src/live/live_handler.dart
import 'package:shelf/shelf.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../http/errors.dart';
import 'hub.dart';

/// Kody zamknięcia połączenia. Aplikacja może użyć tylko 1000 (normalne
/// zamknięcie) albo kodów 3000–4999; resztę zastrzega RFC 6455.
/// Kody 4xxx naśladują statusy HTTP, żeby łatwo je było zapamiętać.
abstract final class CloseCodes {
  static const normal = 1000;
  static const invalidMessage = 4400;
  static const unauthorized = 4401;
  static const forbidden = 4403;
  static const authTimeout = 4408;
  static const upgradeRequired = 4426;
  static const serverShutdown = 4503;
}

/// Kanał na żywo pod `/api/live`: protokół obsługuje [hub].
///
/// [pingInterval] to ping na poziomie protokołu WebSocket: wykrywa
/// zerwane połączenia (telefon bez zasięgu nie wyśle „zamykam”).
/// [allowedOrigins] (z CORS, moduł 4.6) ogranicza połączenia
/// z przeglądarek; klienci natywni nie wysyłają nagłówka `Origin`.
Handler liveHandler(
  LiveHub hub, {
  Duration pingInterval = const Duration(seconds: 20),
  Set<String> allowedOrigins = const {},
}) {
  final upgrade = webSocketHandler(
    (WebSocketChannel socket, String? _) => hub.accept(socket),
    pingInterval: pingInterval,
    allowedOrigins: allowedOrigins.isEmpty ? null : allowedOrigins,
  );

  return (Request request) {
    // Bez tego zwykłe żądanie HTTP dostałoby od shelf_web_socket stronę
    // HTML z kodem 404, a nie błąd API.
    if (request.headers['upgrade']?.toLowerCase() != 'websocket') {
      throw const BadRequest('Oczekiwano połączenia WebSocket');
    }
    return upgrade(request);
  };
}
