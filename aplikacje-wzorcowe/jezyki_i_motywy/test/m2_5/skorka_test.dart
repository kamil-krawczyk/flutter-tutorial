import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jezyki_i_motywy/l10n/app_localizations.dart';
import 'package:jezyki_i_motywy/m2_5/motyw_skorki.dart';
import 'package:jezyki_i_motywy/m2_5/skorka.dart';
import 'package:jezyki_i_motywy/m2_5/wybrana_skorka.dart';
import 'package:jezyki_i_motywy/wspolne/motyw.dart';
import 'package:material_ui/material_ui.dart';

import 'pomocnicze.dart';

List<BladSkorki> bledy(Object json) =>
    switch (wczytajSkorke(jsonEncode(json))) {
      SkorkaBledna(:final bledy) => bledy,
      SkorkaPoprawna() => const [],
    };

const minimalna = {
  'format': 1,
  'id': 'test',
  'nazwa': {'en': 'Test'},
  'paleta': 'uzytkownika',
};

void main() {
  wczytajSkorkiRaz();

  test('każda skórka w assets/skorki: poprawna, nazwa w każdym języku', () {
    final pliki = Directory('assets/skorki')
        .listSync()
        .whereType<File>()
        .where((p) => p.path.endsWith('.json'));
    expect(pliki, hasLength(4));
    for (final plik in pliki) {
      final wynik = wczytajSkorke(plik.readAsStringSync());
      expect(wynik, isA<SkorkaPoprawna>(), reason: plik.path);
      final nazwy = (wynik as SkorkaPoprawna).skorka.nazwy;
      for (final jezyk in AppLocalizations.supportedLocales) {
        expect(nazwy, contains(jezyk.languageCode), reason: plik.path);
      }
    }
    for (final sciezka in sciezkiWbudowanych) {
      expect(File(sciezka).existsSync(), isTrue, reason: sciezka);
    }
  });

  test('domyślna skórka z domyślnym akcentem to motyw() z modułu 2.4', () {
    const paleta = (
      kolor: kolorZrodlowy,
      wariant: DynamicSchemeVariant.tonalSpot,
      kontrast: 0.0,
    );
    for (final jasnosc in Brightness.values) {
      expect(motywSkorki(skorka('domyslna'), paleta, jasnosc), motyw(jasnosc));
    }
  });

  test('format: brak pola i nieznana wersja zatrzymują odczyt', () {
    expect(bledy({...minimalna}..remove('format')), [
      (kod: 'brakPola', pole: 'format'),
    ]);
    expect(bledy({...minimalna, 'format': 2, 'id': 7}), [
      (kod: 'nieznanaWersja', pole: 'format'),
    ]);
    expect(wczytajSkorke('{"format": 1,'), isA<SkorkaBledna>());
    expect(bledy([1, 2]), [(kod: 'zlyJson', pole: '')]);
  });

  test('błędy: wszystkie naraz, z miejscem w pliku', () {
    expect(
      bledy({
        'format': 1,
        'nazwa': 'Test',
        'paleta': {'kolor': 'zielony', 'wariant': 'neonowy', 'kontrast': 2},
        'promienie': {'maly': -1, 'duzy': '8'},
        'gestosc': 'luzna',
        'gruboscTytulow': 650,
      }),
      [
        (kod: 'brakPola', pole: 'id'),
        (kod: 'zlyTyp', pole: 'nazwa'),
        (kod: 'zlyKolor', pole: 'paleta.kolor'),
        (kod: 'zlaWartosc', pole: 'paleta.wariant'),
        (kod: 'zlaWartosc', pole: 'paleta.kontrast'),
        (kod: 'zlaWartosc', pole: 'promienie.maly'),
        (kod: 'zlyTyp', pole: 'promienie.duzy'),
        (kod: 'zlaWartosc', pole: 'gestosc'),
        (kod: 'zlaWartosc', pole: 'gruboscTytulow'),
      ],
    );
  });

  test('role: tylko przy stałej palecie i tylko znane role', () {
    expect(
      bledy({
        ...minimalna,
        'role': {
          'jasny': {'primary': '#1B5E20'},
        },
      }),
      [(kod: 'zlaWartosc', pole: 'role')],
    );
    expect(
      bledy({
        ...minimalna,
        'paleta': {'kolor': '#2E7D32'},
        'role': {
          'jasny': {'tlo': '#FFFFFF', 'primary': '1B5E20'},
        },
      }),
      [
        (kod: 'zlaWartosc', pole: 'role.jasny.tlo'),
        (kod: 'zlyKolor', pole: 'role.jasny.primary'),
      ],
    );
  });

  test('kontrast: nieczytelna skórka jest odrzucana', () {
    // Ciemna zieleń jako primary w ciemnym motywie: tekst na niej jest
    // ciemny, a ona sama ginie na ciemnym tle.
    expect(
      bledy({
        ...minimalna,
        'paleta': {'kolor': '#2E7D32'},
        'role': {
          'ciemny': {'primary': '#1B5E20'},
        },
      }),
      [
        (kod: 'slabyKontrast', pole: 'ciemny: onPrimary / primary'),
        (kod: 'slabyKontrast', pole: 'ciemny: primary / surface'),
      ],
    );
  });

  test('liczby z JSON: 4 to int, 4.5 to double, obie przechodzą', () {
    expect(jsonDecode('4'), isA<int>());
    expect(jsonDecode('4.5'), isA<double>());
    final wynik = wczytajSkorke(
      jsonEncode({
        ...minimalna,
        'promienie': {'maly': 4, 'duzy': 4.5},
      }),
    );
    final wymiary = (wynik as SkorkaPoprawna).skorka.wymiary;
    expect((wymiary.promienMaly, wymiary.promienDuzy), (4.0, 4.5));
  });

  testWidgets('gruboscTytulow: Theme.of ma rozmiar ze skali i nową grubość', (
    tester,
  ) async {
    final marka = skorka('zielona-dolina');
    await tester.pumpWidget(
      MaterialApp(
        theme: motywSkorki(marka, marka.paleta!, Brightness.light),
        home: const SizedBox(),
      ),
    );
    final tytul = Theme.of(tester.element(find.byType(SizedBox)))
        .textTheme
        .titleLarge!;
    expect((tytul.fontSize, tytul.fontWeight), (22, FontWeight.w700));
  });

  group('pobierzSkorke', () {
    final plik = File('assets/skorki/marka.json').readAsBytesSync();
    final adres = Uri.parse('https://przyklad.test/marka.json');

    test('UTF-8 bez charset: polskie litery w nazwie', () async {
      // Serwer nie podaje kodowania: Response.body użyłoby Latin-1.
      final klient = MockClient((_) async => http.Response.bytes(plik, 200));
      final wynik = await pobierzSkorke(klient, adres);
      expect(
        (wynik as SkorkaPoprawna).skorka.nazwa('pl'),
        'Zielona Dolina (marka klienta)',
      );
      expect(http.Response.bytes(plik, 200).body, contains('Dolina'));
    });

    test('błędy pobierania', () async {
      Future<List<BladSkorki>> dla(Uri adres, http.Response odpowiedz) async =>
          switch (await pobierzSkorke(
            MockClient((_) async => odpowiedz),
            adres,
          )) {
            SkorkaBledna(:final bledy) => bledy,
            SkorkaPoprawna() => const [],
          };
      final ok = http.Response.bytes(plik, 200);
      final http1 = Uri.parse('http://przyklad.test/marka.json');
      expect(await dla(http1, ok), [(kod: 'zlyAdres', pole: '$http1')]);
      final lokalny = Uri.parse('http://localhost:8000/marka.json');
      expect(await dla(lokalny, ok), isEmpty);
      expect(await dla(adres, http.Response('', 404)), [
        (kod: 'bladSieci', pole: '$adres'),
      ]);
      final duzy = http.Response.bytes(List.filled(64 * 1024 + 1, 32), 200);
      expect(await dla(adres, duzy), [(kod: 'zaDuzy', pole: '$adres')]);
      final nieUtf8 = http.Response.bytes([0x7B, 0xFF, 0x7D], 200);
      expect(await dla(adres, nieUtf8), [(kod: 'zlyJson', pole: '$adres')]);
    });
  });
}
