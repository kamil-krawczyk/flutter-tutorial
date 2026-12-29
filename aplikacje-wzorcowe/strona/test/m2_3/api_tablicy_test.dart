@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:strona/m2_3/api_tablicy.dart';

/// Serwer WebSocket w maszynie wirtualnej, który mówi protokołem /api/live
/// i wpuszcza tylko token „dobry”.
Future<HttpServer> serwerKanalu() async {
  final serwer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  serwer.listen((zapytanie) async {
    final gniazdo = await WebSocketTransformer.upgrade(zapytanie);
    gniazdo.add(jsonEncode({'type': 'welcome', 'protocolVersion': 1}));
    await for (final wiadomosc in gniazdo) {
      final json = jsonDecode(wiadomosc as String) as Map<String, Object?>;
      if (json['accessToken'] == 'dobry') {
        gniazdo.add(jsonEncode({'type': 'authenticated', 'userId': 1}));
      } else {
        await gniazdo.close(4401, 'Nieprawidłowy token');
      }
    }
  });
  return serwer;
}

void main() {
  final adres = Uri.parse('http://localhost:8080');

  test('wersja: kod i posortowane nazwy nagłówków', () async {
    final api = ApiTablicy(
      MockClient((zapytanie) async {
        expect(zapytanie.url, adres.resolve('/api/info'));
        expect(zapytanie.headers, isEmpty);
        return http.Response(
          '{}',
          200,
          headers: {'etag': 'W/"1"', 'content-type': 'application/json'},
        );
      }),
      adres: adres,
    );
    // Rekord porównuje listę przez ==, czyli tożsamość: pola osobno.
    final (:status, :naglowki) = await api.wersja();
    expect(status, 200);
    expect(naglowki, ['content-type', 'etag']);
  });

  test('token z logowania trafia do nagłówka authorization', () async {
    final wyslane = <http.Request>[];
    final api = ApiTablicy(
      MockClient((zapytanie) async {
        wyslane.add(zapytanie);
        return zapytanie.url.path == '/api/auth/login'
            ? http.Response('{"accessToken": "dobry"}', 200)
            : http.Response('[]', 200);
      }),
      adres: adres,
    );
    await api.zaloguj('ala@example.com', 'długie hasło ali');
    await api.projekty();
    expect(wyslane[0].headers['content-type'], 'application/json');
    expect(
      jsonDecode(wyslane[0].body),
      containsPair('email', 'ala@example.com'),
    );
    expect(wyslane[1].headers['authorization'], 'Bearer dobry');
  });

  group('kanał na żywo', () {
    late HttpServer serwer;
    setUp(() async => serwer = await serwerKanalu());
    tearDown(() => serwer.close(force: true));

    Future<ApiTablicy> zalogowane(String token) async {
      final api = ApiTablicy(
        MockClient(
          (_) async => http.Response('{"accessToken": "$token"}', 200),
        ),
        adres: Uri.parse('http://localhost:${serwer.port}'),
      );
      await api.zaloguj('ala@example.com', 'hasło');
      return api;
    }

    test('token idzie w wiadomości authenticate', () async {
      final api = await zalogowane('dobry');
      final typy = await api
          .naZywo()
          .map((w) => jsonDecode(w)['type'])
          .toList();
      expect(typy, ['welcome', 'authenticated']);
    });

    test('zły token: serwer zamyka kanał kodem 4401', () async {
      final api = await zalogowane('zly');
      await expectLater(
        api.naZywo().drain<void>(),
        throwsA(
          isA<KanalZamkniety>()
              .having((e) => e.kod, 'kod', 4401)
              .having((e) => e.powod, 'powod', 'Nieprawidłowy token'),
        ),
      );
    });
  });
}
