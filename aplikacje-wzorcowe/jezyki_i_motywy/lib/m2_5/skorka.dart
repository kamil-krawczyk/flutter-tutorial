import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../m2_4/kontrast.dart';
import '../m2_4/paleta.dart';
import '../wspolne/tokeny.dart';

/// Wersja formatu pliku skórki, którą rozumie ta aplikacja.
const wersjaFormatu = 1;

/// Paleta zapisana w skórce: kolor źródłowy, wariant i kontrast.
typedef Paleta = ({Color kolor, DynamicSchemeVariant wariant, double kontrast});

/// Błąd w pliku skórki: kod (wartość `select` w ARB) i miejsce w JSON.
typedef BladSkorki = ({String kod, String pole});

/// Role, które skórka może nadpisać, i sposób nadpisania.
final rolePalety = <String, ColorScheme Function(ColorScheme, Color)>{
  'primary': (s, k) => s.copyWith(primary: k),
  'onPrimary': (s, k) => s.copyWith(onPrimary: k),
  'primaryContainer': (s, k) => s.copyWith(primaryContainer: k),
  'onPrimaryContainer': (s, k) => s.copyWith(onPrimaryContainer: k),
  'secondaryContainer': (s, k) => s.copyWith(secondaryContainer: k),
  'onSecondaryContainer': (s, k) => s.copyWith(onSecondaryContainer: k),
};

/// Gęstość: null oznacza domyślną dla platformy.
const gestosci = <String, VisualDensity?>{
  'platforma': null,
  'kompaktowa': VisualDensity.compact,
  'wygodna': VisualDensity.comfortable,
};

/// Zestaw tokenów i ustawień motywów komponentów wczytany z JSON.
class Skorka {
  const Skorka({
    required this.id,
    required this.nazwy,
    required this.paleta,
    required this.role,
    required this.wymiary,
    required this.gestosc,
    required this.zaokraglonePrzyciski,
    required this.gruboscTytulow,
  });

  final String id;

  /// Nazwa skórki w językach: kod języka → nazwa.
  final Map<String, String> nazwy;

  /// Stała paleta marki albo null: paleta wybrana przez użytkownika.
  final Paleta? paleta;

  /// Nadpisane role: osobno dla jasnego i ciemnego motywu.
  final Map<Brightness, Map<String, Color>> role;

  final Wymiary wymiary;
  final VisualDensity? gestosc;
  final bool zaokraglonePrzyciski;
  final FontWeight? gruboscTytulow;

  /// Nazwa w języku [jezyk], potem po angielsku, potem pierwsza.
  String nazwa(String jezyk) =>
      nazwy[jezyk] ?? nazwy['en'] ?? nazwy.values.first;
}

sealed class WynikSkorki {
  const WynikSkorki();
}

final class SkorkaPoprawna extends WynikSkorki {
  const SkorkaPoprawna(this.skorka, this.json);
  final Skorka skorka;

  /// Tekst pliku, z którego powstała: do zapisania w preferencjach.
  final String json;
}

final class SkorkaBledna extends WynikSkorki {
  const SkorkaBledna(this.bledy);
  final List<BladSkorki> bledy;
}

/// Paleta skórki z nadpisanymi rolami, dla jasności [jasnosc].
ColorScheme schematSkorki(Skorka skorka, Paleta paleta, Brightness jasnosc) {
  var schemat = ColorScheme.fromSeed(
    seedColor: paleta.kolor,
    brightness: jasnosc,
    dynamicSchemeVariant: paleta.wariant,
    contrastLevel: paleta.kontrast,
  );
  for (final MapEntry(key: rola, value: kolor)
      in (skorka.role[jasnosc] ?? const {}).entries) {
    schemat = rolePalety[rola]!(schemat, kolor);
  }
  return schemat;
}

/// Czyta i sprawdza skórkę. Zbiera wszystkie błędy, a nie tylko pierwszy,
/// żeby autor pliku poprawił je za jednym razem.
WynikSkorki wczytajSkorke(String tekst) {
  final Object? json;
  try {
    json = jsonDecode(tekst);
  } on FormatException {
    return const SkorkaBledna([(kod: 'zlyJson', pole: '')]);
  }
  if (json is! Map<String, Object?>) {
    return const SkorkaBledna([(kod: 'zlyJson', pole: '')]);
  }
  // Najpierw wersja: pliku w nieznanym formacie nie ma sensu czytać dalej.
  switch (json['format']) {
    case null:
      return const SkorkaBledna([(kod: 'brakPola', pole: 'format')]);
    case != wersjaFormatu:
      return const SkorkaBledna([(kod: 'nieznanaWersja', pole: 'format')]);
  }
  final c = _Czytnik(json);
  final id = c.tekst('id');
  final nazwy = c.nazwy('nazwa');
  final paleta = c.paleta('paleta');
  final role = c.role('role', stalaPaleta: paleta != null);
  final promienie = c.obiekt('promienie');
  final odstepy = c.obiekt('odstepy');
  final s = Wymiary.standardowe;
  final wymiary = Wymiary(
    odstepMaly: c.wymiar(odstepy, 'odstepy', 'maly') ?? s.odstepMaly,
    odstepSredni: c.wymiar(odstepy, 'odstepy', 'sredni') ?? s.odstepSredni,
    odstepDuzy: c.wymiar(odstepy, 'odstepy', 'duzy') ?? s.odstepDuzy,
    promienMaly: c.wymiar(promienie, 'promienie', 'maly') ?? s.promienMaly,
    promienDuzy: c.wymiar(promienie, 'promienie', 'duzy') ?? s.promienDuzy,
  );
  final gestosc = c.wybor('gestosc', gestosci, domyslny: 'platforma');
  final przyciski = c.wybor('przyciski', const {
    'pigulka': false,
    'zaokraglone': true,
  }, domyslny: 'pigulka');
  final grubosc = c.grubosc('gruboscTytulow');

  if (c.bledy.isNotEmpty) return SkorkaBledna(c.bledy);
  final skorka = Skorka(
    id: id!,
    nazwy: nazwy!,
    paleta: paleta,
    role: role,
    wymiary: wymiary,
    gestosc: gestosc,
    zaokraglonePrzyciski: przyciski ?? false,
    gruboscTytulow: grubosc,
  );
  // Bezpieczeństwo: stała paleta z nadpisaniami musi być czytelna.
  final bledy = [
    if (paleta != null)
      for (final (jasnosc, nazwa) in [
        (Brightness.light, 'jasny'),
        (Brightness.dark, 'ciemny'),
      ])
        for (final (para, _) in slabeKontrasty(
          schematSkorki(skorka, paleta, jasnosc),
        ))
          (kod: 'slabyKontrast', pole: '$nazwa: ${para.nazwa}'),
  ];
  return bledy.isEmpty ? SkorkaPoprawna(skorka, tekst) : SkorkaBledna(bledy);
}

/// Odczyt pól z kontrolą typów; każdy problem trafia do [bledy].
class _Czytnik {
  _Czytnik(this.json);

  final Map<String, Object?> json;
  final bledy = <BladSkorki>[];

  /// Zapisuje błąd i zwraca null, więc nadaje się na wynik odczytu.
  Null _blad(String kod, String pole) {
    bledy.add((kod: kod, pole: pole));
    return null;
  }

  String? tekst(String pole) => switch (json[pole]) {
    final String wartosc when wartosc.isNotEmpty => wartosc,
    null => _blad('brakPola', pole),
    _ => _blad('zlyTyp', pole),
  };

  Map<String, Object?>? obiekt(String pole) => switch (json[pole]) {
    null => null,
    final Map<String, Object?> mapa => mapa,
    _ => _blad('zlyTyp', pole),
  };

  Map<String, String>? nazwy(String pole) {
    final wartosc = json[pole];
    if (wartosc == null) return _blad('brakPola', pole);
    if (wartosc is! Map<String, Object?> ||
        wartosc.isEmpty ||
        wartosc.values.any((n) => n is! String)) {
      return _blad('zlyTyp', pole);
    }
    return wartosc.cast<String, String>();
  }

  Color? kolor(Object? wartosc, String pole) {
    if (wartosc is! String) return _blad('zlyTyp', pole);
    return kolorZTekstu(wartosc) ?? _blad('zlyKolor', pole);
  }

  /// "uzytkownika" albo obiekt z kolorem, wariantem i kontrastem.
  Paleta? paleta(String pole) {
    final wartosc = json[pole];
    if (wartosc == 'uzytkownika') return null;
    if (wartosc is! Map<String, Object?>) {
      _blad(wartosc == null ? 'brakPola' : 'zlyTyp', pole);
      return null;
    }
    final kolor = this.kolor(wartosc['kolor'], '$pole.kolor');
    final nazwaWariantu = wartosc['wariant'] ?? 'tonalSpot';
    final wariant = DynamicSchemeVariant.values.asNameMap()[nazwaWariantu];
    if (wariant == null) _blad('zlaWartosc', '$pole.wariant');
    final kontrast = wartosc['kontrast'] ?? 0;
    // JSON nie odróżnia 1 od 1.0: jsonDecode daje int albo double.
    if (kontrast is! num || kontrast < -1 || kontrast > 1) {
      _blad('zlaWartosc', '$pole.kontrast');
    }
    if (kolor == null || wariant == null || kontrast is! num) return null;
    return (kolor: kolor, wariant: wariant, kontrast: kontrast.toDouble());
  }

  Map<Brightness, Map<String, Color>> role(
    String pole, {
    required bool stalaPaleta,
  }) {
    final wynik = <Brightness, Map<String, Color>>{};
    final wartosc = obiekt(pole);
    if (wartosc == null) return wynik;
    // Role da się nadpisać tylko w stałej palecie: kolor wybrany przez
    // użytkownika zmieniłby paletę, a nadpisania by zostały.
    if (!stalaPaleta) {
      _blad('zlaWartosc', pole);
      return wynik;
    }
    for (final (jasnosc, nazwa) in [
      (Brightness.light, 'jasny'),
      (Brightness.dark, 'ciemny'),
    ]) {
      final dla = wartosc[nazwa];
      if (dla == null) continue;
      if (dla is! Map<String, Object?>) {
        _blad('zlyTyp', '$pole.$nazwa');
        continue;
      }
      for (final MapEntry(key: rola, value: zapis) in dla.entries) {
        final sciezka = '$pole.$nazwa.$rola';
        if (!rolePalety.containsKey(rola)) {
          _blad('zlaWartosc', sciezka);
        } else if (kolor(zapis, sciezka) case final k?) {
          (wynik[jasnosc] ??= {})[rola] = k;
        }
      }
    }
    return wynik;
  }

  double? wymiar(Map<String, Object?>? grupa, String pole, String nazwa) =>
      switch (grupa?[nazwa]) {
        null => null,
        final num liczba when liczba >= 0 && liczba <= 64 => liczba.toDouble(),
        num() => _blad('zlaWartosc', '$pole.$nazwa'),
        _ => _blad('zlyTyp', '$pole.$nazwa'),
      };

  T? wybor<T>(String pole, Map<String, T> mozliwe, {required String domyslny}) {
    final nazwa = json[pole] ?? domyslny;
    if (nazwa is String && mozliwe.containsKey(nazwa)) return mozliwe[nazwa];
    return _blad('zlaWartosc', pole);
  }

  FontWeight? grubosc(String pole) => switch (json[pole]) {
    null => null,
    final int g when g % 100 == 0 && g >= 100 && g <= 900 =>
      FontWeight.values[g ~/ 100 - 1],
    _ => _blad('zlaWartosc', pole),
  };
}
