import 'dart:io';

/// Adres paczki: `/teksty/v<format>/<język>.json`.
final _sciezkaPaczki = RegExp(r'^/teksty/(v\d+/[a-z]{2,3}\.json)$');

/// Statyczny serwer paczek tekstów z katalogu [katalog]: plik
/// `katalog/v1/pl.json` pod adresem `/teksty/v1/pl.json`.
/// Port 0 wybiera wolny port. [dziennik] dostaje linię o każdym żądaniu.
Future<HttpServer> uruchomSerwerTekstow(
  Directory katalog, {
  int port = 0,
  void Function(String)? dziennik,
}) async {
  final serwer = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  serwer.listen((zadanie) async {
    final odpowiedz = zadanie.response
      // Strona aplikacji webowej ma inny port, więc i inne pochodzenie.
      ..headers.set('Access-Control-Allow-Origin', '*');
    final dopasowanie = _sciezkaPaczki.firstMatch(zadanie.uri.path);
    final plik = dopasowanie == null
        ? null
        : File('${katalog.path}/${dopasowanie.group(1)}');
    if (zadanie.method != 'GET' || plik == null || !plik.existsSync()) {
      odpowiedz.statusCode = HttpStatus.notFound;
    } else {
      odpowiedz.headers.contentType = ContentType.json;
      await odpowiedz.addStream(plik.openRead());
    }
    dziennik?.call(
      '${zadanie.method} ${zadanie.uri.path} ${odpowiedz.statusCode}',
    );
    await odpowiedz.close();
  });
  return serwer;
}
