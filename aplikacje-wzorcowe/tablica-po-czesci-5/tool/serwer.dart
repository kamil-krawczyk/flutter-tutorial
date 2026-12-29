// Serwer aplikacji webowej tablicy (web 4.1): pliki z build/web jak serwer
// z modułu 3.2 i API tablicy pod tym samym originem.
// Użycie: dart run tool/serwer.dart [katalog] [port] [opcje]
//   dart run tool/serwer.dart build/web 8001 --api=http://localhost:8080
// --api=ADRES  zapytania /api/… (także kanał WebSocket /api/live) idą do
//              serwera tablicy pod ADRES; bez tej opcji tylko pliki
// --csp        nagłówek Content-Security-Policy
// COOP i COEP celowo nie: decyzja z sekcji 6 modułu 4.1 (magazyn drift).
import 'dart:async';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_proxy/shelf_proxy.dart';
import 'package:shelf_static/shelf_static.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Nazwa ze skrótem z --web-content-hash: main.dart.1a2b3c4d.js.
final zeSkrotem = RegExp(r'\.[0-9a-f]{8}(\.\w+)?$');

/// Wszystko z własnego originu, także API i kanał WebSocket (przez
/// proxy); kompilacja WebAssembly i style wbudowane dozwolone (web 3.2).
const politykaCsp =
    "default-src 'self'; "
    "script-src 'self' 'wasm-unsafe-eval'; "
    "style-src 'self' 'unsafe-inline'; "
    "img-src 'self' data: blob:; "
    "object-src 'none'; base-uri 'self'; frame-ancestors 'none'";

/// Typy, które warto kompresować; obrazy są już skompresowane.
bool doKompresji(String? typ) =>
    typ != null &&
    (typ.startsWith('text/') ||
        typ.startsWith('font/') ||
        typ == 'application/json' ||
        typ == 'application/wasm');

/// Pliki z [katalog] z regułą adresów aplikacji, a pod `/api/` (gdy podano
/// [api]) serwer tablicy.
Handler utworzHandler(Directory katalog, {Uri? api, bool csp = false}) {
  final pliki = createStaticHandler(
    katalog.path,
    defaultDocument: 'index.html',
  );
  Future<Response> spa(Request zapytanie) async {
    final odpowiedz = await pliki(zapytanie);
    final segmenty = zapytanie.url.pathSegments;
    final ostatni = segmenty.isEmpty ? '' : segmenty.last;
    if (odpowiedz.statusCode != 404 || ostatni.contains('.')) return odpowiedz;
    final adres = zapytanie.requestedUri.resolve('/index.html');
    return pliki(Request(zapytanie.method, adres, headers: zapytanie.headers));
  }

  final statyczne = const Pipeline()
      .addMiddleware(_kompresja)
      .addMiddleware(_naglowki(csp: csp))
      .addHandler(spa);
  if (api == null) return statyczne;
  final proxy = proxyHandler(api.resolve('/api/'), proxyName: 'tablica');
  final kanal = _kanalNaZywo(api);
  return (zapytanie) {
    final sciezka = zapytanie.url.path;
    if (!sciezka.startsWith('api/')) return statyczne(zapytanie);
    if (sciezka == 'api/live') return kanal(zapytanie);
    // Adres klienta dla limitów i dziennika serwera tablicy: bez tego
    // wszystkie zapytania przyszłyby od 127.0.0.1 (TRUSTED_PROXIES).
    return proxy(
      zapytanie.change(
        path: 'api/',
        headers: {'x-forwarded-for': _adresKlienta(zapytanie)},
      ),
    );
  };
}

String _adresKlienta(Request zapytanie) =>
    (zapytanie.context['shelf.io.connection_info'] as HttpConnectionInfo?)
        ?.remoteAddress
        .address ??
    '';

/// Kanał na żywo: najpierw połączenie z serwerem tablicy, z nagłówkiem
/// Origin przeglądarki (serwer sprawdza go według CORS_ORIGINS), potem
/// przejęcie połączenia przeglądarki. Odmowa serwera wraca do przeglądarki
/// tym samym kodem; kod i powód zamknięcia kanału przechodzą w obie strony.
Handler _kanalNaZywo(Uri api) => (zapytanie) async {
  final serwer = IOWebSocketChannel.connect(
    api.replace(scheme: api.scheme == 'https' ? 'wss' : 'ws', path: 'api/live'),
    headers: {'origin': ?zapytanie.headers['origin']},
  );
  try {
    await serwer.ready;
  } on WebSocketChannelException {
    return Response.forbidden('');
  }
  return webSocketHandler((WebSocketChannel przegladarka, String? _) {
    serwer.stream.listen(
      przegladarka.sink.add,
      onDone: () =>
          przegladarka.sink.close(serwer.closeCode, serwer.closeReason),
    );
    przegladarka.stream.listen(
      serwer.sink.add,
      onDone: () =>
          serwer.sink.close(przegladarka.closeCode, przegladarka.closeReason),
    );
  })(zapytanie);
};

Middleware _naglowki({required bool csp}) =>
    (handler) => (zapytanie) async {
      final odpowiedz = await handler(zapytanie);
      return odpowiedz.change(
        headers: {
          'cache-control': zeSkrotem.hasMatch(zapytanie.url.path)
              ? 'public, max-age=31536000, immutable'
              : 'no-cache',
          if (csp) 'content-security-policy': politykaCsp,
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
      'content-length': null,
      'accept-ranges': null,
      'vary': 'accept-encoding',
    },
  );
};

Future<HttpServer> uruchomSerwer(
  Directory katalog,
  int port, {
  Uri? api,
  bool csp = false,
  bool dziennik = false,
}) {
  var handler = utworzHandler(katalog, api: api, csp: csp);
  if (dziennik) handler = logRequests().addHandler(handler);
  return shelf_io.serve(handler, InternetAddress.loopbackIPv4, port);
}

Future<void> main(List<String> argumenty) async {
  final pozycyjne = argumenty.where((a) => !a.startsWith('--')).toList();
  final katalog = Directory(pozycyjne.elementAtOrNull(0) ?? 'build/web');
  final port = int.parse(pozycyjne.elementAtOrNull(1) ?? '8001');
  final api = argumenty
      .where((a) => a.startsWith('--api='))
      .map((a) => Uri.parse(a.substring('--api='.length)))
      .firstOrNull;
  await uruchomSerwer(
    katalog,
    port,
    api: api,
    csp: argumenty.contains('--csp'),
    dziennik: true,
  );
  stdout.writeln(
    'Serwuję ${katalog.path} na http://localhost:$port'
    '${api == null ? '' : ', API: $api'}',
  );
}
