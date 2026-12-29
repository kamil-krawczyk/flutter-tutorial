@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/ui/aplikacja.dart';
import 'package:tablica/ui/ustawienia/wyglad.dart';

import '../pomocnicze.dart';
import 'fonty.dart';
import 'pomocnicze.dart';

/// Ekrany do zdjęć: nazwa, adres i rozmiar okna.
const ekrany = [
  ('projekty', '/projekty', Size(400, 320)),
  ('zadanie', '/projekty/1?zadanie=1', Size(400, 400)),
  ('ustawienia', '/ustawienia', Size(400, 720)),
];

Future<void> porownaj(WidgetTester tester, String nazwa) async {
  await expectLater(
    find.byType(AplikacjaTablicy),
    matchesGoldenFile('$katalog/$nazwa.png'),
  );
  await rozbierz(tester);
}

void main() {
  setUpAll(wczytajFonty);

  for (final (ekran, adres, rozmiar) in ekrany) {
    for (final jezyk in ['pl', 'en', 'ar']) {
      for (final tryb in [ThemeMode.light, ThemeMode.dark]) {
        final nazwa = '${ekran}_${jezyk}_${tryb.name}';
        testWidgets(nazwa, (tester) async {
          await pokaz(
            tester,
            adres: adres,
            rozmiar: rozmiar,
            jezyk: jezyk,
            tryb: tryb,
          );
          await porownaj(tester, nazwa);
        }, skip: brakGoldenow);
      }
    }
  }

  for (final tryb in [ThemeMode.light, ThemeMode.dark]) {
    final nazwa = 'ustawienia_kontrast_${tryb.name}';
    testWidgets(nazwa, (tester) async {
      await pokaz(
        tester,
        adres: '/ustawienia',
        rozmiar: const Size(400, 720),
        tryb: tryb,
        wyglad: const Wyglad(wysokiKontrast: true),
      );
      await porownaj(tester, nazwa);
    }, skip: brakGoldenow);
  }

  testWidgets('zadanie_marka_ar_dark', (tester) async {
    await pokaz(
      tester,
      adres: '/projekty/1?zadanie=1',
      rozmiar: const Size(400, 400),
      jezyk: 'ar',
      tryb: ThemeMode.dark,
      wyglad: const Wyglad(skorka: 'marka'),
    );
    await porownaj(tester, 'zadanie_marka_ar_dark');
  }, skip: brakGoldenow);

  testWidgets('ustawienia_pseudo', (tester) async {
    await pokaz(
      tester,
      adres: '/ustawienia',
      rozmiar: const Size(400, 720),
      pseudo: true,
    );
    await porownaj(tester, 'ustawienia_pseudo');
  }, skip: brakGoldenow);
}
