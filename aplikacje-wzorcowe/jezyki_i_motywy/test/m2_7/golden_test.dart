@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_7/przeglad.dart';
import 'package:material_ui/material_ui.dart';

import 'fonty.dart';
import 'pomocnicze.dart';

void main() {
  wczytajSkorkiRaz();
  setUpAll(wczytajFonty);

  for (final skorka in ['domyslna', 'kompaktowa', 'marka']) {
    for (final jezyk in ['pl', 'en', 'ar']) {
      for (final tryb in [ThemeMode.light, ThemeMode.dark]) {
        final nazwa = 'przeglad_${skorka}_${jezyk}_${tryb.name}';
        testWidgets(nazwa, (tester) async {
          await pokaz(tester, jezyk: jezyk, skorka: skorka, tryb: tryb);
          await expectLater(
            find.byType(EkranPrzegladu),
            matchesGoldenFile('$katalog/$nazwa.png'),
          );
        }, skip: brakGoldenow);
      }
    }
  }

  for (final tryb in [ThemeMode.light, ThemeMode.dark]) {
    final nazwa = 'przeglad_kontrast_${tryb.name}';
    testWidgets(nazwa, (tester) async {
      await pokaz(tester, tryb: tryb, wysokiKontrast: true);
      await expectLater(
        find.byType(EkranPrzegladu),
        matchesGoldenFile('$katalog/$nazwa.png'),
      );
    }, skip: brakGoldenow);
  }

  testWidgets('przeglad_pseudo', (tester) async {
    await pokaz(tester, pseudo: true);
    await expectLater(
      find.byType(EkranPrzegladu),
      matchesGoldenFile('$katalog/przeglad_pseudo.png'),
    );
  }, skip: brakGoldenow);
}
