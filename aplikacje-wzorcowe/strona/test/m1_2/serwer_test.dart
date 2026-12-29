@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/serwer.dart';

void main() {
  late Directory korzen;
  late Directory katalog;
  late HttpServer serwer;

  setUp(() async {
    korzen = await Directory.systemTemp.createTemp('serwer_test');
    File('${korzen.path}/sekret.txt').writeAsStringSync('tajne');
    katalog = await Directory('${korzen.path}/www').create();
    File('${katalog.path}/index.html').writeAsStringSync('<p>start</p>');
    File('${katalog.path}/main.dart.wasm').writeAsBytesSync([0, 97, 115, 109]);
    serwer = await uruchomSerwer(katalog, 0);
  });

  tearDown(() async {
    await serwer.close(force: true);
    await korzen.delete(recursive: true);
  });

  /// Kod odpowiedzi, typ i treść odpowiedzi serwera na ścieżkę.
  Future<(int, String?, String)> pobierz(String sciezka) async {
    final klient = HttpClient();
    final zapytanie = await klient.open(
      'GET',
      'localhost',
      serwer.port,
      sciezka,
    );
    final odpowiedz = await zapytanie.close();
    final tresc = await odpowiedz.fold<List<int>>([], (a, b) => a..addAll(b));
    klient.close();
    return (
      odpowiedz.statusCode,
      odpowiedz.headers.contentType?.mimeType,
      String.fromCharCodes(tresc),
    );
  }

  test('adres aplikacji dostaje index.html, plik dostaje siebie', () async {
    expect(await pobierz('/'), (200, 'text/html', '<p>start</p>'));
    expect(await pobierz('/przepis/zupa-dyniowa'), (
      200,
      'text/html',
      '<p>start</p>',
    ));
    final (kod, typ, _) = await pobierz('/main.dart.wasm');
    expect((kod, typ), (200, 'application/wasm'));
  });

  test('brakujący plik to 404, a „..” nie wychodzi z katalogu', () async {
    expect((await pobierz('/main.dart.js')).$1, 404);
    expect((await pobierz('/../sekret.txt')).$1, 404);
    expect((await pobierz('/%2E%2E/sekret.txt')).$1, 404);
  });
}
