import 'spojnosc_arb.dart';

/// Teksty tłumaczeń identyczne z szablonem: zwykle skopiowane, ale
/// nieprzetłumaczone. Teksty bez małych liter (skróty: „OK”, „C++”) pomija.
List<Uwaga> kopieSzablonu(PlikArb szablon, Iterable<PlikArb> tlumaczenia) => [
  for (final plik in tlumaczenia)
    for (final klucz in plik.klucze)
      if (szablon.wpisy[klucz] == plik.wpisy[klucz] &&
          RegExp(r'\p{Ll}', unicode: true).hasMatch(plik.tekst(klucz)))
        Uwaga(plik.nazwa, klucz, 'tekst identyczny z szablonem'),
];
