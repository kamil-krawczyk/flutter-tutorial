// Plik: packages/taskboard_server/lib/src/http/limits.dart
import 'package:shelf/shelf.dart';

import 'errors.dart';

/// Odrzuca żądania z treścią większą niż [maxBytes] (`413`).
///
/// Sprawdza nagłówek `content-length`, a przy jego braku (`chunked`)
/// liczy bajty w trakcie czytania i przerywa, gdy przekroczą limit.
Middleware limitBody(int maxBytes) {
  return (Handler inner) {
    return (Request request) {
      final declared = request.contentLength;
      if (declared != null && declared > maxBytes) {
        throw PayloadTooLarge('Treść może mieć najwyżej $maxBytes bajtów');
      }
      var received = 0;
      final limited = request.read().map((chunk) {
        received += chunk.length;
        if (received > maxBytes) {
          throw PayloadTooLarge('Treść może mieć najwyżej $maxBytes bajtów');
        }
        return chunk;
      });
      return inner(request.change(body: limited));
    };
  };
}
