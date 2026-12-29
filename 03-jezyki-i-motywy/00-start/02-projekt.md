---
id: "0.2"
title: "Projekt jezyki_i_motywy"
difficulty: "beginner"
section: "00-start"
prerequisites:
  - "Języki i motywy w pigułce"
---

# 0.2 Projekt `jezyki_i_motywy`

## Informacje o module

- **Poziom trudności:** beginner
- **Wymagania wstępne:** [Języki i motywy w pigułce](01-w-pigulce.md); z części 1 [Narzędzia i pierwszy projekt](../../01-podstawy/00-start/02-narzedzia-i-projekt.md); z części 2 [Projekt stan krok po kroku](../../02-riverpod/00-start/02-projekt.md) i [Generator providerów](../../02-riverpod/01-podstawy/05-generator.md)
- **Cele nauki:**
  1. Utworzyć projekt `jezyki_i_motywy` z pakietami tej części i włączonym `riverpod_lint`
  2. Odtworzyć ramę przykładów znaną z części 2 i wiedzieć, które pliki będą się w tej części zmieniać
  3. Uruchamiać przykłady w wybranym języku i motywie przez `--dart-define`
  4. Sprawdzić projekt analizą i pierwszym testem w dwóch językach

---

W tym module przygotujesz projekt `jezyki_i_motywy`, w którym powstaną wszystkie przykłady działów 1 i 2. Układ jest taki sam jak w poprzednich częściach: każdy moduł dokłada katalog `lib/mX_Y/` z przykładami, które mają własne `main`, i katalog `test/mX_Y/` z testami.

Prawie wszystko już znasz, więc ten moduł jest krótki. Pokazuje w całości tylko pliki, które różnią się od projektu `stan` z [modułu 0.2 części 2](../../02-riverpod/00-start/02-projekt.md): listę pakietów, `analysis_options.yaml`, teksty i test. Rama przykładów (`motyw.dart`, `aplikacja.dart`, `main.dart`) jest identyczna i tutaj dostaniesz do niej link. Na końcu projekt przejdzie analizę i test, po polsku i po angielsku.

## 1. Tworzymy projekt

Ta część zakłada Fluttera 3.50 albo nowszego. Instalację i `flutter doctor` opisuje [część 1](../../01-podstawy/00-start/02-narzedzia-i-projekt.md). Utwórz projekt z tymi samymi opcjami co wcześniej:

```console
$ flutter create --empty --platforms macos,linux,web --org pl.tutorial jezyki_i_motywy
Creating project jezyki_i_motywy...
Got dependencies in `jezyki_i_motywy`.
Wrote 52 files.

All done!
You can find general documentation for Flutter at: https://docs.flutter.dev/
Detailed API documentation is available at: https://api.flutter.dev/
If you prefer video documentation, consider: https://www.youtube.com/c/flutterdev

In order to run your empty application, type:

  $ cd jezyki_i_motywy
  $ flutter run

Your empty application code is in jezyki_i_motywy/lib/main.dart.
```

Szablon `--empty` daje minimalny `lib/main.dart` bez katalogu `test/`, `--platforms` ogranicza platformy do macOS, Linuksa i webu, a `--org` ustala przedrostek identyfikatora aplikacji (na macOS `pl.tutorial.jezykiIMotywy` w `macos/Runner/Configs/AppInfo.xcconfig`, na Linuksie `pl.tutorial.jezyki_i_motywy` w `linux/CMakeLists.txt`). Pakiet `material_ui` jest w projekcie od razu, bo dodaje go szablon.

## 2. Pakiety

Wejdź do katalogu projektu i dodaj zależności:

```console
$ cd jezyki_i_motywy
$ flutter pub add flutter_riverpod riverpod_annotation intl shared_preferences
Resolving dependencies...
Downloading packages...
…
+ flutter_riverpod 3.5.0
…
  intl 0.20.3 (from transitive dependency to direct dependency)
…
+ riverpod 3.5.0
+ riverpod_annotation 4.0.8
+ shared_preferences 2.5.6
…
Changed 36 dependencies!
3 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

Potem zależności deweloperskie, czyli generator providerów i narzędzie, które go uruchamia:

```console
$ flutter pub add dev:build_runner dev:riverpod_generator
Resolving dependencies...
Downloading packages...
…
Changed 32 dependencies!
3 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

Obie listy są skrócone (`…`). Do czego posłużą pakiety w tej części:

| Pakiet | Rodzaj | Do czego | Znasz z |
|---|---|---|---|
| `flutter_riverpod` | zależność | stan całej aplikacji: wybrany język, motyw, akcent, skórka | [Riverpod 1.1](../../02-riverpod/01-podstawy/01-provider-i-ref.md) |
| `riverpod_annotation` | zależność | adnotacja `@riverpod` | [Riverpod 1.5](../../02-riverpod/01-podstawy/05-generator.md) |
| `intl` | zależność | formaty dat i liczb, liczba mnoga w wygenerowanych tłumaczeniach | [podstawy 2.4](../../01-podstawy/02-wyglad/04-jezyki.md) |
| `shared_preferences` | zależność | zapamiętanie wyborów użytkownika między uruchomieniami | [Riverpod 2.7](../../02-riverpod/02-aplikacja/07-ustawienia.md) |
| `build_runner` | deweloperska | uruchamia generatory kodu | [Riverpod 0.2](../../02-riverpod/00-start/02-projekt.md) |
| `riverpod_generator` | deweloperska | generuje providery z funkcji i klas z `@riverpod` | [Riverpod 1.5](../../02-riverpod/01-podstawy/05-generator.md) |

Nie ma tu `freezed` ani `go_router`. Ten projekt nie modeluje danych z serwera, a przykłady mają po jednym ekranie. Moduł, który będzie potrzebował innego pakietu, doda go sam i powie dlaczego.

Na koniec dopisz w sekcji `flutter:` pliku `pubspec.yaml` linię `generate: true`, żeby `flutter pub get`, `flutter run` i `flutter build` generowały klasy tłumaczeń:

```diff
 flutter:
+  generate: true
   uses-material-design: true
```

<details><summary>Pełny plik po zmianach: <code>pubspec.yaml</code></summary>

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
  intl: ^0.20.3
  material_ui: ^1.1.0
  riverpod_annotation: ^4.0.8
  shared_preferences: ^2.5.6

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^6.0.0
  build_runner: ^2.17.1
  riverpod_generator: ^4.0.10

flutter:
  generate: true
  uses-material-design: true
```

</details>

## 3. `riverpod_lint`

Wtyczkę analizatora włączasz tak samo jak w [module 1.5 części 2](../../02-riverpod/01-podstawy/05-generator.md#7-riverpod_lint): nie w `pubspec.yaml`, tylko w sekcji `plugins` pliku `analysis_options.yaml`. Sekcja `analyzer: exclude:` pochodzi z szablonu i wyłącza z analizy katalogi platform i wyniki budowania. Dopisz na końcu:

```diff
     - linux/**
+
+plugins:
+  riverpod_lint: ^3.2.0
```

<details><summary>Pełny plik po zmianach: <code>analysis_options.yaml</code></summary>

```yaml
include: package:flutter_lints/flutter.yaml

analyzer:
  exclude:
    - build/**
    - web/**
    - macos/**
    - linux/**

plugins:
  riverpod_lint: ^3.2.0
```

</details>

Pierwsza analiza po dopisaniu wtyczki trwa dłużej, bo serwer analizy przygotowuje `riverpod_lint` (w tym projekcie pierwsza trwała 23,7 s, kolejne około 6 s).

## 4. Tłumaczenia

Konfiguracja generatora jest taka sama jak w obu poprzednich częściach: szablonem jest polski plik, a `AppLocalizations.of(context)` nie zwraca `null`. Utwórz w katalogu głównym projektu `l10n.yaml`:

```yaml
arb-dir: lib/l10n
template-arb-file: app_pl.arb
output-localization-file: app_localizations.dart
nullable-getter: false
```

W [module 1.1](../01-jezyki/01-wybor-jezyka.md) dopiszesz tu jedną opcję, która ustala język zapasowy.

Teksty są własne dla tego projektu. Utwórz katalog `lib/l10n/` i w nim szablon `lib/l10n/app_pl.arb`:

```json
{
  "@@locale": "pl",
  "tytulAplikacji": "Języki i motywy",
  "@tytulAplikacji": {"description": "Tytuł paska aplikacji i karty przeglądarki"},
  "startPowitanie": "Projekt gotowy. Mów po polsku i po angielsku!",
  "@startPowitanie": {"description": "Tekst pierwszego ekranu (moduł 0.2)"}
}
```

oraz tłumaczenie `lib/l10n/app_en.arb`:

```json
{
  "@@locale": "en",
  "tytulAplikacji": "Languages and themes",
  "startPowitanie": "The project is ready. Speak Polish and English!"
}
```

Klucze kolejnych modułów mają przedrostek modułu (`wybor…` w 1.1, `arb…` w 1.2 i tak dalej), a teksty wspólne dla wielu modułów, jak `tytulAplikacji`, są bez przedrostka. Wygeneruj klasy:

```console
$ flutter gen-l10n
Because l10n.yaml exists, the options defined there will be used instead.
To use the command line arguments, delete the l10n.yaml file in the Flutter project.
```

W `lib/l10n/` pojawiły się `app_localizations.dart`, `app_localizations_pl.dart` i `app_localizations_en.dart`. Przypomnienie z poprzednich części: `flutter analyze` i `flutter test` nie uruchamiają generatora, więc po każdej zmianie ARB wykonaj `flutter gen-l10n` (albo `flutter pub get`).

## 5. Rama przykładów

Trzy pliki są identyczne jak w projekcie `stan` z części 2. Przepisz je stamtąd, razem z objaśnieniami:

- `lib/wspolne/motyw.dart`: kolor źródłowy i funkcja `motyw(Brightness)` z `ColorScheme.fromSeed` ([Riverpod 0.2, „Motyw”](../../02-riverpod/00-start/02-projekt.md#motyw)),
- `lib/wspolne/aplikacja.dart`: `AplikacjaPrzykladu(ekran: …)`, publiczne `jezykUruchomienia()` i `trybMotywuUruchomienia()` oraz skrót `context.l10n` ([Riverpod 0.2, „Rama przykładów”](../../02-riverpod/00-start/02-projekt.md#rama-przykładów)),
- `lib/main.dart`: `ProviderScope` w `runApp` i `EkranStartowy` z dwoma tekstami ([Riverpod 0.2, sekcja 4](../../02-riverpod/00-start/02-projekt.md#4-providerscope-w-runapp)).

Linii `// plik: …` z tamtych bloków nie przepisuj: to tylko etykieta w tekście, w plikach projektu jej nie ma. Nazwy pakietu nie trzeba zmieniać, bo pliki importują się względnie (`'../l10n/app_localizations.dart'`, `'wspolne/aplikacja.dart'`).

W tej części dwa z tych plików będą rosły. `aplikacja.dart` już w module 1.1 dostanie własny algorytm wyboru języka, a `motyw.dart` w dziale 2 zamieni się w bogatszy motyw z tokenami. Każda taka zmiana pojawi się w tekście jako diff z objaśnieniem, a pełny plik po zmianach będzie w rozwijanej sekcji. Jeśli zgubisz się w zmianach, porównaj swój plik z ostatnią pełną wersją.

## 6. Uruchamianie

Ekran startowy uruchomisz w Chrome, na macOS albo na Linuksie:

```console
$ flutter run -d chrome
$ flutter run -d macos
$ flutter run -d linux
```

Przykłady z kolejnych modułów wskazujesz opcją `-t`, np. `flutter run -d chrome -t lib/m1_1/wybor.dart`. Bez opcji `--dart-define` język i motyw wybiera system albo przeglądarka. Żeby je wymusić, podaj `JEZYK` i `MOTYW`:

```console
$ flutter run -d chrome --dart-define=JEZYK=en --dart-define=MOTYW=ciemny
```

![Ekran startowy po angielsku w ciemnym motywie: tytuł „Languages and themes” i tekst „The project is ready. Speak Polish and English!”](img/m0_2_start_en_ciemny.png)

Obie wartości to stałe czasu kompilacji (`String.fromEnvironment`), więc ich zmiana wymaga nowego `flutter run`, a hot reload ich nie widzi. W tej części `JEZYK` jest szczególnie ważny: [moduł 1.1](../01-jezyki/01-wybor-jezyka.md) pokaże, jak dokładnie wymuszony język przechodzi przez wybór języka, i jedną pułapkę z kodami w rodzaju `en_GB`.

> **Na desktopie:** `onGenerateTitle` zmienia tytuł karty przeglądarki, ale nie okna. Okno na macOS i Linuksie nazywa się „jezyki_i_motywy” w każdym języku, bo tytuł pochodzi z projektu natywnego: `PRODUCT_NAME = jezyki_i_motywy` w `macos/Runner/Configs/AppInfo.xcconfig` i `gtk_window_set_title(window, "jezyki_i_motywy");` w `linux/runner/my_application.cc`.

## 7. Pierwszy test

Utwórz katalog `test/` (szablon `--empty` go nie tworzy) i w nim `test/start_test.dart`. Test pompuje to samo drzewo co `main`, razem z `ProviderScope`, i sprawdza oba teksty w obu językach. Polski test ustawia listę języków platformy przez `tester.platformDispatcher.localesTestValue`, bo testy widgetów domyślnie mówią po angielsku (en-US), i przywraca ją w `addTearDown`. Ten mechanizm będzie w module 1.1 głównym narzędziem do sprawdzania wyboru języka.

```dart
// plik: test/start_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jezyki_i_motywy/main.dart';
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';

void main() {
  testWidgets('ekran startowy po polsku', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    expect(find.text('Języki i motywy'), findsOneWidget);
    expect(
      find.text('Projekt gotowy. Mów po polsku i po angielsku!'),
      findsOneWidget,
    );
  });

  testWidgets('ekran startowy po angielsku', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    expect(find.text('Languages and themes'), findsOneWidget);
    expect(
      find.text('The project is ready. Speak Polish and English!'),
      findsOneWidget,
    );
  });
}
```

Sprawdź analizę i uruchom testy:

```console
$ flutter analyze
Analyzing jezyki_i_motywy...
No issues found! (ran in 23.7s)
$ flutter test
00:00 +0: loading /…/jezyki_i_motywy/test/start_test.dart
00:00 +0: ekran startowy po polsku
00:00 +1: ekran startowy po angielsku
00:00 +2: All tests passed!
```

W kolejnych modułach wynik `flutter test` obejmuje także testy, których tekst nie przytacza w całości, więc u ciebie testów będzie zwykle mniej. Co one sprawdzają, opisuje tekst obok wyniku. Komplet testów ma [aplikacja wzorcowa](../../aplikacje-wzorcowe/README.md) w stanie po całej części.

Projekt ma teraz taki układ (bez katalogów platform):

```
lib/
├── l10n/
│   ├── app_en.arb
│   ├── app_pl.arb
│   ├── app_localizations.dart       wygenerowany
│   ├── app_localizations_en.dart    wygenerowany
│   └── app_localizations_pl.dart    wygenerowany
├── wspolne/
│   ├── aplikacja.dart
│   └── motyw.dart
└── main.dart
test/
└── start_test.dart
analysis_options.yaml
l10n.yaml
pubspec.yaml
```

Generator providerów jeszcze nie ma czego generować. Pierwsze uruchomienie `dart run build_runner build` i tryb `watch` opisuje [sekcja 5 modułu 0.2 części 2](../../02-riverpod/00-start/02-projekt.md#5-build_runner). Tutaj wrócisz do nich w module, który doda pierwszy provider.

## Ćwiczenia

### Ćwiczenie 1: Niemiecki na start (Przewidź wynik)

Uruchamiasz ekran startowy poleceniem `flutter run -d chrome --dart-define=JEZYK=de`. Przeglądarka ma ustawiony polski. W jakim języku zobaczysz ekran i dlaczego?

<details>
<summary>Odpowiedź</summary>

Po angielsku. `jezykUruchomienia()` zwraca `Locale('de')`, a `MaterialApp` z ustawionym `locale` dopasowuje do języków aplikacji tylko ten jeden język i nie patrzy na listę przeglądarki. Niemieckiego nie ma w `supportedLocales`, więc wygrywa pierwszy element tej listy, a generator ustawia języki alfabetycznie: `en`, `pl`. To ta sama pułapka co w [module 2.4 części 1](../../01-podstawy/02-wyglad/04-jezyki.md). Moduł 1.1 pokaże ją w źródłach Fluttera.

</details>

### Ćwiczenie 2: Gdzie jest `riverpod_lint`? (Pytanie)

Kolega przegląda `pubspec.yaml` i twierdzi, że `riverpod_lint` nie działa, bo nie ma go na liście zależności. Ma rację?

<details>
<summary>Odpowiedź</summary>

Nie. `riverpod_lint` 3.2.0 to wtyczka zbudowana na `analysis_server_plugin` i włącza się ją w sekcji `plugins` pliku `analysis_options.yaml`. Serwer analizy sam pobiera ją do osobnego pakietu, więc w `pubspec.yaml` jej nie ma. Jej uwagi pokazują `flutter analyze`, `dart analyze` i edytor.

</details>

### Ćwiczenie 3: Test ciemnego motywu (Zadanie)

Napisz test `test/m0_2/cwiczenia_test.dart`, który ustawia ciemny motyw systemu i sprawdza, że `EkranStartowy` dostaje motyw o jasności `Brightness.dark`. Wskazówka: jasność systemu w teście ustawia `tester.platformDispatcher.platformBrightnessTestValue`, a `tester.element(finder)` daje `BuildContext` znalezionego widgetu.

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: test/m0_2/cwiczenia_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/main.dart';
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('ciemny system: ciemny motyw', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    final motyw = Theme.of(tester.element(find.byType(EkranStartowy)));
    expect(motyw.brightness, Brightness.dark);
  });
}
```

`AplikacjaPrzykladu` ma `themeMode` równe `ThemeMode.system` (bez `--dart-define=MOTYW`), więc `MaterialApp` wybiera `darkTheme` według jasności platformy. `Theme.of` z kontekstu ekranu zwraca motyw, który naprawdę dostał ekran. Jak zawsze przy wartościach testowych platformy, `addTearDown` przywraca wartość domyślną.

</details>

## Ściągawka

| Zadanie | Polecenie / plik |
|---|---|
| nowy projekt | `flutter create --empty --platforms macos,linux,web --org pl.tutorial jezyki_i_motywy` |
| pakiety | `flutter pub add flutter_riverpod riverpod_annotation intl shared_preferences`, potem `flutter pub add dev:build_runner dev:riverpod_generator` |
| `riverpod_lint` | `plugins: riverpod_lint: ^3.2.0` w `analysis_options.yaml` |
| tłumaczenia | `generate: true`, `l10n.yaml`, `lib/l10n/app_pl.arb` (szablon) i `app_en.arb`; po zmianie ARB `flutter gen-l10n` |
| klucze ARB | przedrostek modułu (`wybor…`, `arb…`); wspólne bez przedrostka |
| rama przykładów | `lib/wspolne/motyw.dart`, `lib/wspolne/aplikacja.dart`, `lib/main.dart` jak w projekcie `stan` |
| uruchomienie | `flutter run -d chrome\|macos\|linux [-t lib/mX_Y/plik.dart]` |
| język i motyw | `--dart-define=JEZYK=pl\|en --dart-define=MOTYW=jasny\|ciemny` |
| test w języku | `tester.platformDispatcher.localesTestValue = [...]` + `addTearDown(...clearLocalesTestValue)` |
| kontrola | `flutter analyze` → `No issues found!`, `flutter test` |

## Podsumowanie

1. Projekt `jezyki_i_motywy` powstaje z szablonu `--empty` dla macOS, Linuksa i webu, z pakietami `flutter_riverpod`, `riverpod_annotation`, `intl`, `shared_preferences` oraz, jako deweloperskimi, `build_runner` i `riverpod_generator`.
2. `riverpod_lint` włącza się w `analysis_options.yaml`, nie w `pubspec.yaml`.
3. Tłumaczenia mają polski szablon i klucze z przedrostkiem modułu. Po zmianie ARB trzeba uruchomić `flutter gen-l10n`.
4. Rama przykładów jest taka sama jak w części 2. `aplikacja.dart` i `motyw.dart` będą się w tej części zmieniać, zawsze z diffem w tekście.
5. `--dart-define=JEZYK` i `MOTYW` wymuszają język i motyw przy uruchomieniu. Testy ustawiają język przez `localesTestValue`, bo domyślnie mówią po angielsku.

<!-- nawigacja -->

---

**Poprzedni moduł:** [0.1 Języki i motywy w pigułce](01-w-pigulce.md) · **Następny moduł:** [1.1 Jak Flutter wybiera język](../01-jezyki/01-wybor-jezyka.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
