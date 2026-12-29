// Plik: packages/taskboard_server/lib/src/http/security_headers.dart
import 'package:shelf/shelf.dart';

/// HTTP Strict Transport Security: przeglądarka, która raz zobaczy ten
/// nagłówek po HTTPS, przez [maxAge] łączy się z tym hostem wyłącznie
/// po HTTPS, nawet gdy użytkownik wpisze `http://`.
Middleware hsts({Duration maxAge = const Duration(days: 365)}) {
  final value = 'max-age=${maxAge.inSeconds}';
  return (Handler inner) {
    return (Request request) async {
      final response = await inner(request);
      return response.change(headers: {'strict-transport-security': value});
    };
  };
}

/// Handler serwera HTTP, który wszystkie żądania przekierowuje na HTTPS.
Handler redirectToHttps(int httpsPort) {
  return (Request request) {
    final target = request.requestedUri.replace(
      scheme: 'https',
      port: httpsPort,
    );
    return Response(308, headers: {'location': '$target'});
  };
}

/// Nagłówki bezpieczeństwa.
///
/// * `content-security-policy` (tylko dla JSON-a): odpowiedź API otwarta
///   w przeglądarce nie może ładować ani wykonywać niczego i nie może być
///   osadzona w ramce. Pliki statyczne (aplikacja Flutter Web)
///   potrzebują innej polityki, więc tej nie dostają.
/// * `referrer-policy`: adresy z API (z identyfikatorami) nie wyciekają
///   w nagłówku `Referer`.
/// * `x-xss-protection: 0`: wyłącza przestarzały filtr XSS przeglądarek,
///   który sam bywał źródłem luk (`HttpServer` domyślnie go włącza).
Middleware securityHeaders() {
  const always = {
    'referrer-policy': 'no-referrer',
    'x-content-type-options': 'nosniff',
    'x-xss-protection': '0',
  };
  const apiPolicy = {
    'content-security-policy': "default-src 'none'; frame-ancestors 'none'",
  };
  return (Handler inner) {
    return (Request request) async {
      final response = await inner(request);
      final type = response.mimeType ?? '';
      final isJson = type == 'application/json' || type.endsWith('+json');
      return response.change(headers: {...always, if (isJson) ...apiPolicy});
    };
  };
}
