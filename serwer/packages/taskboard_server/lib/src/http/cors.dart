// Plik: packages/taskboard_server/lib/src/http/cors.dart
import 'package:shelf/shelf.dart';

const _allowedHeaders =
    'authorization, content-type, if-none-match, idempotency-key, '
    'x-app-version, x-request-id';
const _exposedHeaders = 'etag, location, retry-after, x-request-id';

/// CORS dla aplikacji webowych (Flutter Web) z innego originu niż API.
///
/// Tylko originy z [allowedOrigins] dostają nagłówki `access-control-*`.
/// Nie zezwalamy na ciasteczka (`allow-credentials`): API używa tokenów
/// w nagłówku `Authorization`, więc przeglądarka nie dołączy ich sama.
Middleware cors(Set<String> allowedOrigins) {
  return (Handler inner) {
    return (Request request) async {
      final origin = request.headers['origin'];
      final allowed = origin != null && allowedOrigins.contains(origin);

      // Zapytanie wstępne (preflight): przeglądarka pyta, czy może wysłać
      // właściwe żądanie. Nie niesie tokenu, więc odpowiadamy od razu,
      // zanim zadziała uwierzytelnianie.
      if (request.method == 'OPTIONS' &&
          request.headers.containsKey('access-control-request-method')) {
        return Response(
          allowed ? 204 : 403,
          headers: {
            'vary': 'origin',
            if (allowed) ...{
              'access-control-allow-origin': origin,
              'access-control-allow-methods':
                  'GET, HEAD, POST, PUT, PATCH, DELETE',
              'access-control-allow-headers': _allowedHeaders,
              'access-control-max-age': '600',
            },
          },
        );
      }

      final response = await inner(request);
      return response.change(
        headers: {
          // Odpowiedź zależy od originu: pamięci podręczne muszą to wiedzieć.
          // Dopisujemy, bo handler mógł podać własne `vary`.
          'vary': [?response.headers['vary'], 'origin'].join(', '),
          if (allowed) ...{
            'access-control-allow-origin': origin,
            'access-control-expose-headers': _exposedHeaders,
          },
        },
      );
    };
  };
}
