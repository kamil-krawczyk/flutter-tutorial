// Plik: packages/taskboard_server/lib/src/observability/request_log.dart
import 'package:shelf/shelf.dart';

import '../http/authentication.dart';
import '../http/middleware.dart';
import 'logger.dart';

/// Jedna linia logu na żądanie: metoda, ścieżka, status, czas, numer
/// żądania i adres klienta. Zastępuje `logRequests` z shelf, który pisze
/// tekst bez numeru żądania i pomija połączenia przejęte (WebSocket).
///
/// Nigdy nie logujemy nagłówków ani treści: są w nich tokeny i hasła.
Middleware requestLog(Logger log) {
  return (Handler inner) {
    return (Request request) async {
      final stopwatch = Stopwatch()..start();
      void write(int status) => log.info('request', {
        'method': request.method,
        'path': request.requestedUri.path,
        'status': status,
        'ms': stopwatch.elapsedMicroseconds / 1000,
        'requestId': request.requestId,
        'ip': request.clientAddress,
      });
      try {
        final response = await inner(request);
        write(response.statusCode);
        return response;
      } on HijackException {
        write(101); // połączenie przejęte, np. WebSocket
        rethrow;
      }
    };
  };
}
