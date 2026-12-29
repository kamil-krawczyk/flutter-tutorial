// Serwer plików aplikacji jednostronicowej (SPA) na shelf i shelf_static.
// Użycie: dart run tool/serwer.dart [katalog] [port] [plik_startowy] [opcje]
//   dart run tool/serwer.dart build/web 8001
//   dart run tool/serwer.dart ../www 8001 przepisy/index.html
//   dart run tool/serwer.dart build/web 8001 --csp --izolacja
// --csp       nagłówek Content-Security-Policy (blokuje skrypty wbudowane)
// --izolacja  nagłówki COOP i COEP (zmieniają magazyn drift, moduł 2.4)
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_static/shelf_static.dart';

/// Nazwa ze skrótem z --web-content-hash: main.dart.1a2b3c4d.js, NOTICES.1a2b3c4d.
final zeSkrotem = RegExp(r'\.[0-9a-f]{8}(\.\w+)?$');

/// Polityka dla buildu z --no-web-resources-cdn: wszystko z własnego
/// źródła, kompilacja WebAssembly dozwolona, style wbudowane też.
const politykaCsp =
    "default-src 'self'; "
    "script-src 'self' 'wasm-unsafe-eval'; "
    "style-src 'self' 'unsafe-inline'; "
    "img-src 'self' data: blob:; "
    "object-src 'none'; base-uri 'self'; frame-ancestors 'none'";

/// Typy, które warto kompresować; obrazy i wideo są już skompresowane.
bool doKompresji(String? typ) =>
    typ != null &&
    (typ.startsWith('text/') ||
        typ.startsWith('font/') ||
        typ == 'application/json' ||
        typ == 'application/wasm');

/// Pliki z [katalog]; adres bez rozszerzenia dostaje [plikStartowy].
Handler utworzHandler(
  Directory katalog, {
  String plikStartowy = 'index.html',
  bool csp = false,
  bool izolacja = false,
}) {
  final pliki = createStaticHandler(
    katalog.path,
    defaultDocument: 'index.html',
  );
  Future<Response> spa(Request zapytanie) async {
    final odpowiedz = await pliki(zapytanie);
    final segmenty = zapytanie.url.pathSegments;
    final ostatni = segmenty.isEmpty ? '' : segmenty.last;
    if (odpowiedz.statusCode != 404 || ostatni.contains('.')) return odpowiedz;
    final adres = zapytanie.requestedUri.resolve('/$plikStartowy');
    return pliki(Request(zapytanie.method, adres, headers: zapytanie.headers));
  }

  return const Pipeline()
      .addMiddleware(_kompresja)
      .addMiddleware(_naglowki(csp: csp, izolacja: izolacja))
      .addHandler(spa);
}

Middleware _naglowki({required bool csp, required bool izolacja}) =>
    (handler) => (zapytanie) async {
      final odpowiedz = await handler(zapytanie);
      return odpowiedz.change(
        headers: {
          'cache-control': zeSkrotem.hasMatch(zapytanie.url.path)
              ? 'public, max-age=31536000, immutable'
              : 'no-cache',
          if (csp) 'content-security-policy': politykaCsp,
          if (izolacja) ...{
            'cross-origin-opener-policy': 'same-origin',
            'cross-origin-embedder-policy': 'credentialless',
          },
        },
      );
    };

/// gzip dla odpowiedzi 200 o typie tekstowym, gdy klient go akceptuje.
Handler _kompresja(Handler handler) => (zapytanie) async {
  final odpowiedz = await handler(zapytanie);
  final akceptuje = zapytanie.headers['accept-encoding'] ?? '';
  if (odpowiedz.statusCode != 200 ||
      !doKompresji(odpowiedz.mimeType) ||
      !akceptuje.contains('gzip')) {
    return odpowiedz;
  }
  return odpowiedz.change(
    body: gzip.encoder.bind(odpowiedz.read()),
    headers: {
      'content-encoding': 'gzip',
      'content-length': null, // długość po kompresji nie jest znana
      'accept-ranges': null, // zakresy bajtów dotyczyłyby pliku przed gzip
      'vary': 'accept-encoding',
    },
  );
};

Future<HttpServer> uruchomSerwer(
  Directory katalog,
  int port, {
  String plikStartowy = 'index.html',
  bool csp = false,
  bool izolacja = false,
  bool dziennik = false,
}) {
  var handler = utworzHandler(
    katalog,
    plikStartowy: plikStartowy,
    csp: csp,
    izolacja: izolacja,
  );
  if (dziennik) handler = logRequests().addHandler(handler);
  return shelf_io.serve(handler, InternetAddress.loopbackIPv4, port);
}

Future<void> main(List<String> argumenty) async {
  final pozycyjne = argumenty.where((a) => !a.startsWith('--')).toList();
  final katalog = Directory(pozycyjne.elementAtOrNull(0) ?? 'build/web');
  final port = int.parse(pozycyjne.elementAtOrNull(1) ?? '8001');
  await uruchomSerwer(
    katalog,
    port,
    plikStartowy: pozycyjne.elementAtOrNull(2) ?? 'index.html',
    csp: argumenty.contains('--csp'),
    izolacja: argumenty.contains('--izolacja'),
    dziennik: true,
  );
  stdout.writeln('Serwuję ${katalog.path} na http://localhost:$port');
}
