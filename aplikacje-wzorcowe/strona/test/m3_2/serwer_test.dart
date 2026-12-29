@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/shelf.dart';

import '../../tool/serwer.dart';

void main() {
  late Directory katalog;

  setUp(() async {
    katalog = await Directory.systemTemp.createTemp('serwer32_test');
    final pliki = {
      'index.html': '<p>start</p>',
      'main.dart.0a1b2c3d.js': 'main();' * 100,
      'flutter_bootstrap.js': 'start();',
      'version.json': '{}',
      'kuchnia.mjs': '',
      'sqlite3.wasm': '',
      'wideo.webm': '',
    };
    for (final MapEntry(:key, :value) in pliki.entries) {
      File('${katalog.path}/$key').writeAsStringSync(value);
    }
  });

  tearDown(() => katalog.delete(recursive: true));

  Future<Response> pobierz(
    String sciezka, {
    Map<String, String> naglowki = const {},
    bool csp = false,
    bool izolacja = false,
  }) async => utworzHandler(katalog, csp: csp, izolacja: izolacja)(
    Request('GET', Uri.parse('http://localhost$sciezka'), headers: naglowki),
  );

  test('typy plików', () async {
    final typy = {
      for (final plik in [
        'index.html',
        'flutter_bootstrap.js',
        'kuchnia.mjs',
        'version.json',
        'sqlite3.wasm',
        'wideo.webm',
      ])
        plik: (await pobierz('/$plik')).mimeType,
    };
    expect(typy, {
      'index.html': 'text/html',
      'flutter_bootstrap.js': 'text/javascript',
      'kuchnia.mjs': 'text/javascript',
      'version.json': 'application/json',
      'sqlite3.wasm': 'application/wasm',
      'wideo.webm': 'video/webm',
    });
  });

  test('adres aplikacji dostaje index.html, brakujący plik 404', () async {
    final przepis = await pobierz('/przepis/zupa-dyniowa');
    expect(await przepis.readAsString(), '<p>start</p>');
    expect((await pobierz('/brak.js')).statusCode, 404);
  });

  test(
    'pamięć podręczna: skrót w nazwie na rok, reszta do sprawdzenia',
    () async {
      expect(
        (await pobierz('/main.dart.0a1b2c3d.js')).headers['cache-control'],
        'public, max-age=31536000, immutable',
      );
      for (final sciezka in ['/', '/przepis/zupa', '/flutter_bootstrap.js']) {
        expect((await pobierz(sciezka)).headers['cache-control'], 'no-cache');
      }
    },
  );

  test('gzip tylko dla klienta, który go akceptuje', () async {
    final zwykla = await pobierz('/main.dart.0a1b2c3d.js');
    expect(zwykla.headers['content-encoding'], isNull);
    expect(zwykla.contentLength, 700);

    final skompresowana = await pobierz(
      '/main.dart.0a1b2c3d.js',
      naglowki: {'accept-encoding': 'gzip, deflate, br'},
    );
    expect(skompresowana.headers['content-encoding'], 'gzip');
    expect(skompresowana.headers['vary'], 'accept-encoding');
    expect(skompresowana.contentLength, isNull);
    final bajty = await skompresowana.read().expand((b) => b).toList();
    expect(bajty.length, lessThan(100));
    expect(utf8.decode(gzip.decode(bajty)), 'main();' * 100);
  });

  test('304 bez treści, gdy przeglądarka ma aktualną kopię', () async {
    final pierwsza = await pobierz('/flutter_bootstrap.js');
    final druga = await pobierz(
      '/flutter_bootstrap.js',
      naglowki: {
        'if-none-match': pierwsza.headers['etag']!,
        'accept-encoding': 'gzip',
      },
    );
    expect(druga.statusCode, 304);
    expect(druga.headers['content-encoding'], isNull);
  });

  test('CSP i izolacja tylko na życzenie', () async {
    final zwykla = await pobierz('/');
    expect(zwykla.headers['content-security-policy'], isNull);
    expect(zwykla.headers['cross-origin-opener-policy'], isNull);

    final pelna = await pobierz('/', csp: true, izolacja: true);
    expect(pelna.headers['content-security-policy'], politykaCsp);
    expect(pelna.headers['cross-origin-opener-policy'], 'same-origin');
    expect(pelna.headers['cross-origin-embedder-policy'], 'credentialless');
  });
}
