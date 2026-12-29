import 'dart:convert';

import 'spojnosc_arb.dart';

/// Plik ARB dla tłumacza: brakujące klucze z tekstem i metadanymi
/// z szablonu, w języku [tlumaczenie].
String doTlumaczenia(PlikArb szablon, PlikArb tlumaczenie) {
  final wynik = <String, Object?>{'@@locale': tlumaczenie.jezyk};
  for (final klucz in szablon.klucze) {
    if (tlumaczenie.wpisy.containsKey(klucz)) continue;
    wynik[klucz] = szablon.wpisy[klucz];
    wynik['@$klucz'] = szablon.wpisy['@$klucz'];
  }
  return const JsonEncoder.withIndent('  ').convert(wynik);
}
