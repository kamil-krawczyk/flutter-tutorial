import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_4/preferencje.dart';
import 'package:jezyki_i_motywy/m2_3/tryb_motywu.dart';
import 'package:jezyki_i_motywy/m2_5/wybrana_skorka.dart';
import 'package:jezyki_i_motywy/m2_6/aplikacja_dostepnosci.dart';
import 'package:jezyki_i_motywy/m2_6/ustawienia_dostepnosci.dart';
import 'package:jezyki_i_motywy/m2_7/przeglad.dart';
import 'package:jezyki_i_motywy/wspolne/pseudo.dart';
import 'package:material_ui/material_ui.dart';

import '../m2_6/pomocnicze.dart';
import 'fonty.dart';

export '../m2_6/pomocnicze.dart' show wbudowane, wczytajSkorkiRaz;

/// Goldeny zależą od systemu, więc każdy ma swój katalog.
final katalog = 'goldeny/${Platform.operatingSystem}';

/// Bez katalogu dla tego systemu testy są pomijane, chyba że właśnie
/// tworzysz goldeny (--update-goldens).
final brakGoldenow =
    !autoUpdateGoldenFiles && !Directory('test/m2_7/$katalog').existsSync();

/// Rozmiar zdjęcia ekranu w pikselach.
const rozmiarZdjecia = Size(400, 480);

/// Uruchamia ekran przeglądu z prawdziwymi krojami.
Future<void> pokaz(
  WidgetTester tester, {
  String jezyk = 'pl',
  String skorka = 'domyslna',
  ThemeMode tryb = ThemeMode.light,
  bool wysokiKontrast = false,
  bool pseudo = false,
  ThemeData Function(ThemeData motyw)? zmiana,
}) async {
  tester.platformDispatcher.localesTestValue = [Locale(jezyk)];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  tester.view.physicalSize = rozmiarZdjecia;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final zapis = await preferencjeDostepnosci();
  await zapis.setString(WybranaSkorka.klucz, skorka);
  await zapis.setString(WybranyMotyw.klucz, tryb.name);
  await zapis.setBool(UstawieniaDostepnosci.kluczKontrastu, wysokiKontrast);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencjeProvider.overrideWithValue(zapis),
        wbudowaneSkorkiProvider.overrideWithValue(wbudowane),
      ],
      child: AplikacjaDostepnosci(
        ekran: Builder(
          builder: (context) => Theme(
            data: (zmiana ?? (m) => m)(zFontamiTestu(Theme.of(context))),
            child: pseudo
                ? Localizations.override(
                    context: context,
                    delegates: const [PseudoDelegat()],
                    child: const EkranPrzegladu(),
                  )
                : const EkranPrzegladu(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
