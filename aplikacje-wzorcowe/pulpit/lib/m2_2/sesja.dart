import 'dart:convert';

import '../m1_2/notatnik.dart';

/// Wersja formatu pliku sesji. Przy każdej zmianie formatu zwiększ ją
/// i dopisz do [_migracje] funkcję z poprzedniej wersji.
const wersjaSesji = 2;

typedef Json = Map<String, Object?>;

/// Migracje: wersja → funkcja, która zamienia JSON tej wersji na następną.
const _migracje = <int, Json Function(Json)>{1: _z1Na2};

/// Wersja 1 zapisywała same teksty notatek. Wersja 2 dodała numer, plik,
/// koniec linii, tekst z ostatniego zapisu i wybraną notatkę.
Json _z1Na2(Json json) {
  final teksty = json['notatki'] as List;
  return {
    'wersja': 2,
    'wybrana': teksty.isEmpty ? null : 0,
    'notatki': [
      for (final (i, tekst) in teksty.indexed)
        {
          'numer': i + 1,
          'tekst': tekst,
          'zapisany': '',
          'sciezka': null,
          'koniecLinii': '\n',
        },
    ],
  };
}

/// Wynik odczytu pliku sesji.
sealed class OdczytSesji {
  const OdczytSesji();
}

/// Brak pliku albo plik uszkodzony: notatnik startuje od pustej notatki.
class BrakSesji extends OdczytSesji {
  const BrakSesji();
}

class Przywrocona extends OdczytSesji {
  const Przywrocona(this.stan);
  final StanNotatnika stan;
}

/// Plik zapisała nowsza wersja aplikacji. Tej wersji nie wolno go nadpisać.
class NowszaWersja extends OdczytSesji {
  const NowszaWersja(this.wersja);
  final int wersja;
}

String sesjaDoJson(StanNotatnika stan) => jsonEncode({
  'wersja': wersjaSesji,
  'wybrana': stan.wybrana,
  'notatki': [
    for (final notatka in stan.notatki)
      {
        'numer': notatka.numer,
        'tekst': notatka.tekst,
        'zapisany': notatka.zapisany,
        'sciezka': notatka.sciezka,
        'koniecLinii': notatka.koniecLinii,
      },
  ],
});

OdczytSesji odczytajSesje(String tekst) {
  Object? json;
  try {
    json = jsonDecode(tekst);
  } on FormatException {
    return const BrakSesji();
  }
  if (json is! Json || json['wersja'] is! int) return const BrakSesji();
  var wersja = json['wersja'] as int;
  if (wersja > wersjaSesji) return NowszaWersja(wersja);
  while (wersja < wersjaSesji) {
    final migracja = _migracje[wersja];
    if (migracja == null) return const BrakSesji();
    try {
      json = migracja(json as Json);
    } on TypeError {
      return const BrakSesji();
    }
    wersja++;
  }
  return switch (_stan(json)) {
    final stan? => Przywrocona(stan),
    null => const BrakSesji(),
  };
}

StanNotatnika? _stan(Object? json) {
  if (json case {
    'wybrana': final int? wybrana,
    'notatki': final List<Object?> lista,
  }) {
    final notatki = [for (final element in lista) ?_notatka(element)];
    final poprawna =
        wybrana == null || (wybrana >= 0 && wybrana < notatki.length);
    if (notatki.length == lista.length && poprawna) {
      return StanNotatnika(notatki: notatki, wybrana: wybrana);
    }
  }
  return null;
}

Notatka? _notatka(Object? json) => switch (json) {
  {
    'numer': final int numer,
    'tekst': final String tekst,
    'zapisany': final String zapisany,
    'sciezka': final String? sciezka,
    'koniecLinii': final String koniecLinii,
  } =>
    Notatka(
      numer: numer,
      tekst: tekst,
      zapisany: zapisany,
      sciezka: sciezka,
      koniecLinii: koniecLinii,
    ),
  _ => null,
};
