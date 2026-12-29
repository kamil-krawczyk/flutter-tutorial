// Bez testWidgets w tym pliku: testWidgets podmienia HttpClient
// na taki, który na każde żądanie odpowiada 400.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jezyki_i_motywy/m1_8/magazyn_tekstow.dart';
import 'package:jezyki_i_motywy/m1_8/paczka_tekstow.dart';
import 'package:jezyki_i_motywy/m1_8/serwer_tekstow.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Paczka pl w wersji [wersja] z nowym powitaniem.
String paczkaPl(int wersja) => jsonEncode({
  'format': 1,
  'jezyk': 'pl',
  'wersja': wersja,
  'teksty': {'serwerPowitanie': 'Powitanie w wersji $wersja'},
});

Future<MagazynTekstow> magazyn(http.Client klient) async => MagazynTekstow(
  adres: Uri.parse('http://localhost/teksty/v1/'),
  klient: klient,
  preferencje: await SharedPreferencesWithCache.create(
    cacheOptions: SharedPreferencesWithCacheOptions(
      allowList: MagazynTekstow.kluczePamieci,
    ),
  ),
  czasOczekiwania: const Duration(milliseconds: 200),
);

/// Klient, który na każde żądanie odpowiada [tresc] z kodem [kod].
MockClient serwer(String Function() tresc, {int kod = 200}) => MockClient(
  (zadanie) async => http.Response.bytes(
    utf8.encode(tresc()),
    kod,
    headers: {'content-type': 'application/json'},
  ),
);

void main() {
  test('pobrana paczka trafia do pamięci podręcznej', () async {
    final m = await magazyn(serwer(() => paczkaPl(3)));
    expect(m.zPamieci('pl'), isNull);
    final p = await m.pobierz('pl');
    expect((p!.wersja, p.zrodlo), (3, ZrodloPaczki.serwer));
    final z = m.zPamieci('pl')!;
    expect((z.wersja, z.zrodlo), (3, ZrodloPaczki.pamiec));
    expect(z.tekst('serwerPowitanie', const {}), 'Powitanie w wersji 3');
  });

  test('starsza wersja z serwera nie zastępuje nowszej', () async {
    var wersja = 3;
    final m = await magazyn(serwer(() => paczkaPl(wersja)));
    await m.pobierz('pl');
    wersja = 2;
    expect((await m.pobierz('pl'))!.wersja, 2);
    expect(m.zPamieci('pl')!.wersja, 3);
    wersja = 4;
    await m.pobierz('pl');
    expect(m.zPamieci('pl')!.wersja, 4);
  });

  test('błąd serwera, zły format, za długo: null i pamięć bez zmian', () async {
    final m404 = await magazyn(serwer(() => '', kod: 404));
    expect(await m404.pobierz('pl'), isNull);
    final mZly = await magazyn(serwer(() => '{"format": 2}'));
    expect(await mZly.pobierz('pl'), isNull);
    final mDuzy = await magazyn(serwer(() => ' ' * (najwiekszaPaczka + 1)));
    expect(await mDuzy.pobierz('pl'), isNull);
    final mWolny = await magazyn(
      MockClient((_) async {
        await Future<void>.delayed(const Duration(seconds: 1));
        return http.Response(paczkaPl(3), 200);
      }),
    );
    expect(await mWolny.pobierz('pl'), isNull);
    expect(mWolny.zPamieci('pl'), isNull);
  });

  test('polskie litery bez charset w nagłówku', () async {
    final m = await magazyn(
      MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(paczkaPl(1).replaceFirst('Powitanie w', 'Zażółć w')),
          200,
          headers: {'content-type': 'text/plain'},
        ),
      ),
    );
    final p = await m.pobierz('pl');
    expect(p!.tekst('serwerPowitanie', const {}), 'Zażółć w wersji 1');
  });

  group('prawdziwy serwer HTTP', () {
    late HttpServer serwer;
    final dziennik = <String>[];
    setUp(() async {
      dziennik.clear();
      serwer = await uruchomSerwerTekstow(
        Directory('serwer_tekstow'),
        dziennik: dziennik.add,
      );
    });
    tearDown(() => serwer.close(force: true));

    test('paczki z katalogu serwer_tekstow', () async {
      final klient = http.Client();
      addTearDown(klient.close);
      final m = MagazynTekstow(
        adres: Uri.parse('http://localhost:${serwer.port}/teksty/v1/'),
        klient: klient,
        preferencje: await SharedPreferencesWithCache.create(
          cacheOptions: SharedPreferencesWithCacheOptions(
            allowList: MagazynTekstow.kluczePamieci,
          ),
        ),
      );
      expect((await m.pobierz('pl'))!.wersja, 3);
      expect(await m.pobierz('ar'), isNull);
      expect(dziennik, [
        'GET /teksty/v1/pl.json 200',
        'GET /teksty/v1/ar.json 404',
      ]);
    });

    test('nagłówek CORS; poza /teksty/ nic nie wydaje', () async {
      final adres = 'http://localhost:${serwer.port}';
      final r = await http.get(Uri.parse('$adres/teksty/v1/en.json'));
      expect(r.headers['access-control-allow-origin'], '*');
      expect(r.headers['content-type'], 'application/json; charset=utf-8');
      for (final sciezka in [
        '/pubspec.yaml',
        '/teksty/v1/../../pubspec.yaml',
      ]) {
        expect((await http.get(Uri.parse('$adres$sciezka'))).statusCode, 404);
      }
    });
  });
}
