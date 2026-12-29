import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_8/generator_zdalne.dart';
import 'package:jezyki_i_motywy/m1_8/zdalne_lokalizacje.dart';

void main() {
  test('zdalne_lokalizacje.dart jest aktualny', () {
    final zrodlo = File('lib/l10n/app_localizations.dart').readAsStringSync();
    final szablon = File('lib/l10n/app_pl.arb').readAsStringSync();
    expect(
      File('lib/m1_8/zdalne_lokalizacje.dart').readAsStringSync(),
      generujZdalne(zrodlo, jsonDecode(szablon) as Map<String, Object?>),
      reason: 'Uruchom: flutter gen-l10n && dart run tool/generuj_pseudo.dart',
    );
  });

  test('daty, liczby ułamkowe i kwoty zostają wbudowane', () {
    expect(argumentZdalny('String', null), isTrue);
    expect(argumentZdalny('int', 'decimalPattern'), isTrue);
    expect(argumentZdalny('int', 'compactSimpleCurrency'), isFalse);
    expect(argumentZdalny('num', 'decimalPattern'), isFalse);
    expect(argumentZdalny('DateTime', 'yMMMd'), isFalse);
    expect(parametryTekstow['arbDodalZadania'], ['kto', 'rodzaj', 'liczba']);
    for (final klucz in ['arbCzasPracy', 'arbOstatniaZmiana', 'arbBudzet']) {
      expect(parametryTekstow, isNot(contains(klucz)));
    }
  });
}
