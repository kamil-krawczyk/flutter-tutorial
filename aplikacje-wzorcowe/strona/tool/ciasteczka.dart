// Serwer sesji w ciasteczku, tylko do sprawdzania przeglądarki (moduł 2.3).
// Użycie: dart run tool/ciasteczka.dart [port] [origin_aplikacji]
//   dart run tool/ciasteczka.dart 8081 http://localhost:8000
import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// POST /zaloguj ustawia dwa ciasteczka: `sesja` (HttpOnly) i `motyw`
/// (bez HttpOnly). GET /kto mówi, czy przyszło ciasteczko znanej sesji.
/// CORS z ciasteczkami: dokładny origin aplikacji (nie `*`)
/// i `access-control-allow-credentials: true`.
Future<HttpServer> uruchomSerwerCiasteczek(int port, String origin) async {
  final sesje = <String>{};
  final losowe = Random.secure();
  final serwer = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  serwer.listen((zapytanie) async {
    final odpowiedz = zapytanie.response;
    if (zapytanie.headers.value('origin') == origin) {
      odpowiedz.headers
        ..set('access-control-allow-origin', origin)
        ..set('access-control-allow-credentials', 'true')
        ..set('vary', 'origin');
    }
    switch ((zapytanie.method, zapytanie.uri.path)) {
      case ('POST', '/zaloguj'):
        final sesja = base64Url.encode(
          List.generate(16, (_) => losowe.nextInt(256)),
        );
        sesje.add(sesja);
        odpowiedz.statusCode = HttpStatus.noContent;
        odpowiedz.cookies
          // Konstruktor Cookie ustawia httpOnly = true sam.
          ..add(
            Cookie('sesja', sesja)
              ..path = '/'
              ..sameSite = SameSite.lax,
          )
          ..add(
            Cookie('motyw', 'ciemny')
              ..path = '/'
              ..sameSite = SameSite.lax
              ..httpOnly = false,
          );
      case ('GET', '/kto'):
        final ciasteczko = zapytanie.cookies
            .where((c) => c.name == 'sesja')
            .firstOrNull;
        odpowiedz.headers.contentType = ContentType.text;
        odpowiedz.write(
          sesje.contains(ciasteczko?.value) ? 'zalogowany' : 'anonim',
        );
      default:
        odpowiedz.statusCode = HttpStatus.notFound;
    }
    await odpowiedz.close();
  });
  return serwer;
}

Future<void> main(List<String> argumenty) async {
  final port = argumenty.isNotEmpty ? int.parse(argumenty[0]) : 8081;
  final origin = argumenty.length > 1 ? argumenty[1] : 'http://localhost:8000';
  final serwer = await uruchomSerwerCiasteczek(port, origin);
  stdout.writeln(
    'Ciasteczka: http://localhost:${serwer.port}, aplikacja: $origin',
  );
}
