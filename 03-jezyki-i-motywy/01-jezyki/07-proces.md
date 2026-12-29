---
id: "1.7"
title: "Proces tłumaczenia"
difficulty: "intermediate"
section: "01-jezyki"
prerequisites:
  - "ARB w praktyce"
---

# 1.7 Proces tłumaczenia

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [ARB w praktyce](02-arb.md), [Arabski: pismo od prawej do lewej](05-rtl.md)
- **Cele nauki:**
  1. Wiedzieć, które błędy w plikach ARB `flutter gen-l10n` zgłasza, które tylko liczy, a które przepuszcza bez słowa
  2. Używać opcji `untranslated-messages-file` i `required-resource-attributes`
  3. Napisać w Darcie własne sprawdzenie plików ARB: brakujące i nadmiarowe klucze, argumenty, formy liczby mnogiej, wartości `select`, nieużywane klucze
  4. Przygotować teksty dla tłumacza: opisy, kontekst, własne atrybuty
  5. Wykrywać przepełnienia i teksty wpisane na sztywno pseudolokalizacją
  6. Złożyć z tego jedną kontrolę do CI

---

Dopóki teksty pisze jeden programista w dwóch językach, błędy w tłumaczeniach widać od razu. Gdy dochodzi trzeci język, tłumacz spoza zespołu i kilka osób dopisujących klucze, pliki ARB zaczynają się rozjeżdżać: komuś ucieknie klucz, tłumacz poprawi literówkę w nazwie argumentu, arabskiemu tekstowi zabraknie jednej z sześciu form liczby mnogiej. Część takich błędów zatrzyma generator, część zobaczysz dopiero w działającej aplikacji, a część nigdy, bo trafi tylko do użytkowników w danym języku.

Najgroźniejsze są te ostatnie, bo nie przerywają budowania. Skoro nie da się przeczytać każdego ekranu w każdym języku przed każdym wydaniem, potrzebna jest kontrola, która robi to mechanicznie i zatrzymuje zmianę, zanim trafi do użytkowników.

W tym module sprawdzisz na kopii projektu, co dokładnie generator mówi o każdym rodzaju błędu, i dopiszesz to, czego nie mówi: bibliotekę sprawdzającą pliki ARB z małym skryptem w `tool/`, pseudolokalizację, która pokazuje przepełnienia bez czekania na tłumacza, i skrypt dla CI, który łączy wszystko w jedno polecenie.

## 1. Co generator sprawdza, a czego nie

Każdy wiersz tabeli to osobny eksperyment na kopii projektu z modułu 1.6: jeden błąd w ARB, potem `flutter gen-l10n` i `flutter analyze`.

| Błąd w ARB | `flutter gen-l10n` | Skutek |
|---|---|---|
| brak klucza w tłumaczeniu | liczy: `"en": 1 untranslated message(s).` | użytkownik widzi tekst z szablonu, czyli po polsku |
| klucz jest w tłumaczeniu, a nie ma go w szablonie | nic | klucz pominięty (moduł [1.5](05-rtl.md)) |
| literówka w argumencie tłumaczenia (`{liczb}`) | nic | nowy parametr `Object` we wszystkich klasach, błąd dopiero w analizatorze (moduł [1.2](02-arb.md#błąd-którego-generator-nie-zgłasza)) |
| brak formy liczby mnogiej (arabskie `two`) | nic | `intl` bierze inną formę |
| `plural` bez `other` | błąd składni, przerywa | nic się nie generuje |
| literówka w wartości `select` (`nieznay`) | nic | wybiera się gałąź `other` |
| brak opisu `@klucz` w szablonie | nic | tłumacz zgaduje kontekst |

Dwa wiersze wymagają komentarza. Gdy arabskiemu tekstowi brakuje formy `two`, `Intl.pluralLogic` z `intl` (`lib/intl.dart`) dla liczby 2 zwraca `two ?? few ?? other`, czyli formę `few`, napisaną dla liczb 3–10. Tekst się pokaże, tylko z błędem gramatycznym, którego programista nieznający arabskiego nie zauważy. Literówka w wartości `select` jest jeszcze cichsza: w angielskim `arbDodalZadania` z gałęzią `nieznay{…}` zamiast `nieznany{…}` wywołanie `arbDodalZadania('', 'nieznany', 3)` nie trafia w żadną gałąź poza `other` i zwraca `" added 3 tasks"`, z pustym imieniem na początku.

Generator ma dwie opcje, które pokrywają część tej tabeli.

### Raport nieprzetłumaczonych tekstów: `untranslated-messages-file`

Bez żadnej opcji generator kończy się sukcesem i wypisuje tylko liczby. Tak wygląda wynik po usunięciu z kopii `app_en.arb` dwóch kluczy, `arbSekcjaCzas` i `formatyDataKrotka`:

```console
$ flutter gen-l10n
Because l10n.yaml exists, the options defined there will be used instead.
To use the command line arguments, delete the l10n.yaml file in the Flutter project.


"en": 2 untranslated message(s).
To see a detailed report, use the untranslated-messages-file 
option in the l10n.yaml file:
untranslated-messages-file: desiredFileName.txt
<other option>: <other selection> 


This will generate a JSON format file containing all messages that 
need to be translated.
```

Dwie pierwsze linie generator wypisuje zawsze, gdy projekt ma `l10n.yaml`. Raport z nazwami kluczy daje opcja z podpowiedzi. Plik nie musi mieć rozszerzenia `.txt`, zawartość i tak jest w JSON-ie:

```yaml
untranslated-messages-file: nieprzetlumaczone.json
```

```console
$ flutter gen-l10n
Because l10n.yaml exists, the options defined there will be used instead.
To use the command line arguments, delete the l10n.yaml file in the Flutter project.


$ cat nieprzetlumaczone.json
{
  "en": [
    "arbSekcjaCzas",
    "formatyDataKrotka"
  ]
}
```

Z włączoną opcją generator nie wypisuje już liczb w konsoli (metoda `writeOutputFiles` w `flutter_tools/lib/src/localizations/gen_l10n.dart` albo zapisuje plik, albo drukuje podsumowanie). Gdy wszystko jest przetłumaczone, plik nadal powstaje i zawiera `{}`. Przy kilku językach między ich listami stoi pusta linia, bo generator składa ten plik ręcznie, a nie koderem JSON.

> **Pułapka:** ścieżka jest względna do katalogu projektu, a generator nie tworzy katalogów. Z `untranslated-messages-file: build/nieprzetlumaczone.json` w świeżym klonie, bez katalogu `build/`, generowanie kończy się błędem:
>
> ```console
> Flutter failed to write to a file at "/…/build/nieprzetlumaczone.json". The file or directory could not be found.
> PathNotFoundException: Cannot open file, path = '/…/build/nieprzetlumaczone.json' (OS Error: No such file or directory, errno = 2)
> This can sometimes happen if the file was deleted or moved while the tool was running. Try running "flutter clean" and try again.
> ```

Raport mówi tylko o brakujących kluczach. Projekt tej części tej opcji nie włącza, bo skrypt z sekcji 2 wypisuje to samo razem z resztą problemów.

### Wymagane metadane: `required-resource-attributes`

Druga opcja wymaga, żeby każdy klucz szablonu miał wpis `@klucz`. Klucz bez niego przerywa generowanie:

```console
$ flutter gen-l10n
…
Resource attribute "@procesProba" was not found. Please ensure that each resource has a corresponding @resource.
```

Sprawdzenie dotyczy tylko szablonu: pliki tłumaczeń metadanych nie potrzebują. Wymaga też samej obecności wpisu, a nie opisu. `"@procesProba": {}` przechodzi bez uwag, bo `_attributes` w `gen_l10n_types.dart` sprawdza tylko, czy `@klucz` istnieje i czy jest mapą. Opis dla tłumacza musi więc sprawdzić ktoś inny. Szablon projektu ma metadane przy każdym kluczu od modułu 0.2, więc opcję możesz włączyć od razu:

```diff
 output-localization-file: app_localizations.dart
 nullable-getter: false
 preferred-supported-locales: [en]
+required-resource-attributes: true
```

## 2. Własne sprawdzenie plików ARB

Resztę tabeli z sekcji 1 sprawdzisz sam. Plik ARB to JSON, więc sprawdzi go zwykły Dart, bez Fluttera. Kod dzieli się na dwie części:

- **biblioteka `lib/m1_7/spojnosc_arb.dart`**: same funkcje na danych, bez czytania plików, więc łatwo je testować na przykładach,
- **skrypt `tool/sprawdz_arb.dart`**: czyta `l10n.yaml`, pliki ARB i kod, woła bibliotekę i kończy się kodem 1, gdy coś znajdzie.

Katalog `tool/` to umowny katalog Darta na skrypty dla programistów: nie trafia do aplikacji, a `dart run tool/sprawdz_arb.dart` uruchamia skrypt z pakietami projektu. Biblioteka nie może importować Fluttera, bo `dart run` uruchamia zwykłą maszynę wirtualną Darta. `package:intl` jest czystym Dartem, więc wolno go użyć.

### Co sprawdza biblioteka

`sprawdzSpojnosc(szablon, tlumaczenia)` zwraca listę uwag:

- **szablon**: każdy klucz ma niepusty `description`,
- **każdy plik tłumaczenia**: brakujące klucze i klucze, których nie ma w szablonie,
- **argumenty**: zbiór argumentów tłumaczenia jest taki sam jak w szablonie, w obie strony, bo zgubiony `{kto}` to zgubiona informacja,
- **`plural`**: każdy ma wszystkie formy, których używa język pliku (szablon też),
- **`select`**: każda wartość gałęzi jest na liście dozwolonych wartości.

Do trzech ostatnich punktów trzeba rozebrać komunikat ICU. Funkcja `rozbierz` to mały parser rekurencyjny: zwykły tekst czyta do `{` albo `}`, w `{` odczytuje nazwę argumentu, a jeśli po niej stoi `plural` albo `select`, czyta przypadki `nazwa{tekst}`, w których tekst może znów zawierać argumenty. Formaty dat i liczb (`{kiedy, date, ::yMMMd}`) pomija do klamry i zapisuje tylko, które argumenty je mają (wykorzysta to moduł 1.8). Projekt nie włącza `use-escaping` (moduł [1.2](02-arb.md#7-klamry-i-apostrofy-use-escaping)), więc apostrofów parser nie obsługuje.

### Skąd wiadomo, jakich form wymaga język

Listę form liczby mnogiej można przepisać z tabel CLDR, ale lepiej zapytać tę samą funkcję, której używa wygenerowany kod. `formyLiczbyMnogiej` woła `Intl.pluralLogic` dla liczb 0–200 i kilku ułamków, z każdą formą podpisaną jej nazwą, i zbiera wyniki. Parametr `useExplicitNumberCases: false` wyłącza skrót, który dla liczb 0, 1 i 2 bierze `zero`, `one` i `two` niezależnie od reguły języka. Bez niego wynik dla polskiego zawierałby `zero`, choć polska reguła go nie ma. Wynik: angielski `one, other`, polski `one, few, many, other` (`other` dla ułamków), arabski wszystkie sześć form.

Dokładne przypadki `=0`, `=1`, `=2` są dodatkiem i nie zastępują żadnej formy, dlatego `procesBrakuje` z sekcji 3 ma po polsku `=0{…}` obok czterech form.

### Wartości `select`: dlaczego nie porównywać z szablonem

Kuszące jest wymaganie, żeby każdy `select` tłumaczenia miał te same gałęzie co szablon. Na plikach projektu taka reguła zgłasza błąd w obu angielskich komunikatach z `rodzaj`:

```console
app_en.arb: arbZamknalProjekt: select {rodzaj}: brak zenski, meski, spoza szablonu nieznany
app_en.arb: arbDodalZadania: select {rodzaj}: brak zenski, meski, spoza szablonu nieznany
```

Błędu tam jednak nie ma. Polski szablon ma gałęzie `zenski`, `meski` i `other` („Ktoś dodał”), bo czasownik zależy od rodzaju. Angielski nie potrzebuje rodzaju, ale ma osobną gałąź `nieznany` („Someone added”). Każdy język ma prawo do innego zestawu gałęzi.

Literówkę od celowej różnicy odróżnia dopiero lista wartości, które przekazuje kod. W tym projekcie to nazwy wartości `enum Rodzaj` z modułu 1.2. Generator nie ma na nią miejsca, ale przepuszcza dodatkowe pola w opisie parametru (z polem `x-wartosci` generowanie kończy się bez uwag), więc lista może stać obok opisu, który już tam jest dla tłumacza:

```diff
-      "rodzaj": {"type": "String", "description": "zenski, meski albo nieznany"},
+      "rodzaj": {"type": "String", "description": "zenski, meski albo nieznany", "x-wartosci": ["zenski", "meski", "nieznany"]},
```

Zmień tak obie linie `"rodzaj"` w `lib/l10n/app_pl.arb` (w `@arbZamknalProjekt` i `@arbDodalZadania`). Przedrostek `x-` to tylko konwencja tego projektu, która mówi, że pole jest własne. Biblioteka sprawdza `select` tylko wtedy, gdy szablon podaje listę: gałąź musi być wartością z listy albo `other`.

Utwórz `lib/m1_7/spojnosc_arb.dart`:

<details><summary>Pełny plik: <code>lib/m1_7/spojnosc_arb.dart</code> (273 linie)</summary>

```dart
// plik: lib/m1_7/spojnosc_arb.dart
import 'dart:convert';

import 'package:intl/intl.dart';

/// Plik ARB: nazwa i wpisy (klucze tekstów i ich metadane `@klucz`).
class PlikArb {
  PlikArb(this.nazwa, this.wpisy);

  factory PlikArb.zTekstu(String nazwa, String tekst) =>
      PlikArb(nazwa, jsonDecode(tekst) as Map<String, Object?>);

  final String nazwa;
  final Map<String, Object?> wpisy;

  /// Język z `@@locale`, a gdy go brak, z nazwy pliku (app_pl.arb → pl).
  String get jezyk =>
      wpisy['@@locale'] as String? ??
      RegExp(r'_([a-zA-Z_]+)\.arb$').firstMatch(nazwa)!.group(1)!;

  /// Klucze tekstów, bez metadanych.
  Iterable<String> get klucze => wpisy.keys.where((k) => !k.startsWith('@'));

  String tekst(String klucz) => wpisy[klucz]! as String;

  /// Opis dla tłumacza z `@klucz.description` albo null.
  String? opis(String klucz) =>
      (wpisy['@$klucz'] as Map<String, Object?>?)?['description'] as String?;

  /// Wartości argumentu select z `@klucz.placeholders.argument.x-wartosci`.
  List<String>? wartosci(String klucz, String argument) {
    final metadane = wpisy['@$klucz'] as Map<String, Object?>?;
    final placeholdery = metadane?['placeholders'] as Map<String, Object?>?;
    final opis = placeholdery?[argument] as Map<String, Object?>?;
    return (opis?['x-wartosci'] as List<Object?>?)?.cast<String>();
  }
}

/// Jeden znaleziony problem.
class Uwaga {
  const Uwaga(this.plik, this.klucz, this.opis);

  final String plik;
  final String klucz;
  final String opis;

  @override
  String toString() => '$plik: $klucz: $opis';
}

/// Rozgałęzienie komunikatu: `{argument, plural|select, przypadek{…} …}`.
typedef Wybor = ({String argument, String rodzaj, Set<String> przypadki});

/// Wynik rozbioru komunikatu ICU: użyte argumenty, te z nich, które mają
/// format (`{kiedy, date, ::yMMMd}`), i rozgałęzienia.
typedef Rozbior = ({
  Set<String> argumenty,
  Set<String> zFormatem,
  List<Wybor> wybory,
});

/// Rozbiera komunikat ICU w składni, którą przyjmuje gen-l10n bez
/// `use-escaping`. Rzuca [FormatException] przy błędzie składni.
Rozbior rozbierz(String komunikat) {
  final parser = _Parser(komunikat);
  parser.tekst();
  if (parser.i < komunikat.length) parser.blad('nadmiarowe „}”');
  return (
    argumenty: parser.argumenty,
    zFormatem: parser.zFormatem,
    wybory: parser.wybory,
  );
}

class _Parser {
  _Parser(this.s);

  final String s;
  int i = 0;
  final argumenty = <String>{};
  final zFormatem = <String>{};
  final wybory = <Wybor>[];

  Never blad(String co) => throw FormatException(co, s, i);

  /// Zwykły tekst z argumentami, do „}” zamykającego albo do końca.
  void tekst() {
    while (i < s.length && s[i] != '}') {
      if (s[i] == '{') {
        argument();
      } else {
        i++;
      }
    }
  }

  void argument() {
    i++; // „{”
    final nazwa = slowo();
    if (nazwa.isEmpty) blad('pusty argument');
    argumenty.add(nazwa);
    if (znak() == '}') {
      i++;
      return;
    }
    oczekuj(',');
    final rodzaj = slowo();
    if (rodzaj != 'plural' && rodzaj != 'select') {
      // Format daty albo liczby, np. {kiedy, date, ::yMMMd}: pomijamy
      // treść i zapamiętujemy tylko nazwę (przyda się w module 1.8).
      zFormatem.add(nazwa);
      while (i < s.length && s[i] != '}') {
        i++;
      }
      oczekuj('}');
      return;
    }
    oczekuj(',');
    final przypadki = <String>{};
    while (znak() != '}') {
      final start = i;
      while (i < s.length && s[i] != '{' && s[i] != '}') {
        i++;
      }
      final przypadek = s.substring(start, i).trim();
      if (przypadek.isEmpty) blad('przypadek bez nazwy');
      oczekuj('{');
      tekst();
      oczekuj('}');
      przypadki.add(przypadek);
    }
    i++; // „}”
    wybory.add((argument: nazwa, rodzaj: rodzaj, przypadki: przypadki));
  }

  /// Następny znak po spacjach.
  String znak() {
    while (i < s.length && s[i].trim().isEmpty) {
      i++;
    }
    if (i == s.length) blad('brak „}”');
    return s[i];
  }

  void oczekuj(String c) {
    if (znak() != c) blad('oczekiwano „$c”');
    i++;
  }

  String slowo() {
    znak();
    final start = i;
    while (i < s.length && RegExp(r'\w').hasMatch(s[i])) {
      i++;
    }
    return s.substring(start, i);
  }
}

/// Formy liczby mnogiej, które intl wybiera dla [jezyk]. Wynik pochodzi
/// z tej samej funkcji, której używa wygenerowany kod.
Set<String> formyLiczbyMnogiej(String jezyk) {
  final probki = [for (var n = 0; n <= 200; n++) n, 0.5, 1.5, 2.5, 5.5];
  return {
    for (final n in probki)
      Intl.pluralLogic(
        n,
        locale: jezyk,
        useExplicitNumberCases: false,
        zero: 'zero',
        one: 'one',
        two: 'two',
        few: 'few',
        many: 'many',
        other: 'other',
      ),
  };
}

/// Sprawdza szablon i tłumaczenia: to, czego gen-l10n nie zgłasza albo
/// zgłasza tylko liczbą.
List<Uwaga> sprawdzSpojnosc(PlikArb szablon, Iterable<PlikArb> tlumaczenia) {
  final uwagi = <Uwaga>[];
  final wzorce = <String, Rozbior>{};
  for (final klucz in szablon.klucze) {
    if (szablon.opis(klucz)?.trim().isEmpty ?? true) {
      uwagi.add(Uwaga(szablon.nazwa, klucz, 'brak opisu dla tłumacza'));
    }
    final rozbior = _rozbierz(szablon, klucz, uwagi);
    if (rozbior == null) continue;
    wzorce[klucz] = rozbior;
    _sprawdzWybory(szablon, klucz, rozbior, szablon, uwagi);
  }

  for (final plik in tlumaczenia) {
    for (final klucz in szablon.klucze) {
      if (!plik.wpisy.containsKey(klucz)) {
        uwagi.add(Uwaga(plik.nazwa, klucz, 'brak tłumaczenia'));
      }
    }
    for (final klucz in plik.klucze) {
      final wzorzec = wzorce[klucz];
      if (!szablon.wpisy.containsKey(klucz)) {
        uwagi.add(Uwaga(plik.nazwa, klucz, 'klucza nie ma w szablonie'));
        continue;
      }
      final rozbior = _rozbierz(plik, klucz, uwagi);
      if (rozbior == null || wzorzec == null) continue;
      for (final a in rozbior.argumenty.difference(wzorzec.argumenty)) {
        uwagi.add(Uwaga(plik.nazwa, klucz, 'argument {$a} spoza szablonu'));
      }
      for (final a in wzorzec.argumenty.difference(rozbior.argumenty)) {
        uwagi.add(Uwaga(plik.nazwa, klucz, 'brak argumentu {$a}'));
      }
      _sprawdzWybory(plik, klucz, rozbior, szablon, uwagi);
    }
  }
  return uwagi;
}

Rozbior? _rozbierz(PlikArb plik, String klucz, List<Uwaga> uwagi) {
  try {
    return rozbierz(plik.tekst(klucz));
  } on FormatException catch (e) {
    uwagi.add(Uwaga(plik.nazwa, klucz, 'błąd składni: ${e.message}'));
    return null;
  }
}

/// Formy liczby mnogiej języka pliku i wartości select z `x-wartosci`.
void _sprawdzWybory(
  PlikArb plik,
  String klucz,
  Rozbior r,
  PlikArb szablon,
  List<Uwaga> uwagi,
) {
  final formy = formyLiczbyMnogiej(plik.jezyk);
  for (final wybor in r.wybory) {
    final Set<String> brak;
    if (wybor.rodzaj == 'plural') {
      brak = formy.difference(wybor.przypadki);
    } else {
      final wartosci = szablon.wartosci(klucz, wybor.argument);
      // Bez listy wartości nie wiadomo, co jest literówką.
      if (wartosci == null) continue;
      brak = wybor.przypadki.difference({...wartosci, 'other'});
    }
    if (brak.isNotEmpty) {
      final co = wybor.rodzaj == 'plural' ? 'brak form' : 'nieznane wartości';
      uwagi.add(
        Uwaga(
          plik.nazwa,
          klucz,
          '${wybor.rodzaj} {${wybor.argument}}: $co ${brak.join(', ')}',
        ),
      );
    }
  }
}

/// Klucze szablonu, których nie widać w żadnym ze [zrodla] jako `.klucz`.
List<Uwaga> nieuzywaneKlucze(PlikArb szablon, Iterable<String> zrodla) {
  final kod = zrodla.join('\n');
  return [
    for (final klucz in szablon.klucze)
      if (!RegExp(
        r'\.\s*'
        '$klucz'
        r'\b',
      ).hasMatch(kod))
        Uwaga(szablon.nazwa, klucz, 'klucz nieużywany w kodzie'),
  ];
}
```

</details>

Nieużywane klucze to osobna funkcja, `nieuzywaneKlucze`. Szuka w podanych tekstach kodu wystąpień `.klucz` jako całego słowa, także z białymi znakami po kropce, bo `dart format` łamie długie łańcuchy wywołań. To wyszukiwanie tekstowe, a nie analiza kodu: klucz użyty tylko w komentarzu `/// l10n.klucz` też liczy się jako użyty. Na tym etapie to wystarczy.

### Skrypt w `tool/`

Skrypt odczytuje z `l10n.yaml` dwie opcje prostym wyrażeniem regularnym, żeby nie dodawać zależności od pakietu YAML. Komunikaty pisze przez `stderr.writeln`, a nie `print`, bo reguła `avoid_print` z `flutter_lints` obejmuje też `tool/`. Kod wyjścia ustawia przez `exitCode`, a nie `exit(1)`, bo `exit` według dokumentacji nie czeka na operacje asynchroniczne, w tym zapis na wyjście, i może zgubić dane. Utwórz `tool/sprawdz_arb.dart`:

```dart
// plik: tool/sprawdz_arb.dart
import 'dart:io';

import 'package:jezyki_i_motywy/m1_7/spojnosc_arb.dart';

/// Sprawdza pliki ARB projektu. Uruchom z katalogu projektu:
/// dart run tool/sprawdz_arb.dart
void main() {
  final konfiguracja = File('l10n.yaml').readAsStringSync();
  String opcja(String nazwa) => RegExp(
    '^$nazwa:\\s*(\\S+)',
    multiLine: true,
  ).firstMatch(konfiguracja)!.group(1)!;
  final katalog = opcja('arb-dir');
  final nazwaSzablonu = opcja('template-arb-file');

  final pliki = [
    for (final plik in Directory(katalog).listSync())
      if (plik is File && plik.path.endsWith('.arb'))
        PlikArb.zTekstu(plik.uri.pathSegments.last, plik.readAsStringSync()),
  ]..sort((a, b) => a.nazwa.compareTo(b.nazwa));
  final szablon = pliki.firstWhere((p) => p.nazwa == nazwaSzablonu);
  final tlumaczenia = pliki.where((p) => p != szablon);

  // Kod aplikacji i testów bez plików wygenerowanych: tych z katalogu ARB
  // i tych, które zaczynają się od „// Wygenerowane” (pseudolokalizacja).
  final zrodla = [
    for (final plik in [
      ...Directory('lib').listSync(recursive: true),
      ...Directory('test').listSync(recursive: true),
    ])
      if (plik is File &&
          plik.path.endsWith('.dart') &&
          !plik.path.startsWith('$katalog/'))
        plik.readAsStringSync(),
  ].where((kod) => !kod.startsWith('// Wygenerowane'));

  final uwagi = [
    ...sprawdzSpojnosc(szablon, tlumaczenia),
    ...nieuzywaneKlucze(szablon, zrodla),
  ];
  for (final uwaga in uwagi) {
    stderr.writeln(uwaga);
  }
  stdout.writeln(
    'Pliki ARB: ${pliki.length}, klucze w szablonie: ${szablon.klucze.length}, '
    'uwagi: ${uwagi.length}',
  );
  if (uwagi.isNotEmpty) exitCode = 1;
}
```

Kod do szukania kluczy obejmuje `lib/` i `test/`. Gdyby skrypt czytał tylko `lib/`, na plikach projektu znalazłby jeden nieużywany klucz:

```console
app_pl.arb: arbUkonczono: klucz nieużywany w kodzie
```

To klucz z ćwiczenia 3 modułu 1.2: używa go tylko test rozwiązania, a żaden ekran go nie pokazuje. Zamiast listy wyjątków skrypt liczy testy jako kod. Jeśli nie masz testu do tego ćwiczenia, skrypt zgłosi ten klucz także u ciebie: dopisz test albo usuń klucz. Pomija za to pliki wygenerowane: katalog ARB i pliki, które zaczynają się od `// Wygenerowane`, czyli klasę pseudolokalizacji z sekcji 4, która wymienia wszystkie klucze.

Na projekcie po zmianie `x-wartosci`:

```console
$ dart run tool/sprawdz_arb.dart
Pliki ARB: 3, klucze w szablonie: 74, uwagi: 0
```

### Skrypt na zepsutych plikach

Teraz kopia projektu z pięcioma błędami, każdym z innego wiersza tabeli z sekcji 1. W `app_en.arb` brakuje `procesSzkic`, a w `arbDodalZadania` jest gałąź `nieznay`. W `app_ar.arb` z `procesBrakuje` zniknęła forma `two`, w formie `few` stoi `{liczb}`, a klucz `procesWyslij` zmienił nazwę na `procesWyslji` (klucze `proces…` dodasz w sekcji 3). Generator:

```console
$ flutter gen-l10n
Because l10n.yaml exists, the options defined there will be used instead.
To use the command line arguments, delete the l10n.yaml file in the Flutter project.


"ar": 1 untranslated message(s).
"en": 1 untranslated message(s).
To see a detailed report, use the untranslated-messages-file 
option in the l10n.yaml file:
untranslated-messages-file: desiredFileName.txt
<other option>: <other selection> 


This will generate a JSON format file containing all messages that 
need to be translated.
```

kończy się kodem 0. Skrypt nazywa każdy błąd i kończy się kodem 1:

```console
$ dart run tool/sprawdz_arb.dart
app_ar.arb: procesWyslij: brak tłumaczenia
app_ar.arb: procesBrakuje: argument {liczb} spoza szablonu
app_ar.arb: procesBrakuje: plural {liczba}: brak form two
app_ar.arb: procesWyslji: klucza nie ma w szablonie
app_en.arb: procesSzkic: brak tłumaczenia
app_en.arb: arbDodalZadania: select {rodzaj}: nieznane wartości nieznay
Pliki ARB: 3, klucze w szablonie: 79, uwagi: 6
```

Analizator widzi tylko jeden z tych błędów, `{liczb}`, i to w kodzie ekranu oraz w klasie pseudolokalizacji, a nie w ARB:

```console
$ flutter analyze
…
  error • 2 positional arguments expected by 'procesBrakuje', but 1 found. Try adding the missing arguments • lib/m1_7/proces.dart:38:62 • not_enough_positional_arguments
  error • 'PseudoLokalizacje.procesBrakuje' ('String Function(int)') isn't a valid override of 'AppLocalizations.procesBrakuje' ('String Function(int, Object)') • lib/wspolne/pseudo_lokalizacje.dart:242:10 • invalid_override
  error • 2 positional arguments expected by 'procesBrakuje', but 1 found. Try adding the missing arguments • lib/wspolne/pseudo_lokalizacje.dart:242:71 • not_enough_positional_arguments
3 issues found. (ran in 7.2s)
```

### Testy

Bibliotekę najlepiej testować na małym szablonie i tłumaczeniu z kilkoma błędami naraz: test porównuje całą listę uwag, więc wykryje też uwagi nadmiarowe. Drugi test czyta prawdziwe pliki z `lib/l10n/` (`flutter test` uruchamia testy w katalogu projektu) i oczekuje pustej listy. Dzięki niemu spójność ARB sprawdza każde `flutter test`, także bez osobnego kroku w CI.

```dart nocheck
  test('pliki ARB projektu są spójne', () {
    final pliki = [
      for (final jezyk in ['pl', 'en', 'ar'])
        PlikArb.zTekstu(
          'app_$jezyk.arb',
          File('lib/l10n/app_$jezyk.arb').readAsStringSync(),
        ),
    ];
    expect(sprawdzSpojnosc(pliki.first, pliki.skip(1)), isEmpty);
  });
```

## 3. Teksty dla tłumacza

Tłumacz dostaje zwykle te same pliki, które czyta generator: szablon i plik swojego języka. ARB jest JSON-em, więc otworzy go każdy edytor tekstu, a wpisy `@klucz` przenoszą wszystko, czego tłumacz potrzebuje poza samym tekstem. Z rzeczy, które ARB przenosi, liczą się w praktyce cztery:

- **opis**: gdzie tekst stoi i co znaczy. „Zapisz” na przycisku i „Zapisz” w menu mogą wymagać innych form. Opis wymusza skrypt z sekcji 2.
- **przykład parametru** (`"example": "Ala"`): generator go nie używa (moduł [1.2](02-arb.md#6-opisy-i-przykłady-dla-tłumaczy)), ale tłumacz widzi, co podstawi się w miejsce `{kto}`.
- **dozwolone wartości `select`**: `x-wartosci` z sekcji 2 mówi tłumaczowi, jakie gałęzie ma do dyspozycji.
- **ekran**: w którym miejscu aplikacji tekst się pokazuje. Tu przyda się kolejny własny atrybut, `x-ekran`, i zrzut ekranu z pseudolokalizacją z sekcji 4.

Generator przepuszcza nieznane pola w `@klucz`. W kopii projektu wpis `"@procesProba": {"description": "Przycisk", "context": "Ekran X", "x-zrzut": "img/x.png", "maxLength": 12}` i dwa globalne wpisy `"@@x-zespol"` oraz `"@@last_modified"` nie zmieniają wyniku `flutter gen-l10n`. Pola `context` czy `maxLength` nie mają jednak dla generatora żadnego znaczenia: nie skróci tekstu ani nie ostrzeże, że jest za długi.

### Teksty ekranu z sekcji 4

Ekran z sekcji 4 pokazuje dla każdego języka, ile tekstów czeka na tłumaczenie, i trzy przyciski. Dopisz do `lib/l10n/app_pl.arb`:

```json
  "procesTytul": "Teksty do tłumaczenia",
  "@procesTytul": {"description": "Tytuł ekranu z listą języków i brakujących tłumaczeń", "x-ekran": "EkranProcesu, pasek aplikacji"},
  "procesBrakuje": "{liczba, plural, =0{Wszystko przetłumaczone} one{Brakuje jednego tłumaczenia} few{Brakuje {liczba} tłumaczeń} many{Brakuje {liczba} tłumaczeń} other{Brakuje {liczba} tłumaczenia}}",
  "@procesBrakuje": {
    "description": "Podtytuł karty języka: ile tekstów czeka na tłumaczenie",
    "x-ekran": "EkranProcesu, karta języka",
    "placeholders": {"liczba": {"type": "int", "example": "3"}}
  },
  "procesOdrzuc": "Odrzuć",
  "@procesOdrzuc": {"description": "Przycisk: odrzuć przesłane tłumaczenia", "x-ekran": "EkranProcesu, przyciski karty"},
  "procesSzkic": "Zapisz szkic",
  "@procesSzkic": {"description": "Przycisk: zapisz tłumaczenia bez wysyłania", "x-ekran": "EkranProcesu, przyciski karty"},
  "procesWyslij": "Wyślij do tłumacza",
  "@procesWyslij": {"description": "Przycisk: wyślij brakujące teksty tłumaczowi", "x-ekran": "EkranProcesu, przyciski karty"}
```

`procesBrakuje` ma po polsku dokładny przypadek `=0` i cztery formy. Po „brakuje” stoi dopełniacz, więc `few` i `many` mają tę samą postać „tłumaczeń”, a `other` dla ułamków „tłumaczenia”. Dopisz do `lib/l10n/app_en.arb`:

```json
  "procesTytul": "Texts to translate",
  "procesBrakuje": "{liczba, plural, =0{Everything translated} one{One translation missing} other{{liczba} translations missing}}",
  "procesOdrzuc": "Reject",
  "procesSzkic": "Save draft",
  "procesWyslij": "Send to translator"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "procesTytul": "نصوص للترجمة",
  "procesBrakuje": "{liczba, plural, zero{تمت ترجمة كل شيء} one{تنقص ترجمة واحدة} two{تنقص ترجمتان} few{تنقص {liczba} ترجمات} many{تنقص {liczba} ترجمة} other{تنقص {liczba} ترجمة}}",
  "procesOdrzuc": "رفض",
  "procesSzkic": "حفظ المسودة",
  "procesWyslij": "إرسال إلى المترجم"
```

Arabski tekst ma wszystkie sześć form. Gdyby jednej brakowało, skrypt z sekcji 2 by ją wskazał.

## 4. Pseudolokalizacja

Tłumaczenia przychodzą zwykle po tym, jak ekran jest gotowy. Do tego czasu nie wiadomo, czy niemiecki napis zmieści się na przycisku i czy na pewno każdy tekst idzie przez `context.l10n`. Pseudolokalizacja odpowiada na oba pytania od razu. To sztuczny „język”, który z każdego tekstu robi dłuższy i inaczej wyglądający tekst, ale nadal czytelny:

- litery dostają akcenty (`a` → `á`), więc tekst wpisany w kodzie na sztywno od razu odróżnia się od przetworzonego,
- nawiasy `[` i `]` na brzegach pokazują, czy tekst nie został ucięty,
- dopełnienie `~` o 40% długości udaje język, w którym napisy są dłuższe.

```dart nocheck
String pseudo(String tekst) {
  final litery = tekst.split('').map((z) => _akcenty[z] ?? z).join();
  final dopelnienie = '~' * (tekst.length * 0.4).ceil();
  return '[$litery $dopelnienie]';
}
```

„Zapisz” daje `[Zápísz ~~~]`. Polskie litery i arabski zostają bez zmian, bo mapa obejmuje tylko kilkanaście liter ASCII. Pseudolokalizacja działa na gotowym tekście, po podstawieniu argumentów, więc akcenty dostają też imiona i nazwy podane jako argumenty. Dla wyszukiwania tekstów wpisanych na sztywno to nie przeszkadza.

### Jak podmienić wszystkie teksty

`AppLocalizations` to klasa abstrakcyjna z jedną metodą albo getterem na klucz. Wersja z pseudolokalizacją musi nadpisać każdy z nich i owinąć wynik w `pseudo`. Ręcznie to 79 nadpisań do aktualizacji przy każdym nowym kluczu, a Flutter nie udostępnia refleksji, która zrobiłaby to w działaniu (`dart:mirrors` nie ma na liście bibliotek silnika w `bin/cache/pkg/sky_engine/lib/_embedder.yaml`). Zostaje generator: skrypt czyta wygenerowany `lib/l10n/app_localizations.dart`, znajduje linie `String get klucz;` i `String klucz(typ a, typ b);` i wypisuje klasę, która każdą z nich przekazuje do prawdziwych tłumaczeń:

```dart nocheck
  @override
  String arbDodalZadania(String kto, String rodzaj, int liczba) =>
      pseudo(baza.arbDodalZadania(kto, rodzaj, liczba));
```

Utwórz `lib/m1_7/generator_pseudo.dart`. Generator łamie linie tak jak `dart format` (do 80 znaków), żeby formatowanie projektu nie zmieniało wygenerowanego pliku:

Uwaga na zależność od formatu: wyrażenie regularne szuka składowych w takiej postaci, w jakiej `gen-l10n` zapisuje je dziś, z wcięciem dwóch spacji. Gdyby którąś pominęło, klasa `PseudoLokalizacje` nie nadpisałaby metody abstrakcyjnej i analizator zgłosiłby błąd, więc pomyłka nie przejdzie niezauważona.

```dart
// plik: lib/m1_7/generator_pseudo.dart
/// Składowa klasy AppLocalizations: getter albo metoda z parametrami.
typedef Skladowa = ({String nazwa, String? parametry});

/// Wyszukuje teksty w wygenerowanym pliku app_localizations.dart:
/// `String get klucz;` i `String klucz(typ a, typ b);`.
List<Skladowa> skladowe(String zrodlo) => [
  for (final m in RegExp(
    r'^  String (get )?(\w+)(?:\(([^)]*)\))?;',
    multiLine: true,
  ).allMatches(zrodlo))
    (nazwa: m.group(2)!, parametry: m.group(3)),
];

/// Kod klasy PseudoLokalizacje dla składowych z [zrodlo].
String generujPseudo(String zrodlo) {
  final kod = StringBuffer('''
// Wygenerowane przez tool/generuj_pseudo.dart. Nie edytuj ręcznie.
import '../l10n/app_localizations.dart';
import 'pseudo.dart';

/// Teksty z [baza] po pseudolokalizacji.
class PseudoLokalizacje extends AppLocalizations {
  PseudoLokalizacje(this.baza) : super(baza.localeName);

  final AppLocalizations baza;
''');
  for (final s in skladowe(zrodlo)) {
    final parametry = s.parametry;
    final String naglowek, wywolanie;
    if (parametry == null) {
      naglowek = '  String get ${s.nazwa} =>';
      wywolanie = 'pseudo(baza.${s.nazwa});';
    } else {
      // „String kto, int liczba” → „kto, liczba”.
      final argumenty = parametry
          .split(',')
          .map((p) => p.trim().split(RegExp(r'\s+')).last)
          .where((a) => a.isNotEmpty)
          .join(', ');
      naglowek = '  String ${s.nazwa}(${parametry.trim()}) =>';
      wywolanie = 'pseudo(baza.${s.nazwa}($argumenty));';
    }
    // Tak jak dart format: w jednej linii, gdy mieści się w 80 znakach.
    final linia = '$naglowek $wywolanie';
    kod
      ..writeln()
      ..writeln('  @override')
      ..writeln(linia.length <= 80 ? linia : '$naglowek\n      $wywolanie');
  }
  kod.writeln('}');
  return kod.toString();
}
```

I skrypt `tool/generuj_pseudo.dart`:

```dart
// plik: tool/generuj_pseudo.dart
import 'dart:io';

import 'package:jezyki_i_motywy/m1_7/generator_pseudo.dart';

/// Generuje lib/wspolne/pseudo_lokalizacje.dart. Uruchom z katalogu
/// projektu po każdym `flutter gen-l10n`:
/// dart run tool/generuj_pseudo.dart
void main() {
  final zrodlo = File('lib/l10n/app_localizations.dart').readAsStringSync();
  const cel = 'lib/wspolne/pseudo_lokalizacje.dart';
  File(cel).writeAsStringSync(generujPseudo(zrodlo));
  stdout.writeln('Zapisano $cel: ${skladowe(zrodlo).length} tekstów');
}
```

```console
$ dart run tool/generuj_pseudo.dart
Zapisano lib/wspolne/pseudo_lokalizacje.dart: 79 tekstów
```

Wynik trafia do `lib/wspolne/`, bo pseudolokalizacji używa rama przykładów. Plik ma 79 nadpisań w tej samej postaci co fragment wyżej, więc ta część go nie pokazuje.

> **Pułapka:** po każdej zmianie kluczy w szablonie trzeba uruchomić `flutter gen-l10n` **i** `dart run tool/generuj_pseudo.dart`. Gdy zapomnisz o drugim, `flutter analyze` pokaże błędy w `pseudo_lokalizacje.dart` (jak `invalid_override` w sekcji 2), ale nie podpowie, co uruchomić. Dlatego projekt ma też test, który porównuje plik z wynikiem `generujPseudo` i przy różnicy wypisuje to polecenie.

### Delegat i rama przykładów

Wygenerowana klasa potrzebuje delegata, który zwróci ją zamiast zwykłych tłumaczeń. `Localizations` rozpoznaje delegaty po typie (`LocalizationsDelegate<AppLocalizations>`), więc `PseudoDelegat` zajmuje w liście miejsce `AppLocalizations.delegate`. Wczytuje prawdziwe tłumaczenia przez `lookupAppLocalizations` i owija je w `PseudoLokalizacje`. Zwraca `SynchronousFuture`, tak jak wygenerowany delegat (moduł [1.4](04-przelaczanie.md)), więc pierwsza klatka nie czeka.

Utwórz `lib/wspolne/pseudo.dart`:

```dart
// plik: lib/wspolne/pseudo.dart
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'pseudo_lokalizacje.dart';

/// Czy uruchomić z pseudolokalizacją (--dart-define=PSEUDO=true).
const pseudolokalizacja = bool.fromEnvironment('PSEUDO');

const _akcenty = {
  'a': 'á', 'c': 'ç', 'e': 'é', 'i': 'í', 'n': 'ñ', 'o': 'ó', 'u': 'ú', //
  'y': 'ý', 'A': 'Á', 'C': 'Ç', 'E': 'É', 'I': 'Í', 'N': 'Ñ', 'O': 'Ó', //
  'U': 'Ú', 'Y': 'Ý',
};

/// Tekst po pseudolokalizacji: litery z akcentami, nawiasy na brzegach
/// i dopełnienie o 40% długości, np. „Zapisz” → „[Zápísz ~~~]”.
String pseudo(String tekst) {
  final litery = tekst.split('').map((z) => _akcenty[z] ?? z).join();
  final dopelnienie = '~' * (tekst.length * 0.4).ceil();
  return '[$litery $dopelnienie]';
}

/// Delegat w miejsce AppLocalizations.delegate: te same języki,
/// teksty po pseudolokalizacji.
class PseudoDelegat extends LocalizationsDelegate<AppLocalizations> {
  const PseudoDelegat();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.delegate.isSupported(locale);

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(PseudoLokalizacje(lookupAppLocalizations(locale)));

  @override
  bool shouldReload(PseudoDelegat old) => false;
}

/// Delegaty ramy przykładów: zwykłe albo z pseudolokalizacją.
const List<LocalizationsDelegate<Object?>> delegatyTekstow = [
  if (pseudolokalizacja) PseudoDelegat() else AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];
```

W ramie przykładów zmienia się lista delegatów:

```diff
 
 import '../l10n/app_localizations.dart';
 import 'motyw.dart';
+import 'pseudo.dart';
 import 'wybor_jezyka.dart';
 
 /// Język wymuszony przy uruchomieniu (--dart-define=JEZYK=en) albo null,
 …
       theme: motyw(Brightness.light),
       darkTheme: motyw(Brightness.dark),
       themeMode: trybMotywuUruchomienia(),
-      localizationsDelegates: AppLocalizations.localizationsDelegates,
+      localizationsDelegates: delegatyTekstow,
       supportedLocales: AppLocalizations.supportedLocales,
       locale: jezykUruchomienia(),
       localeListResolutionCallback: wybierzJezyk,
```

Każdy przykład z tutorialu możesz teraz uruchomić z pseudolokalizacją, dopisując `--dart-define=PSEUDO=true`.

### Ekran z przyciskami

Ekran `EkranProcesu` ma kartę dla każdego języka: nazwę języka w nim samym, liczbę brakujących tekstów i trzy przyciski. Przyciski stoją w `OverflowBar`, a nie w `Row`. `OverflowBar` układa dzieci w rzędzie, a gdy rząd się nie mieści, ustawia **wszystkie** w kolumnie, jedno pod drugim, wyrównane według `overflowAlignment`. `Row` w tej samej sytuacji wychodzi poza ekran i rysuje żółto-czarny pasek przepełnienia. Utwórz `lib/m1_7/proces.dart`:

```dart
// plik: lib/m1_7/proces.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranProcesu())));
}

/// Przykładowe dane: ile tekstów czeka na tłumaczenie w każdym języku.
const brakiPrzykladowe = {'pl': 0, 'en': 1, 'ar': 3};

/// Języki projektu i stan ich tłumaczeń.
class EkranProcesu extends StatelessWidget {
  const EkranProcesu({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.procesTytul)),
      body: ListView(
        padding: const EdgeInsets.all(8),
        children: [
          for (final MapEntry(key: kod, value: braki)
              in brakiPrzykladowe.entries)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      title: Text(
                        lookupAppLocalizations(Locale(kod)).przelaczNazwaJezyka,
                      ),
                      subtitle: Text(l10n.procesBrakuje(braki)),
                    ),
                    // Przyciski w rzędzie, a gdy się nie mieszczą, w kolumnie.
                    OverflowBar(
                      alignment: MainAxisAlignment.end,
                      overflowAlignment: OverflowBarAlignment.end,
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: () {},
                          child: Text(l10n.procesOdrzuc),
                        ),
                        TextButton(
                          onPressed: () {},
                          child: Text(l10n.procesSzkic),
                        ),
                        FilledButton(
                          onPressed: braki == 0 ? null : () {},
                          child: Text(l10n.procesWyslij),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
```

### Uruchomienie

```console
$ flutter run -d chrome -t lib/m1_7/proces.dart --dart-define=JEZYK=pl --dart-define=PSEUDO=true
```

![Ekran procesu tłumaczenia z pseudolokalizacją w oknie 480 px: teksty w nawiasach z akcentami i tyldami, przyciski w każdej karcie ułożone jeden pod drugim, nazwy języków Polski, English i arabska bez zmian](img/m1_7_pseudo.png)

Zrzut pokazuje dwie rzeczy. Po pierwsze, przy szerokości 480 pikseli przyciski z dłuższymi tekstami nie mieszczą się w rzędzie i `OverflowBar` ustawia je w kolumnie. Z `Row` w tym miejscu byłoby przepełnienie. Po drugie, nazwy języków („Polski”, „English” i arabska) zostały bez akcentów i nawiasów. To nie są teksty wpisane na sztywno, tylko teksty pobrane obok delegata: `lookupAppLocalizations(Locale(kod))` zwraca zwykłe tłumaczenia danego języka i nie wie nic o pseudolokalizacji. Tu tak ma być, bo nazwa języka ma być zawsze w nim samym. W innym miejscu tekst bez akcentów to sygnał, że nie przeszedł przez `context.l10n`.

### Testy

Przepełnienia da się sprawdzać testem widgetu, ale z jednym zastrzeżeniem. `flutter test` rysuje cały tekst czcionką testową `FlutterTest` (SDK w komentarzach nazywa ją jeszcze Ahem), w której każdy znak to kwadrat o boku równym rozmiarowi czcionki (komentarz przy `LiveTestWidgetsFlutterBinding` w `flutter_test/lib/src/binding.dart`). Tekst w teście jest więc znacznie szerszy niż w Roboto: „Odrzuć” na przycisku, czcionką 14 px z odstępem 0,1 px między literami, ma dokładnie 6 × 14,1 = 84,6 piksela. Szerokości w teście nie przenoszą się na prawdziwy ekran. Test porównuje tylko dwa warianty w tej samej czcionce: polskie teksty i pseudolokalizację, na szerokości 800 pikseli.

Pierwszy test buduje te same trzy przyciski w zwykłym `Row`. Po polsku nie ma wyjątku, z pseudolokalizacją `tester.takeException()` zwraca:

```console
A RenderFlex overflowed by 156 pixels on the right.
```

```dart nocheck
  testWidgets('rząd przycisków: po polsku się mieści, pseudo nie', (
    tester,
  ) async {
    await uruchom(tester, const RzadPrzyciskow(), jezyk: 'pl', pseudo: false);
    expect(tester.takeException(), isNull);
    // Czcionka testowa Ahem: każdy znak to kwadrat o boku równym rozmiarowi
    // czcionki (14 px w przyciskach, plus 0,1 px odstępu między literami).
    expect(
      tester.getSize(find.text('Odrzuć')).width,
      moreOrLessEquals(6 * 14.1, epsilon: 0.01),
    );

    await uruchom(tester, const RzadPrzyciskow(), jezyk: 'pl', pseudo: true);
    expect('${tester.takeException()}', contains('A RenderFlex overflowed by'));
  });
```

Pomocnicza funkcja `uruchom` buduje `MaterialApp` z `PseudoDelegat` albo `AppLocalizations.delegate` na początku listy delegatów, a `RzadPrzyciskow` to trzy przyciski z `EkranProcesu` w zwykłym `Row`.

Drugi test sprawdza ekran z tej sekcji, czyli `OverflowBar`: po polsku „Wyślij do tłumacza” i „Odrzuć” leżą na tej samej wysokości, z pseudolokalizacją pierwszy jest niżej i nie ma wyjątku.


## 5. Jedna kontrola dla CI

Ostatni krok to złożenie wszystkiego w jedno polecenie, które CI uruchamia przy każdej zmianie. Kolejność ma znaczenie. `flutter test` i `flutter analyze` nie uruchamiają generatora (moduł [1.2](02-arb.md#8-błędy-składni-icu)), więc pierwszy krok to `flutter gen-l10n`: inaczej testy przejdą na starych klasach. Skrypt porównuje przy tym sumę kontrolną klas sprzed generowania i po nim. Różnica znaczy, że ktoś zmienił ARB i nie dołączył do zmiany odświeżonych klas. Skrypt ARB stoi przed analizatorem, bo nazywa błąd w ARB, zanim analizator pokaże jego skutek w kodzie ekranu. `set -e` przerywa skrypt na pierwszym poleceniu, które zwróci kod różny od zera. Utwórz `tool/ci.sh`:

```sh
#!/bin/sh
# Kontrola tłumaczeń przed scaleniem zmian. Uruchom z katalogu projektu:
# sh tool/ci.sh
# Argumenty skryptu trafiają do flutter test, np. sh tool/ci.sh -j 2
set -e
przed=$(cat lib/l10n/*.dart | cksum)
flutter gen-l10n
if [ "$przed" != "$(cat lib/l10n/*.dart | cksum)" ]; then
  echo 'Klasy w lib/l10n/ nie pasowały do plików ARB.' >&2
  echo 'Dołącz do zmiany pliki, które właśnie odświeżył generator.' >&2
  exit 1
fi
dart run tool/sprawdz_arb.dart
flutter analyze
flutter test "$@"
```

```console
$ sh tool/ci.sh -j 2
Because l10n.yaml exists, the options defined there will be used instead.
To use the command line arguments, delete the l10n.yaml file in the Flutter project.


Pliki ARB: 3, klucze w szablonie: 79, uwagi: 0
Analyzing jezyki_i_motywy...
No issues found! (ran in 7.5s)
…
00:13 +158: All tests passed!
```

Skrypt nie zależy od konkretnego systemu CI: każdy, który potrafi zainstalować Fluttera i uruchomić polecenie powłoki, wywoła `sh tool/ci.sh`. Klasy pseudolokalizacji `flutter gen-l10n` nie odświeża, dlatego jej aktualności pilnuje test (sekcja 4). Wygenerowane pliki w `lib/l10n/` i `lib/wspolne/pseudo_lokalizacje.dart` trzymasz w repozytorium razem z resztą kodu, żeby projekt dało się otworzyć w edytorze bez generowania. Dlatego skrypt pilnuje, żeby pasowały do plików ARB.

## Ćwiczenia

### Ćwiczenie 1: Skopiowane, nieprzetłumaczone (Zadanie)

Częsty błąd w pracy z tłumaczem: klucz jest w pliku tłumaczenia, ale z tekstem skopiowanym z szablonu. Generator i skrypt z sekcji 2 uznają go za przetłumaczony. Napisz w `lib/m1_7/cwiczenie_kopie.dart` funkcję `List<Uwaga> kopieSzablonu(PlikArb szablon, Iterable<PlikArb> tlumaczenia)`, która zgłasza teksty identyczne z szablonem. Skróty takie jak „OK” czy „C++” mogą być identyczne w każdym języku, więc pomiń teksty bez małych liter.

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: lib/m1_7/cwiczenie_kopie.dart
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
```

`\p{Ll}` z flagą `unicode: true` to dowolna mała litera, także polska i grecka (alfabet arabski nie ma wielkich ani małych liter, ale jego teksty i tak nie będą identyczne z polskimi). W plikach ARB projektu funkcja nie znajduje nic.

</details>

### Ćwiczenie 2: Plik dla tłumacza (Zadanie)

Tłumacz arabskiego ma dostać tylko to, czego brakuje. Napisz w `lib/m1_7/cwiczenie_eksport.dart` funkcję `String doTlumaczenia(PlikArb szablon, PlikArb tlumaczenie)`, która zwraca tekst pliku ARB z `@@locale` języka tłumaczenia i każdym brakującym kluczem: z polskim tekstem jako wartością i z metadanymi z szablonu.

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: lib/m1_7/cwiczenie_eksport.dart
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
```

Polski tekst jako wartość to wygodny punkt wyjścia dla tłumacza, ale też pułapka: plik wklejony z powrotem bez tłumaczenia przejdzie przez generator i skrypt z sekcji 2. Wyłapie to dopiero funkcja z ćwiczenia 1.

</details>

### Ćwiczenie 3: Nazwy języków bez akcentów (Przewidź wynik)

Na zrzucie z sekcji 4 nazwy języków zostały bez pseudolokalizacji. Ktoś „naprawia” to, zastępując w `EkranProcesu` wywołanie `lookupAppLocalizations(Locale(kod)).przelaczNazwaJezyka` przez `l10n.przelaczNazwaJezyka`. Co pokaże ekran bez pseudolokalizacji, po polsku?

<details>
<summary>Odpowiedź</summary>

Trzy razy „Polski”. `l10n` to tłumaczenia języka ekranu, a `przelaczNazwaJezyka` to nazwa tego właśnie języka w nim samym (opis w ARB: „Nazwa TEGO języka zapisana w nim samym”). Nazwę innego języka daje tylko jego własna klasa z `lookupAppLocalizations`. Brak akcentów był tu poprawny: pseudolokalizacja nie oznacza błędu, tylko tekst, który nie przeszedł przez `context.l10n`, i to trzeba ocenić samemu.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Uwagi |
|---|---|---|
| `"en": N untranslated message(s).` | liczba brakujących kluczy | generator kończy się sukcesem; w aplikacji tekst z szablonu |
| `untranslated-messages-file` | JSON z brakującymi kluczami | katalog musi istnieć; `{}` gdy brak braków |
| `required-resource-attributes: true` | `@klucz` wymagany w szablonie | `{}` wystarcza, opisu nie sprawdza |
| klucz spoza szablonu | pominięty bez słowa | literówka w nazwie klucza ginie |
| `{liczb}` w tłumaczeniu | nowy parametr `Object` wszędzie | błąd dopiero w kodzie ekranu |
| brak formy `plural` | `intl` bierze inną formę | `two ?? few ?? other` |
| `Intl.pluralLogic(…, useExplicitNumberCases: false)` | formy z reguły języka | źródło listy form dla skryptu |
| własne pola w `@klucz` | generator je przepuszcza | `x-wartosci`, `x-ekran` w tym projekcie |
| `tool/sprawdz_arb.dart` | klucze, argumenty, formy, `select`, opisy, nieużywane | kod 1 przy uwagach |
| pseudolokalizacja | `[Zápísz ~~~]` | akcenty, nawiasy, +40%; tekst bez akcentów nie przeszedł przez `l10n` |
| `PseudoDelegat` | delegat zamiast `AppLocalizations.delegate` | `--dart-define=PSEUDO=true` w ramie |
| `tool/generuj_pseudo.dart` | klasa `PseudoLokalizacje` | uruchom po `flutter gen-l10n` |
| `OverflowBar` | rząd, a gdy brak miejsca, kolumna | zamiast `Row` dla przycisków |
| czcionka `FlutterTest` w testach | znak = kwadrat rozmiaru czcionki | szerokości tylko do porównań |
| `tool/ci.sh` | gen-l10n z kontrolą, czy klasy były aktualne, skrypt ARB, analyze, test | `set -e`; generator najpierw |

## Podsumowanie

1. `flutter gen-l10n` zatrzymuje się na błędach składni, ale brakujące tłumaczenia tylko liczy, a klucze spoza szablonu, brakujące formy liczby mnogiej i literówki w wartościach `select` przepuszcza bez słowa. Literówka w argumencie tłumaczenia zmienia sygnaturę metody we wszystkich językach.
2. `untranslated-messages-file` daje listę brakujących kluczy, `required-resource-attributes` wymusza wpis `@klucz` w szablonie, ale nie opis.
3. Własne sprawdzenie ARB to biblioteka w czystym Darcie i krótki skrypt w `tool/`. Formy liczby mnogiej bierze z `intl`, a wartości `select` z własnego pola `x-wartosci` w szablonie, bo każdy język może mieć inne gałęzie.
4. Tłumacz dostaje ARB z opisem, przykładami parametrów, dozwolonymi wartościami i informacją o ekranie. Generator przepuszcza własne pola, ale nic z nimi nie robi.
5. Pseudolokalizacja z akcentami, nawiasami i dopełnieniem pokazuje przepełnienia i teksty spoza `context.l10n`, zanim przyjdą tłumaczenia. Klasę dla niej generuje skrypt z `app_localizations.dart`.
6. `tool/ci.sh` uruchamia generator, sprawdzenie ARB, analizator i testy, w tej kolejności, a test z prawdziwymi plikami ARB pilnuje spójności także w samym `flutter test`.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.6 Języki na webie](06-web.md) · **Następny moduł:** [1.8 Tłumaczenia z serwera](08-z-serwera.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
