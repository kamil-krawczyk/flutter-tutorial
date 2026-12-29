@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/ciasteczka.dart';

void main() {
  const origin = 'http://localhost:8000';
  late HttpServer serwer;
  final klient = HttpClient();

  setUp(() async => serwer = await uruchomSerwerCiasteczek(0, origin));
  tearDown(() => serwer.close(force: true));

  Future<HttpClientResponse> wyslij(
    String metoda,
    String sciezka, {
    String origin = origin,
    List<Cookie> ciasteczka = const [],
  }) async {
    final zapytanie = await klient.open(
      metoda,
      'localhost',
      serwer.port,
      sciezka,
    );
    zapytanie.headers.set('origin', origin);
    zapytanie.cookies.addAll(ciasteczka);
    return zapytanie.close();
  }

  test('logowanie ustawia sesję z HttpOnly i motyw bez HttpOnly', () async {
    final odpowiedz = await wyslij('POST', '/zaloguj');
    expect(odpowiedz.statusCode, 204);
    final naglowki = odpowiedz.headers['set-cookie']!;
    expect(
      naglowki[0],
      matches(RegExp(r'^sesja=\S+; Path=/; HttpOnly; SameSite=Lax$')),
    );
    expect(naglowki[1], 'motyw=ciemny; Path=/; SameSite=Lax');
    expect(odpowiedz.headers.value('access-control-allow-origin'), origin);
    expect(odpowiedz.headers.value('access-control-allow-credentials'), 'true');
  });

  test('obcy origin nie dostaje nagłówków CORS', () async {
    final odpowiedz = await wyslij(
      'POST',
      '/zaloguj',
      origin: 'http://127.0.0.1:8000',
    );
    expect(odpowiedz.headers.value('access-control-allow-origin'), isNull);
    expect(odpowiedz.headers.value('access-control-allow-credentials'), isNull);
  });

  test('kto: z ciasteczkiem sesji zalogowany, bez niego anonim', () async {
    final sesja = (await wyslij(
      'POST',
      '/zaloguj',
    )).cookies.firstWhere((c) => c.name == 'sesja');
    final z = await wyslij(
      'GET',
      '/kto',
      ciasteczka: [Cookie('sesja', sesja.value)],
    );
    expect(await z.transform(systemEncoding.decoder).join(), 'zalogowany');
    final bez = await wyslij('GET', '/kto');
    expect(await bez.transform(systemEncoding.decoder).join(), 'anonim');
  });
}
