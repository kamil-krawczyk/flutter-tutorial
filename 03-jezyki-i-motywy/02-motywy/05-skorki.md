---
id: "2.5"
title: "Skórki z pliku"
difficulty: "advanced"
section: "02-motywy"
prerequisites:
  - "Kolor akcentu wybierany przez użytkownika"
---

# 2.5 Skórki z pliku

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** [Kolor akcentu wybierany przez użytkownika](04-akcent.md), [Tokeny projektowe](02-tokeny.md), [Tłumaczenia z serwera](../01-jezyki/08-z-serwera.md) (pobieranie i dekodowanie UTF-8)
- **Cele nauki:**
  1. Opisać skórkę jako dane: zestaw tokenów i kilku ustawień motywów komponentów, bez kodu
  2. Zaprojektować wersjonowany format JSON i sprawdzać go tak, żeby autor pliku dostał wszystkie błędy naraz
  3. Zbudować `ThemeData` ze skórki i połączyć skórkę z kolorem akcentu i trybem jasnym lub ciemnym
  4. Wczytać skórki dołączone do aplikacji i skórkę spod adresu, z ograniczeniami bezpieczeństwa
  5. Wiedzieć, czego skórka w tym kształcie nie zmieni

---

Kolor akcentu z [modułu 2.4](04-akcent.md) to jeden parametr. Firma, która kupuje aplikację, chce zwykle więcej: swój kolor bez możliwości zmiany, mniejsze zaokrąglenia, gęstszy układ, grubsze tytuły. Gdy takich zestawów jest kilka, nie trzeba pisać dla każdego funkcji motywu. Wystarczy jedna funkcja, która buduje motyw z danych, i pliki z danymi. Taki plik to w tej części **skórka**.

Osobna funkcja motywu dla każdego klienta oznacza nowe wydanie przy każdej zmianie odcienia i kod, który rozrasta się razem z listą klientów. Dane w pliku może przygotować projektant, ale w zamian program musi przyjąć, że plik bywa błędny, i powiedzieć co i gdzie jest w nim nie tak.

Zbudujesz ekran „Skórki”: trzy skórki dołączone do aplikacji (domyślna, kompaktowa i marka klienta), pole do wczytania skórki spod adresu, listę błędów, gdy plik jest zły, i podgląd z kartami projektów z [modułu 2.2](02-tokeny.md). Wybór skórki przenika się jak zmiana akcentu, a skórki, które nie mają własnej palety, biorą akcent wybrany w module 2.4.

## 1. Skórka to dane, nie kod

`ThemeData` ma setki pól. Skórka, która pozwala ustawić każde z nich, jest trudna do sprawdzenia i łatwo nią zepsuć aplikację: wystarczy biały tekst na białym tle albo promień 500. Dlatego skórka w tym module ma kilka pól, a każde ma znaczenie w języku projektu, a nie Fluttera:

| Pole | Co ustawia | Skąd się bierze w motywie |
|---|---|---|
| `paleta` | `"uzytkownika"` albo stały kolor, wariant i kontrast | `ColorScheme.fromSeed` (moduły 2.1 i 2.4) |
| `role` | kilka ról palety nadpisanych kolorem marki, osobno dla jasnego i ciemnego motywu | `ColorScheme.copyWith` |
| `odstepy`, `promienie` | wartości tokenów `Wymiary` | rozszerzenie z modułu 2.2 |
| `gestosc` | `platforma`, `kompaktowa`, `wygodna` | `ThemeData.visualDensity` |
| `przyciski` | `pigulka` (domyślne w Material 3) albo `zaokraglone` | motywy trzech rodzajów przycisków |
| `gruboscTytulow` | 100–900 | `fontWeight` stylów display, headline i title |

Każde pole poza `format`, `id`, `nazwa` i `paleta` jest opcjonalne, a brak oznacza wartość domyślną. Najprostsza skórka to więc cztery pola. Plik `assets/skorki/domyslna.json`:

```json
{
  "format": 1,
  "id": "domyslna",
  "nazwa": {"pl": "Domyślna", "en": "Default", "ar": "الافتراضية"},
  "paleta": "uzytkownika"
}
```

Skórka kompaktowa (`assets/skorki/kompaktowa.json`) zmienia gęstość, tokeny i kształt przycisków, a kolor nadal bierze od użytkownika:

```json
{
  "format": 1,
  "id": "kompaktowa",
  "nazwa": {"pl": "Kompaktowa", "en": "Compact", "ar": "مضغوطة"},
  "paleta": "uzytkownika",
  "gestosc": "kompaktowa",
  "odstepy": {"maly": 2, "sredni": 4, "duzy": 8},
  "promienie": {"maly": 4, "duzy": 8},
  "przyciski": "zaokraglone"
}
```

Skórka marki (`assets/skorki/marka.json`) ma stałą paletę z koloru `#2E7D32` w wariancie `fidelity` (moduł 2.4: kolor marki trafia do `primaryContainer`) i ciemniejszą zieleń marki jako `primary` w jasnym motywie:

```json
{
  "format": 1,
  "id": "zielona-dolina",
  "nazwa": {"pl": "Zielona Dolina (marka klienta)", "en": "Green Valley (client brand)", "ar": "الوادي الأخضر (علامة العميل)"},
  "paleta": {"kolor": "#2E7D32", "wariant": "fidelity", "kontrast": 0},
  "role": {
    "jasny": {"primary": "#1B5E20"},
    "ciemny": {"primary": "#A5D6A7"}
  },
  "promienie": {"maly": 2, "duzy": 4},
  "przyciski": "zaokraglone",
  "gruboscTytulow": 700
}
```

Trzy decyzje w tym formacie warto omówić.

**Nazwa jest w pliku, nie w ARB.** Skórka spod adresu powstaje poza aplikacją, więc jej nazwy nie ma w żadnym pliku ARB. Plik niesie nazwę we wszystkich językach, a aplikacja wybiera tę w bieżącym języku, potem angielską, potem pierwszą. To ta sama zasada co przy tekstach z serwera z [modułu 1.8](../01-jezyki/08-z-serwera.md): to dane, nie interfejs. Test każdej wbudowanej skórki pilnuje, żeby miała nazwę w każdym języku z `supportedLocales`.

**Pole `format` jest pierwsze i obowiązkowe.** Gdy format się zmieni (np. `promienie` staną się jedną liczbą), aplikacja w starej wersji musi rozpoznać nowy plik i odmówić, zamiast czytać go po swojemu. Dlatego `format` jest sprawdzany przed wszystkim innym, a nieznana wersja kończy odczyt.

**Role tylko przy stałej palecie.** Nadpisanie `primary` ma sens dla znanej palety marki: autor skórki widział, jak wygląda, i może sprawdzić kontrast. Przy palecie `"uzytkownika"` użytkownik może wybrać dowolny kolor, a nadpisana rola zostałaby taka sama na każdej palecie. To dokładnie błąd z ćwiczenia 2 w module 2.4. Format na to nie pozwala.

> **Pułapka:** JSON nie odróżnia `4` od `4.0`. `jsonDecode` zwraca `int` dla liczby bez części ułamkowej i `double` dla liczby z kropką. Kod, który czyta wymiar przez `as double`, działa dla `4.5` i rzuca `TypeError` dla `4` (ćwiczenie 2). Czytaj `num` i wołaj `toDouble()`.

## 2. Odczyt i sprawdzanie

Plik skórki pochodzi od kogoś innego niż programista: od projektanta, od klienta, z serwera. Program nie może więc zakładać, że plik jest poprawny, a komunikat o błędzie powinien pomóc autorowi pliku. Funkcja `wczytajSkorke` w `lib/m2_5/skorka.dart`:

- zwraca typ zamknięty `WynikSkorki`: `SkorkaPoprawna` ze skórką i tekstem pliku albo `SkorkaBledna` z listą błędów; wyjątków nie rzuca;
- każdy błąd to rekord `(kod, pole)`: kod to wartość `select` w ARB (komunikat tłumaczy aplikacja, nie parser), pole to miejsce w pliku, np. `paleta.kolor` albo `role.jasny.primary`;
- zbiera wszystkie błędy, a nie tylko pierwszy, więc autor poprawia plik za jednym razem; wyjątkiem są zły JSON i nieznany format, po których dalszy odczyt nie ma sensu;
- na końcu sprawdza kontrast stałej palety funkcją `slabeKontrasty` z modułu 2.4 i odrzuca skórkę, w której para tekstu i tła ma mniej niż 4,5:1.

Zbieranie błędów robi prywatna klasa `_Czytnik`. Każda metoda odczytu zwraca wartość albo `null`, a przy problemie dopisuje błąd do listy. Metoda `_blad` ma typ wyniku `Null`, więc pasuje jako gałąź `switch` w każdej metodzie, która zwraca typ z `?`:

```dart nocheck
  String? tekst(String pole) => switch (json[pole]) {
    final String wartosc when wartosc.isNotEmpty => wartosc,
    null => _blad('brakPola', pole),
    _ => _blad('zlyTyp', pole),
  };
```

Wzorzec `final String wartosc when …` sprawdza typ i warunek naraz, więc kod nie ma rzutowań, a każda wartość spoza oczekiwanego typu trafia do ostatniej gałęzi. Do kolorów służy `kolorZTekstu` z modułu 2.4, która przyjmuje tylko `#RRGGBB`. Wariant palety to nazwa z `DynamicSchemeVariant.values.asNameMap()`, więc plik może podać każdy wariant Fluttera, ale nic spoza nich.

Gdy wszystkie pola są poprawne, funkcja buduje `Skorka` i sprawdza kontrast w obu jasnościach. Sprawdza go tylko dla stałej palety: palety z akcentu użytkownika pilnuje ekran z modułu 2.4. Paletę skórki, razem z nadpisanymi rolami, liczy `schematSkorki`. Używa jej zarówno sprawdzanie, jak i motyw, więc sprawdzana jest dokładnie ta paleta, którą zobaczy użytkownik.

```dart
// plik: lib/m2_5/skorka.dart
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
```

Kilka szczegółów:

- `switch (json['format'])` z gałęzią `case != wersjaFormatu` to wzorzec relacyjny: pasuje do każdej wartości różnej od 1, także do tekstu `"1"`.
- `gestosci` mapuje `platforma` na `null`, bo `ThemeData(visualDensity: null)` daje gęstość domyślną dla platformy (`VisualDensity.defaultDensityForPlatform`: na macOS, Windows i Linuksie kompaktową, na Androidzie i iOS standardową; na webie decyduje system, na którym działa przeglądarka). Dlatego `wybor` zwraca `null` także dla poprawnej wartości i nie da się po nim poznać, czy był błąd. Błąd i tak trafia do listy, a skórka powstaje tylko przy pustej liście.
- Grubość `650` to błąd. To decyzja formatu, a nie ograniczenie Fluttera: `FontWeight` przyjmuje każdą wartość od 1 do 1000, ale zwykłe pliki krojów mają grubości co 100.
- `SkorkaPoprawna` przechowuje tekst pliku. Do zapamiętania skórki spod adresu wystarczy zapisać ten tekst, a przy starcie wczytać go tą samą funkcją (sekcja 4).

## 3. Motyw ze skórki

`motywSkorki` w `lib/m2_5/motyw_skorki.dart` robi to samo co `motyw()` z modułu 2.4, ale z wartościami ze skórki: paleta, `cardTheme` z dużym promieniem, rozszerzenia `KoloryStatusow` i `Wymiary`. Do tego trzy rzeczy, których `motyw()` nie miał: gęstość, grubość tytułów i kształt przycisków. Domyślna skórka z domyślnym akcentem daje motyw równy `motyw()`, więc ekrany z poprzednich modułów wyglądają w niej tak samo.

**Grubość tytułów.** `TextTheme` przekazany do `ThemeData` nie musi mieć rozmiarów ani kolorów. `ThemeData` łączy go ze stylami domyślnymi, a `Theme.of` łączy wynik z geometrią tekstu dla języka (`ThemeData.localize`: `localTextGeometry.merge(textTheme)`). Styl z samym `fontWeight` zachowuje więc rozmiar z typografii Material 3: test `gruboscTytulow` sprawdza, że `titleLarge` ma rozmiar 22 i grubość 700.

**Kształt przycisków.** Przyciski Material 3 mają kształt pigułki. Skórka z `"przyciski": "zaokraglone"` dostaje motywy trzech rodzajów przycisków z promieniem `promienMaly`. Motywy komponentów dopisuje `copyWith` na gotowym `ThemeData`, bo `styleFrom` nie potrzebuje palety: ustawia tylko kształt, a kolory zostają z palety.

```dart
// plik: lib/m2_5/motyw_skorki.dart
import 'package:material_ui/material_ui.dart';

import '../wspolne/tokeny.dart';
import 'skorka.dart';

/// Motyw ze skórki: paleta, tokeny i motywy komponentów z jej wartości.
ThemeData motywSkorki(Skorka skorka, Paleta paleta, Brightness jasnosc) {
  final wymiary = skorka.wymiary;
  final baza = ThemeData(
    colorScheme: schematSkorki(skorka, paleta, jasnosc),
    visualDensity: skorka.gestosc,
    textTheme: _tytuly(skorka.gruboscTytulow),
    cardTheme: CardThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(wymiary.promienDuzy),
      ),
    ),
    extensions: [
      KoloryStatusow.zharmonizowane(
        zrodlo: paleta.kolor,
        jasnosc: jasnosc,
        kontrast: paleta.kontrast,
      ),
      wymiary,
    ],
  );
  if (!skorka.zaokraglonePrzyciski) return baza;
  final ksztalt = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(wymiary.promienMaly),
  );
  return baza.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: ksztalt),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: ksztalt),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: ksztalt),
    ),
  );
}

/// Grubość stylów tytułowych. ThemeData łączy ten TextTheme z domyślnym,
/// więc kolory i krój zostają, a rozmiary dołoży Theme.of.
TextTheme? _tytuly(FontWeight? grubosc) {
  if (grubosc == null) return null;
  final styl = TextStyle(fontWeight: grubosc);
  return TextTheme(
    displayLarge: styl,
    displayMedium: styl,
    displaySmall: styl,
    headlineLarge: styl,
    headlineMedium: styl,
    headlineSmall: styl,
    titleLarge: styl,
    titleMedium: styl,
    titleSmall: styl,
  );
}
```

Zmiana skórki to dla `MaterialApp` zwykła zmiana motywu, więc przenika się przez 400 ms jak zmiana akcentu. Przenikają się też tokeny: promień kart przechodzi z 16 do 4 przez 10 w połowie. Gęstość też przechodzi płynnie: `ThemeData.lerp` woła `VisualDensity.lerp`.

## 4. Skórki w providerach

### Pliki w zasobach

Wbudowane skórki to zasoby aplikacji. Dopisz katalog do `pubspec.yaml`:

```diff
 flutter:
   generate: true
   uses-material-design: true
+  assets:
+    - assets/skorki/
```

<details><summary>Pełny plik po zmianach: <code>pubspec.yaml</code> (33 linie)</summary>

```yaml
name: jezyki_i_motywy
description: "A new Flutter project."
publish_to: 'none'
version: 0.1.0+1

environment:
  sdk: ^3.14.2

dependencies:
  flutter:
    sdk: flutter
  flutter_riverpod: ^3.5.0
  go_router: ^18.2.1
  http: ^1.7.0
  intl: ^0.20.3
  material_color_utilities: ^0.13.0
  material_ui: ^1.1.0
  riverpod_annotation: ^4.0.8
  shared_preferences: ^2.5.6

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^6.0.0
  build_runner: ^2.17.1
  riverpod_generator: ^4.0.10
  shared_preferences_platform_interface: ^2.4.2

flutter:
  generate: true
  uses-material-design: true
  assets:
    - assets/skorki/
```

</details>

Wpis z ukośnikiem na końcu dołącza pliki z tego katalogu, ale nie z jego podkatalogów. Zasoby czyta się przez `AssetBundle`; globalny `rootBundle` jest w `package:flutter/services.dart`.

> **Pułapka:** `material_ui.dart` eksportuje klasę `AssetBundle`, ale nie `rootBundle`. Kod, który ma tylko import Materiala, dostaje błąd „Undefined name 'rootBundle'”. Dodaj `import 'package:flutter/services.dart' show rootBundle;`.

Odczyt zasobu jest asynchroniczny, a motyw potrzebny jest od pierwszej klatki. Dlatego `main()` wczytuje wbudowane skórki przed `runApp`, tak jak preferencje w module 1.4, i podstawia je w `ProviderScope(overrides:)`. Błąd we wbudowanej skórce to błąd programisty, więc `wczytajWbudowane` rzuca wyjątek z nazwą pliku i listą błędów. Aplikacja z takim plikiem się nie uruchomi, ale wcześniej zatrzyma ją test `każda skórka w assets/skorki`, który czyta wszystkie pliki z katalogu, a nie tylko te z listy.

### Skórka spod adresu

`pobierzSkorke` pobiera plik pakietem `http` (moduł 1.8) i stawia mu warunki, zanim odda go do `wczytajSkorke`:

| Warunek | Dlaczego | Kod błędu |
|---|---|---|
| `https`, a `http` tylko dla `localhost` | plik zmienia wygląd aplikacji; po zwykłym `http` ktoś po drodze może go podmienić | `zlyAdres` |
| odpowiedź w 10 s, status 200 | brak odpowiedzi nie może zawiesić ekranu | `bladSieci` |
| najwyżej 64 KiB | skórka ma kilkaset bajtów; duży plik to pomyłka albo atak | `zaDuzy` |
| UTF-8 | nazwy skórki mają polskie i arabskie litery | `zlyJson` |
| identyfikator inny niż wbudowanych | skórka z sieci nie może podszyć się pod „Domyślną” | `zajeteId` |

Bez nagłówka `charset` właściwość `Response.body` dekoduje tekst jako Latin-1, chyba że typ to `application/json` (moduł 1.8). Serwer plików, który wyda skórkę jako `text/plain`, zepsuje więc arabską nazwę („Zielona Dolina” ma same znaki ASCII i przejdzie). `utf8.decode(bodyBytes)` dekoduje zawsze UTF-8, a przy złych bajtach rzuca `FormatException`.

Na webie dochodzi CORS. Przeglądarka nie odda aplikacji odpowiedzi z innej domeny, jeśli serwer nie dołączy nagłówka `Access-Control-Allow-Origin`. `BrowserClient` z pakietu `http` 1.7 korzysta z `fetch`, a odrzucenie `fetch` (`TypeError`) zamienia na `ClientException` (`_toClientException` w `browser_client.dart`). `pobierzSkorke` łapie je razem z `TimeoutException` jako `bladSieci`. Plik skórki, który ma działać w aplikacji webowej, trzeba więc trzymać na serwerze, który wysyła ten nagłówek, albo w tej samej domenie co aplikacja.

Skórka z pliku to nadal tylko dane: nie wykona kodu, nie zmieni tekstów, nie doda ekranu. Najgorsze, co może zrobić poprawna skórka, to brzydki wygląd. Nieczytelny wygląd odrzuca sprawdzanie kontrastu.

### Providery

`lib/m2_5/wybrana_skorka.dart` ma siedem providerów:

- `wbudowaneSkorki`: skórki z zasobów, podstawiane w `main()`; bez podstawienia rzuca wyjątek z instrukcją;
- `klientHttp`: klient z `ref.onDispose(klient.close)`; w testach podstawia go `MockClient`;
- `SkorkaZAdresu`: ostatnia skórka spod adresu, zapamiętana jako tekst JSON pod kluczem `skorki.zAdresu`; przy starcie wczytana tą samą funkcją co z sieci, bo plik zapisany przez starszą wersję aplikacji mógł przestać być poprawny;
- `WybranaSkorka`: identyfikator wybranej skórki pod kluczem `skorki.skorka`;
- `dostepneSkorki`: wbudowane i ta spod adresu; element `?ref.watch(skorkaZAdresuProvider)` (null-aware element z Darta 3.8) dodaje ją tylko, gdy nie jest `null`;
- `aktywnaSkorka`: wybrana albo pierwsza, gdy zapisanego identyfikatora już nie ma (np. skórkę usunięto z nowej wersji aplikacji);
- `motywySkorki`: oba motywy. Skórka z `paleta: null` bierze kolor, wariant i kontrast z `wybranyAkcent` z modułu 2.4.

Ostatni provider zwraca rekord `Motywy` z modułu 2.4, więc rama `AplikacjaAkcentu` przyjmuje go parametrem `motywy` bez zmian. Wybór akcentu i wybór skórki są niezależne: skórka marki ignoruje akcent, ale go nie kasuje (ćwiczenie 1).

```dart
// plik: lib/m2_5/wybrana_skorka.dart
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_4/preferencje.dart';
import '../m2_4/aplikacja_akcentu.dart';
import '../m2_4/wybrany_akcent.dart';
import 'motyw_skorki.dart';
import 'skorka.dart';

part 'wybrana_skorka.g.dart';

/// Skórki dołączone do aplikacji, w kolejności na ekranie.
const sciezkiWbudowanych = [
  'assets/skorki/domyslna.json',
  'assets/skorki/kompaktowa.json',
  'assets/skorki/marka.json',
];

/// Wczytuje wbudowane skórki. Błąd w nich to błąd programisty: wyjątek.
Future<List<Skorka>> wczytajWbudowane(AssetBundle zasoby) async => [
  for (final sciezka in sciezkiWbudowanych)
    switch (wczytajSkorke(await zasoby.loadString(sciezka))) {
      SkorkaPoprawna(:final skorka) => skorka,
      SkorkaBledna(:final bledy) => throw StateError('$sciezka: $bledy'),
    },
];

/// Wbudowane skórki: wczytuje je main() przed runApp.
@Riverpod(keepAlive: true)
List<Skorka> wbudowaneSkorki(Ref ref) =>
    throw UnimplementedError('Podstaw skórki w ProviderScope(overrides:)');

@Riverpod(keepAlive: true)
http.Client klientHttp(Ref ref) {
  final klient = http.Client();
  ref.onDispose(klient.close);
  return klient;
}

/// Największy plik skórki, jaki przyjmujemy (64 KiB).
const najwiekszaSkorka = 64 * 1024;

/// Pobiera i sprawdza skórkę spod adresu [adres].
Future<WynikSkorki> pobierzSkorke(http.Client klient, Uri adres) async {
  SkorkaBledna blad(String kod) => SkorkaBledna([(kod: kod, pole: '$adres')]);
  // Tylko https; zwykłe http wyłącznie z tego komputera.
  final dozwolony =
      adres.isScheme('https') ||
      (adres.isScheme('http') && adres.host == 'localhost');
  if (!dozwolony) return blad('zlyAdres');
  final http.Response odpowiedz;
  try {
    odpowiedz = await klient.get(adres).timeout(const Duration(seconds: 10));
  } on Exception {
    // TimeoutException, http.ClientException (także CORS na webie)…
    return blad('bladSieci');
  }
  if (odpowiedz.statusCode != 200) return blad('bladSieci');
  if (odpowiedz.bodyBytes.length > najwiekszaSkorka) return blad('zaDuzy');
  try {
    // Bez charset `body` dekoduje Latin-1, jeśli typ to nie
    // application/json (moduł 1.8). JSON jest zawsze w UTF-8.
    return wczytajSkorke(utf8.decode(odpowiedz.bodyBytes));
  } on FormatException {
    return blad('zlyJson');
  }
}

/// Ostatnia skórka wczytana z adresu, zapamiętana jako tekst JSON.
@Riverpod(keepAlive: true)
class SkorkaZAdresu extends _$SkorkaZAdresu {
  static const klucz = 'skorki.zAdresu';

  @override
  Skorka? build() {
    final zapis = ref.watch(preferencjeProvider).getString(klucz);
    if (zapis == null) return null;
    // Zapis z innej wersji aplikacji mógł przestać być poprawny.
    return switch (wczytajSkorke(zapis)) {
      SkorkaPoprawna(:final skorka) => skorka,
      SkorkaBledna() => null,
    };
  }

  /// Pobiera skórkę i ją wybiera. Zwraca błędy; pusta lista: sukces.
  Future<List<BladSkorki>> wczytaj(Uri adres) async {
    final wynik = await pobierzSkorke(ref.read(klientHttpProvider), adres);
    switch (wynik) {
      case SkorkaBledna(:final bledy):
        return bledy;
      case SkorkaPoprawna(:final skorka)
          when ref.read(wbudowaneSkorkiProvider).any((s) => s.id == skorka.id):
        return [(kod: 'zajeteId', pole: 'id')];
      case SkorkaPoprawna(:final skorka, :final json):
        state = skorka;
        await ref.read(preferencjeProvider).setString(klucz, json);
        await ref.read(wybranaSkorkaProvider.notifier).ustaw(skorka.id);
        return const [];
    }
  }
}

/// Identyfikator skórki wybranej przez użytkownika.
@Riverpod(keepAlive: true)
class WybranaSkorka extends _$WybranaSkorka {
  static const klucz = 'skorki.skorka';

  @override
  String build() =>
      ref.watch(preferencjeProvider).getString(klucz) ?? 'domyslna';

  Future<void> ustaw(String id) async {
    state = id;
    await ref.read(preferencjeProvider).setString(klucz, id);
  }
}

/// Wbudowane skórki i ta z adresu, jeśli jest.
@riverpod
List<Skorka> dostepneSkorki(Ref ref) => [
  ...ref.watch(wbudowaneSkorkiProvider),
  ?ref.watch(skorkaZAdresuProvider),
];

/// Wybrana skórka; nieznany identyfikator daje pierwszą z listy.
@riverpod
Skorka aktywnaSkorka(Ref ref) {
  final id = ref.watch(wybranaSkorkaProvider);
  final skorki = ref.watch(dostepneSkorkiProvider);
  return skorki.firstWhere((s) => s.id == id, orElse: () => skorki.first);
}

/// Motywy ze skórki. Skórka bez stałej palety bierze akcent z modułu 2.4.
@riverpod
Motywy motywySkorki(Ref ref) {
  final skorka = ref.watch(aktywnaSkorkaProvider);
  final akcent = ref.watch(wybranyAkcentProvider);
  final paleta =
      skorka.paleta ??
      (
        kolor: ref.watch(zrodloAkcentuProvider),
        wariant: akcent.wariant,
        kontrast: akcent.kontrast,
      );
  return (
    jasny: motywSkorki(skorka, paleta, Brightness.light),
    ciemny: motywSkorki(skorka, paleta, Brightness.dark),
  );
}
```

W `wczytaj` ostatnie dwie gałęzie `switch` to ten sam typ, `SkorkaPoprawna`. Pierwsza ma strażnika `when`, więc druga wykona się tylko dla wolnego identyfikatora. Dwa nowe klucze preferencji trzeba dopisać do `allowList` w `main()` i w testach (moduł 1.4: klucz spoza listy rzuca błąd przy zapisie).

## 5. Ekran skórek

Ekran ma trzy części: listę skórek (`RadioGroup` z `RadioListTile`), pole adresu z przyciskiem „Wczytaj” i listą błędów pod spodem oraz podgląd. Podpis skórki mówi, skąd ma kolor: „Kolor akcentu z ustawień” albo „Stały kolor marki #2E7D32”. Wartość szesnastkową formatuje `szesnastkowo` z modułu 2.1. Błędy są w kolorze `colorScheme.error`, a każdy to jedno wywołanie `l10n.skorkiBlad(kod, pole)`. Przyciski podglądu korzystają z kluczy `anatomiaZapisz`, `anatomiaSzkic` i `anatomiaAnuluj` z modułu 2.1. Pole wyszukiwania w podglądzie niczego nie szuka: pokazuje, jak gęstość zmienia pola tekstowe.

Stan „trwa wczytywanie” i lista błędów należą tylko do tego ekranu, więc trzyma je `ConsumerStatefulWidget`, a nie provider. Po `await` ekran sprawdza `mounted`, bo użytkownik mógł go w tym czasie zamknąć.

```dart
// plik: lib/m2_5/skorki.dart
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m1_4/jezyk.dart';
import '../m1_4/preferencje.dart';
import '../m2_1/anatomia.dart' show szesnastkowo;
import '../m2_2/statusy.dart';
import '../m2_3/tryb_motywu.dart';
import '../m2_4/aplikacja_akcentu.dart';
import '../m2_4/wybrany_akcent.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/tokeny.dart';
import 'skorka.dart';
import 'wybrana_skorka.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {
        WybranyJezyk.klucz,
        WybranyMotyw.klucz,
        ...WybranyAkcent.klucze,
        WybranaSkorka.klucz,
        SkorkaZAdresu.klucz,
      },
    ),
  );
  final wbudowane = await wczytajWbudowane(rootBundle);
  runApp(
    ProviderScope(
      overrides: [
        preferencjeProvider.overrideWithValue(preferencje),
        wbudowaneSkorkiProvider.overrideWithValue(wbudowane),
      ],
      child: AplikacjaAkcentu(
        motywy: motywySkorkiProvider,
        ekran: const EkranSkorek(),
      ),
    ),
  );
}

/// Wybór skórki, wczytanie skórki z adresu i podgląd.
class EkranSkorek extends ConsumerStatefulWidget {
  const EkranSkorek({super.key});

  @override
  ConsumerState<EkranSkorek> createState() => _EkranSkorekState();
}

class _EkranSkorekState extends ConsumerState<EkranSkorek> {
  final _adres = TextEditingController();
  var _bledy = <BladSkorki>[];
  var _wczytywanie = false;

  @override
  void dispose() {
    _adres.dispose();
    super.dispose();
  }

  Future<void> _wczytaj() async {
    final adres = Uri.tryParse(_adres.text.trim());
    setState(() => _wczytywanie = true);
    final bledy = adres == null
        ? [(kod: 'zlyAdres', pole: _adres.text)]
        : await ref.read(skorkaZAdresuProvider.notifier).wczytaj(adres);
    if (!mounted) return;
    setState(() {
      _bledy = bledy;
      _wczytywanie = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final wymiary = context.wymiary;
    final tekst = Theme.of(context).textTheme;
    final jezyk = Localizations.localeOf(context).languageCode;
    final odstep = SizedBox(height: wymiary.odstepDuzy);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.skorkiTytul)),
      body: ListView(
        padding: EdgeInsets.all(wymiary.odstepDuzy),
        children: [
          Text(l10n.skorkiWybor, style: tekst.titleMedium),
          RadioGroup<String>(
            groupValue: ref.watch(aktywnaSkorkaProvider).id,
            onChanged: (id) =>
                ref.read(wybranaSkorkaProvider.notifier).ustaw(id!),
            child: Column(
              children: [
                for (final skorka in ref.watch(dostepneSkorkiProvider))
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    value: skorka.id,
                    // Nazwa to dane skórki: w jej pliku, w kilku językach.
                    title: Text(skorka.nazwa(jezyk)),
                    subtitle: Text(switch (skorka.paleta) {
                      null => l10n.skorkiPaletaUzytkownika,
                      final paleta => l10n.skorkiStalaPaleta(
                        szesnastkowo(paleta.kolor),
                      ),
                    }),
                  ),
              ],
            ),
          ),
          odstep,
          Text(l10n.skorkiZAdresu, style: tekst.titleMedium),
          SizedBox(height: wymiary.odstepSredni),
          Row(
            spacing: wymiary.odstepSredni,
            children: [
              Expanded(
                child: TextField(
                  controller: _adres,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(labelText: l10n.skorkiAdres),
                  onSubmitted: (_) => _wczytaj(),
                ),
              ),
              FilledButton(
                onPressed: _wczytywanie ? null : _wczytaj,
                child: Text(l10n.skorkiWczytaj),
              ),
            ],
          ),
          for (final blad in _bledy)
            Padding(
              padding: EdgeInsets.only(top: wymiary.odstepMaly),
              child: Text(
                l10n.skorkiBlad(blad.kod, blad.pole),
                style: tekst.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          odstep,
          Text(l10n.skorkiPodglad, style: tekst.titleMedium),
          SizedBox(height: wymiary.odstepSredni),
          Wrap(
            spacing: wymiary.odstepSredni,
            runSpacing: wymiary.odstepSredni,
            children: [
              FilledButton(onPressed: () {}, child: Text(l10n.anatomiaZapisz)),
              FilledButton.tonal(
                onPressed: () {},
                child: Text(l10n.anatomiaSzkic),
              ),
              OutlinedButton(
                onPressed: () {},
                child: Text(l10n.anatomiaAnuluj),
              ),
            ],
          ),
          SizedBox(height: wymiary.odstepSredni),
          TextField(
            decoration: InputDecoration(
              labelText: l10n.skorkiSzukaj,
              prefixIcon: const Icon(Icons.search),
            ),
          ),
          SizedBox(height: wymiary.odstepSredni),
          for (final projekt in projektyPrzykladowe) KartaProjektu(projekt),
        ],
      ),
    );
  }
}
```

### Teksty

Komunikat błędu to jeden `select` z jedenastoma kodami i listą `x-wartosci` (moduł 1.7). Pole `pole` to miejsce w pliku JSON, nazwa pary ról albo adres i nie jest tłumaczone. W arabskim komunikacie przed `#RRGGBB` stoi znak LRM (`\u200E`), a w etykiecie pola adresu przed `(https)` znak RLM (`\u200F`), żeby nawiasy i krzyżyk nie przeskoczyły na złą stronę (moduł 1.5). W pliku ARB są zapisane jako sekwencje `\u`, nie jako wklejone znaki. Dopisz do `lib/l10n/app_pl.arb`:

```json
  "skorkiTytul": "Skórki",
  "@skorkiTytul": {"description": "Tytuł ekranu wyboru skórki (moduł 2.5); skórka = zestaw kolorów, zaokrągleń i odstępów aplikacji", "x-ekran": "EkranSkorek, pasek aplikacji"},
  "skorkiWybor": "Skórka",
  "@skorkiWybor": {"description": "Nagłówek listy dostępnych skórek", "x-ekran": "EkranSkorek"},
  "skorkiPaletaUzytkownika": "Kolor akcentu z ustawień",
  "@skorkiPaletaUzytkownika": {"description": "Podpis skórki, która bierze kolor akcentu wybrany przez użytkownika", "x-ekran": "EkranSkorek, lista skórek"},
  "skorkiStalaPaleta": "Stały kolor marki {kolor}",
  "@skorkiStalaPaleta": {
    "description": "Podpis skórki ze stałym kolorem; kolor to zapis szesnastkowy",
    "x-ekran": "EkranSkorek, lista skórek",
    "placeholders": {"kolor": {"type": "String", "example": "#2E7D32"}}
  },
  "skorkiZAdresu": "Skórka z adresu",
  "@skorkiZAdresu": {"description": "Nagłówek sekcji wczytywania skórki z pliku JSON w internecie", "x-ekran": "EkranSkorek"},
  "skorkiAdres": "Adres pliku JSON (https)",
  "@skorkiAdres": {"description": "Etykieta pola z adresem pliku skórki", "x-ekran": "EkranSkorek, skórka z adresu"},
  "skorkiWczytaj": "Wczytaj",
  "@skorkiWczytaj": {"description": "Przycisk pobierający skórkę spod podanego adresu", "x-ekran": "EkranSkorek, skórka z adresu"},
  "skorkiBlad": "{kod, select, zlyJson{Plik nie jest obiektem JSON.} zlyTyp{Pole „{pole}” ma zły typ.} brakPola{Brak pola „{pole}”.} zlyKolor{Pole „{pole}” nie jest kolorem #RRGGBB.} zlaWartosc{Pole „{pole}” ma niedozwoloną wartość.} nieznanaWersja{Ta wersja aplikacji nie zna tego formatu skórki.} slabyKontrast{Za słaby kontrast: {pole}.} zlyAdres{Niedozwolony adres: {pole}. Użyj https.} bladSieci{Nie udało się pobrać pliku {pole}.} zaDuzy{Plik {pole} jest za duży.} zajeteId{Skórka o tym identyfikatorze już istnieje.} other{Błąd w pliku skórki.}}",
  "@skorkiBlad": {
    "description": "Opis błędu w pliku skórki; pole to miejsce w pliku JSON, nazwa pary ról albo adres (nie tłumacz)",
    "x-ekran": "EkranSkorek, pod polem adresu",
    "placeholders": {
      "kod": {"type": "String", "x-wartosci": ["zlyJson", "zlyTyp", "brakPola", "zlyKolor", "zlaWartosc", "nieznanaWersja", "slabyKontrast", "zlyAdres", "bladSieci", "zaDuzy", "zajeteId"]},
      "pole": {"type": "String", "example": "paleta.kolor"}
    }
  },
  "skorkiPodglad": "Podgląd",
  "@skorkiPodglad": {"description": "Nagłówek części ekranu z komponentami w wybranej skórce", "x-ekran": "EkranSkorek"},
  "skorkiSzukaj": "Szukaj w projektach",
  "@skorkiSzukaj": {"description": "Etykieta przykładowego pola wyszukiwania w podglądzie skórki", "x-ekran": "EkranSkorek, podgląd"}
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "skorkiTytul": "Skins",
  "skorkiWybor": "Skin",
  "skorkiPaletaUzytkownika": "Accent color from settings",
  "skorkiStalaPaleta": "Fixed brand color {kolor}",
  "skorkiZAdresu": "Skin from a URL",
  "skorkiAdres": "JSON file URL (https)",
  "skorkiWczytaj": "Load",
  "skorkiBlad": "{kod, select, zlyJson{The file is not a JSON object.} zlyTyp{Field “{pole}” has the wrong type.} brakPola{Field “{pole}” is missing.} zlyKolor{Field “{pole}” is not a #RRGGBB color.} zlaWartosc{Field “{pole}” has a value that is not allowed.} nieznanaWersja{This version of the app does not know this skin format.} slabyKontrast{Contrast too low: {pole}.} zlyAdres{URL not allowed: {pole}. Use https.} bladSieci{Could not download {pole}.} zaDuzy{The file {pole} is too large.} zajeteId{A skin with this ID already exists.} other{Error in the skin file.}}",
  "skorkiPodglad": "Preview",
  "skorkiSzukaj": "Search projects"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "skorkiTytul": "المظاهر",
  "skorkiWybor": "المظهر",
  "skorkiPaletaUzytkownika": "لون التمييز من الإعدادات",
  "skorkiStalaPaleta": "لون ثابت للعلامة التجارية {kolor}",
  "skorkiZAdresu": "مظهر من عنوان",
  "skorkiAdres": "عنوان ملف JSON \u200F(https)",
  "skorkiWczytaj": "تحميل",
  "skorkiBlad": "{kod, select, zlyJson{الملف ليس كائن JSON.} zlyTyp{نوع الحقل «{pole}» غير صحيح.} brakPola{الحقل «{pole}» مفقود.} zlyKolor{الحقل «{pole}» ليس لونًا بصيغة \u200E#RRGGBB.} zlaWartosc{قيمة الحقل «{pole}» غير مسموح بها.} nieznanaWersja{لا يعرف هذا الإصدار من التطبيق صيغة هذا المظهر.} slabyKontrast{التباين ضعيف جدًا: {pole}.} zlyAdres{العنوان غير مسموح به: {pole}. استخدم https.} bladSieci{تعذّر تنزيل {pole}.} zaDuzy{الملف {pole} كبير جدًا.} zajeteId{يوجد مظهر بهذا المعرّف بالفعل.} other{خطأ في ملف المظهر.}}",
  "skorkiPodglad": "معاينة",
  "skorkiSzukaj": "البحث في المشاريع"
```

Wygeneruj klasy i providery, potem uruchom przykład:

```console
$ flutter gen-l10n
$ dart run tool/generuj_pseudo.dart
$ dart run build_runner build
$ flutter run -d chrome -t lib/m2_5/skorki.dart --dart-define=JEZYK=pl
```

Wybierz „Kompaktowa”:

![Ekran „Skórki” w jasnym motywie ze skórką kompaktową: lista trzech skórek z zaznaczoną „Kompaktowa”, pod nimi pole „Adres pliku JSON (https)” z przyciskiem „Wczytaj” o lekko zaokrąglonych rogach, podgląd z prostokątnymi przyciskami „Zapisz”, „Szkic”, „Anuluj”, pole wyszukiwania i ciasno ułożone karty projektów z małymi zaokrągleniami](img/m2_5_kompaktowa.png)

Elementy listy, pola i przyciski są niższe (gęstość), karty mają mniejsze odstępy i zaokrąglenia (tokeny), a przyciski straciły kształt pigułki. Kolor się nie zmienił, bo obie skórki biorą akcent z ustawień.

Ta sama aplikacja po angielsku w ciemnym motywie ze skórką marki:

![Ekran „Skins” w ciemnym motywie ze skórką „Green Valley (client brand)”: pogrubione nagłówki „Skin”, „Skin from a URL”, „Preview” i nazwy projektów, jasnozielony przycisk „Load” i „Save” o małym zaokrągleniu, ciemnozielony „Draft”, karty projektów prawie bez zaokrągleń, statusy „Done”, „In progress”, „At risk”, „Blocked”](img/m2_5_marka_en_ciemny.png)

W ciemnym motywie `primary` to jasna zieleń `#A5D6A7` z pliku skórki, tytuły mają grubość 700, karty promień 4. Statusy z modułu 2.2 przesunęły się w stronę zieleni, bo `zharmonizowane` dostaje kolor marki.

### Testy

Format skórki da się przetestować bez ekranu: każdy plik z `assets/skorki`, każdy rodzaj błędu, liczby całkowite i ułamkowe oraz `pobierzSkorke` z `MockClient` (adres, status, rozmiar, UTF-8). Testom ekranu zostaje wybór i zapis skórki, stała paleta mimo zapisanego akcentu, nieznany identyfikator i skórka spod adresu, także po ponownym uruchomieniu.

Skórki z zasobów wczytuje w testach `rootBundle`, raz na plik testów, w `setUpAll` (robi to pomocnicza funkcja `wczytajSkorkiRaz`). `flutter test` dołącza zasoby z `pubspec.yaml`, więc testy czytają te same pliki co aplikacja.

Tej funkcji i reszty wspólnego przygotowania testów potrzebują też testy z modułów 2.6 i 2.7, dlatego mają osobny plik. `uruchom` ustawia język, rozmiar okna i preferencje, a w `ProviderScope` podmienia skórki wbudowane na wczytane w teście (i opcjonalnie klienta HTTP).

<details><summary>Pełny plik: <code>test/m2_5/pomocnicze.dart</code> (70 linii)</summary>

```dart
// plik: test/m2_5/pomocnicze.dart
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jezyki_i_motywy/m1_4/jezyk.dart';
import 'package:jezyki_i_motywy/m1_4/preferencje.dart';
import 'package:jezyki_i_motywy/m2_3/tryb_motywu.dart';
import 'package:jezyki_i_motywy/m2_4/aplikacja_akcentu.dart';
import 'package:jezyki_i_motywy/m2_4/wybrany_akcent.dart';
import 'package:jezyki_i_motywy/m2_5/skorka.dart';
import 'package:jezyki_i_motywy/m2_5/skorki.dart';
import 'package:jezyki_i_motywy/m2_5/wybrana_skorka.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencje jak w main(): wszystkie klucze na liście allowList.
Future<SharedPreferencesWithCache> preferencjeTestowe() =>
    SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {
          WybranyJezyk.klucz,
          WybranyMotyw.klucz,
          ...WybranyAkcent.klucze,
          WybranaSkorka.klucz,
          SkorkaZAdresu.klucz,
        },
      ),
    );

/// Skórki z assets/skorki, wczytane raz dla pliku testów.
late List<Skorka> wbudowane;

void wczytajSkorkiRaz() {
  setUpAll(() async => wbudowane = await wczytajWbudowane(rootBundle));
}

Skorka skorka(String id) => wbudowane.firstWhere((s) => s.id == id);

/// Uruchamia ekran skórek po polsku.
Future<SharedPreferencesWithCache> uruchom(
  WidgetTester tester, {
  SharedPreferencesWithCache? preferencje,
  http.Client? klient,
}) async {
  tester.platformDispatcher.localesTestValue = [const Locale('pl')];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final zapis = preferencje ?? await preferencjeTestowe();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencjeProvider.overrideWithValue(zapis),
        wbudowaneSkorkiProvider.overrideWithValue(wbudowane),
        if (klient != null) klientHttpProvider.overrideWithValue(klient),
      ],
      child: AplikacjaAkcentu(
        motywy: motywySkorkiProvider,
        ekran: const EkranSkorek(),
      ),
    ),
  );
  return zapis;
}

/// Motyw, który widzi ekran w tej klatce.
ThemeData motywEkranu(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(EkranSkorek)));
```

</details>

```console
$ flutter test -j 2 test/m2_5
…
00:02 +21: All tests passed!
```

## 6. Granice skórek

Skórka w tym kształcie zmienia kolory, tokeny, gęstość, kształt przycisków i grubość tytułów. Nie zmieni:

- **kroju pisma.** Krój musi być w aplikacji (zasoby w `pubspec.yaml`) albo wczytany w trakcie działania przez `FontLoader` z `package:flutter/services.dart`. Skórka mogłaby wybierać spośród krojów dołączonych do aplikacji, ale wtedy każdy krój musi obsłużyć polski i arabski (moduł 1.5).
- **ikon, obrazów i układu ekranów.** To kod, a skórka jest danymi. Logo klienta to osobny zasób, który aplikacja pokazuje w swoim miejscu.
- **tekstów.** Nazwa produktu klienta w tekstach interfejsu to sprawa ARB i nadpisań z modułu 1.8, a nie motywu.
- **komponentów, których format nie zna.** Każde nowe pole (np. kształt pól tekstowych) to zmiana formatu, kod w `_Czytnik` i `motywSkorki` oraz testy. Gdy zmiana nie jest zgodna wstecz, rośnie `wersjaFormatu`.

Skórka z sieci nie ma też podpisu: każdy, kto poda adres, wczyta swój plik. W tym przykładzie to wybór użytkownika, więc wystarczają ograniczenia z sekcji 4. Jeśli skórkę ustawia administrator dla całej firmy, lepiej pobierać ją z serwera aplikacji po zalogowaniu, tak jak teksty w module 1.8.

## Ćwiczenia

### Ćwiczenie 1: Akcent i marka (Przewidź wynik)

Użytkownik wybrał w module 2.4 czerwony akcent `#D32F2F`. Na ekranie skórek wybiera „Zielona Dolina (marka klienta)”, a potem z powrotem „Domyślna”. Jaki `primary` ma jasny motyw po każdym kroku i co jest zapisane pod kluczem `akcent.kolor`?

<details>
<summary>Odpowiedź</summary>

Na starcie domyślna skórka bierze czerwony akcent: paleta to `ColorScheme.fromSeed(seedColor: Color(0xFFD32F2F))`. Po wyborze marki `primary` to `#1B5E20` z pola `role.jasny.primary`, a reszta palety pochodzi z `#2E7D32`. Pod `akcent.kolor` nadal jest `#D32F2F`: `motywySkorki` nie czyta akcentu, gdy skórka ma stałą paletę, ale `wybranyAkcent` niczego nie kasuje. Po powrocie do domyślnej wraca czerwona paleta. Na ekranie akcentu warto by przy skórce ze stałą paletą pokazać informację, że wybór koloru teraz nie działa.

</details>

### Ćwiczenie 2: Promień jako double (Znajdź błąd)

Ktoś skrócił odczyt promienia:

```dart nocheck
double promienDuzy(String tekst) {
  final json = jsonDecode(tekst) as Map<String, Object?>;
  final promienie = json['promienie'] as Map<String, Object?>;
  return promienie['duzy'] as double;
}
```

Działa dla `{"promienie": {"duzy": 4.5}}`. Co się stanie dla skórki marki, która ma `"duzy": 4`?

<details>
<summary>Odpowiedź</summary>

`jsonDecode` zwraca dla `4` wartość typu `int`, a `int` nie jest podtypem `double`, więc rzutowanie rzuca `TypeError` z komunikatem `type 'int' is not a subtype of type 'double' in type cast`. Poprawnie: sprawdzić `num` i wołać `toDouble()`, jak `wymiar` w `_Czytnik`. Dodatkowo kod nie sprawdza zakresu i braku pola: `"duzy": -5` przejdzie, a skórka bez `promienie` rzuci `TypeError` przy rzutowaniu `null`.

</details>

### Ćwiczenie 3: Skórka wysokiego kontrastu (Zadanie)

Napisz skórkę `assets/skorki/wysoki_kontrast.json` z kolorem projektu `#3F6FB5`, w której każda para z `paryTekstu` (moduł 2.4) ma w obu motywach kontrast co najmniej 7:1 (poziom AAA w WCAG). Nie nadpisuj ról. Skórki nie dopisuj do `sciezkiWbudowanych`: przyda się do wczytania spod adresu.

<details>
<summary>Rozwiązanie referencyjne</summary>

```json
{
  "format": 1,
  "id": "wysoki-kontrast",
  "nazwa": {"pl": "Wysoki kontrast", "en": "High contrast", "ar": "تباين عالٍ"},
  "paleta": {"kolor": "#3F6FB5", "wariant": "tonalSpot", "kontrast": 1}
}
```

Kontrast palety ustawia `contrastLevel` z modułu 2.1: przy 1 algorytm dobiera tony ról tak, żeby pary spełniały wyższe progi. Ręczne nadpisywanie ról nie jest potrzebne. Przy stałej palecie skórka przechodzi też sprawdzanie kontrastu w `wczytajSkorke`. Jak w pozostałych skórkach możesz dodać np. `"przyciski": "zaokraglone"`.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Uwagi |
|---|---|---|
| skórka | tokeny i kilka ustawień motywu jako JSON | dane, nie kod |
| `"format": 1` | wersja formatu | sprawdzana pierwsza; nieznana kończy odczyt |
| `"paleta": "uzytkownika"` | kolor z ustawień akcentu | role wtedy niedozwolone |
| `role` | nadpisanie ról przez `copyWith` | tylko przy stałej palecie, potem kontrola kontrastu |
| `sealed class WynikSkorki` | wynik bez wyjątków | `SkorkaPoprawna` / `SkorkaBledna` |
| `(kod, pole)` | błąd do `select` w ARB | parser nie tworzy tekstów |
| `Null _blad(…)` | zapisuje błąd, zwraca null | pasuje jako gałąź `switch` |
| `int` / `double` z `jsonDecode` | `4` to `int`, `4.5` to `double` | czytaj `num`, `toDouble()` |
| `TextTheme(titleLarge: TextStyle(fontWeight: …))` | sama grubość | rozmiar dołoży `Theme.of` |
| `FilledButton.styleFrom(shape: …)` | kształt przycisków | kolory zostają z palety |
| `visualDensity: null` | gęstość domyślna dla platformy | |
| `rootBundle` | zasoby aplikacji | import z `services.dart`, nie z Materiala |
| `assets: - katalog/` | pliki z katalogu | bez podkatalogów |
| `utf8.decode(bodyBytes)` | UTF-8 bez względu na nagłówek | `body` bez `charset` to Latin-1 (poza `application/json`) |
| CORS na webie | `fetch` odrzucony → `ClientException` | serwer musi wysłać `Access-Control-Allow-Origin` |
| `?wyrazenie` w liście | element tylko, gdy nie jest null | Dart 3.8 |

## Podsumowanie

1. Skórka to plik JSON z kilkoma polami w języku projektu: paleta, role, tokeny, gęstość, kształt przycisków, grubość tytułów. Jedna funkcja buduje z niej `ThemeData`, a domyślna skórka daje dokładnie dotychczasowy motyw.
2. Plik ma wersję formatu, sprawdzaną pierwszą. Odczyt zbiera wszystkie błędy jako kody i miejsca w pliku; komunikaty tłumaczy aplikacja przez `select` w ARB.
3. Stała paleta marki może nadpisać kilka ról i musi przejść kontrolę kontrastu. Skórka bez stałej palety bierze akcent użytkownika, a wybór akcentu przetrwa przejście na skórkę marki.
4. Wbudowane skórki wczytuje `main()` przed `runApp`, a test sprawdza każdy plik z katalogu. Skórkę spod adresu ograniczają https, rozmiar, czas, UTF-8 i unikalny identyfikator; na webie dochodzi CORS.
5. Skórka nie zmieni krojów, ikon, układu ani tekstów: to kod i ARB, nie motyw.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.4 Kolor akcentu wybierany przez użytkownika](04-akcent.md) · **Następny moduł:** [2.6 Dostępność wyglądu](06-dostepnosc.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
