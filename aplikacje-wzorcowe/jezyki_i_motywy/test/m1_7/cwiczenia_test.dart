import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_7/cwiczenie_eksport.dart';
import 'package:jezyki_i_motywy/m1_7/cwiczenie_kopie.dart';
import 'package:jezyki_i_motywy/m1_7/spojnosc_arb.dart';

PlikArb wczytaj(String jezyk) => PlikArb.zTekstu(
  'app_$jezyk.arb',
  File('lib/l10n/app_$jezyk.arb').readAsStringSync(),
);

void main() {
  test('ćwiczenie 1: teksty skopiowane z szablonu', () {
    final szablon = PlikArb('app_pl.arb', {
      'zapisz': 'Zapisz',
      'jezyk': 'C++',
      'ok': 'OK',
    });
    final en = PlikArb('app_en.arb', {
      'zapisz': 'Zapisz',
      'jezyk': 'C++',
      'ok': 'OK',
    });
    expect(kopieSzablonu(szablon, [en]).map((u) => u.klucz), ['zapisz']);
    // W ARB projektu takich tekstów nie ma.
    expect(
      kopieSzablonu(wczytaj('pl'), [wczytaj('en'), wczytaj('ar')]),
      isEmpty,
    );
  });

  test('ćwiczenie 2: plik dla tłumacza', () {
    final szablon = PlikArb('app_pl.arb', {
      '@@locale': 'pl',
      'zapisz': 'Zapisz',
      '@zapisz': {'description': 'Przycisk'},
      'odrzuc': 'Odrzuć',
      '@odrzuc': {'description': 'Przycisk'},
    });
    final ar = PlikArb('app_ar.arb', {'@@locale': 'ar', 'zapisz': 'حفظ'});
    expect(jsonDecode(doTlumaczenia(szablon, ar)), {
      '@@locale': 'ar',
      'odrzuc': 'Odrzuć',
      '@odrzuc': {'description': 'Przycisk'},
    });
  });
}
