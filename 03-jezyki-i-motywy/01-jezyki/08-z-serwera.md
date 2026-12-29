---
id: "1.8"
title: "Tłumaczenia z serwera"
difficulty: "advanced"
section: "01-jezyki"
prerequisites:
  - "Przełączanie języka w trakcie działania"
  - "Proces tłumaczenia"
---

# 1.8 Tłumaczenia z serwera

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** [Przełączanie języka](04-przelaczanie.md), [Proces tłumaczenia](07-proces.md)
- **Cele nauki:**
  1. Ocenić, kiedy teksty pobierane w działaniu aplikacji są warte swojej ceny, a kiedy wystarczy nowe wydanie
  2. Formatować komunikaty ICU w działaniu aplikacji klasą `MessageFormat` z pakietu `intl` i znać jej różnice wobec kodu z `gen-l10n`
  3. Nadpisywać wygenerowane teksty paczką z serwera, z powrotem do tekstu wbudowanego dla każdego klucza osobno
  4. Sprawdzać paczkę przed użyciem: format, język, klucze, argumenty, składnię
  5. Napisać delegat z asynchronicznym ładowaniem, pamięcią podręczną i wersjonowaniem paczek
  6. Testować kod sieciowy: `MockClient`, prawdziwy `HttpServer` i pułapka `testWidgets`

---

Z [modułu 0.1](../00-start/01-w-pigulce.md#4-droga-tekstu-od-pliku-arb-do-ekranu) wiesz, że `gen-l10n` zamienia pliki ARB na kod Darta. Tłumaczenia są stałymi w skompilowanej aplikacji, więc poprawka literówki w arabskim tekście to nowe wydanie: build, publikacja, czekanie, aż użytkownicy zaktualizują aplikację. Zwykle to rozsądna cena za to, co dostajesz w zamian. Czasem jednak tekst trzeba zmienić dziś, a nie przy następnym wydaniu.

Przykład: w tłumaczeniu regulaminu promocji jest błędna kwota, a promocja kończy się jutro. Teksty pobierane z serwera pozwalają to poprawić od razu, ale mają swoją cenę, bo omijają sprawdzenia, które dla plików ARB robi generator. Aplikacja musi je więc sprawdzić sama i mieć do czego wrócić, gdy serwer nie odpowiada albo odpowiada bzdurą.

W tym module zbudujesz mechanizm, który pobiera z serwera paczkę tekstów w formacie JSON i nadpisuje nimi teksty wygenerowane, klucz po kluczu. Kod ekranów się nie zmieni: nadal woła `context.l10n.arbDodalZadania(...)`. Komunikaty z serwera sformatuje `MessageFormat` z pakietu `intl`, czyli ICU w czasie działania. Paczka przejdzie kontrolę, trafi do pamięci podręcznej i będzie miała wersję, a gdy cokolwiek się nie uda, użytkownik zobaczy teksty wbudowane. Serwerem będzie mały program w Darcie uruchamiany lokalnie.

## 1. Kiedy to ma sens

Zanim napiszesz pierwszą linię, zważ, co zyskujesz i co tracisz.

Zyskujesz jedno: zmiana tekstu bez nowego wydania. To się przydaje, gdy:

- aplikacja desktopowa ma długi cykl aktualizacji (użytkownicy instalują nowe wersje rzadko, a sklep z aplikacjami może je jeszcze sprawdzać),
- teksty często zmieniają osoby spoza zespołu programistów (wsparcie, marketing) i nie chcesz ich wiązać z wydaniami,
- trzeba szybko poprawić błąd w tłumaczeniu, który wprowadza w błąd albo obraża.

Na webie argument słabnie: nowe wydanie to nowy build na serwerze, a użytkownik dostaje je przy następnym otwarciu strony. Jeśli twoja aplikacja to głównie web, poprawka tekstu przez normalne wydanie jest zwykle prostsza od wszystkiego, co pokazuje ten moduł.

Czego **nie** dostajesz:

- **Nowych kluczy.** Serwer może zmienić treść tekstu, który aplikacja już zna, ale nie doda nowego: nowy tekst to nowe miejsce w kodzie ekranu, a więc i tak nowe wydanie.
- **Kontroli generatora nad tekstami z serwera.** Kod nadal woła metody wygenerowane z szablonu, więc literówka w nazwie klucza w kodzie jest błędem kompilacji jak dotąd. Ale tekst z serwera nie przechodzi przez `gen-l10n` ani przez `tool/sprawdz_arb.dart` z [modułu 1.7](07-proces.md): błąd składni, zgubiony argument czy brakująca forma liczby mnogiej wyjdą dopiero w działającej aplikacji. Sprawdzenie, które zrobi to w aplikacji, napiszesz w sekcji 4, ale ono może tylko odrzucić tekst, a nie go poprawić.
- **Wszystkich formatów.** `MessageFormat` nie formatuje dat ani kwot (sekcja 2), więc teksty z takimi argumentami zostają wbudowane.
- **Nowych języków.** Lista `supportedLocales`, reguły liczby mnogiej i teksty komponentów Material są w aplikacji. Język, którego aplikacja nie zna, wymagałby dużo więcej niż paczki tekstów.

## 2. ICU w działaniu: `MessageFormat`

Komunikat ICU z serwera trzeba w aplikacji rozebrać i sformatować z argumentami. Nie potrzebujesz do tego nowego pakietu: `intl`, który już jest w projekcie, ma bibliotekę `package:intl/message_format.dart` z klasą `MessageFormat`. Dostaje wzorzec i język, a metoda `format` przyjmuje argumenty jako mapę nazwa → wartość:

```dart nocheck
    return MessageFormat(wzor, locale: jezyk).formatIgnoringPound(argumenty);
```

Porównajmy wyniki `MessageFormat` z kodem wygenerowanym z tego samego komunikatu (`procesBrakuje` z modułu 1.7). Formy liczby mnogiej wychodzą te same, bo obie strony pytają tę samą funkcję, `Intl.pluralLogic` (w `message_format.dart` klasa `_PluralRules`). Reszta się różni:

| Sytuacja | `MessageFormat` | kod z `gen-l10n` |
|---|---|---|
| `{liczba}` typu `int`, 1234 | `1 234` (zawsze `NumberFormat.decimalPattern`) | `1234`, gdy w ARB nie ma `"format"` |
| `{liczba}` typu `double`, 1,5 | `1.5` (przez `toString()`), choć forma dobrze wybrana | według formatu z ARB |
| `{kiedy, date, ::yMMMd}` | tekst `Undefined parameter - kiedy, date, ::yMMMd` | data |
| brak argumentu w mapie | tekst `Undefined parameter - kto` w środku zdania | nie skompiluje się |
| błąd składni (`{kto dodała`) | `AssertionError` przy **pierwszym formatowaniu**, nie przy tworzeniu | generator przerywa pracę |
| `plural` bez `other` | `AssertionError: Missing other key in plural statement.` | generator przerywa pracę |
| `#` poza `plural` | `format` rzuca `AssertionError` (`Not all # were replaced.`), `formatIgnoringPound` zostawia znak | zwykły znak |
| `'{x}'` | dosłowny tekst `{x}` | w tym projekcie (bez `use-escaping`) apostrof to zwykły znak |

Trzy wnioski kształtują resztę modułu.

Po pierwsze, `MessageFormat` sygnalizuje błędy w danych na dwa sposoby: wyjątkiem albo tekstem w wyniku. Wynik z `Undefined parameter` trafiłby na ekran użytkownika, więc tekst z serwera trzeba sprawdzić, zanim zostanie użyty.

Po drugie, błędy składni to `AssertionError`, czyli `Error`, a nie `Exception` (funkcja `_checkAndThrow` w `message_format.dart` rzuca go także w wersji release). `try … on Exception` go nie złapie.

Po trzecie, nasz projekt używa `formatIgnoringPound`. Komunikaty w ARB nie używają `#` (`gen-l10n` traktuje go jak zwykły znak), więc tekst z serwera w tej samej składni nie może się wysypać na „Zadanie #3”.

Argumenty dzielą się więc na dwie grupy. Tekst (`String`) i liczba całkowita bez formatu albo z `decimalPattern` wychodzą z `MessageFormat` tak samo jak z wygenerowanego kodu (z wyjątkiem separatora tysięcy z pierwszego wiersza tabeli, który akurat jest poprawą). Daty, liczby ułamkowe i kwoty wychodzą inaczej, więc teksty z takimi argumentami serwer nie będzie mógł nadpisać.

## 3. Plan: nadpisania z powrotem do tekstów wbudowanych

Kod ekranów ma się nie zmienić, więc teksty z serwera muszą dotrzeć tam, skąd ekrany je biorą: do obiektu `AppLocalizations` w `Localizations`. Ten sam pomysł znasz z pseudolokalizacji w [module 1.7](07-proces.md#4-pseudolokalizacja): podklasa `AppLocalizations`, która owija prawdziwe tłumaczenia, i delegat, który ją zwraca. Tym razem każda metoda najpierw pyta paczkę z serwera, a gdy paczka nie ma tekstu, oddaje tekst wbudowany. Powrót do tekstu wbudowanego działa więc dla każdego klucza osobno: zepsuty tekst z serwera nie psuje pozostałych.

Części kodu, wszystkie w `lib/m1_8/`:

| Plik | Co robi | Sekcja |
|---|---|---|
| `paczka_tekstow.dart` | czyta i sprawdza paczkę JSON, formatuje teksty | 4 |
| `generator_zdalne.dart` → `zdalne_lokalizacje.dart` | podklasa `AppLocalizations` z nadpisaniami | 5 |
| `magazyn_tekstow.dart` | pobiera paczkę, trzyma ostatnią dobrą w pamięci podręcznej | 6 |
| `zdalny_delegat.dart` | delegat: pamięć podręczna albo czekanie na serwer | 7 |
| `serwer_tekstow.dart` | lokalny serwer paczek dla przykładu i testów | 8 |
| `z_serwera.dart` | ekran przykładu | 8 |

Przebieg wczytywania tekstów dla jednego języka:

```mermaid
flowchart TD
    load(["Localizations woła<br/>ZdalnyDelegat.load(locale)"]) --> baza["lookupAppLocalizations:<br/>teksty wbudowane"]
    baza --> pob["magazyn.pobierz(język)<br/>rusza w tle"]
    pob --> pam{"paczka w pamięci<br/>podręcznej?"}
    pam -- tak --> od["SynchronousFuture:<br/>ZdalneLokalizacje(baza, zapisana)<br/>ekran od razu"]
    pam -- nie --> czeka["czekamy na serwer<br/>(najdłużej czasOczekiwania);<br/>pierwsza klatka wstrzymana"]
    czeka --> jest{"poprawna paczka?"}
    jest -- tak --> zd["ZdalneLokalizacje(baza, paczka)"]
    jest -- nie --> wb["baza: same teksty wbudowane"]
    pob -. "nowsza wersja" .-> zapis["zapis w pamięci podręcznej:<br/>widoczna przy następnym load"]
```

## 4. Paczka tekstów

### Format i wersje

Paczka to plik JSON dla jednego języka. Tak wygląda polska paczka przykładu, `serwer_tekstow/v1/pl.json` w katalogu projektu:

```json
{
  "format": 1,
  "jezyk": "pl",
  "wersja": 3,
  "teksty": {
    "serwerPowitanie": "Witaj w dzienniku zespołu! Nowość: zdarzenia z całego tygodnia",
    "arbDodalZadania": "{rodzaj, select, zenski{{kto} dodała do tablicy {liczba, plural, one{jedno zadanie} few{{liczba} zadania} many{{liczba} zadań} other{{liczba} zadania}}} meski{{kto} dodał do tablicy {liczba, plural, one{jedno zadanie} few{{liczba} zadania} many{{liczba} zadań} other{{liczba} zadania}}} other{Ktoś dodał do tablicy {liczba, plural, one{jedno zadanie} few{{liczba} zadania} many{{liczba} zadań} other{{liczba} zadania}}}}",
    "arbZamknalProjekt": "{kto} zamknął projekt {nazwa}",
    "serwerNowyEkran": "Tego klucza ta wersja aplikacji nie zna"
  }
}
```

Klucze i składnia tekstów są takie jak w ARB, bez metadanych `@klucz`: tłumacze pracują w tym samym formacie co zwykle. Dwa ostatnie teksty są zepsute celowo, żeby przykład pokazał odrzucanie.

Paczka ma **dwie** wersje i każda odpowiada na inne pytanie:

- **`format`** mówi, czy aplikacja w ogóle rozumie plik. Jeśli kiedyś zmienisz budowę paczki (np. dodasz podpis), nowa aplikacja dostanie format 2, a stare dalej będą pobierać format 1. Dlatego format jest też w adresie (`/teksty/v1/pl.json`): serwer może trzymać obie wersje obok siebie. Aplikacja odrzuca każdy format inny niż jej własny.
- **`wersja`** to numer treści. Rośnie przy każdej zmianie tekstów i decyduje o pamięci podręcznej: nowsza paczka zastępuje zapisaną, starsza nie. Wycofanie złego tekstu to więc nowa paczka z **wyższym** numerem i starą treścią, a nie powrót do poprzedniego pliku.

Jest jeszcze trzecia oś wersjonowania, której nie widać w pliku: wersja aplikacji. Jeden plik na serwerze czytają wszystkie zainstalowane wersje aplikacji. Nowsza może mieć klucze, których starsza nie zna (`serwerNowyEkran`), albo inne argumenty tego samego klucza. Dlatego każda aplikacja sprawdza paczkę względem **swoich** kluczy i argumentów i odrzuca to, czego nie zna. Ta sama zasada działa przy odczycie z pamięci podręcznej: paczka zapisana przez poprzednią wersję aplikacji jest sprawdzana od nowa.

### Sprawdzanie

Plik `lib/m1_8/paczka_tekstow.dart` ma ponad sto linii, więc najpierw części. Fabryka `PaczkaTekstow.zJson` sprawdza całość wzorcem mapy z Darta 3: cztery pola z właściwymi typami albo `FormatException`. Potem format i język, bo paczka dla innego języka (pomyłka na serwerze) to też błąd całości:

```dart nocheck
    final dane = jsonDecode(json);
    if (dane case {
      'format': final int format,
      'jezyk': final String jezykPaczki,
      'wersja': final int wersja,
      'teksty': final Map<String, Object?> teksty,
    }) {
```

Każdy tekst sprawdza osobno funkcja `_sprawdz`, która zwraca powód odrzucenia albo `null`. Odrzucony tekst trafia do mapy `odrzucone`, a reszta paczki zostaje w użyciu. Kolejne kroki:

1. klucz musi być w mapie `parametry` (dozwolone klucze i ich argumenty, sekcja 5),
2. wartość musi być tekstem nie dłuższym niż `najdluzszyTekst`,
3. parser `rozbierz` z [modułu 1.7](07-proces.md#co-sprawdza-biblioteka) sprawdza składnię i zbiera nazwy argumentów,
4. tekst może używać tylko argumentów tego klucza (`{nazwa}` zamiast `{projekt}` to tekst odrzucony),
5. argument z formatem (`{kiedy, date, ::yMMMd}`) i `plural` albo `select` bez `other` odpadają na podstawie wyniku `rozbierz`. `MessageFormat` zgłasza je dopiero wtedy, gdy formatowanie dojdzie do danej gałęzi, a parser widzi wszystkie gałęzie naraz, także te schowane w `zenski`,
6. próbne formatowanie przez `MessageFormat` z każdym argumentem równym 1 łapie to, czego nasz parser nie widzi.

Krok 6 wymaga `catch` bez `on`, bo według tabeli z sekcji 2 `MessageFormat` rzuca `AssertionError`:

```dart nocheck
  try {
    MessageFormat(
      tekst,
      locale: jezyk,
    ).formatIgnoringPound({for (final a in dozwolone) a: 1});
  } catch (e) {
    return 'MessageFormat: $e';
  }
```

Język formatowania to język aplikacji (`jezyk` z parametru), a nie pole z pliku. To nie przypadek: konstruktor `MessageFormat` od razu tworzy `NumberFormat` dla podanego języka, a dla nieznanego `intl` rzuca `ArgumentError: Invalid locale "xx"`, czyli kolejny `Error`, który przeszedłby przez `on Exception`.

<details><summary>Pełny plik: <code>lib/m1_8/paczka_tekstow.dart</code> (122 linie)</summary>

```dart
// plik: lib/m1_8/paczka_tekstow.dart
import 'dart:convert';

import 'package:intl/message_format.dart';

import '../m1_7/spojnosc_arb.dart';

/// Wersja formatu paczki, którą rozumie ta wersja aplikacji.
const formatPaczki = 1;

/// Najdłuższy tekst, jaki przyjmujemy z serwera.
const najdluzszyTekst = 1000;

/// Skąd pochodzi paczka.
enum ZrodloPaczki { serwer, pamiec }

/// Paczka tekstów z serwera po sprawdzeniu: tylko komunikaty, które ta
/// wersja aplikacji umie pokazać.
class PaczkaTekstow {
  PaczkaTekstow._(
    this.jezyk,
    this.wersja,
    this.zrodlo,
    this._komunikaty,
    this.odrzucone,
  );

  /// Sprawdza paczkę w formacie:
  /// `{"format": 1, "jezyk": "pl", "wersja": 3, "teksty": {"klucz": "…"}}`.
  ///
  /// [jezyk] to język, o który prosiliśmy, a [parametry] to argumenty każdego
  /// klucza, który wolno nadpisać. Błędny pojedynczy tekst trafia do [odrzucone], błędna całość rzuca
  /// [FormatException].
  factory PaczkaTekstow.zJson(
    String json, {
    required String jezyk,
    required Map<String, List<String>> parametry,
    required ZrodloPaczki zrodlo,
  }) {
    final dane = jsonDecode(json);
    if (dane case {
      'format': final int format,
      'jezyk': final String jezykPaczki,
      'wersja': final int wersja,
      'teksty': final Map<String, Object?> teksty,
    }) {
      if (format != formatPaczki) {
        throw FormatException('Nieznany format paczki: $format');
      }
      if (jezykPaczki != jezyk) {
        throw FormatException('Paczka dla „$jezykPaczki”, a nie „$jezyk”');
      }
      final komunikaty = <String, MessageFormat>{};
      final odrzucone = <String, String>{};
      for (final MapEntry(key: klucz, value: tekst) in teksty.entries) {
        final blad = _sprawdz(tekst, parametry[klucz], jezyk);
        if (blad != null) {
          odrzucone[klucz] = blad;
        } else {
          komunikaty[klucz] = MessageFormat(tekst as String, locale: jezyk);
        }
      }
      return PaczkaTekstow._(jezyk, wersja, zrodlo, komunikaty, odrzucone);
    }
    throw const FormatException('Paczka bez pól format, jezyk, wersja, teksty');
  }

  final String jezyk;
  final int wersja;
  final ZrodloPaczki zrodlo;
  final Map<String, MessageFormat> _komunikaty;

  /// Klucze odrzucone przy sprawdzaniu, z powodem.
  final Map<String, String> odrzucone;

  /// Czy paczka nadpisuje tekst [klucz].
  bool ma(String klucz) => _komunikaty.containsKey(klucz);

  /// Tekst [klucz] z argumentami albo null, gdy paczka go nie ma.
  String? tekst(String klucz, Map<String, Object> argumenty) {
    final wynik = _komunikaty[klucz]?.formatIgnoringPound(argumenty);
    // {kto, plural, …} z tekstem zamiast liczby: MessageFormat nie rzuca,
    // tylko wstawia do wyniku „Invalid parameter”.
    return wynik == null || wynik.contains('Invalid parameter') ? null : wynik;
  }
}

/// Powód odrzucenia tekstu albo null, gdy tekst jest dobry.
String? _sprawdz(Object? tekst, List<String>? dozwolone, String jezyk) {
  if (dozwolone == null) return 'klucz nieznany albo nie do nadpisania';
  if (tekst is! String) return 'wartość nie jest tekstem';
  if (tekst.length > najdluzszyTekst) return 'tekst za długi';
  final Rozbior rozbior;
  try {
    rozbior = rozbierz(tekst);
  } on FormatException catch (e) {
    return 'błąd składni: ${e.message}';
  }
  final obce = rozbior.argumenty.difference(dozwolone.toSet());
  if (obce.isNotEmpty) return 'nieznane argumenty: ${obce.join(', ')}';
  // Np. {kiedy, date, ::yMMMd}: MessageFormat nie rzuca, tylko wstawia
  // do tekstu „Undefined parameter”.
  if (rozbior.zFormatem.isNotEmpty) {
    return 'format, którego MessageFormat nie obsługuje: '
        '${rozbior.zFormatem.join(', ')}';
  }
  for (final wybor in rozbior.wybory) {
    if (!wybor.przypadki.contains('other')) {
      return '${wybor.rodzaj} {${wybor.argument}} bez other';
    }
  }
  // MessageFormat rozbiera tekst dopiero przy pierwszym formatowaniu
  // i rzuca AssertionError, a nie wyjątek.
  try {
    MessageFormat(
      tekst,
      locale: jezyk,
    ).formatIgnoringPound({for (final a in dozwolone) a: 1});
  } catch (e) {
    return 'MessageFormat: $e';
  }
  return null;
}
```

</details>

Jednego błędu nie da się wykryć przy wczytywaniu: `plural` na argumencie, który jest tekstem (`{kto, plural, …}`), bo mapa `parametry` nie zna typów. Łapie go dopiero metoda `tekst`, która zwraca wtedy `null`, czyli oddaje tekst wbudowany.

Funkcję `_sprawdz` warto przetestować paczką, w której każdy tekst jest zepsuty inaczej, i sprawdzić podany powód, np. `'arbZamknalProjekt': 'nieznane argumenty: nazwa'` i `'serwerPowitanie': 'błąd składni: brak „}”'`.

## 5. Klasa, która nadpisuje teksty

`ZdalneLokalizacje` musi nadpisać każdą metodę `AppLocalizations`, tak jak `PseudoLokalizacje` w module 1.7. Różnica: pseudolokalizacja przetwarza gotowy wynik, a tu tekst z serwera trzeba sformatować z **argumentami po nazwie**. Wygenerowana metoda wygląda tak:

```dart nocheck
  String arbDodalZadania(String kto, String rodzaj, int liczba) =>
      paczka.tekst('arbDodalZadania', {'kto': kto, 'rodzaj': rodzaj, 'liczba': liczba}) ?? baza.arbDodalZadania(kto, rodzaj, liczba);
```

`paczka.tekst` zwraca `null`, gdy paczka nie ma tego klucza (albo go odrzuciła), a `??` oddaje wtedy tekst wbudowany. Nazwy argumentów w mapie to nazwy parametrów metody, czyli placeholderów z szablonu ARB.

Generator potrzebuje dwóch źródeł. Sygnatury bierze z `lib/l10n/app_localizations.dart` funkcją `skladowe` z modułu 1.7. Formaty argumentów bierze z szablonu ARB, bo w sygnaturze `String arbBudzet(int kwota)` nie widać, że `kwota` ma format `compactSimpleCurrency`. Funkcja `argumentZdalny` decyduje według wniosków z sekcji 2, a metody z innymi argumentami dostają tylko tekst wbudowany. Obok klasy generator wypisuje mapę `parametryTekstow`, czyli listę dozwolonych kluczy z argumentami dla `PaczkaTekstow.zJson`.

Wygenerowane linie są długie, a `dart format` przy każdym formatowaniu projektu połamałby je inaczej, niż wypisał generator, i test aktualności (niżej) przestałby przechodzić. W module 1.7 generator naśladował `dart format`. Tu wystarczy komentarz `// dart format off` na początku pliku: formatter Darta zostawia bez zmian wszystko od tego komentarza do `// dart format on` albo do końca pliku. Utwórz `lib/m1_8/generator_zdalne.dart`:

```dart
// plik: lib/m1_8/generator_zdalne.dart
import '../m1_7/generator_pseudo.dart';

/// Czy MessageFormat sformatuje argument tak samo jak gen-l10n: tekst
/// albo liczba całkowita bez formatu lub z formatem decimalPattern.
bool argumentZdalny(String typ, Object? format) =>
    typ == 'String' ||
    (typ == 'int' && (format == null || format == 'decimalPattern'));

/// Kod klasy ZdalneLokalizacje i mapy parametryTekstow dla składowych
/// z [zrodlo] (wygenerowany app_localizations.dart). Formaty argumentów
/// bierze z [szablon] (szablon ARB po jsonDecode).
String generujZdalne(String zrodlo, Map<String, Object?> szablon) {
  final parametry = StringBuffer();
  final metody = StringBuffer();
  for (final s in skladowe(zrodlo)) {
    // „String kto, int liczba” → [[String, kto], [int, liczba]].
    final argumenty = [
      for (final p in (s.parametry ?? '').split(','))
        if (p.trim().isNotEmpty) p.trim().split(RegExp(r'\s+')),
    ];
    final metadane = szablon['@${s.nazwa}'] as Map<String, Object?>?;
    final placeholdery = metadane?['placeholders'] as Map<String, Object?>?;
    final zdalny = argumenty.every((a) {
      final opis = placeholdery?[a.last] as Map<String, Object?>?;
      return argumentZdalny(a.first, opis?['format']);
    });
    final nazwy = argumenty.map((a) => a.last).join(', ');
    final wbudowany = s.parametry == null
        ? 'baza.${s.nazwa}'
        : 'baza.${s.nazwa}($nazwy)';
    final naglowek = s.parametry == null
        ? 'String get ${s.nazwa}'
        : 'String ${s.nazwa}(${s.parametry!.trim()})';
    if (zdalny) {
      final lista = argumenty.map((a) => "'${a.last}'").join(', ');
      parametry.writeln("  '${s.nazwa}': [$lista],");
      final mapa = argumenty.isEmpty
          ? 'const {}'
          : '{${argumenty.map((a) => "'${a.last}': ${a.last}").join(', ')}}';
      metody.writeln(
        '\n  @override\n  $naglowek =>\n'
        "      paczka.tekst('${s.nazwa}', $mapa) ?? $wbudowany;",
      );
    } else {
      // Daty, liczby ułamkowe, kwoty: tylko tekst wbudowany.
      metody.writeln('\n  @override\n  $naglowek => $wbudowany;');
    }
  }
  return '''
// Wygenerowane przez tool/generuj_pseudo.dart. Nie edytuj ręcznie.
// dart format off
import '../l10n/app_localizations.dart';
import 'paczka_tekstow.dart';

/// Klucze, które może nadpisać serwer, i ich argumenty.
const parametryTekstow = <String, List<String>>{
$parametry};

/// Teksty z [paczka], a gdy ich tam nie ma, z [baza].
class ZdalneLokalizacje extends AppLocalizations {
  ZdalneLokalizacje(this.baza, this.paczka) : super(baza.localeName);

  final AppLocalizations baza;
  final PaczkaTekstow paczka;
$metody}
''';
}
```

Generator uruchamia ten sam skrypt co pseudolokalizację, więc reguła z modułu 1.7 zostaje jedna: po `flutter gen-l10n` zawsze `dart run tool/generuj_pseudo.dart`. Zmień `tool/generuj_pseudo.dart`:

```diff
+import 'dart:convert';
 import 'dart:io';
 
 import 'package:jezyki_i_motywy/m1_7/generator_pseudo.dart';
+import 'package:jezyki_i_motywy/m1_8/generator_zdalne.dart';
 
-/// Generuje lib/wspolne/pseudo_lokalizacje.dart. Uruchom z katalogu
-/// projektu po każdym `flutter gen-l10n`:
+/// Generuje lib/wspolne/pseudo_lokalizacje.dart i
+/// lib/m1_8/zdalne_lokalizacje.dart. Uruchom z katalogu projektu po każdym
+/// `flutter gen-l10n`:
 /// dart run tool/generuj_pseudo.dart
 void main() {
   final zrodlo = File('lib/l10n/app_localizations.dart').readAsStringSync();
   const cel = 'lib/wspolne/pseudo_lokalizacje.dart';
   File(cel).writeAsStringSync(generujPseudo(zrodlo));
   stdout.writeln('Zapisano $cel: ${skladowe(zrodlo).length} tekstów');
+
+  final szablon = File('lib/l10n/app_pl.arb').readAsStringSync();
+  const zdalne = 'lib/m1_8/zdalne_lokalizacje.dart';
+  final kod = generujZdalne(
+    zrodlo,
+    jsonDecode(szablon) as Map<String, Object?>,
+  );
+  File(zdalne).writeAsStringSync(kod);
+  final ile = RegExp(r'paczka\.tekst\(').allMatches(kod).length;
+  stdout.writeln('Zapisano $zdalne: $ile tekstów do nadpisania');
 }
```

<details><summary>Pełny plik po zmianach: <code>tool/generuj_pseudo.dart</code> (26 linii)</summary>

```dart
// plik: tool/generuj_pseudo.dart
import 'dart:convert';
import 'dart:io';

import 'package:jezyki_i_motywy/m1_7/generator_pseudo.dart';
import 'package:jezyki_i_motywy/m1_8/generator_zdalne.dart';

/// Generuje lib/wspolne/pseudo_lokalizacje.dart i
/// lib/m1_8/zdalne_lokalizacje.dart. Uruchom z katalogu projektu po każdym
/// `flutter gen-l10n`:
/// dart run tool/generuj_pseudo.dart
void main() {
  final zrodlo = File('lib/l10n/app_localizations.dart').readAsStringSync();
  const cel = 'lib/wspolne/pseudo_lokalizacje.dart';
  File(cel).writeAsStringSync(generujPseudo(zrodlo));
  stdout.writeln('Zapisano $cel: ${skladowe(zrodlo).length} tekstów');

  final szablon = File('lib/l10n/app_pl.arb').readAsStringSync();
  const zdalne = 'lib/m1_8/zdalne_lokalizacje.dart';
  final kod = generujZdalne(
    zrodlo,
    jsonDecode(szablon) as Map<String, Object?>,
  );
  File(zdalne).writeAsStringSync(kod);
  final ile = RegExp(r'paczka\.tekst\(').allMatches(kod).length;
  stdout.writeln('Zapisano $zdalne: $ile tekstów do nadpisania');
}
```

</details>

```console
$ dart run tool/generuj_pseudo.dart
Zapisano lib/wspolne/pseudo_lokalizacje.dart: 84 tekstów
Zapisano lib/m1_8/zdalne_lokalizacje.dart: 81 tekstów do nadpisania
```

Liczby uwzględniają już pięć kluczy ekranu z sekcji 8. Z 84 tekstów trzy zostają wbudowane: `arbCzasPracy` (`num`), `arbOstatniaZmiana` (`DateTime`) i `arbBudzet` (kwota). Test aktualności porównuje plik z wynikiem generatora i w razie różnicy podpowiada polecenie, tak jak test pseudolokalizacji.

## 6. Pobieranie i pamięć podręczna

Do pobierania użyj pakietu `http`. Działa w przeglądarce (przez `fetch`) i na desktopie (przez `dart:io`), a w testach da się go podmienić na `MockClient`:

```console
$ flutter pub add http
Resolving dependencies...
Downloading packages...
+ http 1.7.0
…
Changed 1 dependency!
```

W `pubspec.yaml` przybywa jedna zależność:

```diff
     sdk: flutter
   flutter_riverpod: ^3.5.0
   go_router: ^18.2.1
+  http: ^1.7.0
   intl: ^0.20.3
   material_ui: ^1.1.0
   riverpod_annotation: ^4.0.8
```

`MagazynTekstow` łączy klienta HTTP z `SharedPreferencesWithCache` z [modułu 1.4](04-przelaczanie.md#2-zapamiętany-wybór-bez-czekania). Wybór tej klasy jest tu ważny: odczyt jest synchroniczny, więc delegat może sprawdzić pamięć podręczną bez czekania. Paczka leży w preferencjach jako tekst JSON pod kluczem `teksty.pl`, `teksty.en` i tak dalej. Getter `kluczePamieci` buduje z tych kluczy `allowList` (bez niej `SharedPreferencesWithCache` odmawia zapisu).

Odczyt z pamięci podręcznej sprawdza paczkę od nowa, z bieżącą listą kluczy aplikacji. Paczka zapisana przez poprzednią wersję aplikacji może mieć klucz, którego argumenty się zmieniły:

```dart nocheck
  PaczkaTekstow? zPamieci(String jezyk) {
    final json = preferencje.getString(kluczPamieci(jezyk));
    if (json == null) return null;
    try {
      return _paczka(json, jezyk, ZrodloPaczki.pamiec);
    } on FormatException {
      return null;
    }
  }
```

`pobierz` ma jedną zasadę: **nigdy nie kończy się błędem**. Każdy problem (brak sieci, kod inny niż 200, za duża odpowiedź, zły JSON, przekroczony czas) daje `null`. Sekcja 7 wyjaśni, dlaczego to ważne. Paczka trafia do pamięci podręcznej tylko wtedy, gdy jest poprawna i nowsza od zapisanej:

```dart nocheck
    final odpowiedz = await klient.send(http.Request('GET', paczka));
    final bajty = BytesBuilder(copy: false);
    await for (final porcja in odpowiedz.stream) {
      bajty.add(porcja);
      // Wyjście z pętli anuluje strumień, a to przerywa pobieranie.
      if (odpowiedz.statusCode != 200 || bajty.length > najwiekszaPaczka) {
        return null;
      }
    }
```

`klient.get` wczytałby całą odpowiedź do pamięci, zanim dałoby się sprawdzić jej rozmiar. `klient.send` zwraca odpowiedź zaraz po nagłówkach, a treść oddaje strumieniem, więc za duża paczka przestaje się pobierać zaraz po przekroczeniu limitu.

> **Pułapka:** `Response.body` z pakietu `http` dekoduje bajty według `charset` z nagłówka `Content-Type`. Gdy go brak, dla `application/json` używa UTF-8, ale dla każdego innego typu Latin-1 (`_encodingForHeaders` w `http/lib/src/response.dart`). Serwer plików, który wyda `pl.json` jako `text/plain` bez `charset`, zamieni „Ala dodała” w `Ala dodaÅ‚a`. JSON jest z definicji w UTF-8, więc dekoduj bajty sam przez `utf8.decode`.

`on Exception` łapie `TimeoutException`, `http.ClientException` i `FormatException` (także z `jsonDecode` i `utf8.decode`), a przepuszcza `Error`, czyli błędy programisty. To dlatego `_sprawdz` z sekcji 4 łapie `AssertionError` z `MessageFormat` sam: inaczej zepsuty tekst z serwera przeszedłby przez `pobierz` jak błąd w kodzie.

<details><summary>Pełny plik: <code>lib/m1_8/magazyn_tekstow.dart</code> (94 linie)</summary>

```dart
// plik: lib/m1_8/magazyn_tekstow.dart
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import 'paczka_tekstow.dart';
import 'zdalne_lokalizacje.dart';

/// Największa paczka, jaką przyjmujemy z serwera (w bajtach).
const najwiekszaPaczka = 256 * 1024;

/// Pobiera paczki tekstów z serwera i trzyma ostatnią dobrą w pamięci
/// podręcznej (shared_preferences).
class MagazynTekstow {
  MagazynTekstow({
    required this.adres,
    required this.klient,
    required this.preferencje,
    this.czasOczekiwania = const Duration(seconds: 3),
  });

  /// Katalog paczek, np. http://localhost:8801/teksty/v1/.
  final Uri adres;
  final http.Client klient;
  final SharedPreferencesWithCache preferencje;
  final Duration czasOczekiwania;

  /// Klucz paczki [jezyk] w preferencjach.
  static String kluczPamieci(String jezyk) => 'teksty.$jezyk';

  /// Klucze do allowList preferencji: po jednym na język aplikacji.
  static Set<String> get kluczePamieci => {
    for (final jezyk in AppLocalizations.supportedLocales)
      kluczPamieci(jezyk.languageCode),
  };

  /// Paczka zapisana przy poprzednim pobraniu albo null. Sprawdzana od
  /// nowa, bo zapis mógł powstać w innej wersji aplikacji.
  PaczkaTekstow? zPamieci(String jezyk) {
    final json = preferencje.getString(kluczPamieci(jezyk));
    if (json == null) return null;
    try {
      return _paczka(json, jezyk, ZrodloPaczki.pamiec);
    } on FormatException {
      return null;
    }
  }

  /// Pobiera paczkę [jezyk] z serwera i zapisuje ją, gdy jest nowsza od
  /// zapisanej. Przy każdym błędzie (sieć, czas, format) zwraca null.
  Future<PaczkaTekstow?> pobierz(String jezyk) async {
    try {
      final json = await _tresc(
        adres.resolve('$jezyk.json'),
      ).timeout(czasOczekiwania);
      if (json == null) return null;
      final paczka = _paczka(json, jezyk, ZrodloPaczki.serwer);
      if (paczka.wersja > (zPamieci(jezyk)?.wersja ?? 0)) {
        await preferencje.setString(kluczPamieci(jezyk), json);
      }
      return paczka;
    } on Exception {
      // TimeoutException, http.ClientException, FormatException…
      return null;
    }
  }

  /// Treść odpowiedzi albo null, gdy kod jest inny niż 200 lub paczka za duża.
  Future<String?> _tresc(Uri paczka) async {
    final odpowiedz = await klient.send(http.Request('GET', paczka));
    final bajty = BytesBuilder(copy: false);
    await for (final porcja in odpowiedz.stream) {
      bajty.add(porcja);
      // Wyjście z pętli anuluje strumień, a to przerywa pobieranie.
      if (odpowiedz.statusCode != 200 || bajty.length > najwiekszaPaczka) {
        return null;
      }
    }
    if (odpowiedz.statusCode != 200) return null;
    // Bez charset w nagłówku Response.body nie musi oznaczać UTF-8.
    return utf8.decode(bajty.takeBytes());
  }

  PaczkaTekstow _paczka(String json, String jezyk, ZrodloPaczki zrodlo) =>
      PaczkaTekstow.zJson(
        json,
        jezyk: jezyk,
        parametry: parametryTekstow,
        zrodlo: zrodlo,
      );
}
```

</details>

## 7. Delegat z asynchronicznym ładowaniem

Delegat zastępuje `AppLocalizations.delegate`, tak jak `PseudoDelegat` z modułu 1.7. Różni się metodą `load`, która ma dwie drogi z diagramu w sekcji 3:

- **Jest paczka w pamięci podręcznej.** Delegat zwraca `SynchronousFuture` z tekstami z pamięci, więc ekran pojawia się od razu, jak przy wygenerowanym delegacie. Pobieranie i tak rusza w tle, a nowsza paczka trafi do pamięci i pokaże się przy następnym `load`: po ponownym uruchomieniu albo zmianie języka.
- **Pamięć podręczna jest pusta** (pierwsze uruchomienie). Delegat zwraca zwykły `Future` i czeka na serwer najdłużej `czasOczekiwania` (3 sekundy). Z [modułu 1.4](04-przelaczanie.md#1-co-się-dzieje-po-zmianie-języka) wiesz, co wtedy robi `Localizations`: wstrzymuje pierwszą klatkę (`deferFirstFrame`) i do końca wczytywania buduje `SizedBox.shrink()`. Okno jest puste, ale użytkownik nie widzi tekstów, które po chwili się zmienią.

Dlaczego nowa wersja nie podmienia tekstów od razu, gdy przyjdzie? Bo tekst zmieniający się pod palcem użytkownika jest gorszy niż tekst o jedno uruchomienie starszy. Gdyby był potrzebny, mechanizm istnieje: `Localizations` w `didUpdateWidget` woła `load` ponownie, gdy któryś delegat zwróci `true` z `shouldReload` (`_anyDelegatesShouldReload` w `flutter/lib/src/widgets/localizations.dart`). Nasz zwraca `true` tylko dla innego magazynu, więc przebudowa `MaterialApp` z nowym obiektem `ZdalnyDelegat(magazyn)` (np. po zmianie motywu) niczego nie wczytuje od nowa.

Utwórz `lib/m1_8/zdalny_delegat.dart`:

```dart
// plik: lib/m1_8/zdalny_delegat.dart
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'magazyn_tekstow.dart';
import 'zdalne_lokalizacje.dart';

/// Delegat w miejsce AppLocalizations.delegate: teksty wbudowane
/// nadpisane paczką z serwera.
class ZdalnyDelegat extends LocalizationsDelegate<AppLocalizations> {
  const ZdalnyDelegat(this.magazyn);

  final MagazynTekstow magazyn;

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.delegate.isSupported(locale);

  @override
  Future<AppLocalizations> load(Locale locale) {
    final baza = lookupAppLocalizations(locale);
    final zapisana = magazyn.zPamieci(baza.localeName);
    // Zawsze pytamy serwer: nowa wersja trafi do pamięci podręcznej.
    final pobieranie = magazyn.pobierz(baza.localeName);
    if (zapisana != null) {
      // Bez czekania na sieć: nowa wersja pokaże się przy następnym load.
      return SynchronousFuture(ZdalneLokalizacje(baza, zapisana));
    }
    // Pierwsze uruchomienie: czekamy na serwer najdłużej
    // magazyn.czasOczekiwania. pobierz() nigdy nie kończy się błędem.
    return pobieranie.then(
      (paczka) => paczka == null ? baza : ZdalneLokalizacje(baza, paczka),
    );
  }

  @override
  bool shouldReload(ZdalnyDelegat old) => old.magazyn != magazyn;
}
```

> **Pułapka:** `Future` zwrócony z `load` nie może zakończyć się błędem. `_LocalizationsState.load` czeka na wyniki przez `then` bez obsługi błędu, a dopiero w tym `then` woła `setState` z nowymi tekstami i `RendererBinding.instance.allowFirstFrame()`. Gdyby `pobierz` rzucił wyjątek przy pierwszym uruchomieniu, aplikacja zostałaby na zawsze z pustym oknem. Stąd zasada z sekcji 6.

## 8. Serwer i ekran

### Lokalny serwer paczek

Do przykładu wystarczy statyczny serwer plików, ale z jednym nagłówkiem, którego nie wysyła zwykły serwer plików. Aplikacja webowa uruchomiona przez `flutter run -d chrome` ma inny port niż serwer paczek, a więc inne pochodzenie (origin), i przeglądarka odda jej odpowiedź tylko z nagłówkiem `Access-Control-Allow-Origin`. Serwer napiszesz w Darcie, w dwóch częściach, jak skrypty z modułu 1.7: funkcja w `lib/`, którą wołają też testy, i mały skrypt w `tool/`. Funkcja wydaje tylko pliki pasujące do `/teksty/v<format>/<język>.json`, a na wszystko inne odpowiada 404. Utwórz `lib/m1_8/serwer_tekstow.dart`:

```dart
// plik: lib/m1_8/serwer_tekstow.dart
import 'dart:io';

/// Adres paczki: `/teksty/v<format>/<język>.json`.
final _sciezkaPaczki = RegExp(r'^/teksty/(v\d+/[a-z]{2,3}\.json)$');

/// Statyczny serwer paczek tekstów z katalogu [katalog]: plik
/// `katalog/v1/pl.json` pod adresem `/teksty/v1/pl.json`.
/// Port 0 wybiera wolny port. [dziennik] dostaje linię o każdym żądaniu.
Future<HttpServer> uruchomSerwerTekstow(
  Directory katalog, {
  int port = 0,
  void Function(String)? dziennik,
}) async {
  final serwer = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  serwer.listen((zadanie) async {
    final odpowiedz = zadanie.response
      // Strona aplikacji webowej ma inny port, więc i inne pochodzenie.
      ..headers.set('Access-Control-Allow-Origin', '*');
    final dopasowanie = _sciezkaPaczki.firstMatch(zadanie.uri.path);
    final plik = dopasowanie == null
        ? null
        : File('${katalog.path}/${dopasowanie.group(1)}');
    if (zadanie.method != 'GET' || plik == null || !plik.existsSync()) {
      odpowiedz.statusCode = HttpStatus.notFound;
    } else {
      odpowiedz.headers.contentType = ContentType.json;
      await odpowiedz.addStream(plik.openRead());
    }
    dziennik?.call(
      '${zadanie.method} ${zadanie.uri.path} ${odpowiedz.statusCode}',
    );
    await odpowiedz.close();
  });
  return serwer;
}
```

Biblioteka importuje `dart:io`, więc nie wolno jej importować w kodzie aplikacji budowanej na web. Importuje ją tylko skrypt `tool/serwer_tekstow.dart` i testy:

```dart
// plik: tool/serwer_tekstow.dart
import 'dart:io';

import 'package:jezyki_i_motywy/m1_8/serwer_tekstow.dart';

/// Serwer paczek tekstów dla przykładu z modułu 1.8. Uruchom z katalogu
/// projektu: dart run tool/serwer_tekstow.dart [port]
Future<void> main(List<String> argumenty) async {
  final port = argumenty.isEmpty ? 8801 : int.parse(argumenty.first);
  final serwer = await uruchomSerwerTekstow(
    Directory('serwer_tekstow'),
    port: port,
    dziennik: stdout.writeln,
  );
  stdout.writeln('Paczki tekstów: http://localhost:${serwer.port}/teksty/v1/');
}
```

Paczki leżą w katalogu `serwer_tekstow/v1/` w katalogu projektu: `pl.json` z sekcji 4 i angielska `en.json` o tej samej budowie. Arabskiej paczki nie ma, więc po arabsku aplikacja zostanie przy tekstach wbudowanych.

<details><summary>Plik: <code>serwer_tekstow/v1/en.json</code></summary>

```json
{
  "format": 1,
  "jezyk": "en",
  "wersja": 3,
  "teksty": {
    "serwerPowitanie": "Welcome to the team log! New: events from the whole week",
    "arbDodalZadania": "{rodzaj, select, nieznany{Someone added {liczba, plural, one{a task} other{{liczba} tasks}} to the board} other{{kto} added {liczba, plural, one{a task} other{{liczba} tasks}} to the board}}",
    "arbZamknalProjekt": "{kto} closed the {nazwa} project",
    "serwerNowyEkran": "This app version does not know this key"
  }
}
```

</details>

> **Na desktopie:** aplikacja na macOS działa w piaskownicy (`com.apple.security.app-sandbox` w obu plikach uprawnień szablonu) i bez uprawnienia `com.apple.security.network.client` nie może nawiązywać połączeń. Szablon `flutter create` daje wersji debug tylko `network.server` (potrzebne narzędziom deweloperskim), a wersji release nic. Zbudowana bez zmian aplikacja tego przykładu nie wysłała do lokalnego serwera ani jednego żądania i pokazała teksty wbudowane. Po dopisaniu uprawnienia serwer zapisał `GET /teksty/v1/en.json 200`. Dopisz je w `macos/Runner/DebugProfile.entitlements` i `macos/Runner/Release.entitlements`:
>
> ```diff
>  	<key>com.apple.security.app-sandbox</key>
>  	<true/>
> +	<key>com.apple.security.network.client</key>
> +	<true/>
> ```

### Teksty ekranu

Ekran pokazuje skąd pochodzą teksty (serwer, pamięć podręczna albo wbudowane), ile tekstów z serwera odrzucono i trzy zdarzenia z podpisem: klucz ARB i źródło tekstu. Dopisz do `lib/l10n/app_pl.arb`:

```json
  "serwerTytul": "Teksty z serwera",
  "@serwerTytul": {"description": "Tytuł ekranu z tekstami pobieranymi z serwera (moduł 1.8)", "x-ekran": "EkranZSerwera, pasek aplikacji"},
  "serwerPowitanie": "Witaj w dzienniku zespołu",
  "@serwerPowitanie": {"description": "Powitanie nad listą zdarzeń; serwer może je zmienić", "x-ekran": "EkranZSerwera, pierwsza karta"},
  "serwerZrodlo": "{zrodlo, select, serwer{Teksty z serwera, wersja {wersja}} pamiec{Teksty z pamięci podręcznej, wersja {wersja}} other{Teksty wbudowane w aplikację}}",
  "@serwerZrodlo": {
    "description": "Skąd pochodzą teksty ekranu: prosto z serwera, z zapisanej wcześniej kopii albo z aplikacji",
    "x-ekran": "EkranZSerwera, pierwsza karta",
    "placeholders": {
      "zrodlo": {"type": "String", "description": "serwer, pamiec albo wbudowane", "x-wartosci": ["serwer", "pamiec", "wbudowane"]},
      "wersja": {"type": "int", "example": "3"}
    }
  },
  "serwerOdrzucone": "{liczba, plural, =0{Wszystkie teksty z serwera przyjęte} one{Odrzucono jeden tekst z serwera} few{Odrzucono {liczba} teksty z serwera} many{Odrzucono {liczba} tekstów z serwera} other{Odrzucono {liczba} tekstu z serwera}}",
  "@serwerOdrzucone": {
    "description": "Ile tekstów z serwera aplikacja odrzuciła przy sprawdzaniu",
    "x-ekran": "EkranZSerwera, pierwsza karta",
    "placeholders": {"liczba": {"type": "int", "example": "1"}}
  },
  "serwerPochodzenie": "{klucz}: {zrodlo, select, serwer{z serwera} other{wbudowany}}",
  "@serwerPochodzenie": {
    "description": "Podpis pod tekstem: nazwa klucza ARB i skąd pochodzi tekst",
    "x-ekran": "EkranZSerwera, karty zdarzeń",
    "placeholders": {
      "klucz": {"type": "String", "example": "arbDodalZadania"},
      "zrodlo": {"type": "String", "description": "serwer albo wbudowany", "x-wartosci": ["serwer", "wbudowany"]}
    }
  }
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "serwerTytul": "Texts from the server",
  "serwerPowitanie": "Welcome to the team log",
  "serwerZrodlo": "{zrodlo, select, serwer{Texts from the server, version {wersja}} pamiec{Texts from the cache, version {wersja}} other{Texts built into the app}}",
  "serwerOdrzucone": "{liczba, plural, =0{All texts from the server accepted} one{One text from the server rejected} other{{liczba} texts from the server rejected}}",
  "serwerPochodzenie": "{klucz}: {zrodlo, select, serwer{from the server} other{built in}}"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "serwerTytul": "نصوص من الخادم",
  "serwerPowitanie": "مرحبًا بك في سجل الفريق",
  "serwerZrodlo": "{zrodlo, select, serwer{نصوص من الخادم، الإصدار {wersja}} pamiec{نصوص من الذاكرة المؤقتة، الإصدار {wersja}} other{نصوص مدمجة في التطبيق}}",
  "serwerOdrzucone": "{liczba, plural, zero{قُبلت كل النصوص من الخادم} one{رُفض نص واحد من الخادم} two{رُفض نصان من الخادم} few{رُفضت {liczba} نصوص من الخادم} many{رُفض {liczba} نصًا من الخادم} other{رُفض {liczba} نص من الخادم}}",
  "serwerPochodzenie": "{klucz}: {zrodlo, select, serwer{من الخادم} other{مدمج}}"
```

Wygeneruj klasy i obie klasy owijające:

```console
$ flutter gen-l10n
$ dart run tool/generuj_pseudo.dart
```

### Ekran

`AplikacjaZSerwera` to rama przykładów z jedną zmianą: w liście delegatów stoi `ZdalnyDelegat(magazyn)` zamiast `AppLocalizations.delegate`. Rama nie bierze magazynu z providera, tylko z konstruktora, bo powstaje on w `main` przed `runApp` (jak preferencje w module 1.4) i nie zmienia się w trakcie działania. Adres serwera daje `--dart-define=SERWER_TEKSTOW`, domyślnie lokalny serwer z formatem w ścieżce:

```dart nocheck
const adresTekstow = String.fromEnvironment(
  'SERWER_TEKSTOW',
  defaultValue: 'http://localhost:8801/teksty/v$formatPaczki/',
);
```

Ekran musi wiedzieć, czy dostał teksty z serwera. Wystarczy wzorzec na typie obiektu z `context.l10n`: `ZdalneLokalizacje` ma paczkę, wygenerowana klasa nie.

```dart nocheck
    final paczka = switch (l10n) {
      ZdalneLokalizacje(:final paczka) => paczka,
      _ => null,
    };
```

Reszta to karty z tekstami i podpisem z `serwerPochodzenie`, który mówi, czy paczka nadpisała dany klucz (`paczka.ma(klucz)`).

<details><summary>Pełny plik: <code>lib/m1_8/z_serwera.dart</code> (117 linii)</summary>

```dart
// plik: lib/m1_8/z_serwera.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../m1_2/dziennik.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/wybor_jezyka.dart';
import 'magazyn_tekstow.dart';
import 'paczka_tekstow.dart';
import 'zdalne_lokalizacje.dart';
import 'zdalny_delegat.dart';

/// Katalog paczek tekstów (--dart-define=SERWER_TEKSTOW=…).
const adresTekstow = String.fromEnvironment(
  'SERWER_TEKSTOW',
  defaultValue: 'http://localhost:8801/teksty/v$formatPaczki/',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: SharedPreferencesWithCacheOptions(
      allowList: MagazynTekstow.kluczePamieci,
    ),
  );
  final magazyn = MagazynTekstow(
    adres: Uri.parse(adresTekstow),
    klient: http.Client(),
    preferencje: preferencje,
  );
  runApp(ProviderScope(child: AplikacjaZSerwera(magazyn: magazyn)));
}

/// Rama przykładu: zamiast AppLocalizations.delegate ZdalnyDelegat.
class AplikacjaZSerwera extends StatelessWidget {
  const AplikacjaZSerwera({super.key, required this.magazyn});

  final MagazynTekstow magazyn;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.tytulAplikacji,
      theme: motyw(Brightness.light),
      darkTheme: motyw(Brightness.dark),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: [
        ZdalnyDelegat(magazyn),
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: jezykUruchomienia(),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
      home: const EkranZSerwera(),
    );
  }
}

/// Skąd pochodzą teksty i które z nich nadpisał serwer.
class EkranZSerwera extends StatelessWidget {
  const EkranZSerwera({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final paczka = switch (l10n) {
      ZdalneLokalizacje(:final paczka) => paczka,
      _ => null,
    };
    Widget zdarzenie(String tekst, String klucz) => Card(
      child: ListTile(
        title: Text(tekst),
        subtitle: Text(
          l10n.serwerPochodzenie(
            klucz,
            paczka != null && paczka.ma(klucz) ? 'serwer' : 'wbudowany',
          ),
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.serwerTytul)),
      body: ListView(
        padding: const EdgeInsets.all(8),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.cloud_download_outlined),
              title: Text(
                l10n.serwerZrodlo(
                  paczka?.zrodlo.name ?? 'wbudowane',
                  paczka?.wersja ?? 0,
                ),
              ),
              subtitle: paczka == null
                  ? null
                  : Text(l10n.serwerOdrzucone(paczka.odrzucone.length)),
            ),
          ),
          zdarzenie(l10n.serwerPowitanie, 'serwerPowitanie'),
          zdarzenie(
            l10n.arbDodalZadania(ala.imie, ala.rodzaj.name, 3),
            'arbDodalZadania',
          ),
          zdarzenie(
            l10n.arbZamknalProjekt(olek.imie, olek.rodzaj.name, 'Strona'),
            'arbZamknalProjekt',
          ),
        ],
      ),
    );
  }
}
```

</details>

### Uruchomienie

W jednym terminalu uruchom serwer, w drugim przykład:

```console
$ dart run tool/serwer_tekstow.dart
Paczki tekstów: http://localhost:8801/teksty/v1/
GET /teksty/v1/pl.json 200
```

```console
$ flutter run -d chrome -t lib/m1_8/z_serwera.dart --dart-define=JEZYK=pl
```

![Ekran „Teksty z serwera” po polsku: karta „Teksty z serwera, wersja 3” z podpisem „Odrzucono 2 teksty z serwera”, powitanie z nowością i zdarzenie „Ala dodała do tablicy 3 zadania” z podpisem „z serwera”, zdarzenie „Olek zamknął projekt Strona” z podpisem „wbudowany”](img/m1_8_z_serwera.png)

Dwa teksty przyszły z serwera, a dwa odrzuciło sprawdzenie: `arbZamknalProjekt` z nieznanym argumentem `{nazwa}` i `serwerNowyEkran`, którego ta wersja aplikacji nie zna. Zdarzenie Olka ma więc tekst wbudowany. Gdy przeładujesz stronę, karta pokaże „Teksty z pamięci podręcznej, wersja 3”: paczka jest w `localStorage` przeglądarki (tam `shared_preferences` trzyma dane na webie).

Ten sam przykład po angielsku, w ciemnym motywie, z wyłączonym serwerem:

![Ekran „Texts from the server” po angielsku w ciemnym motywie: karta „Texts built into the app” bez podpisu i trzy zdarzenia z podpisem „built in”](img/m1_8_wbudowane_en.png)

Serwer nie odpowiada, więc `pobierz` zwraca `null`, a delegat oddaje same teksty wbudowane. Karta nie ma podpisu o odrzuconych tekstach, bo nie było czego sprawdzać. Tytuł brzmi „Texts from the server”, bo to tekst wbudowany z `app_en.arb`, a nie opis stanu.

## 9. Testy kodu sieciowego

Trzy rzeczy z testów tego modułu przydadzą się w każdym projekcie, który rozmawia z siecią.

> **Pułapka:** `testWidgets` podmienia globalnie `HttpClient` z `dart:io` na atrapę, która na każde żądanie odpowiada kodem 400 i nic nie wysyła (`setupHttpOverrides` w `flutter_test/lib/src/_binding_io.dart`). Dzieje się to przy inicjalizacji `TestWidgetsFlutterBinding`, a `testWidgets` inicjalizuje ją już przy rejestracji testu. Skutek: w pliku, który ma choć jeden `testWidgets`, także zwykły `test` z prawdziwym serwerem dostaje 400. Flutter wypisuje wtedy, tylko przy niepowodzeniu testu: „Warning: At least one test in this suite creates an HttpClient. When running a test suite that uses TestWidgetsFlutterBinding, all HTTP requests will return status code 400, and no network request will actually be made.” Dlatego testy z prawdziwym `HttpServer` trzymaj w osobnym pliku, w którym nie ma żadnego `testWidgets`.

W testach widgetów zamiast sieci jest `MockClient` z `package:http/testing.dart`: funkcja, która dostaje żądanie i zwraca odpowiedź. Klient z opóźnieniem pozwala sprawdzić czekanie na serwer. Opóźnienie to zwykły `Future.delayed`, a w `testWidgets` czas jest sztuczny i płynie tylko w `tester.pump(...)`:

```dart nocheck
    final m = await magazyn(opoznienie: const Duration(seconds: 1));
    await uruchom(tester, m);
    // Delegat jeszcze czeka: zamiast ekranu jest pusty SizedBox.
    expect(find.byType(EkranZSerwera), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Teksty z serwera, wersja 3'), findsOneWidget);
```

Ta sama właściwość sztucznego czasu ma drugą stronę. Wywołanie `await m.pobierz('en')` w ciele `testWidgets`, z klientem, który czeka na `Future.delayed`, nie skończy się nigdy: nikt nie przesunie zegara, a test wisi aż do limitu czasu. Kod, który ma czekać w prawdziwym czasie, uruchamia się w `tester.runAsync(() => m.pobierz('en'))`.

## 10. Bezpieczeństwo

Kto kontroluje serwer paczek, ten kontroluje każde zdanie w aplikacji, więc paczka jest daną z zewnątrz i tak ją traktuj.

- **Co może pójść źle.** Tekst z serwera nie wykona kodu: `Text` wyświetla zwykły tekst i niczego w nim nie interpretuje, a `MessageFormat` tylko wstawia argumenty. Ryzyko jest inne: ktoś, kto przejmie serwer albo połączenie, może podmienić „Zapłać” na fałszywy numer konta albo w komunikacie błędu dopisać „zadzwoń pod numer…”. Użytkownik nie odróżni takiego tekstu od prawdziwego.
- **Transport.** W produkcji tylko HTTPS. Lokalne `http://localhost` w tym module to wyłącznie przykład.
- **Co serwer może zmienić.** Nie każdy tekst musi być do nadpisania. Teksty o płatnościach, zgodach i bezpieczeństwie lepiej zostawić wbudowane i zmieniać je przez wydanie, które ktoś przegląda. Wystarczy przekazać do `PaczkaTekstow.zJson` mniejszą mapę `parametry` (ćwiczenie 3).
- **Limity.** Paczka do 256 KiB, tekst do 1000 znaków, tylko znane klucze i argumenty. Odpowiedź jest czytana strumieniem, więc pobieranie za dużej paczki kończy się po przekroczeniu limitu, a nie po ostatnim bajcie. Odrzucenie zawsze kończy się tekstem wbudowanym, nigdy pustym ekranem.
- **Podpis.** Gdy paczki rozchodzą się przez CDN albo cudze serwery, warto je podpisywać (np. Ed25519) i trzymać klucz publiczny w aplikacji. Wtedy zmiana tekstu wymaga klucza prywatnego, a nie tylko dostępu do serwera. Ten moduł tego nie implementuje: nowe pole podpisu to typowy powód, żeby wprowadzić `format: 2`.

## Ćwiczenia

### Ćwiczenie 1: Krzyżyk z ICU (Przewidź wynik)

Tłumacz zna ICU z innych projektów i przysyła na serwer tekst `procesBrakuje` z `#` zamiast `{liczba}`: `{liczba, plural, one{Brakuje jednego tłumaczenia} few{Brakuje # tłumaczeń} many{Brakuje # tłumaczeń} other{Brakuje # tłumaczenia}}`. Czy paczka go przyjmie? Co pokaże ekran dla 5?

<details>
<summary>Odpowiedź</summary>

Paczka go przyjmie: składnia jest poprawna, a jedyny argument to `liczba`. Ekran pokaże „Brakuje # tłumaczeń”. W standardowym ICU `#` w gałęzi `plural` oznacza liczbę i `MessageFormat.format` by go podstawił. Projekt formatuje jednak przez `formatIgnoringPound`, żeby składnia była taka sama jak w ARB, gdzie `gen-l10n` traktuje `#` jak zwykły znak. Przy `format` z kolei tekst „Zadanie #3” rzucałby `AssertionError`. Wniosek dla procesu: tłumacze piszą teksty na serwer w tej samej składni co ARB, a gdyby `#` miał być zakazany, sprawdzenie w `_sprawdz` może go odrzucać.

</details>

### Ćwiczenie 2: Pusty ekran po aktualizacji (Znajdź błąd)

Kolega uznał, że `catch (e)` w `_sprawdz` jest „za szeroki”, i w próbnym formatowaniu zamienił `} catch (e) {` na `} on Exception catch (e) {`. Wszystkie testy przechodzą poza jednym. Tydzień później ktoś wgrywa na serwer tekst z `plural` bez `other`, a nowi użytkownicy (bez pamięci podręcznej) widzą po uruchomieniu puste okno. Dlaczego?

<details>
<summary>Odpowiedź</summary>

`MessageFormat` zgłasza błąd składni jako `AssertionError`, który jest `Error`, a nie `Exception` (sekcja 2). `on Exception` go nie łapie, więc wyjątek wychodzi z `PaczkaTekstow.zJson`, przechodzi przez `on Exception` w `pobierz` i kończy błędem `Future` zwrócony przez `ZdalnyDelegat.load`. `Localizations` czeka na ten `Future` przez `then` bez obsługi błędu, więc nigdy nie woła `allowFirstFrame()` i okno zostaje puste. Użytkownicy z paczką w pamięci podręcznej nic nie zauważą, bo dla nich `load` zwraca `SynchronousFuture` (do pamięci trafia tylko paczka poprawna). Jedyny test, który to wykrywa, to ten z paczką zepsutych tekstów: wyjątek przerywa jej wczytywanie. Poprawka to powrót do `catch (e)`: tu łapiemy błąd w **danych**, a nie w kodzie.

</details>

### Ćwiczenie 3: Tylko wybrane klucze (Zadanie)

Napisz w `lib/m1_8/cwiczenie_dozwolone.dart` funkcję `Map<String, List<String>> tylkoDozwolone(Map<String, List<String>> parametry, Set<String> przedrostki)`, która z mapy `parametryTekstow` zostawia tylko klucze zaczynające się jednym z przedrostków. Wynik przekazany do `PaczkaTekstow.zJson` sprawi, że serwer zmieni tylko teksty np. z przedrostkiem `serwer`, a próba nadpisania `tytulAplikacji` zostanie odrzucona.

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: lib/m1_8/cwiczenie_dozwolone.dart
/// Tylko klucze zaczynające się jednym z [przedrostki]: reszty tekstów
/// serwer nie może zmienić.
Map<String, List<String>> tylkoDozwolone(
  Map<String, List<String>> parametry,
  Set<String> przedrostki,
) => {
  for (final MapEntry(key: klucz, value: argumenty) in parametry.entries)
    if (przedrostki.any(klucz.startsWith)) klucz: argumenty,
};
```

`przedrostki.any(klucz.startsWith)` przekazuje metodę `startsWith` konkretnego klucza jako funkcję: dla każdego przedrostka sprawdza, czy klucz się od niego zaczyna. Z `{'serwer'}` paczka z tekstem `tytulAplikacji` ma w `odrzucone` wpis `'klucz nieznany albo nie do nadpisania'`, a `serwerPowitanie` przechodzi. W aplikacji wystarczy w `MagazynTekstow._paczka` zamienić `parametryTekstow` na `tylkoDozwolone(parametryTekstow, {'serwer'})`.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Uwagi |
|---|---|---|
| `MessageFormat(wzor, locale: j)` | komunikat ICU w działaniu aplikacji | `package:intl/message_format.dart`; rozbiór przy pierwszym formatowaniu |
| `formatIgnoringPound(argumenty)` | formatuje, `#` jako zwykły znak | `format` podstawia `#` w `plural`, a poza nim rzuca |
| błąd składni w `MessageFormat` | `AssertionError` | to `Error`: `on Exception` go nie złapie |
| `Undefined parameter - x` | brak argumentu albo `{x, date, …}` | tekst w wyniku, nie wyjątek |
| argumenty bezpieczne zdalnie | `String`, `int` bez formatu lub z `decimalPattern` | daty, `double`, kwoty zostają wbudowane |
| `format` w paczce | wersja budowy pliku | też w adresie: `/teksty/v1/` |
| `wersja` w paczce | numer treści | nowsza zastępuje zapisaną; wycofanie = wyższy numer |
| `ZdalneLokalizacje` | `paczka.tekst(...) ?? baza.klucz(...)` | generowana przez `tool/generuj_pseudo.dart` |
| `// dart format off` | formatter pomija resztę pliku | dla plików generowanych |
| `SynchronousFuture` z pamięci | ekran od razu | nowa paczka przy następnym `load` |
| `Future` z `load` | pierwsza klatka wstrzymana | nie może skończyć się błędem: puste okno |
| `shouldReload` | czy wczytać teksty ponownie | porównuj dane, nie tożsamość delegata |
| `utf8.decode(bajty)` | JSON zawsze jako UTF-8 | `body` bez `charset` daje Latin-1 (poza `application/json`) |
| `Access-Control-Allow-Origin` | odpowiedź dla strony z innego pochodzenia | potrzebny dla aplikacji webowej |
| `com.apple.security.network.client` | połączenia wychodzące na macOS | w obu plikach `.entitlements` |
| `testWidgets` a `HttpClient` | każde żądanie: 400 | prawdziwy serwer w pliku bez `testWidgets` |
| `MockClient` | serwer w teście | czas w `testWidgets` płynie w `pump` |
| `tester.runAsync` | prawdziwe czekanie w `testWidgets` | inaczej `Future.delayed` wisi |

## Podsumowanie

1. Teksty z serwera dają zmianę treści bez wydania, ale nie nowe klucze ani języki, a teksty tracą kontrolę generatora. Na webie nowe wydanie jest zwykle prostsze.
2. `MessageFormat` z `intl` formatuje komunikaty ICU w działaniu aplikacji z tymi samymi formami liczby mnogiej co wygenerowany kod. Nie zna dat ani formatów liczb, błędy zgłasza jako `AssertionError` albo tekstem w wyniku.
3. Podklasa `AppLocalizations`, generowana jak pseudolokalizacja, nadpisuje każdy tekst osobno i wraca do tekstu wbudowanego przez `??`. Kod ekranów się nie zmienia.
4. Paczka ma `format` (budowa pliku, także w adresie) i `wersja` (treść). Każda wersja aplikacji sprawdza ją względem swoich kluczy i argumentów, także przy odczycie z pamięci podręcznej.
5. Delegat oddaje paczkę z pamięci od razu, a bez niej czeka na serwer z limitem czasu. `load` nigdy nie może zakończyć się błędem, bo `Localizations` zostawiłby puste okno.
6. Testy sieci: `MockClient` i sztuczny czas w `testWidgets`, prawdziwy `HttpServer` tylko w pliku bez `testWidgets`. Na macOS połączenia wychodzące wymagają uprawnienia `network.client`, a na webie serwer na innym porcie musi wysłać nagłówek CORS.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.7 Proces tłumaczenia](07-proces.md) · **Następny moduł:** [2.1 Anatomia motywu](../02-motywy/01-anatomia.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
