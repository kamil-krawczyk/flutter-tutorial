@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../tool/serwer.dart';

const aplikacja = 'http://localhost:8001';

void main() {
  late Directory katalog;
  late HttpServer api;
  late HttpServer serwer;
  final klient = HttpClient();

  setUp(() async {
    katalog = await Directory.systemTemp.createTemp('tablica_web');
    File('${katalog.path}/index.html').writeAsStringSync('<!DOCTYPE html>');
    File('${katalog.path}/main.dart.0a1b2c3d.js').writeAsStringSync('main();');
    // Atrapa serwera tablicy: odsyła, co do niej doszło, a kanał na żywo
    // wpuszcza tylko origin aplikacji i od razu zamyka (zły token).
    api = await shelf_io.serve(
      (Request zapytanie) {
        if (zapytanie.url.path == 'api/live') {
          if (zapytanie.headers['origin'] != aplikacja) {
            return Response.forbidden('');
          }
          return webSocketHandler((WebSocketChannel kanal, String? _) {
            kanal.sink.close(4401, 'Nieprawidłowy token');
          })(zapytanie);
        }
        return Response.ok(
          jsonEncode({
            'adres': '/${zapytanie.url}',
            'x-forwarded-for': zapytanie.headers['x-forwarded-for'],
            'origin': zapytanie.headers['origin'],
          }),
          headers: {
            'content-type': 'application/json',
            'cache-control': 'no-store',
          },
        );
      },
      InternetAddress.loopbackIPv4,
      0,
    );
    serwer = await uruchomSerwer(
      katalog,
      0,
      api: Uri.parse('http://localhost:${api.port}'),
    );
  });

  tearDown(() async {
    await serwer.close(force: true);
    await api.close(force: true);
    await katalog.delete(recursive: true);
  });

  Future<HttpClientResponse> pobierz(String sciezka) async {
    final zapytanie = await klient.getUrl(
      Uri.parse('http://localhost:${serwer.port}$sciezka'),
    );
    zapytanie.headers.set('origin', aplikacja);
    return zapytanie.close();
  }

  test('adres z językiem: index.html; skrót: rok; bez COOP i COEP', () async {
    final strona = await pobierz('/pl/projekty/1?zadanie=3');
    expect(strona.statusCode, 200);
    expect(strona.headers.contentType?.mimeType, 'text/html');
    expect(strona.headers.value('cache-control'), 'no-cache');
    expect(strona.headers.value('cross-origin-opener-policy'), isNull);
    expect(strona.headers.value('cross-origin-embedder-policy'), isNull);
    await strona.drain<void>();

    final program = await pobierz('/main.dart.0a1b2c3d.js');
    expect(
      program.headers.value('cache-control'),
      'public, max-age=31536000, immutable',
    );
    await program.drain<void>();
  });

  test(
    'API przez proxy: adres, origin i adres klienta, nagłówki bez zmian',
    () async {
      final odpowiedz = await pobierz('/api/projects?strona=2');
      expect(odpowiedz.statusCode, 200);
      // Pamięć podręczną odpowiedzi API ustala serwer tablicy, nie ten.
      expect(odpowiedz.headers.value('cache-control'), 'no-store');
      expect(odpowiedz.headers.value('via'), contains('tablica'));
      final tresc = jsonDecode(await utf8.decodeStream(odpowiedz));
      expect(tresc, {
        'adres': '/api/projects?strona=2',
        'x-forwarded-for': '127.0.0.1',
        'origin': aplikacja,
      });
    },
  );

  test('kanał na żywo: kod zamknięcia przechodzi, zły origin to 403', () async {
    final adres = Uri.parse('ws://localhost:${serwer.port}/api/live');
    final kanal = IOWebSocketChannel.connect(
      adres,
      headers: {'origin': aplikacja},
    );
    await kanal.stream.drain<void>();
    expect(kanal.closeCode, 4401);
    expect(kanal.closeReason, 'Nieprawidłowy token');

    final obcy = IOWebSocketChannel.connect(
      adres,
      headers: {'origin': 'http://127.0.0.1:8001'},
    );
    await expectLater(
      obcy.ready,
      throwsA(
        isA<WebSocketChannelException>().having(
          (e) => e.message,
          'message',
          contains('was not upgraded to websocket, HTTP status code: 403'),
        ),
      ),
    );
  });
}
