import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_8/cwiczenie_dozwolone.dart';
import 'package:jezyki_i_motywy/m1_8/paczka_tekstow.dart';
import 'package:jezyki_i_motywy/m1_8/zdalne_lokalizacje.dart';

PaczkaTekstow paczka(
  Map<String, String> teksty,
  Map<String, List<String>> parametry,
) => PaczkaTekstow.zJson(
  jsonEncode({'format': 1, 'jezyk': 'pl', 'wersja': 1, 'teksty': teksty}),
  jezyk: 'pl',
  parametry: parametry,
  zrodlo: ZrodloPaczki.serwer,
);

void main() {
  test('ćwiczenie 1: # zostaje znakiem', () {
    final p = paczka({
      'procesBrakuje':
          '{liczba, plural, one{Brakuje jednego tłumaczenia} '
          'few{Brakuje # tłumaczeń} many{Brakuje # tłumaczeń} '
          'other{Brakuje # tłumaczenia}}',
    }, parametryTekstow);
    expect(p.tekst('procesBrakuje', {'liczba': 5}), 'Brakuje # tłumaczeń');
  });

  test('ćwiczenie 3: tylko klucze z przedrostkiem serwer', () {
    final dozwolone = tylkoDozwolone(parametryTekstow, {'serwer'});
    expect(dozwolone.keys, everyElement(startsWith('serwer')));
    expect(dozwolone['serwerPochodzenie'], ['klucz', 'zrodlo']);
    final p = paczka({
      'serwerPowitanie': 'Cześć!',
      'tytulAplikacji': 'Zadzwoń pod 123 456 789',
    }, dozwolone);
    expect(p.ma('serwerPowitanie'), isTrue);
    expect(p.odrzucone, {
      'tytulAplikacji': 'klucz nieznany albo nie do nadpisania',
    });
  });
}
