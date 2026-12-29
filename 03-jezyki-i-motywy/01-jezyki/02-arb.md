---
id: "1.2"
title: "ARB w praktyce"
difficulty: "intermediate"
section: "01-jezyki"
prerequisites:
  - "Jak Flutter wybiera język"
---

# 1.2 ARB w praktyce

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Jak Flutter wybiera język](01-wybor-jezyka.md); z części 1 moduł [Języki od pierwszego dnia](../../01-podstawy/02-wyglad/04-jezyki.md), zwłaszcza sekcje o liczbie mnogiej, `select` i formatach
- **Cele nauki:**
  1. Wiedzieć, jak `intl` wybiera polską formę liczby mnogiej, także dla liczb ułamkowych
  2. Pisać komunikaty z `select` dla rodzaju gramatycznego i zagnieżdżać w nich `plural`
  3. Świadomie wybierać typ i format parametru, łącznie z formatami złożonymi i `optionalParameters`
  4. Pisać opisy i przykłady, które odpowiadają na pytania tłumacza
  5. Rozumieć `use-escaping` i jego koszt dla tekstów z apostrofami
  6. Czytać komunikaty błędów generatora i znać błędy, których generator nie zgłasza

---

[Moduł 2.4 części 1](../../01-podstawy/02-wyglad/04-jezyki.md) pokazał składnię ARB na prostych komunikatach: „Masz 5 nowych wiadomości”, „Anna dodała plik”. Prawdziwa aplikacja szybko wychodzi poza te przykłady. Dziennik zdarzeń zespołu musi powiedzieć „Ala dodała 3 zadania”, „Olek dodał jedno zadanie” i „Ktoś dodał 5 zadań”, gdy konto autora usunięto. Licznik czasu pracy pokaże „1,5 godziny”, a nie „1.5 godzin”. Do tego dochodzą daty z godziną, kwoty w skrócie i błędy, które generator zgłasza komunikatami w rodzaju `Expected "}" but found ","`.

Zwykły odruch to złożyć taki tekst w Darcie: `if` dla liczby, drugi dla rodzaju, a resztę dokleić plusem. Po polsku może to nawet działać, ale tłumacz na inny język dostaje wtedy kawałki zdań, których nie może przestawić, i warunki, których nie może zmienić. Dlatego cała logika wariantów zostaje w komunikacie, a kod przekazuje do niego tylko dane.

W tym module zbudujesz ekran dziennika zespołu. Każdy jego wiersz to jeden komunikat ARB, który uczy czegoś nowego: liczby ułamkowej w `plural`, `select` z wartościami z `enum`, `plural` zagnieżdżonego w `select`, złożonego formatu daty i formatu liczby z parametrami. Na końcu przejdziesz przez katalog błędów generatora z dosłownymi komunikatami i przez dwa błędy, przy których generator milczy.

## 1. Polska liczba mnoga: cztery kategorie i ułamki

Z modułu podstaw wiesz, że polski używa kategorii `one`, `few` i `many`, a `other` jest obowiązkowe. Tam `other` służyło głównie za formalność. Tutaj będzie potrzebne, bo czas pracy liczy się w godzinach z ułamkiem.

### Jak to działa: reguła `pl` w `intl`

Wygenerowana metoda woła `Intl.pluralLogic` z liczbą i językiem. Ta funkcja w `intl/lib/intl.dart` robi trzy kroki:

1. Jeśli liczba typu `double` ma wartość całkowitą (np. `1.0`), zamienia ją na `int`. Dzięki temu `1.0` i `1` dają tę samą formę.
2. Jeśli w komunikacie jest wariant dla dokładnej liczby 0, 1 lub 2 (`=0`, `=1`, `=2`, czyli argumenty `zero`, `one`, `two`), zwraca go od razu.
3. W pozostałych przypadkach pyta regułę języka z `intl/lib/src/plural_rules.dart`.

Reguła polska (`_pl_rule`) korzysta z dwóch wartości liczby: `i`, czyli części całkowitej, i `v`, czyli liczby widocznych cyfr po przecinku. Kategorie `one`, `few` i `many` wymagają `v == 0`, czyli liczby całkowitej:

| Kategoria | Warunek w `_pl_rule` | Przykłady |
|---|---|---|
| `one` | `i == 1` i `v == 0` | 1 |
| `few` | `v == 0`, końcówka `i` to 2–4, ale nie 12–14 | 2, 3, 22, 104 |
| `many` | `v == 0` i każda inna liczba całkowita | 0, 5, 12, 21, 25 |
| `other` | `v > 0`, czyli każda liczba z częścią ułamkową | 0,5; 1,5; 2,5; 22,5 |

Polska gramatyka zgadza się z tym podziałem: po liczbie ułamkowej rzeczownik stoi w dopełniaczu liczby pojedynczej, niezależnie od wartości. Mówisz „1,5 godziny”, „2,5 godziny” i „22,5 godziny”. Formę `other` piszesz więc raz, a działa dla każdego ułamka.

### Komunikat z liczbą ułamkową

Parametr, który może być ułamkiem, musi mieć typ `num` (albo `int`, gdy ułamków nie ma). Typu `double` generator nie przyjmie w `plural` (sekcja 8). Drugi warunek to format: bez niego generator wstawi liczbę do tekstu przez zwykłe `toString()` Darta, a to daje kropkę („1.5 godziny”). `"format": "decimalPattern"` każe formatować ją według języka: „1,5” po polsku, „1.5” po angielsku.

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "arbCzasPracy": "Zarejestrowano {godziny, plural, one{{godziny} godzinę} few{{godziny} godziny} many{{godziny} godzin} other{{godziny} godziny}} pracy",
  "@arbCzasPracy": {
    "description": "Ile godzin pracy zapisano; godziny mogą być ułamkiem (1,5)",
    "placeholders": {
      "godziny": {"type": "num", "format": "decimalPattern", "example": "1.5"}
    }
  }
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "arbCzasPracy": "Logged {godziny, plural, one{{godziny} hour} other{{godziny} hours}} of work"
```

Zdanie zaczyna się od „Zarejestrowano”, a nie od „Czas pracy:”, bo forma `one` to biernik („zarejestrowano 1 godzinę”). Gdyby po dwukropku stała sama liczba, `one` brzmiałoby „1 godzina”. Liczba mnoga to nie tylko liczba, ale też przypadek, który narzuca reszta zdania. Wrócisz do tego w ćwiczeniu 3.

Wygenerowany kod najpierw formatuje liczbę, a potem w każdym wariancie używa gotowego napisu `godzinyString` (fragment `lib/l10n/app_localizations_pl.dart`):

```dart nocheck
  String arbCzasPracy(num godziny) {
    final intl.NumberFormat godzinyNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String godzinyString = godzinyNumberFormat.format(godziny);
```

Wyniki dla kilku wartości:

| Argument | `pl` | `en` |
|---|---|---|
| `1` | Zarejestrowano 1 godzinę pracy | Logged 1 hour of work |
| `1.0` | Zarejestrowano 1 godzinę pracy | Logged 1 hour of work |
| `1.5` | Zarejestrowano 1,5 godziny pracy | Logged 1.5 hours of work |
| `2.0` | Zarejestrowano 2 godziny pracy | Logged 2 hours of work |
| `5` | Zarejestrowano 5 godzin pracy | Logged 5 hours of work |
| `22.5` | Zarejestrowano 22,5 godziny pracy | Logged 22.5 hours of work |

> **Pułapka:** dokładne liczby w ARB to tylko `=0`, `=1` i `=2`, bo tylko na nie są argumenty w `Intl.pluralLogic`. Wariant `=5{pięć}` kończy się błędem generatora:
>
> ```console
> [app_pl.arb:a] The plural cases must be one of "=0", "=1", "=2", "zero", "one", "two", "few", "many", or "other.
>     5 is not a valid plural case.
>     {n, plural, one{jedno} few{kilka} =5{pięć} other{inne}}
>                                       ^
> Found syntax errors.
> ```
>
> Brak zamykającego cudzysłowu po `"other` jest w oryginalnym komunikacie.

## 2. Rodzaj gramatyczny: `select` z wartościami z `enum`

`select` wybiera wariant według wartości tekstowej. W dzienniku przyda się trzech autorów: kobieta, mężczyzna i ktoś, kogo już nie znamy, bo jego konto usunięto. Ostatni przypadek nie jest egzotyczny: każdy dziennik zdarzeń prędzej czy później pokaże wpis byłego członka zespołu.

Polski potrzebuje trzech wariantów, bo czasownik w czasie przeszłym ma rodzaj, a nieznany autor to „Ktoś” bez imienia. Dopisz do `lib/l10n/app_pl.arb`:

```json
  "arbZamknalProjekt": "{rodzaj, select, zenski{{kto} zamknęła projekt {projekt}} meski{{kto} zamknął projekt {projekt}} other{Ktoś zamknął projekt {projekt}}}",
  "@arbZamknalProjekt": {
    "description": "Zdarzenie w dzienniku: osoba zamknęła projekt. Gdy autor jest nieznany (konto usunięte), kto jest pusty.",
    "placeholders": {
      "kto": {"type": "String", "example": "Ala"},
      "rodzaj": {"type": "String", "description": "zenski, meski albo nieznany"},
      "projekt": {"type": "String", "example": "Strona"}
    }
  }
```

Angielski nie odmienia czasownika przez rodzaje, ale też musi obsłużyć nieznanego autora. Jego `select` ma więc inne warianty niż polski: `nieznany` i `other`. Dopisz do `lib/l10n/app_en.arb`:

```json
  "arbZamknalProjekt": "{rodzaj, select, nieznany{Someone closed the {projekt} project} other{{kto} closed the {projekt} project}}"
```

**Każdy język ma własną strukturę komunikatu**. Szablon ustala tylko listę parametrów i ich typy. Polski rozróżnia trzy przypadki, angielski dwa, a język, który nie odmienia czasowników i ma słowo na „ktoś” bez rodzaju, mógłby obejść się bez `select`.

### Wartości `select` z `enum`

Wartości wariantów to zwykłe napisy, a kod wywołujący musi podać dokładnie taki sam napis. Literówka nie jest błędem: `select` po prostu wybierze `other`. Ten test pokazuje, co się dzieje, gdy ktoś poda `'kobieta'` zamiast `'zenski'`:

```dart nocheck
    test('wartość spoza listy po cichu trafia do other', () {
      expect(pl.arbDodalZadania('Ala', 'kobieta', 3), 'Ktoś dodał 3 zadania');
      expect(en.arbDodalZadania('Ala', 'kobieta', 3), 'Ala added 3 tasks');
    });
```

Po polsku Ala staje się „Ktosiem”, a po angielsku nikt nic nie zauważy. Dlatego wartości nie pisz w kodzie ręcznie, tylko trzymaj je w `enum` i przekazuj `name`. Nazwy wartości `enum` są identyczne z kluczami wariantów w ARB, a kompilator nie dopuści literówki w nazwie wartości:

```dart nocheck
/// Rodzaj gramatyczny autora. Nazwy wartości to klucze `select` w ARB.
enum Rodzaj { zenski, meski, nieznany }

/// Autor zdarzenia w dzienniku.
typedef Autor = ({String imie, Rodzaj rodzaj});
```

Wywołanie to `l10n.arbZamknalProjekt(ala.imie, ala.rodzaj.name, 'Strona')`. Polski plik nie wymienia wariantu `nieznany`, tylko łapie go w `other`. To celowe: `other` jest obowiązkowe, a „Ktoś” to najlepsza odpowiedź na każdą nieznaną wartość.

> **Pułapka:** parametr w `select` musi być typu `String`. Deklaracja `"type": "Rodzaj"` (albo `int`) kończy się błędem generatora `Placeholders used in selects must be of type 'String'`. Dlatego `enum` zostaje w kodzie, a do komunikatu trafia jego `name`.

## 3. Zagnieżdżanie: `plural` w `select`

„Ala dodała 3 zadania” zależy od dwóch parametrów naraz: rodzaj wybiera czasownik, liczba wybiera formę rzeczownika. ICU pozwala zagnieździć jedną konstrukcję w drugiej: w każdym wariancie `select` może stać `plural`.

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "arbDodalZadania": "{rodzaj, select, zenski{{kto} dodała {liczba, plural, one{jedno zadanie} few{{liczba} zadania} many{{liczba} zadań} other{{liczba} zadania}}} meski{{kto} dodał {liczba, plural, one{jedno zadanie} few{{liczba} zadania} many{{liczba} zadań} other{{liczba} zadania}}} other{Ktoś dodał {liczba, plural, one{jedno zadanie} few{{liczba} zadania} many{{liczba} zadań} other{{liczba} zadania}}}}",
  "@arbDodalZadania": {
    "description": "Zdarzenie w dzienniku: osoba dodała zadania. Gdy autor jest nieznany (konto usunięte), kto jest pusty.",
    "placeholders": {
      "kto": {"type": "String", "example": "Ala"},
      "rodzaj": {"type": "String", "description": "zenski, meski albo nieznany"},
      "liczba": {"type": "int", "format": "decimalPattern", "example": "3"}
    }
  }
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "arbDodalZadania": "{rodzaj, select, nieznany{Someone added {liczba, plural, one{a task} other{{liczba} tasks}}} other{{kto} added {liczba, plural, one{a task} other{{liczba} tasks}}}}"
```

Komunikat jest długi, a ten sam `plural` powtarza się trzy razy. Kusi, żeby skrócić go do samego czasownika: `{kto} {rodzaj, select, zenski{dodała} …} {liczba, plural, …}`. Nie rób tego z dwóch powodów. Po pierwsze, wariant „Ktoś dodał” nie pasuje do schematu `{kto} czasownik`, bo zamienia imię na zaimek. Po drugie, tłumacz innego języka dostałby zdanie pocięte na kawałki z ustaloną kolejnością: najpierw imię, potem czasownik, potem liczba. Zasada „jeden klucz to jedno pełne zdanie” z części 1 obowiązuje także wewnątrz komunikatu: zewnętrzna konstrukcja wybiera wariant, a każdy wariant zawiera całe zdanie.

Parametr `liczba` ma format `decimalPattern`, choć jest całkowity. Bez formatu 1234 zadania wyglądałyby jak „1234 zadania”, a polski zapis to „1 234 zadania” (z twardą spacją U+00A0). Format działa w każdym miejscu, w którym `{liczba}` występuje w tekście.

### Jak to działa: kod zagnieżdżonego komunikatu

Generator zamienia każdy `plural` na osobną zmienną tymczasową, a `select` na `Intl.selectLogic` z mapą wariantów (fragment `lib/l10n/app_localizations_pl.dart`):

```dart nocheck
    String _temp2 = intl.Intl.pluralLogic(
      liczba,
      locale: localeName,
      other: '$liczbaString zadania',
      many: '$liczbaString zadań',
      few: '$liczbaString zadania',
      one: 'jedno zadanie',
    );
    String _temp3 = intl.Intl.selectLogic(rodzaj, {
      'zenski': '$kto dodała $_temp0',
      'meski': '$kto dodał $_temp1',
      'other': 'Ktoś dodał $_temp2',
    });
    return '$_temp3';
```

Wszystkie trzy zmienne `_temp0`, `_temp1` i `_temp2` są obliczane przy każdym wywołaniu, choć wynik użyje tylko jednej. Dla tekstu w dzienniku to bez znaczenia, ale wyjaśnia, dlaczego wygenerowany kod jest taki długi.

Wyniki:

| Wywołanie | `pl` | `en` |
|---|---|---|
| `('Ala', 'zenski', 3)` | Ala dodała 3 zadania | Ala added 3 tasks |
| `('Olek', 'meski', 1)` | Olek dodał jedno zadanie | Olek added a task |
| `('', 'nieznany', 5)` | Ktoś dodał 5 zadań | Someone added 5 tasks |
| `('Ala', 'zenski', 21)` | Ala dodała 21 zadań | Ala added 21 tasks |
| `('Ala', 'zenski', 1234)` | Ala dodała 1 234 zadania | Ala added 1,234 tasks |

## 4. Parametry: typy i formaty

Każdy parametr komunikatu ma typ, który staje się typem argumentu wygenerowanej metody. Skąd generator go bierze, opisuje metoda `_inferPlaceholders` w `flutter_tools/lib/src/localizations/gen_l10n_types.dart`:

| Parametr | Bez `type` w `placeholders` | Dozwolone `type` |
|---|---|---|
| liczba w `plural` | `num` | `num`, `int` |
| wartość w `select` | `String` | `String` |
| zwykły `{x}` w tekście | `Object` | dowolna nazwa typu Darta |

Zawsze podawaj typ jawnie. `Object` przyjmie wszystko, więc pomyłka w kolejności argumentów (`arbZamknalProjekt('Strona', …)`) skompiluje się bez ostrzeżenia.

### Formaty dat

Parametr typu `DateTime` musi mieć `format`. Wartość to nazwa konstruktora `DateFormat`, czyli **szkieletu**: opisu, jakie pola mają się pojawić, a nie w jakiej kolejności. Kolejność i separatory dobiera `intl` według języka, dlatego `yMMMd` daje „24 gru 2026” po polsku i „Dec 24, 2026” po angielsku. Generator zna 41 nazw (zbiór `validDateFormats` w tym samym pliku): od `d` i `y` przez `yMMMMEEEEd` do godzin `Hm`, `jm` i `jms`.

Dwie możliwości nie są oczywiste z dokumentacji:

- **Złożony format.** Nazwy połączone znakiem `+` tworzą jeden format: pierwsza to konstruktor, kolejne są dopisywane metodami `add_…`. `"yMMMd+jm"` daje datę i godzinę.
- **Własny wzorzec.** `"isCustomDateFormat": "true"` pozwala podać dowolny wzorzec `DateFormat`, np. `"d MMMM, EEEE"`. Wzorzec ma jednak stałą kolejność pól we wszystkich językach, więc Amerykanin zobaczy „24 December, Thursday”. Używaj go tylko wtedy, gdy żaden szkielet nie pasuje.

W dzienniku data ostatniej zmiany ma datę i godzinę. Godzinę opisuje `jm`, a nie `Hm`: `jm` znaczy „godzina w zwyczaju języka” (24-godzinna po polsku, 12-godzinna z AM/PM po angielsku), a `Hm` wymusza zegar 24-godzinny w każdym języku. Dopisz do `lib/l10n/app_pl.arb`:

```json
  "arbOstatniaZmiana": "Ostatnia zmiana: {kiedy}",
  "@arbOstatniaZmiana": {
    "description": "Data i godzina ostatniej zmiany w projekcie",
    "placeholders": {
      "kiedy": {"type": "DateTime", "format": "yMMMd+jm"}
    }
  }
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "arbOstatniaZmiana": "Last change: {kiedy}"
```

Dla 24 grudnia 2026, 15:30 wynik to „Ostatnia zmiana: 24 gru 2026 15:30” i „Last change: Dec 24, 2026 3:30 PM” (przed PM stoi wąska twarda spacja U+202F). Format, jak każdą informację o parametrze, podajesz tylko w szablonie.

### Formaty liczb

Parametr typu `int`, `num` lub `double` może mieć `format` z jedną z 11 nazw konstruktorów `NumberFormat` (zbiór `_validNumberFormats`): `compact`, `compactCurrency`, `compactSimpleCurrency`, `compactLong`, `currency`, `decimalPattern`, `decimalPatternDigits`, `decimalPercentPattern`, `percentPattern`, `scientificPattern` i `simpleCurrency`. Osiem z nich ma parametry nazwane (`locale:`, `name:`, `decimalDigits:`…), a pozostałe trzy przyjmują język pozycyjnie. Generator wie, które są które (zbiór `_numberFormatsWithNamedParameters`), więc ty piszesz tylko nazwę.

Parametry nazwane podajesz w `optionalParameters`. Generator przepisuje je do wywołania konstruktora bez sprawdzania (liczby jako liczby, resztę jako napisy), więc literówka w nazwie parametru wyjdzie dopiero w analizatorze. Przy trzech formatach z parametrami pozycyjnymi `optionalParameters` jest po cichu pomijane: `decimalPattern` z `{"decimalDigits": 2}` formatuje tak samo jak bez niego. Do ustalenia liczby miejsc po przecinku służy `decimalPatternDigits`.

Dziennik pokaże budżet projektu w skrócie i zawsze w złotych, niezależnie od języka. Dopisz do `lib/l10n/app_pl.arb`:

```json
  "arbBudzet": "Budżet projektu: {kwota}",
  "@arbBudzet": {
    "description": "Budżet projektu w złotych, w skrócie (np. 1,25 mln zł)",
    "placeholders": {
      "kwota": {
        "type": "int",
        "format": "compactSimpleCurrency",
        "optionalParameters": {"name": "PLN"}
      }
    }
  }
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "arbBudzet": "Project budget: {kwota}"
```

Wygenerowany kod (fragment `lib/l10n/app_localizations_pl.dart`) pokazuje, gdzie trafia `name`:

```dart nocheck
  String arbBudzet(int kwota) {
    final intl.NumberFormat kwotaNumberFormat = intl
        .NumberFormat.compactSimpleCurrency(locale: localeName, name: 'PLN');
    final String kwotaString = kwotaNumberFormat.format(kwota);
```

Dla 1 250 000 wynik to „Budżet projektu: 1,25 mln zł” (z twardymi spacjami) i „Project budget: zł1.25M”. Formaty liczb, walut i dat w kodzie, poza ARB, omawia dokładnie [moduł 1.3](03-formaty.md).

> **Pułapka:** `intl` formatuje w języku `localeName` wygenerowanej klasy, a ten nie zawiera regionu (moduł [1.1](01-wybor-jezyka.md#4-własny-algorytm-wyboru)). Brytyjczyk z `en_GB` zobaczy więc datę ostatniej zmiany po amerykańsku. Jak to obejść, pokaże moduł 1.3.

### Składnia ICU dla dat

Generator rozumie też zapis daty wprost w komunikacie, bez `placeholders`: `"Dnia {kiedy, date, ::yMMMd}"`. Szkielet musi być poprzedzony dwoma dwukropkami. Bez nich (`{kiedy, date, yMMMd}`) generator zgłasza mało czytelny błąd `ICU Syntax Error: Expected "null" but found "yMMMd".` Zapis w `placeholders` jest wygodniejszy, bo obsługuje `+`, własne wzorce i opis parametru, więc ta część używa tylko jego.

## 5. Ekran dziennika

Ekran zbiera wszystkie komunikaty tego modułu. Potrzebuje jeszcze tytułu i trzech nagłówków sekcji. Dopisz do `lib/l10n/app_pl.arb`:

```json
  "arbTytul": "Dziennik zespołu",
  "@arbTytul": {"description": "Tytuł ekranu z dziennikiem zdarzeń zespołu (moduł 1.2)"},
  "arbSekcjaZdarzenia": "Zdarzenia",
  "@arbSekcjaZdarzenia": {"description": "Nagłówek listy zdarzeń: kto co zrobił"},
  "arbSekcjaCzas": "Czas pracy",
  "@arbSekcjaCzas": {"description": "Nagłówek listy zarejestrowanego czasu pracy"},
  "arbSekcjaProjekt": "Projekt",
  "@arbSekcjaProjekt": {"description": "Nagłówek sekcji z datą zmiany i budżetem projektu"}
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "arbTytul": "Team log",
  "arbSekcjaZdarzenia": "Events",
  "arbSekcjaCzas": "Time worked",
  "arbSekcjaProjekt": "Project"
```

Wygeneruj klasy (`flutter gen-l10n`). Plik ekranu ma trzy części. Pierwsza to model: `enum Rodzaj` z sekcji 2, rekord `Autor` i trzech przykładowych autorów. Usunięty autor ma puste imię, którego żaden polski ani angielski wariant nie wypisuje:

```dart nocheck
const Autor ala = (imie: 'Ala', rodzaj: Rodzaj.zenski);
const Autor olek = (imie: 'Olek', rodzaj: Rodzaj.meski);

/// Autor, którego konto usunięto: imienia już nie znamy.
const Autor usuniety = (imie: '', rodzaj: Rodzaj.nieznany);
```

Druga to lista zdarzeń. Każde wywołanie przekazuje `rodzaj.name`, nigdy napis wpisany ręcznie:

```dart nocheck
    final zdarzenia = [
      l10n.arbDodalZadania(ala.imie, ala.rodzaj.name, 3),
      l10n.arbDodalZadania(olek.imie, olek.rodzaj.name, 1),
      l10n.arbDodalZadania(usuniety.imie, usuniety.rodzaj.name, 5),
      l10n.arbZamknalProjekt(ala.imie, ala.rodzaj.name, 'Strona'),
      l10n.arbZamknalProjekt(olek.imie, olek.rodzaj.name, 'Aplikacja'),
    ];
```

Trzecia to `ListView` z nagłówkami i wierszami. Nagłówek bierze styl `titleSmall` i kolor `primary` z motywu, a odstępy to jedyne liczby w kodzie widoku. Czas pracy pokazuje cztery wartości ze stałej `godzinyPrzykladowe` (`1`, `1.5`, `2`, `5`), żeby test mógł użyć tych samych liczb.

<details><summary>Pełny plik: <code>lib/m1_2/dziennik.dart</code> (80 linii)</summary>

```dart
// plik: lib/m1_2/dziennik.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranDziennika())),
  );
}

/// Rodzaj gramatyczny autora. Nazwy wartości to klucze `select` w ARB.
enum Rodzaj { zenski, meski, nieznany }

/// Autor zdarzenia w dzienniku.
typedef Autor = ({String imie, Rodzaj rodzaj});

const Autor ala = (imie: 'Ala', rodzaj: Rodzaj.zenski);
const Autor olek = (imie: 'Olek', rodzaj: Rodzaj.meski);

/// Autor, którego konto usunięto: imienia już nie znamy.
const Autor usuniety = (imie: '', rodzaj: Rodzaj.nieznany);

/// Godziny pracy pokazane w dzienniku: całe i ułamkowe.
const godzinyPrzykladowe = [1, 1.5, 2, 5];

/// Dziennik zdarzeń zespołu: select, plural i parametry z formatem.
class EkranDziennika extends StatelessWidget {
  const EkranDziennika({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final motyw = Theme.of(context);
    // Nagłówki sekcji: styl i kolor z motywu, nie z kodu.
    final naglowek = motyw.textTheme.titleSmall?.copyWith(
      color: motyw.colorScheme.primary,
    );
    final zdarzenia = [
      l10n.arbDodalZadania(ala.imie, ala.rodzaj.name, 3),
      l10n.arbDodalZadania(olek.imie, olek.rodzaj.name, 1),
      l10n.arbDodalZadania(usuniety.imie, usuniety.rodzaj.name, 5),
      l10n.arbZamknalProjekt(ala.imie, ala.rodzaj.name, 'Strona'),
      l10n.arbZamknalProjekt(olek.imie, olek.rodzaj.name, 'Aplikacja'),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.arbTytul)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          _Naglowek(l10n.arbSekcjaZdarzenia, styl: naglowek),
          for (final zdarzenie in zdarzenia) ListTile(title: Text(zdarzenie)),
          _Naglowek(l10n.arbSekcjaCzas, styl: naglowek),
          for (final godziny in godzinyPrzykladowe)
            ListTile(title: Text(l10n.arbCzasPracy(godziny))),
          _Naglowek(l10n.arbSekcjaProjekt, styl: naglowek),
          ListTile(
            title: Text(l10n.arbOstatniaZmiana(DateTime(2026, 12, 24, 15, 30))),
          ),
          ListTile(title: Text(l10n.arbBudzet(1250000))),
        ],
      ),
    );
  }
}

class _Naglowek extends StatelessWidget {
  const _Naglowek(this.tekst, {required this.styl});

  final String tekst;
  final TextStyle? styl;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(tekst, style: styl),
    );
  }
}
```

</details>

Uruchom ekran po polsku:

```console
$ flutter run -d chrome -t lib/m1_2/dziennik.dart --dart-define=JEZYK=pl
```

![Ekran „Dziennik zespołu”: zdarzenia „Ala dodała 3 zadania”, „Olek dodał jedno zadanie”, „Ktoś dodał 5 zadań”, dwa zamknięte projekty, czas pracy od 1 godziny do 5 godzin z 1,5 godziny, data ostatniej zmiany i budżet 1,25 mln zł](img/m1_2_dziennik.png)

Teksty z ARB można testować bez widgetów, bezpośrednio na obiekcie z `lookupAppLocalizations`. Tak możesz sprawdzić każdą tabelę tego modułu. Taki test nie ma `MaterialApp`, więc nikt nie wczyta danych `intl` o datach. Dopisz wtedy na początku `setUpAll(initializeDateFormatting)` z `package:intl/date_symbol_data_local.dart`. Osobny test ekranu sprawdza najważniejsze wiersze w obu językach.

```console
$ flutter test test/m1_2
…
00:00 +13: All tests passed!
```

## 6. Opisy i przykłady dla tłumaczy

Tłumacz zwykle widzi komunikat w tabeli albo w narzędziu do tłumaczeń, bez kodu i bez ekranu. Wpis `@klucz` to jedyny kontekst, jaki dostaje. Dobry opis odpowiada na pytania, których tłumacz nie może zadać:

- **Gdzie tekst się pojawia?** „Zdarzenie w dzienniku”, „Nagłówek listy”, „Etykieta przycisku”. Od tego zależy długość i forma (zdanie czy równoważnik).
- **Co znaczą parametry i jakie mają wartości?** Dla `select` wypisz wszystkie wartości (`zenski, meski albo nieznany`), bo tłumacz musi wiedzieć, które warianty napisać. Dla liczby powiedz, czy bywa ułamkiem.
- **Co się dzieje w przypadkach brzegowych?** „Gdy autor jest nieznany, `kto` jest pusty” mówi tłumaczowi, że w tym wariancie nie wolno użyć `{kto}`.

Opis z `description` trafia do komentarza dokumentacji wygenerowanej metody, więc widzisz go w podpowiedziach edytora (fragment `lib/l10n/app_localizations.dart`):

```dart nocheck
  /// Ile godzin pracy zapisano; godziny mogą być ułamkiem (1,5)
  ///
  /// In pl, this message translates to:
  /// **'Zarejestrowano {godziny, plural, one{{godziny} godzinę} few{{godziny} godziny} many{{godziny} godzin} other{{godziny} godziny}} pracy'**
  String arbCzasPracy(num godziny);
```

Pole `example` w opisie parametru (`"example": "Ala"`) generator odczytuje i sprawdza, że jest niepustym napisem, ale nigdzie go nie używa: w źródłach `flutter_tools` nie ma żadnego miejsca, które czyta `Placeholder.example`. Przykład jest wyłącznie dla ludzi i narzędzi tłumaczy. To samo dotyczy pola `description` wewnątrz parametru, którego generator w ogóle nie czyta: wpisaliśmy tam listę wartości `rodzaj`, bo dla tłumacza to najważniejsza informacja o tym parametrze.

Opisy są obowiązkowe tylko wtedy, gdy włączysz `required-resource-attributes: true`. Wtedy brak `@klucz` przerywa generowanie. Tę opcję i resztę procesu pracy z tłumaczami opisze [moduł 1.7](07-proces.md).

## 7. Klamry i apostrofy: `use-escaping`

Czasem komunikat ma zawierać klamrę jako zwykły znak, np. podpowiedź w edytorze szablonów powiadomień: „Wpisz {kto} w treści, a aplikacja wstawi imię”. Bez dodatkowych opcji generator potraktuje `{kto}` jak parametr i zrobi z komunikatu metodę `arbSzablon(Object kto)`.

Opcja `use-escaping: true` w `l10n.yaml` włącza zapis znany z ICU: tekst w apostrofach jest dosłowny, a dwa apostrofy obok siebie (`''`) to jeden apostrof. Po jej włączeniu komunikat w szablonie wygląda tak:

```json
"arbSzablon": "Wpisz '{kto}' w treści, a aplikacja wstawi imię"
```

a generator robi z niego getter `'Wpisz {kto} w treści, a aplikacja wstawi imię'`. Apostrofy znikają, klamry zostają.

Koszt tej opcji ponosi każdy komunikat w każdym języku, nie tylko ten jeden. Pojedynczy apostrof w angielskim tekście przerywa generowanie. Wpis `"arbSzablon": "Type '{kto}' and we'll insert the name"` w pliku angielskim daje:

```console
$ flutter gen-l10n
[app_en.arb:arbSzablon] ICU Lexing Error: Unmatched single quotes.
    Type '{kto}' and we'll insert the name
                       ^
Found syntax errors.
```

Gorzej, gdy apostrofy są dwa. Tekst `"Don't forget: we'll insert the name"` generator przyjmuje bez słowa i tworzy getter `'Dont forget: well insert the name'`: wszystko między apostrofami uznał za tekst dosłowny, a same apostrofy usunął. Gdyby między nimi stał parametr, zamieniłby się w zwykły tekst `{n}`.

Jeśli potrzebujesz `use-escaping`, przyjmij w projekcie zasadę, że w tekstach używa się apostrofu typograficznego ’ (U+2019): „we’ll” zamiast „we'll”. To i tak poprawna typografia, a generator go nie rusza. Alternatywą jest podwajanie: `we''ll`. Projekt tej części nie ma komunikatu z klamrą, więc opcji nie włącza. Wszystkie wyniki z tej sekcji pochodzą z kopii projektu z dopisanym `use-escaping: true`.

> **Pułapka:** bez `use-escaping` apostrof jest zwykłym znakiem, a w pliku `.dart` pojawia się jako `\'`. Włączenie opcji w dojrzałym projekcie zmienia znaczenie każdego apostrofu we wszystkich plikach ARB. Zanim ją włączysz, wyszukaj `'` w plikach tłumaczeń.

## 8. Błędy składni ICU

Generator sprawdza każdy komunikat parserem ICU (`flutter_tools/lib/src/localizations/message_parser.dart`). Błąd podaje w formie `[plik:klucz] opis`, pod nim komunikat i znak `^` pod miejscem, w którym parser się zatrzymał. Wypisuje błędy wszystkich komunikatów, a potem kończy pracę komunikatem `Found syntax errors.` i kodem wyjścia 1. Przykład z brakującym `other`:

```console
$ flutter gen-l10n
[app_pl.arb:a] ICU Syntax Error: Plural expressions must have an "other" case.
    {n, plural, one{jedno} few{kilka} many{wiele}}
                ^
Found syntax errors.
```

Błąd w pliku tłumaczenia przerywa generowanie tak samo jak błąd w szablonie, choć w nazwie pliku zobaczysz wtedy `app_en.arb`. Katalog komunikatów, wszystkie dosłownie z generatora Fluttera 3.50 (komunikat ICU, linię z `^` pomijam):

| Komunikat | Przyczyna | Przykład |
|---|---|---|
| `ICU Syntax Error: Plural expressions must have an "other" case.` | brak `other` w `plural` | `{n, plural, one{…} many{…}}` |
| `ICU Syntax Error: Select expressions must have an "other" case.` | brak `other` w `select` | `{rodzaj, select, zenski{…} meski{…}}` |
| `ICU Syntax Error: Plural expressions case must be one of "zero", "one", "two", "few", "many", or "other".` | literówka w kategorii | `fiew{…}` |
| `The plural cases must be one of "=0", "=1", "=2", …` + `5 is not a valid plural case.` | dokładna liczba inna niż 0, 1, 2 | `=5{…}` |
| `ICU Syntax Error: Expected "}" but found no tokens.` | brak zamykającej klamry na końcu | `{n, plural, one{…} other{…}` |
| `ICU Syntax Error: Expected "}" but found ",".` | przecinek między wariantami | `one{…}, other{…}` |
| `ICU Lexing Error: Unexpected character.` | niesparowana klamra w środku tekstu | `Masz {n zadań` |
| `ICU Lexing Error: Unmatched single quotes.` | pojedynczy apostrof przy `use-escaping` | `we'll` |
| `Placeholders used in plurals must be of type 'num' or 'int'` | zły typ liczby w `plural` | `"type": "double"` |
| `Placeholders used in selects must be of type 'String'` | zły typ wartości w `select` | `"type": "int"` |

Błędy formatów mają osobne, dłuższe komunikaty, bo zgłasza je nie parser, tylko kod generujący metody (`gen_l10n.dart`). Trzy, na które trafisz najczęściej:

```console
For the message "f" the placeholder "kiedy" has its "type" resource attribute set to the type "DateTime" in locale "en". To properly resolve for the right DateTime format, the "format" attribute needs to be set to determine which DateFormat to use.
Check the intl library's DateFormat class constructors for allowed date formats.

For the message "c" the date format "dMMMM" for placeholder kiedy does not have a corresponding DateFormat constructor in locale "en". Check the intl library's DateFormat class constructors for allowed date formats, or set "isCustomDateFormat" attribute to "true".

For the message "g" the number format decimal for the n placeholder does not have a corresponding NumberFormat constructor in locale "en".
Check the intl library's NumberFormat class constructors for allowed number formats.
```

Pierwszy to `DateTime` bez `format`, drugi nieznany szkielet daty (`dMMMM` nie istnieje, jest `MMMMd`), trzeci nieznany format liczby (`decimal` zamiast `decimalPattern`). Komunikaty wymieniają `"en"`, choć błąd jest w szablonie: generator sprawdza formaty, tworząc klasę każdego języka, i zatrzymuje się na pierwszej, w tym projekcie angielskiej.

> **Pułapka:** gdy generator zgłosi błąd, nie zapisuje żadnego pliku (`writeOutputFiles` w `gen_l10n.dart` przerywa przed zapisem). W `lib/l10n/` zostają klasy z poprzedniego udanego generowania. `flutter test` i `flutter analyze` nie uruchamiają generatora, więc przejdą na starych tekstach, jakby zmiany w ARB nie było. Gdy test „nie widzi” nowego tłumaczenia, najpierw uruchom `flutter gen-l10n` i przeczytaj, co mówi.

### Błąd, którego generator nie zgłasza

Generator nie zauważy literówki w nazwie parametru w pliku tłumaczenia. Załóżmy, że tłumacz w `app_en.arb` napisał w `arbDodalZadania` wariant `other{{liczb} tasks}` zamiast `{liczba}`. Dla generatora `{liczb}` to po prostu nowy parametr. Nie zgłasza błędu, tylko dopisuje go z typem `Object` na koniec listy parametrów, **także w klasie bazowej i w polskiej klasie**. Sygnatura metody zmienia się na `arbDodalZadania(String kto, String rodzaj, int liczba, Object liczb)` i dopiero analizator pokazuje problem, w dodatku daleko od przyczyny, bo w kodzie ekranu:

```console
$ flutter analyze
Analyzing jezyki_i_motywy...

  error • 4 positional arguments expected by 'arbDodalZadania', but 3 found. Try adding the missing arguments • lib/m1_2/dziennik.dart:40:56 • not_enough_positional_arguments
  …
```

Gdy po zmianie samych tłumaczeń kod nagle przestaje się kompilować z powodu liczby argumentów, porównaj sygnaturę w `lib/l10n/app_localizations.dart` z parametrami w szablonie. [Moduł 1.7](07-proces.md) pokaże skrypt, który wyłapuje takie niezgodności, zanim dotrą do kodu.

## Ćwiczenia

### Ćwiczenie 1: Godziny i rodzaj (Przewidź wynik)

Co zwróci każde z wywołań po polsku? `arbCzasPracy(0)`, `arbCzasPracy(0.5)`, `arbCzasPracy(1.0)`, `arbCzasPracy(21)`, `arbCzasPracy(22.5)` oraz `arbDodalZadania('Ala', 'Zenski', 2)`.

<details>
<summary>Odpowiedź</summary>

„Zarejestrowano 0 godzin pracy” (0 to `many`, a komunikat nie ma `=0`), „Zarejestrowano 0,5 godziny pracy” (ułamek, `other`), „Zarejestrowano 1 godzinę pracy” (`1.0` ma wartość całkowitą, więc `Intl.pluralLogic` zamienia je na `1`), „Zarejestrowano 21 godzin pracy” (21 to `many`), „Zarejestrowano 22,5 godziny pracy” (`other`). Ostatnie wywołanie daje „Ktoś dodał 2 zadania”: wartości `select` rozróżniają wielkość liter, więc `Zenski` trafia do `other`. Gdyby wartość pochodziła z `Rodzaj.zenski.name`, tego błędu nie dałoby się popełnić.

</details>

### Ćwiczenie 2: Kod przestał się kompilować (Znajdź błąd)

Po wczytaniu nowej wersji `app_en.arb` od tłumacza `flutter gen-l10n` kończy się bez błędów, ale `flutter analyze` zgłasza w `lib/m1_2/dziennik.dart` trzy błędy `4 positional arguments expected by 'arbDodalZadania', but 3 found.` Nikt nie zmieniał ani kodu, ani polskiego pliku. Gdzie szukać przyczyny i jak ją znaleźć najszybciej?

<details>
<summary>Odpowiedź</summary>

W pliku tłumaczenia: tłumacz użył w `arbDodalZadania` parametru o nazwie, której nie ma w szablonie (np. `{liczb}`). Generator uznał go za nowy parametr typu `Object` i dopisał do sygnatury metody we wszystkich klasach. Najszybciej znajdziesz go, otwierając `lib/l10n/app_localizations.dart`: sygnatura `arbDodalZadania(String kto, String rodzaj, int liczba, Object liczb)` od razu pokazuje nazwę obcego parametru. Popraw ją w `app_en.arb` i wygeneruj klasy ponownie. Kodu ekranu nie zmieniaj, bo jest poprawny.

</details>

### Ćwiczenie 3: Ukończono 3 z 5 (Zadanie)

Dodaj klucz `arbUkonczono` z parametrami `ukonczone` i `wszystkie` (oba `int`), który mówi, ile zadań ukończono: „Ukończono 0 z 1 zadania”, „Ukończono 1 z 2 zadań”, „Ukończono 3 z 5 zadań”, „Ukończono 20 z 22 zadań”. Od którego parametru zależy forma i dlaczego `few` nie brzmi tu „zadania”? Napisz też wersję angielską.

<details>
<summary>Rozwiązanie referencyjne</summary>

Forma zależy od liczby `wszystkie`, bo to po niej stoi rzeczownik. Przyimek „z” wymaga dopełniacza, a w dopełniaczu liczby mnogiej polski ma jedną formę dla `few` i `many`: „z 2 zadań”, „z 5 zadań”, „z 22 zadań”. Tylko `one` ma dopełniacz liczby pojedynczej („z 1 zadania”), a `other` (ułamki) również („z 1,5 zadania”). Kategorie `few` i `many` to nazwy grup liczb, a nie form wyrazu: jaką formę mają, decyduje reszta zdania.

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "arbUkonczono": "{wszystkie, plural, one{Ukończono {ukonczone} z {wszystkie} zadania} few{Ukończono {ukonczone} z {wszystkie} zadań} many{Ukończono {ukonczone} z {wszystkie} zadań} other{Ukończono {ukonczone} z {wszystkie} zadania}}",
  "@arbUkonczono": {
    "description": "Postęp projektu: ile zadań z wszystkich ukończono (ćwiczenie modułu 1.2)",
    "placeholders": {
      "ukonczone": {"type": "int", "example": "3"},
      "wszystkie": {"type": "int", "example": "5"}
    }
  }
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "arbUkonczono": "Completed {ukonczone} of {wszystkie, plural, one{{wszystkie} task} other{{wszystkie} tasks}}"
```

Polski komunikat ma `few` i `many` z identycznym tekstem. Można by je pominąć i zostawić tylko `other`, ale wtedy `other` musiałoby brzmieć „zadań”, a ułamki dostałyby złą formę. Jawne `few` i `many` mówią następnemu tłumaczowi, że te formy są takie same celowo. Angielska wersja stawia `plural` tylko wokół rzeczownika, bo reszta zdania się nie zmienia.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Uwagi |
|---|---|---|
| `Intl.pluralLogic` | wybiera wariant `plural` | najpierw `=0`/`=1`/`=2`, potem reguła języka; `1.0` → `1` |
| `other` po polsku | liczby z częścią ułamkową | „1,5 godziny”, „22,5 godziny” |
| `"type": "num", "format": "decimalPattern"` | ułamek z przecinkiem | bez formatu `toString()`: „1.5” |
| `=5{…}` | błąd | dokładne liczby tylko 0, 1, 2 |
| `{x, select, a{…} other{…}}` | wariant według napisu | wartość spoza listy po cichu → `other` |
| `enum` + `.name` | wartości `select` bez literówek | parametr i tak typu `String` |
| `plural` w `select` | dwa parametry naraz | każdy wariant to pełne zdanie |
| typ bez deklaracji | `plural` → `num`, `select` → `String`, reszta → `Object` | zawsze deklaruj |
| `"format": "yMMMd+jm"` | złożony format daty | `jm` według języka, `Hm` zawsze 24 h |
| `"isCustomDateFormat": "true"` | dowolny wzorzec daty | stała kolejność pól we wszystkich językach |
| `"optionalParameters": {"name": "PLN"}` | parametry nazwane `NumberFormat` | przepisywane bez sprawdzania |
| `{kiedy, date, ::yMMMd}` | data w składni ICU | `::` obowiązkowe |
| `description`, `example` | kontekst dla tłumacza | `example` nie trafia do kodu |
| `use-escaping: true` | `'…'` dosłownie, `''` apostrof | „we'll” → błąd; dwa apostrofy znikają po cichu |
| błąd generatora | `Found syntax errors.`, pliki niezapisane | testy działają na starych klasach |
| obcy parametr w tłumaczeniu | nowy parametr `Object` w sygnaturze | błąd dopiero w analizatorze |

## Podsumowanie

1. Polska reguła liczby mnogiej przydziela `one`, `few` i `many` tylko liczbom całkowitym. Każda liczba z częścią ułamkową to `other`, a po polsku ma formę dopełniacza liczby pojedynczej („1,5 godziny”).
2. Parametr ułamkowy w `plural` ma typ `num` i format `decimalPattern`, inaczej liczba pojawi się z kropką.
3. `select` rozróżnia napisy dokładnie i bez ostrzeżeń kieruje nieznaną wartość do `other`. Wartości trzymaj w `enum` i przekazuj `name`. Każdy język może mieć inne warianty.
4. `plural` zagnieżdżony w `select` pozwala zależeć od rodzaju i liczby naraz. Każdy wariant powinien zawierać całe zdanie, nie jego kawałek.
5. Formaty dat to szkielety `DateFormat`, łączone znakiem `+`; formaty liczb to 11 konstruktorów `NumberFormat` z parametrami w `optionalParameters`. Formatowanie używa `localeName` klasy, czyli języka bez regionu.
6. Opisy i przykłady pisz dla tłumacza: gdzie tekst stoi, jakie wartości mają parametry, co dzieje się w przypadkach brzegowych. `example` nie trafia do kodu.
7. `use-escaping` pozwala wstawić klamry do tekstu, ale zmienia znaczenie każdego apostrofu we wszystkich plikach ARB.
8. Błąd ICU zatrzymuje generator i zostawia stare klasy. Literówka w nazwie parametru w tłumaczeniu nie jest błędem generatora, tylko zmienia sygnaturę metody.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.1 Jak Flutter wybiera język](01-wybor-jezyka.md) · **Następny moduł:** [1.3 Daty, liczby i tekst w języku użytkownika](03-formaty.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
