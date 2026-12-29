# Flutter: desktop i web

Tutorial o Flutterze dla aplikacji **desktopowych (macOS, Linux) i webowych**: **od pierwszego widgetu przez stan aplikacji, języki i motywy, po specyfikę obu platform, zaawansowany interfejs, testy i wydajność**. Dla osób, które znają już Darta, na przykład z [tutorialu Darta](../dart-tutorial/README.md). Urządzenia mobilne i Windows są świadomie pominięte.

Od pierwszego przykładu obowiązują dwie zasady: **żadnych tekstów na sztywno** (wszystko z plików ARB) i **żadnych kolorów ani stylów na sztywno** (wszystko z motywu).

Tutorial ma **103 moduły w 7 częściach**. Czytaj je po kolei: części 1–3 to wspólny fundament, części 4 i 5 opisują desktop i web (część 5 zakłada znajomość części 4, a jej projekt rozwija projekt z części 4), a części 6 i 7 dotyczą zaawansowanego interfejsu, testów i wydajności.

Odnośniki do tutorialu Darta prowadzą do osobnego repozytorium `dart-tutorial`. Działają w lokalnej kopii, gdy oba repozytoria leżą obok siebie w katalogach `flutter-tutorial` i `dart-tutorial`.

> **Informacja o sposobie powstania materiału:** Ten tutorial został przygotowany z asystą AI pod nadzorem merytorycznym autora. Przykłady kodu, testy oraz aplikacje wzorcowe zostały uruchomione i zweryfikowane w praktyce (szczegóły oraz elementy niesprawdzone opisuje sekcja „Co sprawdzono”). Mimo zachowania wysokiej staranności, zawsze warto podchodzić do materiałów z krytycznym spojrzeniem inżyniera — szczególnie przy wdrażaniu opisanych wzorców w środowiskach produkcyjnych.

## Wymagania

- **Flutter 3.50 lub nowszy** (razem z Dartem). Instalację sprawdzisz poleceniami `flutter --version` i `flutter doctor`.
- **macOS z Xcode** do aplikacji macOS. Na tym systemie sprawdzano przykłady.
- **Linux** jako druga platforma desktopowa, z pakietami z [modułu 0.2 części 4](04-desktop/00-start/02-projekt.md). Na macOS wystarczy Linux w kontenerze (Podman).
- **Google Chrome** do przykładów webowych.
- **Serwer tablicy zadań** dla części 2 i modułów, które z niej korzystają: gotowy leży w katalogu [serwer/](serwer/README.md), więc nie musisz przechodzić backendu z tutorialu Darta.
- **Aplikacja wzorcowa** `tablica` w stanie po części 2, z kompletem testów, leży w katalogu [tablica-wzorzec/](tablica-wzorzec/README.md). Przyda się do porównania z twoim kodem.
- **Aplikacje po częściach 2–5**, z kompletem testów, leżą w katalogu [aplikacje-wzorcowe/](aplikacje-wzorcowe/README.md), razem z punktami startu dla projektów części 4 i 5.
- **Narzędzia pomocnicze** (np. `jq`, ImageMagick, Python). Tam, gdzie moduły uruchamiają je przez `nix-shell -p …` (menedżer pakietów Nix), możesz zamiast tego zainstalować je przez Homebrew albo `apt`.

## Co sprawdzono

- Przykłady sprawdzano na macOS (Apple Silicon) z **Flutterem 3.50.2** (Dart 3.14.2): jako aplikacje macOS i w Chrome. Buildy linuksowe wybranych przykładów sprawdzano w kontenerach Debiana (Podman), na wirtualnym ekranie.
- Nie sprawdzono m.in.: Safari, Firefoksa i Edge, prawdziwego pulpitu GNOME i KDE ani Waylanda, podpisu Developer ID i notaryzacji, budowania Flatpaka, workflow na serwerach GitHuba, wdrożenia na serwer z HTTPS, czytnika ekranu VoiceOver ani `integration_test` w Chrome.
- Szczegóły opisuje sekcja „Środowisko” każdej części, a w modułach takie miejsca są oznaczone jako **niesprawdzone**.

## Spis treści

1. [Flutter od podstaw](#część-1-flutter-od-podstaw): widgety, układ, listy, stan lokalny, motyw, języki od pierwszego dnia, nawigacja `go_router`, testy widgetów.
2. [Stan aplikacji z Riverpodem](#część-2-stan-aplikacji-z-riverpodem): Riverpod 3, `Notifier`, `AsyncNotifier`, generator `@riverpod`, klient REST, sesja, offline (`drift`), WebSocket.
3. [Języki i motywy](#część-3-języki-i-motywy): ARB w praktyce, formaty, RTL (arabski), web i18n, `ThemeExtension`, dynamiczny akcent, skórki, dostępność wizualna, goldeny.
4. [Flutter na desktopie: macOS i Linux](#część-4-flutter-na-desktopie-macos-i-linux): okno, menu natywne, skróty klawiszowe, pliki i sandbox, zasobnik, kanały Swift/C++, FFI, paczki macOS i Linux (Podman), CI.
5. [Flutter w przeglądarce](#część-5-flutter-w-przeglądarce): dart2js i dart2wasm, CanvasKit i Skwasm, adresy URL, `dart:js_interop`, `HtmlElementView`, CORS, `drift` na Wasm, PWA i serwer.
6. [Zaawansowany interfejs](#część-6-zaawansowany-interfejs): trzy drzewa i potok klatki, animacje i fizyka, slivery, wirtualizacja 2D (`TableView`), `CustomPainter`, shadery `FragmentProgram`, własny `RenderObject`, `Semantics`.
7. [Testy i wydajność](#część-7-testy-i-wydajność): zaawansowane testy widgetów, goldeny z tolerancją, `integration_test`, CI z pokryciem, przebudowy, `FrameTiming`, silniki renderowania, `leak_tracker`, isolate'y.

## Odwołania między częściami

Numery modułów (np. 2.1) liczą się osobno w każdej części. Gdy tekst albo komentarz w kodzie odsyła do innej części, używa często skrótu:

| Skrót, np. | Gdzie szukać |
|------------|--------------|
| „podstawy 2.4” albo „basics 2.4” | część 1, moduł 2.4 |
| „Riverpod 2.7” | część 2, moduł 2.7 |
| „i18n 1.6” | część 3, moduł 1.6 |
| „desktop 3.2” | część 4, moduł 3.2 |
| „web 1.1” | część 5, moduł 1.1 |
| „backend 4.6” | moduł 4.6 [części o backendzie w tutorialu Darta](../dart-tutorial/README.md#część-3-backend-dla-aplikacji-flutter) |
| „Dart 10.1” | moduł 10.1 [części o języku w tutorialu Darta](../dart-tutorial/README.md#część-1-język-dart) |

## Część 1. Flutter od podstaw

Dla osób, które znają już Darta (np. z [tutorialu Darta](../dart-tutorial/README.md#część-1-język-dart)) i chcą pisać we Flutterze aplikacje **desktopowe (macOS, Linux) i webowe**. Prowadzi od pierwszego widgetu przez układ, stan, motywy, języki, formularze, klawiaturę, nawigację z adresami URL i dane asynchroniczne po testy widgetów. Kończy się projektem: przeglądarką notatek Markdown działającą na desktopie i w przeglądarce.

**Urządzenia mobilne i Windows są świadomie pominięte.** Większość kodu działa także tam, ale przykłady, uwagi o platformach i zrzuty dotyczą tylko macOS, Linuksa i przeglądarki.

Dwie zasady obowiązują od pierwszego przykładu:

1. **Żadnych tekstów na sztywno.** Każdy napis widoczny dla użytkownika pochodzi z plików tłumaczeń (ARB), a każdy przykład działa po polsku i po angielsku.
2. **Żadnych kolorów ani stylów na sztywno.** Kolory i style tekstu pochodzą z motywu, więc każdy ekran wygląda poprawnie w trybie jasnym i ciemnym.

Dzięki temu aplikacja jest od początku gotowa na zmianę języka i wyglądu i nie trzeba jej później przerabiać.

To pierwsza część tutorialu. Kolejne części rozwijają zarządzanie stanem ([Riverpod](README.md#część-2-stan-aplikacji-z-riverpodem)), [języki i motywy](README.md#część-3-języki-i-motywy) zmieniane w trakcie działania, specyfikę desktopu i webu, zaawansowany interfejs oraz testy i wydajność.

### Środowisko

- Przykłady sprawdzono na macOS (Apple Silicon) z **Flutterem 3.50.2** (Dart 3.14.2) z Homebrew: jako aplikację macOS i w Chrome. Każdy przykład ma testy widgetów, a zrzuty ekranu pochodzą z prawdziwych buildów webowych.
- Material Design jest od Fluttera 3.47 osobnym pakietem **`material_ui`**. Tutorial używa `import 'package:material_ui/material_ui.dart';`. Starszy `package:flutter/material.dart`, który pokazuje wiele kursów w sieci, jest oznaczony jako przestarzały (moduł 0.2 wyjaśnia, jak przerobić stary kod).
- Projekty tworzymy od razu z platformami macOS, Linux i web, a kod przykładów nie korzysta z niczego, co zależy od systemu. Tam, gdzie zachowanie różni się między platformami (np. wyrównanie tytułu w `AppBar` czy domyślny rozmiar okna), moduły mówią o tym w ramkach „Na desktopie”. Wymagania narzędzi do budowania na Linuksie opisuje moduł 0.2. Build linuksowy (`flutter build linux`, x86_64) wybranych przykładów i projektu końcowego sprawdzono w kontenerze Debiana uruchomionym przez Podman. Aplikacje uruchomiono tam na wirtualnym ekranie (Xvfb): okno GTK ma 1280 × 720, tytuł w `AppBar` jest wyrównany do lewej, a język interfejsu pochodzi z systemu (`LANG`).
- Narzędzia pomocnicze: ImageMagick i curl.
- Urządzenia mobilne i Windows są poza zakresem tutorialu.

### Jak korzystać

1. Sprawdź instalację: `flutter --version` (wymagany Flutter 3.50 lub nowszy) i `flutter doctor`.
2. Przejdź moduł 0.2. Tworzysz w nim projekt `podstawy`, w którym rosną przykłady z kolejnych modułów: każdy moduł ma własny katalog `lib/mX_Y/`.
3. Każdy przykład to osobny punkt wejścia. Uruchamiasz go poleceniem z opcją `-t`:
   ```console
   $ flutter run -d chrome -t lib/m1_2/osie.dart
   $ flutter run -d macos -t lib/m1_2/osie.dart
   ```
   Język i motyw możesz wymusić: `--dart-define=JEZYK=en`, `--dart-define=MOTYW=ciemny`.
4. Bloki zaczynające się od `// plik: lib/...` zapisuj pod podaną ścieżką, a wpisy z bloków „Dopisz do `lib/l10n/app_pl.arb`” dopisuj do obu plików tłumaczeń.
5. Moduły czytaj po kolei. Projekt końcowy (7.1) jest osobnym projektem `notatnik` i korzysta ze wszystkiego, co było wcześniej.
6. Rób ćwiczenia, zanim zajrzysz do rozwiązań.

#### Konwencje

| Oznaczenie | Znaczenie |
|------------|-----------|
| **Ściągawka** | Na końcu modułu, przed podsumowaniem: najważniejsze pojęcia, API i decyzje w jednej tabeli |
| **Pełny plik** | Długie pliki pokazujemy najpierw we fragmentach z objaśnieniem, a w całości w rozwijanym bloku pod nimi |
| **Pułapka** | Miejsce, w którym łatwo o błąd, często znalezione podczas pisania tej części |
| **Na desktopie** / **Na webie** | Różnice między platformami: mysz, klawiatura, okno, przeglądarka |
| `// plik: lib/...` | Pełny plik: zapisz go pod tą ścieżką |
| `// ❌ BŁĄD KOMPILACJI` | Kod celowo niepoprawny, z dosłownym komunikatem analizatora |
| `// Oczekiwane wyjście:` | Dokładnie to, co wypisze program |

### 0. Start
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 0.1 | [Flutter w pigułce](01-podstawy/00-start/01-flutter-w-pigulce.md) | beginner | Framework, silnik i embedder; trzy drzewa (widgetów, elementów, render); deklaratywne UI i przebieg klatki. |
| 0.2 | [Narzędzia i pierwszy projekt](01-podstawy/00-start/02-narzedzia-i-projekt.md) | beginner | `flutter doctor`, projekt `podstawy`, `material_ui`, tłumaczenia i motyw od pierwszego ekranu, hot reload i hot restart. |

### 1. Widgety
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 1.1 | [Widgety bezstanowe](01-podstawy/01-widgety/01-widgety-bezstanowe.md) | beginner | `StatelessWidget`, `build`, `BuildContext`, kompozycja, `const`, `Scaffold` i `AppBar`. |
| 1.2 | [Układ: Row, Column, Stack i ograniczenia](01-podstawy/01-widgety/02-layout.md) | beginner | Zasada „ograniczenia w dół, rozmiary w górę”, `Expanded`, `Flexible`, `Stack`, błąd przepełnienia i jego naprawa. |
| 1.3 | [Listy i przewijanie](01-podstawy/01-widgety/03-listy.md) | beginner | `ListView.builder`, `itemExtent`, `GridView`, pasek przewijania na desktopie, błąd nieograniczonej wysokości. |
| 1.4 | [Stan widgetu: StatefulWidget, setState i klucze](01-podstawy/01-widgety/04-stan-widgetu.md) | beginner | `setState`, cykl życia `State`, sprzątanie w `dispose`, klucze przy zmianie kolejności. |
| 1.5 | [Interakcja: przyciski, gesty i mysz](01-podstawy/01-widgety/05-interakcja.md) | beginner | Przyciski Material 3, `InkWell` i `GestureDetector`, hover, kursory, prawy przycisk, menu kontekstowe na webie. |

### 2. Wygląd
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 2.1 | [Motyw: kolory, style tekstu, jasny i ciemny](01-podstawy/02-wyglad/01-motyw.md) | beginner | `ColorScheme.fromSeed`, role kolorów, `textTheme`, motywy komponentów, przełącznik jasny/ciemny. |
| 2.2 | [Zasoby: obrazy, fonty i ikony](01-podstawy/02-wyglad/02-zasoby.md) | beginner | Assety i warianty rozdzielczości, własny font z licencją OFL, ikony i ich przycinanie, zasoby na webie. |
| 2.3 | [Responsywność: jeden kod na wąskie i szerokie okna](01-podstawy/02-wyglad/03-responsywnosc.md) | intermediate | `LayoutBuilder` i `MediaQuery`, klasy szerokości okna, lista ze szczegółami obok, `NavigationRail` i `NavigationBar`. |
| 2.4 | [Języki od pierwszego dnia](01-podstawy/02-wyglad/04-jezyki.md) | intermediate | `l10n.yaml`, ARB, parametry, polska liczba mnoga, `select`, daty, liczby i waluty z `intl`, wybór języka. |

### 3. Formularze i klawiatura
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 3.1 | [Formularze: pola, walidacja i kontrolki wyboru](01-podstawy/03-formularze/01-formularze.md) | intermediate | `TextField` i kontrolery, `Form` z walidacją, tryby `AutovalidateMode`, `Checkbox`, `Switch`, `DropdownMenu`. |
| 3.2 | [Fokus i klawiatura](01-podstawy/03-formularze/02-fokus-klawiatura.md) | intermediate | `FocusNode`, kolejność Tab, Enter wysyła formularz, skróty Cmd/Ctrl zależne od platformy, skróty a przeglądarka. |

### 4. Nawigacja
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 4.1 | [Navigator i dialogi](01-podstawy/04-nawigacja/01-navigator-dialogi.md) | intermediate | Stos ekranów, przekazywanie wyniku, `showDialog`, arkusz dolny, `SnackBar`. |
| 4.2 | [Nawigacja z adresami: go_router](01-podstawy/04-nawigacja/02-go-router.md) | intermediate | Trasy i parametry, `go` a `push`, stała nawigacja w `StatefulShellRoute`, strona 404, adresy URL i serwer. |

### 5. Dane asynchroniczne
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 5.1 | [Dane asynchroniczne: FutureBuilder i StreamBuilder](01-podstawy/05-async/01-dane-asynchroniczne.md) | intermediate | Stany wczytywania, błąd i ponowienie, pułapka `Future` w `build`; dlaczego to się nie skaluje. |

### 6. Testy
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 6.1 | [Testy widgetów](01-podstawy/06-testy/01-testy-widgetow.md) | intermediate | `testWidgets`, findery, symulowanie myszy i klawiatury, język, motyw i rozmiar okna w teście, testy w Chrome. |

### 7. Projekt
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 7.1 | [Projekt: przeglądarka notatek](01-podstawy/07-projekt/01-przegladarka-notatek.md) | intermediate | Notatki Markdown na desktop i web: lista ze szczegółami, adresy URL, wyszukiwanie, dwa języki, tryb jasny i ciemny, skróty, testy. |

## Część 2. Stan aplikacji z Riverpodem

Dla osób, które znają podstawy Fluttera (np. z [części 1](README.md#część-1-flutter-od-podstaw)) i chcą zarządzać stanem aplikacji tak, żeby dało się ją dalej rozwijać i testować. Uczy **Riverpoda 3**: od pierwszego providera, przez stan niezmienny, dane asynchroniczne, rodziny i cykl życia, po generator kodu. Potem buduje prawdziwą aplikację: klienta tablicy zadań, który rozmawia z serwerem tablicy zadań. Gotowy serwer leży w katalogu [serwer/](serwer/README.md), a jak powstaje, pokazuje [część o backendzie w tutorialu Darta](../dart-tutorial/README.md#część-3-backend-dla-aplikacji-flutter). Aplikacja ma logowanie i trwałą sesję, obsługę błędów i ponawianie, pracę bez sieci z lokalną bazą, aktualizacje na żywo przez WebSocket oraz język i motyw zmieniane w trakcie działania. Tę część kończą testy i projekt, w którym dokańczasz klienta samodzielnie.

**Urządzenia mobilne i Windows są świadomie pominięte.** Przykłady, uwagi o platformach i zrzuty dotyczą macOS, Linuksa i przeglądarki.

Riverpod jest w tym tutorialu jedynym narzędziem do zarządzania stanem. `setState` zostaje tylko dla stanu lokalnego jednego widgetu, np. kontrolera pola tekstowego. Obowiązują też dwie zasady z części 1: **żadnych tekstów na sztywno** (wszystko z plików ARB, każdy ekran po polsku i po angielsku) i **żadnych kolorów ani stylów na sztywno** (wszystko z motywu, każdy ekran w trybie jasnym i ciemnym).

### Środowisko

- Przykłady sprawdzono na macOS (Apple Silicon) z **Flutterem 3.50.2** (Dart 3.14.2) z Homebrew: w Chrome i jako aplikację macOS. Każdy przykład ma testy. Tekst pokazuje te, które czegoś uczą, a z pozostałych podaje tylko wynik, więc `flutter test` może u ciebie zgłosić mniej testów niż w przykładowych wyjściach. Zrzuty ekranu pochodzą z prawdziwych buildów webowych. Zrzuty z działów 2 i 4 powstały przy działającym serwerze tablicy zadań.
- Wersje pakietów: `flutter_riverpod` 3.5.0, `riverpod_annotation` 4.0.8, `riverpod_generator` 4.0.10, `riverpod_lint` 3.2.0, `freezed` 4.0.3, `go_router` 18.2.0, `shared_preferences` 2.5.6, `drift` 2.36.0 z `drift_flutter` 0.3.1. Tam, gdzie Riverpod 3 zachowuje się inaczej niż opisuje jego dokumentacja albo wcześniejsza wersja, moduły podają miejsce w źródłach i test, który to pokazuje.
- Material Design jest od Fluttera 3.47 osobnym pakietem `material_ui` (`import 'package:material_ui/material_ui.dart';`), tak jak w części 1.
- **Dział 2 i projekt potrzebują serwera** tablicy zadań z backendu w Darcie (pakiety `taskboard_shared` i `taskboard_server`). Gotowy workspace z tym serwerem leży w katalogu [serwer/](serwer/README.md), więc nie musisz wcześniej przechodzić backendu. Do jego uruchomienia potrzebny jest Flutter (sam Dart nie wystarczy), bo workspace zawiera też aplikację `taskboard_app`. Aplikacja `tablica` powstaje jako kolejny pakiet w jego workspace i korzysta ze wspólnego pakietu z modelami, klientem API i obserwatorem kanału na żywo. Moduł 2.1 pokazuje, jak uruchomić serwer, a moduł 2.2, jak założyć konta klientem CLI.
- Linuksa traktujemy jako pełnoprawną platformę docelową. Tam, gdzie zachowanie różni się między platformami (miejsce zapisu preferencji i bazy, przechowywanie tokenów), moduły mówią o tym w ramkach „Na desktopie”. Build linuksowy (`flutter build linux`, x86_64, wersja wydawnicza) przykładu z projektu `stan` i aplikacji `tablica` sprawdzono w kontenerze Debiana uruchomionym przez Podman. Aplikacje uruchomiono tam na wirtualnym ekranie (Xvfb): `tablica` połączyła się z serwerem uruchomionym w tym samym kontenerze, odtworzyła sesję z preferencji, pokazała projekty i zadania, otworzyła kanał WebSocket, a preferencje i bazę zapisała w `~/.local/share/pl.tutorial.tablica/`.
- Narzędzia pomocnicze: np. `jq` dla skryptu konfiguracji HTTPS.

### Jak korzystać

1. Sprawdź instalację: `flutter --version` (wymagany Flutter 3.50 lub nowszy) i `flutter doctor`.
2. Przejdź moduł 0.2. Tworzysz w nim projekt `stan`, w którym rosną przykłady z działu 1: każdy moduł ma własny katalog `lib/mX_Y/`, a każdy przykład uruchamiasz osobno:
   ```console
   $ flutter run -d chrome -t lib/m1_1/licznik.dart
   $ flutter run -d macos -t lib/m1_1/licznik.dart
   ```
   Język i motyw możesz wymusić: `--dart-define=JEZYK=en`, `--dart-define=MOTYW=ciemny`.
3. Od modułu 1.2 część plików powstaje z generatora. Po zmianie adnotacji uruchom `dart run build_runner build` (albo zostaw włączone `dart run build_runner watch`).
4. W dziale 2 pracujesz w jednej rosnącej aplikacji `tablica` (`taskboard/packages/tablica`). Moduły zmieniają jej pliki: nowe pokazują w całości, zmienione jako diff, a pełną wersję po zmianach w rozwijanym bloku pod nim.
5. Bloki zaczynające się od `// plik: …` zapisuj pod podaną ścieżką, a wpisy z bloków „Dopisz do `lib/l10n/app_pl.arb`” dopisuj do obu plików tłumaczeń.
6. Rób ćwiczenia, zanim zajrzysz do rozwiązań. Projekt 4.1 to w całości ćwiczenie z rozwiązaniami referencyjnymi.

#### Konwencje

| Oznaczenie | Znaczenie |
|------------|-----------|
| **Ściągawka** | Na końcu modułu, przed podsumowaniem: najważniejsze pojęcia, API i decyzje w jednej tabeli |
| **Pełny plik** | Długie pliki pokazujemy najpierw we fragmentach z objaśnieniem, a w całości w rozwijanym bloku pod nimi |
| blok `diff` | Zmiany w pliku znanym z wcześniejszego modułu: linie z `+` dochodzą, z `-` znikają, reszta to kontekst |
| **Pułapka** | Miejsce, w którym łatwo o błąd, zwykle znalezione podczas pisania i sprawdzania tej części, z dosłownym komunikatem |
| **Na desktopie** / **Na webie** | Różnice między platformami |
| `// plik: lib/...` | Pełny plik: zapisz go pod tą ścieżką. Samej linii z etykietą nie przepisuj |
| `// ❌ BŁĄD KOMPILACJI` | Kod celowo niepoprawny, z dosłownym komunikatem analizatora |
| `// Oczekiwane wyjście:` | Dokładnie to, co wypisze program |

### 0. Start
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 0.1 | [Riverpod w pigułce](02-riverpod/00-start/01-riverpod-w-pigulce.md) | beginner | Problem stanu współdzielonego, mapa pojęć: provider, `ref`, kontener, rodzaje providerów; co zmienił Riverpod 3. |
| 0.2 | [Projekt stan krok po kroku](02-riverpod/00-start/02-projekt.md) | beginner | Projekt `stan`, pakiety i ich role, tłumaczenia i motyw, `ProviderScope`, pierwsze uruchomienie `build_runner`, pierwszy test. |

### 1. Podstawy Riverpoda
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 1.1 | [Provider i ref: watch, read, listen](02-riverpod/01-podstawy/01-provider-i-ref.md) | beginner | `Provider`, `ConsumerWidget`, zależności między providerami, `select`, `ref.listen` i SnackBar, trzy typowe błędy. |
| 1.2 | [Notifier i niezmienny stan z freezed](02-riverpod/01-podstawy/02-notifier-freezed.md) | beginner | `Notifier`, dlaczego mutacja w miejscu nie przebudowuje UI, `freezed` i JSON, unie wyników, providery pochodne. |
| 1.3 | [Dane asynchroniczne: FutureProvider, AsyncNotifier i AsyncValue](02-riverpod/01-podstawy/03-async-notifier.md) | intermediate | Ładowanie, błąd i dane, odświeżanie ze starymi danymi, automatyczne ponawianie w Riverpodzie 3, `ref.mounted`. |
| 1.4 | [Rodziny i cykl życia: family, autoDispose, keepAlive](02-riverpod/01-podstawy/04-rodziny-cykl-zycia.md) | intermediate | Providery z argumentem, sprzątanie stanu, `onDispose`/`onCancel`/`onResume`, pamięć podręczna z czasem wygaśnięcia. |
| 1.5 | [Generator providerów: @riverpod i riverpod_lint](02-riverpod/01-podstawy/05-generator.md) | intermediate | `@riverpod` dla funkcji i klas, różnice względem zapisu ręcznego (m.in. `autoDispose` i hot reload), `riverpod_lint`. |

### 2. Aplikacja z serwerem
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 2.1 | [Warstwy aplikacji i providery infrastruktury](02-riverpod/02-aplikacja/01-warstwy.md) | intermediate | Aplikacja `tablica` w workspace backendu, warstwy dane/domena/UI, repozytoria jako providery, dwie warstwy ponawiania, CORS, podmiana w testach. |
| 2.2 | [Klient REST: logowanie, projekty i zadania](02-riverpod/02-aplikacja/02-klient-rest.md) | intermediate | Konta z CLI, logowanie, lista projektów, zadania ze stronicowaniem, dodawanie i zmiany z wersją (409), testy na atrapie serwera. |
| 2.3 | [Sesja: trwałe tokeny, wygasanie i router](02-riverpod/02-aplikacja/03-sesja.md) | intermediate | Sesja jako provider, gdzie trzymać tokeny na macOS, Linuksie i webie, odświeżanie, `go_router` z przekierowaniem zależnym od sesji. |
| 2.4 | [Błędy, ponawianie i idempotencja](02-riverpod/02-aplikacja/04-bledy.md) | intermediate | Problem Details na teksty z ARB, 422 przy polu formularza, klucz idempotencji, 426 i ekran aktualizacji, 429. |
| 2.5 | [Praca bez sieci: lokalna baza i synchronizacja](02-riverpod/02-aplikacja/05-offline.md) | advanced | `drift` na desktopie i w przeglądarce (Wasm), lokalna kopia zadań, kolejka zmian, synchronizacja przez dziennik zmian serwera. |
| 2.6 | [Na żywo: kanał WebSocket w providerze](02-riverpod/02-aplikacja/06-na-zywo.md) | advanced | Obserwator kanału jako `StreamProvider`, zmiany innych użytkowników bez odświeżania, ponowne łączenie, wstrzymany ekran. |
| 2.7 | [Ustawienia: język i motyw jako providery](02-riverpod/02-aplikacja/07-ustawienia.md) | intermediate | Zmiana w locie, zapamiętanie wyboru, tryb „jak w systemie”, wartości z uruchomienia, start bez mignięcia. |

### 3. Testy
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 3.1 | [Testy providerów](02-riverpod/03-testy/01-testy-providerow.md) | advanced | `ProviderContainer.test`, nadpisania i atrapy, historia stanów, czas w testach (`fake_async`), sprzątanie `autoDispose`. |
| 3.2 | [Testy widgetów ze stanem](02-riverpod/03-testy/02-testy-widgetow.md) | advanced | `ProviderScope` w teście, start pod adresem `go_router`, język i motyw, stany ładowania i błędu, dostępność. |

### 4. Projekt
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 4.1 | [Projekt: dokończ klienta tablicy](02-riverpod/04-projekt/01-klient-tablicy.md) | advanced | Szczegóły i edycja zadania, członkowie projektu z rolami, lista ze szczegółami na szerokim oknie, kopie per użytkownik, HTTPS i wersje wydawnicze. |

## Część 3. Języki i motywy

Dla osób, które znają podstawy Fluttera i Riverpoda (np. z części [Flutter od podstaw](README.md#część-1-flutter-od-podstaw) i [Stan aplikacji z Riverpodem](README.md#część-2-stan-aplikacji-z-riverpodem)) i chcą rozwijać aplikację w wielu językach i wyglądach, a nie tylko w dwóch. Dział 1 zajmuje się językami: jak Flutter wybiera język, pliki ARB z liczbą mnogą i `select`, daty i liczby z regionem, przełączanie języka w trakcie działania, arabski i pismo od prawej do lewej, specyfika przeglądarki, proces tłumaczenia z kontrolą plików i pseudolokalizacją oraz tłumaczenia pobierane z serwera. Dział 2 zajmuje się motywami: budowa motywu Material 3, tokeny projektowe przez `ThemeExtension`, animowana zmiana motywu, kolor akcentu wybierany przez użytkownika, skórki wczytywane z pliku, dostępność wyglądu i testy golden. Tę część kończy projekt: ekran ustawień w kliencie tablicy zadań z części 2.

**Urządzenia mobilne i Windows są świadomie pominięte.** Przykłady, uwagi o platformach i zrzuty dotyczą macOS, Linuksa i przeglądarki.

Obowiązują zasady całego tutorialu: **żadnych tekstów na sztywno** (wszystko z plików ARB) i **żadnych kolorów ani stylów na sztywno** (wszystko z motywu). Riverpod jest jedynym narzędziem do zarządzania stanem.

### Środowisko

- Przykłady sprawdzono na macOS (Apple Silicon) z **Flutterem 3.50.2** (Dart 3.14.2) z Homebrew: w Chrome i jako aplikację macOS. Każdy przykład ma testy, ale tekst pokazuje tylko część z nich, więc `flutter test` może zgłosić u ciebie mniej testów niż w cytowanych wynikach. Zrzuty ekranu pochodzą z prawdziwych buildów webowych. Zrzuty z projektu 3.1 powstały przy działającym serwerze tablicy zadań.
- Wersje pakietów: `material_ui` 1.14.0, `intl` 0.20.3, `flutter_riverpod` 3.5.0, `riverpod_annotation` 4.0.8, `riverpod_generator` 4.0.10, `shared_preferences` 2.5.6, `go_router` 18.2.1, `http` 1.7, `material_color_utilities` 0.13.0. Tam, gdzie Flutter, `intl` albo generator `gen-l10n` zachowują się inaczej, niż sugeruje dokumentacja, moduły podają miejsce w źródłach.
- Linuksa traktujemy jako pełnoprawną platformę docelową. Tam, gdzie platformy się różnią (skąd biorą listę języków, czy zgłaszają skalę tekstu i wysoki kontrast, czy przekazują kolor akcentu), moduły mówią, co robi kod silnika Fluttera na każdej z nich. Sprawdzono to w kontenerze Debiana uruchomionym przez Podman: wszystkie testy obu projektów przechodzą także na Linuksie, testy golden z obrazami wygenerowanymi w kontenerze (moduł 2.7 pokazuje, jak zbudować taki obraz), a wersje wydawnicze (`flutter build linux`, x86_64) przykładu z arabskim i aplikacji `tablica` uruchomione na wirtualnym ekranie (Xvfb) pokazały poprawny układ od prawej do lewej; `tablica` z `LANG=ar_EG.UTF-8` sama wybrała arabski.
- **Tłumaczenie arabskie jest przykładowe.** Przygotowano je na potrzeby tutorialu (współczesny arabski standardowy) i nie przeszło korekty osoby, dla której arabski jest językiem ojczystym. Do pokazania mechanizmów (pismo od prawej do lewej, sześć form liczby mnogiej, cyfry) wystarcza, ale nie kopiuj go do prawdziwej aplikacji bez sprawdzenia.
- Narzędzia pomocnicze: np. Python dla skryptów i Podman dla kontenera z testami golden.

### Jak korzystać

1. Sprawdź instalację: `flutter --version` (wymagany Flutter 3.50 lub nowszy) i `flutter doctor`.
2. Przejdź moduł 0.2. Tworzysz w nim projekt `jezyki_i_motywy`, w którym rosną przykłady z działów 1 i 2: każdy moduł ma własny katalog `lib/mX_Y/`, a każdy przykład uruchamiasz osobno:
   ```console
   $ flutter run -d chrome -t lib/m1_1/wybor.dart
   $ flutter run -d macos -t lib/m1_1/wybor.dart
   ```
   Język i motyw możesz wymusić: `--dart-define=JEZYK=en`, `--dart-define=MOTYW=ciemny`. Od modułu 1.7 każdy przykład uruchomisz też w pseudolokalizacji: `--dart-define=PSEUDO=true`.
3. Po każdej zmianie plików ARB uruchom `flutter gen-l10n`, a od modułu 1.7 także `dart run tool/generuj_pseudo.dart`. Od modułu 1.4 część plików powstaje z generatora Riverpoda: `dart run build_runner build`. Całą kontrolę projektu (teksty, analiza, testy, goldeny) robi `sh tool/ci.sh`.
4. Moduły zmieniają także pliki wspólne projektu (`lib/wspolne/`, `l10n.yaml`, pliki ARB). Nowe pliki pokazują w całości, zmienione jako diff, a pełną wersję po zmianach w rozwijanym bloku pod nim.
5. Bloki zaczynające się od `// plik: …` zapisuj pod podaną ścieżką, a wpisy z bloków „Dopisz do `lib/l10n/app_pl.arb`” dopisuj do wszystkich plików tłumaczeń (od modułu 1.5 także do `app_ar.arb`).
6. Projekt 3.1 rozwija aplikację `tablica` z części 2 (stan po jej module 4.1) i potrzebuje [serwera tablicy zadań](serwer/README.md).
7. Rób ćwiczenia, zanim zajrzysz do rozwiązań. Projekt 3.1 to w całości ćwiczenie z rozwiązaniami referencyjnymi.

#### Konwencje

| Oznaczenie | Znaczenie |
|------------|-----------|
| **Ściągawka** | Na końcu modułu, przed podsumowaniem: najważniejsze pojęcia, API i decyzje w jednej tabeli |
| **Pełny plik** | Długie pliki pokazujemy najpierw we fragmentach z objaśnieniem, a w całości w rozwijanym bloku pod nimi |
| blok `diff` | Zmiany w pliku znanym z wcześniejszego modułu: linie z `+` dochodzą, z `-` znikają, reszta to kontekst |
| **Pułapka** | Miejsce, w którym łatwo o błąd, zwykle znalezione podczas pisania i sprawdzania tej części, z dosłownym komunikatem |
| **Na desktopie** / **Na webie** | Różnice między platformami |
| `// plik: lib/...` | Pełny plik: zapisz go pod tą ścieżką. Samej linii z etykietą nie przepisuj |
| `// ❌ BŁĄD KOMPILACJI` | Kod celowo niepoprawny, z dosłownym komunikatem analizatora albo generatora |
| `// Oczekiwane wyjście:` | Dokładnie to, co wypisze program |
| `\u200F`, `\u2068` | Niewidoczne znaki sterujące kierunkiem pisma zawsze zapisujemy jawnie, nigdy wklejone |

### 0. Start
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 0.1 | [Języki i motywy w pigułce](03-jezyki-i-motywy/00-start/01-w-pigulce.md) | beginner | Internacjonalizacja i lokalizacja, `Locale` (język, skrypt, region), ICU MessageFormat, droga tekstu od ARB do ekranu, części motywu. |
| 0.2 | [Projekt jezyki_i_motywy](03-jezyki-i-motywy/00-start/02-projekt.md) | beginner | Projekt, `l10n.yaml`, rama przykładów z wymuszaniem języka i motywu, pierwsze teksty i test. |

### 1. Języki
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 1.1 | [Jak Flutter wybiera język](03-jezyki-i-motywy/01-jezyki/01-wybor-jezyka.md) | intermediate | Lista języków z systemu i przeglądarki, dopasowanie do obsługiwanych, język zapasowy, region a tłumaczenia. |
| 1.2 | [ARB w praktyce](03-jezyki-i-motywy/01-jezyki/02-arb.md) | intermediate | Parametry z typami, liczba mnoga po polsku, `select`, zagnieżdżanie, opisy dla tłumacza, błędy generatora i te, których nie zgłasza. |
| 1.3 | [Daty, liczby i tekst w języku użytkownika](03-jezyki-i-motywy/01-jezyki/03-formaty.md) | intermediate | Formaty z regionem, czas względny, zegar 12/24 h, strefy czasowe, waluty, sortowanie po polsku, wielkie litery. |
| 1.4 | [Przełączanie języka w trakcie działania](03-jezyki-i-motywy/01-jezyki/04-przelaczanie.md) | intermediate | „Jak w systemie” kontra wybrany, zmiana języka systemu w trakcie działania, co się przebudowuje, `Intl.defaultLocale`. |
| 1.5 | [Arabski: pismo od prawej do lewej](03-jezyki-i-motywy/01-jezyki/05-rtl.md) | intermediate | `Directionality`, odstępy i wyrównania kierunkowe, ikony, cyfry, sześć form liczby mnogiej, izolacja tekstu mieszanego. |
| 1.6 | [Języki na webie](03-jezyki-i-motywy/01-jezyki/06-web.md) | intermediate | `<html lang>`, język w adresie, opóźnione ładowanie tłumaczeń, czcionki innych pism i praca bez internetu. |
| 1.7 | [Proces tłumaczenia](03-jezyki-i-motywy/01-jezyki/07-proces.md) | intermediate | Brakujące tłumaczenia, wymagane opisy, własny skrypt sprawdzający pliki ARB, pseudolokalizacja, kontrola w CI. |
| 1.8 | [Tłumaczenia z serwera](03-jezyki-i-motywy/01-jezyki/08-z-serwera.md) | advanced | `MessageFormat` w czasie działania, własny delegat z wczytywaniem, pamięć podręczna, wersje i powrót do tekstów wbudowanych. |

### 2. Motywy
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 2.1 | [Anatomia motywu](03-jezyki-i-motywy/02-motywy/01-anatomia.md) | intermediate | Role palety, warianty `fromSeed` i poziom kontrastu, `TextTheme` i jego geometria, skąd komponenty biorą domyślne wartości. |
| 2.2 | [Tokeny projektowe](03-jezyki-i-motywy/02-motywy/02-tokeny.md) | intermediate | `ThemeExtension` z kolorami statusów, odstępami i promieniami, harmonizacja z paletą, test braku kolorów na sztywno. |
| 2.3 | [Animacja zmiany motywu](03-jezyki-i-motywy/02-motywy/03-animacja.md) | intermediate | `AnimatedTheme` w `MaterialApp`, `lerp` własnych tokenów, co się animuje, a co przeskakuje, ograniczenie ruchu. |
| 2.4 | [Kolor akcentu wybierany przez użytkownika](03-jezyki-i-motywy/02-motywy/04-akcent.md) | intermediate | Paleta i własny kolor, warianty i kontrast, ostrzeżenie o słabej czytelności, akcent systemu na każdej platformie. |
| 2.5 | [Skórki z pliku](03-jezyki-i-motywy/02-motywy/05-skorki.md) | advanced | Skórka jako zestaw tokenów i motywów komponentów, JSON z walidacją, wczytywanie z zasobów i spod adresu. |
| 2.6 | [Dostępność wyglądu](03-jezyki-i-motywy/02-motywy/06-dostepnosc.md) | intermediate | Powiększony tekst, wysoki kontrast, pogrubienie, cele kliknięcia, widoczny fokus, testy z wytycznymi dostępności. |
| 2.7 | [Testy golden](03-jezyki-i-motywy/02-motywy/07-golden.md) | advanced | Macierz języków, motywów i skórek, prawdziwe czcionki w testach, różnice między systemami, goldeny w CI. |

### 3. Projekt
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 3.1 | [Projekt: ustawienia tablicy](03-jezyki-i-motywy/03-projekt/01-ustawienia-tablicy.md) | advanced | Klient tablicy po arabsku, ekran ustawień z akcentem, skórką i dostępnością, kontrola tekstów i macierz goldenów. |

## Część 4. Flutter na desktopie: macOS i Linux

Dla osób, które znają podstawy Fluttera, Riverpoda oraz języków i motywów (np. z części [Flutter od podstaw](README.md#część-1-flutter-od-podstaw), [Stan aplikacji z Riverpodem](README.md#część-2-stan-aplikacji-z-riverpodem) i [Języki i motywy we Flutterze](README.md#część-3-języki-i-motywy)) i chcą, żeby ich aplikacja zachowywała się jak program na komputer, a nie jak powiększony telefon.

- **Dział 1, okno i obsługa:** rozmiar i położenie okna, zamykanie z pytaniem o niezapisane zmiany, menu natywne i w oknie, skróty klawiszowe, mysz i touchpad, przeciąganie i upuszczanie plików.
- **Dział 2, dane:** okna otwierania i zapisu plików w piaskownicy macOS, miejsca na dane aplikacji, sesja i jedna instancja, ikona w zasobniku i to, co dziś da się zrobić z wieloma oknami.
- **Dział 3, kod natywny:** kanały platformowe w Swifcie i C (ręcznie i przez Pigeona) oraz biblioteka C przez FFI, budowana hookiem.
- **Dział 4, dystrybucja:** podpis, `.dmg` i Gatekeeper na macOS; bundle, `.deb`, AppImage i Flatpak na Linuksie; ciągła integracja jednym skryptem lokalnie i w GitHub Actions.

Tę część kończy projekt: klient tablicy zadań z poprzednich części jako natywna aplikacja desktopowa.

**Windows, urządzenia mobilne i web są świadomie pominięte.** Przykłady, uwagi o platformach i zrzuty dotyczą macOS i Linuksa.

Obowiązują zasady całego tutorialu:
- **żadnych tekstów na sztywno**: wszystkie teksty, także w menu i zasobniku, pochodzą z plików ARB, po polsku i angielsku;
- **żadnych kolorów ani stylów na sztywno**: wszystko pochodzi z motywu;
- **Riverpod jest jedynym narzędziem do zarządzania stanem.**

### Środowisko

- **System i Flutter:** przykłady sprawdzono na macOS (Apple Silicon) z **Flutterem 3.50.2** (Dart 3.14.2) z Homebrew.
- **Testy i zrzuty:** każdy przykład ma testy, a zrzuty ekranu pochodzą z uruchomionych aplikacji. Każdy zrzut obejmuje tylko okno aplikacji.
- **Linux:** to platforma docelowa na równi z macOS. Sprawdzono go w kontenerach Debiana 12 uruchomionych przez Podman:
  - budowanie (arm64, a raz także x86_64);
  - uruchamianie na wirtualnym ekranie (Xvfb) z menedżerem okien;
  - prawdziwe przeciąganie plików z innego programu;
  - ikonę w panelu Xfce;
  - instalację paczki `.deb` w czystym systemie.

  Tam, gdzie platformy się różnią, moduły mówią, co robi kod silnika Fluttera albo wtyczki na każdej z nich, i podają miejsce w źródłach.
- **Wersje pakietów:**
  - `material_ui` 1.14.0, `flutter_riverpod` 3.5.0, `intl` 0.20.3, `shared_preferences` 2.5.6;
  - `window_manager` 0.7.2, `desktop_drop` 0.8.4, `file_selector` 1.1.0, `path_provider` 2.1.7, `tray_manager` 0.9.2;
  - `pigeon` 31.1.0, `native_toolchain_c` 0.19.7.

  Moduł 1.5 wyjaśnia, dlaczego `desktop_drop` jest w wersji 0.8, a nie najnowszej.
- **Czego nie sprawdzono:**
  - podpisu Developer ID i notaryzacji u Apple;
  - budowania Flatpaka;
  - prawdziwego GNOME, KDE i Waylanda;
  - działań, które na macOS wymagają prawdziwej myszy, np. upuszczenia pliku z Findera.

  Moduły opisują je według dokumentacji i oznaczają jako **niesprawdzone**.
- **Narzędzia pomocnicze:** Python, ImageMagick i `actionlint`.

### Jak korzystać

1. Sprawdź instalację: `flutter --version` (wymagany Flutter 3.50 lub nowszy) i `flutter doctor`. Na macOS potrzebujesz Xcode, a na Linuksie pakietów wymienionych w module 0.2.
2. Przejdź moduł 0.2. Tworzysz w nim projekt `pulpit`, w którym rosną przykłady z działów 1–4. Każdy moduł ma własny katalog `lib/mX_Y/`, a każdy przykład uruchamiasz osobno:
   ```console
   $ flutter run -d macos -t lib/m1_1/okno.dart
   $ flutter run -d linux -t lib/m1_1/okno.dart
   ```
   Język i motyw możesz wymusić: `--dart-define=JEZYK=en`, `--dart-define=MOTYW=ciemny`.
3. Po każdej zmianie plików ARB uruchom `flutter gen-l10n`. Od modułu 1.1 część plików powstaje z generatora Riverpoda: `dart run build_runner build`. Całą kontrolę projektu (teksty, generator, formatowanie, analiza, testy, a na życzenie build i paczka) robi od modułu 4.3 `tool/ci.sh`.
4. Moduły zmieniają także pliki wspólne projektu oraz kod natywny w `macos/` i `linux/`. Nowe pliki są pokazane w całości. Zmienione są pokazane jako diff, a pełna wersja po zmianach jest w rozwijanym bloku pod nim.
5. Bloki zaczynające się od `// plik: …` (albo `# plik: …`) zapisuj pod podaną ścieżką. Wpisy z bloków „Dopisz do `lib/l10n/app_pl.arb`” dopisuj do obu plików tłumaczeń.
6. Projekt 5.1 rozwija aplikację `tablica` z części 3 (stan po jej module 3.1). Potrzebuje [serwera tablicy zadań](serwer/README.md).
7. Rób ćwiczenia, zanim zajrzysz do rozwiązań. Projekt 5.1 to w całości ćwiczenie z rozwiązaniami referencyjnymi.

#### Konwencje

| Oznaczenie | Znaczenie |
|------------|-----------|
| **Ściągawka** | Na końcu modułu, przed podsumowaniem: najważniejsze pojęcia, API i decyzje w jednej tabeli |
| **Pełny plik** | Długie pliki pokazujemy najpierw we fragmentach z objaśnieniem, a w całości w rozwijanym bloku pod nimi |
| blok `diff` | Zmiany w pliku znanym z wcześniejszego modułu: linie z `+` dochodzą, z `-` znikają, reszta to kontekst |
| **Pułapka** | Miejsce, w którym łatwo o błąd, zwykle znalezione podczas pisania i sprawdzania tej części, z dosłownym komunikatem |
| **Na macOS** / **Na Linuksie** | Różnice między platformami |
| **Niesprawdzone** | Opis według dokumentacji, którego w tej części nie dało się uruchomić |
| `// plik: lib/...` | Pełny plik: zapisz go pod tą ścieżką. Samej linii z etykietą nie przepisuj |
| `// ❌ BŁĄD KOMPILACJI` | Kod celowo niepoprawny, z dosłownym komunikatem analizatora albo kompilatora |
| `// Oczekiwane wyjście:` | Dokładnie to, co wypisze program |

### 0. Start
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 0.1 | [Aplikacja desktopowa Fluttera w pigułce](04-desktop/00-start/01-w-pigulce.md) | beginner | Embedder na macOS i Linuksie, proces i wątki, co jest w `macos/` i `linux/`, co robi Dart, a co kod natywny. |
| 0.2 | [Projekt pulpit](04-desktop/00-start/02-projekt.md) | beginner | Projekt, uruchamianie na macOS, build linuksowy i potrzebne pakiety systemowe, pierwszy test. |

### 1. Okno i obsługa
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 1.1 | [Okno](04-desktop/01-okno/01-okno.md) | intermediate | Rozmiar startowy i minimalny, tytuł, położenie i pełny ekran z Darta i z kodu natywnego, zapamiętywanie stanu okna, zamykanie z pytaniem o niezapisane zmiany. |
| 1.2 | [Menu](04-desktop/01-okno/02-menu.md) | intermediate | `PlatformMenuBar` na macOS i menu w oknie na Linuksie, menu aplikacji, tłumaczenie menu, pozycje wyłączone i zaznaczone. |
| 1.3 | [Skróty klawiszowe](04-desktop/01-okno/03-skroty.md) | intermediate | `Shortcuts`, `Actions` i `Intent`, Cmd na macOS i Ctrl na Linuksie w jednym kodzie, konflikty z polami tekstowymi, fokus. |
| 1.4 | [Mysz i touchpad](04-desktop/01-okno/04-mysz.md) | intermediate | Najechanie i kursory, menu pod prawym przyciskiem, zaznaczanie i kopiowanie, kółko, gesty touchpada, przeciągany podział okna. |
| 1.5 | [Przeciągnij i upuść](04-desktop/01-okno/05-przeciagnij.md) | intermediate | `Draggable` i zmiana kolejności na liście, pliki upuszczane z Findera i menedżera plików, czego Flutter sam nie umie. |

### 2. Dane
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 2.1 | [Pliki](04-desktop/02-dane/01-pliki.md) | intermediate | `file_selector`, piaskownica macOS i uprawnienia w wersji Debug i Release, kodowanie i końce linii, zapis atomowy, lista ostatnich plików. |
| 2.2 | [Dane lokalne](04-desktop/02-dane/02-dane-lokalne.md) | intermediate | Katalogi `path_provider` w piaskownicy i według XDG, gdzie fizycznie leżą preferencje, sesja z wersją i migracją, autozapis, jedna instancja. |
| 2.3 | [Zasobnik i okna](04-desktop/02-dane/03-zasobnik-okna.md) | intermediate | Ikona w pasku menu i zasobniku, przetłumaczone menu ikony, chowanie okna zamiast zamykania, stan wielu okien we Flutterze 3.50 i drugi widok w jednym oknie. |

### 3. Kod natywny
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 3.1 | [Kanały platformowe](04-desktop/03-natywne/01-kanaly.md) | advanced | `MethodChannel` i `EventChannel` w Swifcie i C, kolor akcentu systemu na żywo, zakładki z zakresem bezpieczeństwa przez Pigeona, testy kanałów. |
| 3.2 | [FFI i biblioteka C](04-desktop/03-natywne/02-ffi.md) | advanced | Biblioteka C budowana hookiem, wywołanie w osobnym isolacie, uczciwy pomiar, gdzie biblioteka trafia w `.app` i w bundlu, kiedy FFI, a kiedy kanał. |

### 4. Dystrybucja
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 4.1 | [Dystrybucja na macOS](04-desktop/04-dystrybucja/01-macos.md) | advanced | Build wydania, wersja i `Info.plist`, ikona, podpis i hardened runtime, `.dmg`, kwarantanna i Gatekeeper, notaryzacja. |
| 4.2 | [Dystrybucja na Linuksie](04-desktop/04-dystrybucja/02-linux.md) | advanced | Zawartość bundla i zależności, plik `.desktop` i ikona, paczka `.deb`, budowanie w kontenerze, arm64 i x86_64, Flatpak i AppImage. |
| 4.3 | [Ciągła integracja](04-desktop/04-dystrybucja/03-ci.md) | advanced | Jeden skrypt `tool/ci.sh` lokalnie i w kontenerze, workflow GitHub Actions dla macOS i dwóch architektur Linuksa, artefakty, podpis w CI. |

### 5. Projekt
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 5.1 | [Projekt: tablica na pulpicie](04-desktop/05-projekt/01-tablica-na-pulpicie.md) | advanced | Klient tablicy zadań jako aplikacja desktopowa: menu i skróty zależne od ekranu, stan okna, liczba zadań na dziś w zasobniku, pliki upuszczane jako załączniki, paczki `.dmg` i `.deb`. |

## Część 5. Flutter w przeglądarce

Dla osób, które znają podstawy Fluttera, Riverpoda, języków i motywów oraz Fluttera na desktopie (np. z części [Flutter od podstaw](README.md#część-1-flutter-od-podstaw), [Stan aplikacji z Riverpodem](README.md#część-2-stan-aplikacji-z-riverpodem), [Języki i motywy we Flutterze](README.md#część-3-języki-i-motywy) i [Flutter na desktopie](README.md#część-4-flutter-na-desktopie-macos-i-linux)). Pokazuje, co zmienia się, gdy ta sama aplikacja działa w przeglądarce: co przeglądarka pobiera i uruchamia, jak wygląda adres, jak rozmawiać z JavaScriptem, siecią i magazynami przeglądarki oraz jak wystawić aplikację na serwerze.

- **Dział 1, przeglądarka:** build JavaScript i WebAssembly, ich rozmiary i czas startu, adresy z prawdziwą ścieżką, Wstecz i odświeżanie, tytuł karty, zachowanie przeglądarki i ograniczenia w SEO.
- **Dział 2, interop:** `dart:js_interop` i `package:web` zamiast kanałów i FFI, elementy HTML w drzewie widżetów, Flutter osadzony w istniejącej stronie, CORS, ciasteczka i WebSocket, `localStorage`, IndexedDB i `drift` w przeglądarce.
- **Dział 3, wdrożenie:** ekran ładowania, odroczone ładowanie kodu, PWA z własnym service workerem i pracą bez sieci, serwer z kompresją, pamięcią podręczną i CSP, ciągła integracja.

Tę część kończy projekt: klient tablicy zadań z poprzednich części działający w przeglądarce, z adresami do dzielenia się, jednym originem dla aplikacji i API oraz pracą bez sieci. Ten sam projekt dalej buduje się jako aplikacja na macOS.

**Jedyną przeglądarką w tej części jest Google Chrome.** Safari, Firefoksa i Edge nie testowano. Tam, gdzie znana z dokumentacji różnica jest istotna, moduł zaznacza ją jednym zdaniem jako niesprawdzoną.

Obowiązują zasady całego tutorialu:
- **żadnych tekstów na sztywno**: wszystkie teksty, także tytuł karty, ekran ładowania i manifest aplikacji, pochodzą z plików ARB, po polsku i angielsku;
- **żadnych kolorów ani stylów na sztywno**: wszystko pochodzi z motywu, także kolory w manifeście, pilnowane testem;
- **Riverpod jest jedynym narzędziem do zarządzania stanem.**

### Środowisko

- **System, Flutter i przeglądarka:** przykłady sprawdzono na macOS (Apple Silicon) z **Flutterem 3.50.2** (Dart 3.14.2) z Homebrew i z **Google Chrome 159**.
- **Testy, pomiary i zrzuty:** każdy przykład ma testy w maszynie wirtualnej Darta albo w Chrome (`flutter test --platform chrome`). Rozmiary, czasy startu i nagłówki HTTP zmierzono w Chrome sterowanym przez protokół DevTools (Puppeteer). Zrzuty pokazują tylko zawartość strony.
- **Wersje pakietów:**
  - `material_ui` 1.14.0, `flutter_riverpod` 3.5.0, `go_router` 18.2.1, `intl` 0.20.3, `shared_preferences` 2.5.6;
  - `web` 1.1.2, `url_launcher` 6.3.3, `http` 1.7.0, `web_socket_channel` 3.0.3, `drift` 2.36.0;
  - do serwera: `shelf` 1.4.3, `shelf_static` 1.2.1.
- **Czego nie sprawdzono:**
  - Safari, Firefoksa i Edge;
  - wdrożenia na prawdziwy serwer z HTTPS (wszystko działa na `localhost`);
  - workflow CI na prawdziwym GitHubie;
  - okna instalacji PWA i decyzji Chrome o trwałym przechowywaniu danych (`persist()`) poza trybem headless.

  Moduły opisują je według dokumentacji i źródeł i wyraźnie oznaczają jako **niesprawdzone**.
- **Narzędzia pomocnicze:** Python i Node.

### Jak korzystać

1. Sprawdź instalację: `flutter --version` (wymagany Flutter 3.50 lub nowszy), `flutter doctor` i Chrome w systemie.
2. Przejdź moduł 0.2. Tworzysz w nim projekt `strona` (strona z przepisami), w którym rosną przykłady z działów 1–3. Każdy moduł ma własny katalog `lib/mX_Y/`, a każdy przykład uruchamiasz osobno:
   ```console
   $ flutter run -d chrome -t lib/m1_2/adresy.dart
   $ flutter run -d web-server --web-port 8000 -t lib/m1_2/adresy.dart
   ```
   Język i motyw możesz wymusić: `--dart-define=JEZYK=en`, `--dart-define=MOTYW=ciemny`. Na macOS nie używaj portu 5000: zajmuje go odbiornik AirPlay (moduł 0.2).
3. Po każdej zmianie plików ARB uruchom `flutter gen-l10n`. Część plików powstaje z generatora Riverpoda i `drift`: `dart run build_runner build`. Testy w maszynie wirtualnej i w Chrome uruchamia po kolei `tool/testy.sh`, a od modułu 3.2 całą kontrolę projektu robi `tool/ci.sh`.
4. Moduły zmieniają także pliki wspólne projektu oraz pliki w `web/` (`index.html`, `flutter_bootstrap.js`, `manifest.json`, `sw.js`). Nowe pliki są pokazane w całości. Przy zmienionych widzisz diff, a pełna wersja po zmianach jest w rozwijanym bloku pod nim.
5. Bloki zaczynające się od `// plik: …` (albo `<!-- plik: … -->`) zapisuj pod podaną ścieżką. Wpisy z bloków „Dopisz do `lib/l10n/app_pl.arb`” dopisuj do obu plików tłumaczeń.
6. Moduł 2.3 i projekt 4.1 potrzebują [serwera tablicy zadań](serwer/README.md). Projekt 4.1 rozwija aplikację `tablica` w stanie po [projekcie 5.1 części 4](04-desktop/05-projekt/01-tablica-na-pulpicie.md).
7. Rób ćwiczenia, zanim zajrzysz do rozwiązań. Projekt 4.1 to w całości ćwiczenie z rozwiązaniami referencyjnymi.

#### Konwencje

| Oznaczenie | Znaczenie |
|------------|-----------|
| **Ściągawka** | Na końcu modułu, przed podsumowaniem: najważniejsze pojęcia, API i decyzje w jednej tabeli |
| **Pełny plik** | Długie pliki pokazujemy najpierw we fragmentach z objaśnieniem, a w całości w rozwijanym bloku pod nimi |
| blok `diff` | Zmiany w pliku znanym z wcześniejszego modułu: linie z `+` dochodzą, z `-` znikają, reszta to kontekst |
| **Pułapka** | Miejsce, w którym łatwo o błąd, zwykle znalezione podczas pisania i sprawdzania tej części, z dosłownym komunikatem |
| **Na desktopie** | Czym to samo różni się w aplikacji desktopowej |
| **Niesprawdzone** | Opis według dokumentacji, którego w tej części nie dało się uruchomić |
| `// plik: lib/...` | Pełny plik: zapisz go pod tą ścieżką. Samej linii z etykietą nie przepisuj |
| `// ❌ BŁĄD KOMPILACJI` | Kod celowo niepoprawny, z dosłownym komunikatem analizatora albo kompilatora |

### 0. Start
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 0.1 | [Aplikacja webowa Fluttera w pigułce](05-web/00-start/01-w-pigulce.md) | beginner | Z czego składa się aplikacja w przeglądarce, start strony od `index.html` do pierwszej klatki, renderery CanvasKit i Skwasm, kompilatory dartdevc, dart2js i dart2wasm. |
| 0.2 | [Projekt strona](05-web/00-start/02-projekt.md) | beginner | Projekt tylko dla webu, `flutter run -d chrome` i `-d web-server`, hot reload, `flutter build web` i lokalny serwer, testy w maszynie wirtualnej i w Chrome. |

### 1. Przeglądarka
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 1.1 | [JavaScript czy WebAssembly](05-web/01-przegladarka/01-js-czy-wasm.md) | intermediate | Build z `--wasm`, rozmiary przed kompresją i po niej, wybór wariantu i powrót do JavaScriptu, pomiar startu i płynności, różnice w zachowaniu kodu. |
| 1.2 | [Adresy i zachowanie przeglądarki](05-web/01-przegladarka/02-adres.md) | intermediate | Ścieżka zamiast `#`, Wstecz, Dalej i odświeżenie, serwer oddający `index.html`, `--base-href`, tytuł karty, zaznaczanie tekstu, linki i SEO. |

### 2. Interop
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 2.1 | [JavaScript z Darta: dart:js_interop i package:web](05-web/02-interop/01-js-interop.md) | advanced | Czym na webie zastępuje się kanały i FFI, typy rozszerzeń i `@JS`, konwersje, schowek, `navigator.share`, `window.print`, `matchMedia`, testy w Chrome. |
| 2.2 | [Elementy HTML i Flutter osadzony w stronie](05-web/02-interop/02-html-i-osadzanie.md) | advanced | `HtmlElementView`, koszt elementu HTML i kliknięcia, które trafiają nie tam, Flutter w jednym elemencie istniejącej strony i w kilku widokach naraz. |
| 2.3 | [Sieć z przeglądarki](05-web/02-interop/03-siec.md) | advanced | Origin i witryna, CORS i preflight, ciasteczka `HttpOnly` i `SameSite` a tokeny, `package:http` w przeglądarce, WebSocket, co z odpowiedzi widzi Dart. |
| 2.4 | [Dane w przeglądarce](05-web/02-interop/04-dane.md) | advanced | Magazyny przeglądarki, co zapisuje `shared_preferences` w `localStorage`, `drift` w IndexedDB i OPFS, nagłówki COOP i COEP, limity, trwałość i czyszczenie danych. |

### 3. Wdrożenie
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 3.1 | [Rozmiar i start](05-web/03-wdrozenie/01-rozmiar-i-start.md) | advanced | Co przeglądarka pobiera przed pierwszą klatką, ekran ładowania, odroczone ładowanie kodu, `--dump-info`, ślady stosu z buildu wydania. |
| 3.2 | [PWA i serwer](05-web/03-wdrozenie/02-pwa-i-serwer.md) | advanced | Manifest z ARB i motywu, instalacja w Chrome, własny service worker i praca bez sieci, nazwy ze skrótem, serwer z kompresją, pamięcią podręczną i CSP, ciągła integracja. |

### 4. Projekt
| Nr | Moduł | Poziom | Opis |
|----|-------|--------|------|
| 4.1 | [Tablica w przeglądarce](05-web/04-projekt/01-tablica-w-przegladarce.md) | advanced | Klient tablicy zadań w przeglądarce i na desktopie z jednego projektu: język w adresie, tytuł karty, serwer z proxy do API i WebSocketu, build Wasm z powrotem do JavaScriptu, PWA i praca bez sieci. |

## Część 6. Zaawansowany interfejs

Szósta część tutorialu. Uczy budować to, czego nie da się złożyć z gotowych widgetów: od trzech drzew i potoku klatki, przez animacje i fizykę gestów, slivery oraz wirtualizację 2D, aż po `CustomPainter`, shadery GLSL (`FragmentProgram`), własny `RenderObject` z obsługą RTL i dostępność (`Semantics`).

- **Dla kogo:** dla osób, które znają podstawy Fluttera, Riverpoda 3 oraz zasady lokalizacji i motywów (części 1–3).
- **Platformy docelowe:** **macOS** i **Google Chrome**. Urządzenia mobilne i Windows są świadomie pominięte.
- **Zasady tutorialu:** żadnych tekstów na sztywno (wszystko z plików ARB: `pl`, `en`, `ar`), żadnych kolorów, grubości ani czasów animacji na sztywno (wszystko z `ColorScheme`, `TextTheme` i `ThemeExtension`), Riverpod 3 jako jedyne narzędzie do zarządzania stanem.

### Środowisko

Przykłady i zrzuty ekranu zostały zweryfikowane na macOS (Apple Silicon) z następującymi wersjami narzędzi:

- **Flutter:** 3.50.2 (stable), pakiet `material_ui`
- **Dart:** 3.14.2
- **Przeglądarka:** Google Chrome 159 (buildy JS / CanvasKit oraz `--wasm` / Skwasm)
- **Dodatkowe pakiety:** `flutter_riverpod` 3.5.0, `go_router` 18.2.1, `intl` 0.20.3, `two_dimensional_scrollables` 0.5.9
- **Czego nie sprawdzono:** działania z czytnikiem ekranu VoiceOver

### Jak korzystać

- W [module 0.2](06-zaawansowany-interfejs/00-start/02-projekt.md) tworzysz projekt ćwiczeniowy `interfejs`. Kolejne moduły działów 1–4 dopisują przykłady do katalogów `lib/mX_Y/` (każdy uruchamiany przez `-t lib/mX_Y/plik.dart`) i testy do `test/mX_Y/`.
- W [module 5.1](06-zaawansowany-interfejs/05-projekt/01-edytor-diagramow.md) budujesz osobną aplikację `diagramy` — edytor diagramów na macOS i w Chrome.
- Każdy przykład możesz uruchomić z wymuszonym językiem i motywem:

```console
$ flutter run -d macos -t lib/m3_3/ekran_render.dart --dart-define=JEZYK=ar --dart-define=MOTYW=ciemny
$ flutter run -d chrome -t lib/m3_2/shader.dart --dart-define=JEZYK=pl --dart-define=MOTYW=jasny
```

### Konwencje

| Oznaczenie | Znaczenie |
|---|---|
| `// plik: ścieżka` | Pełny plik projektu: zapisz go pod tą ścieżką |
| `> **Pułapka:**` | Realny błąd lub nieoczywiste zachowanie wykryte podczas weryfikacji |
| `> **W przeglądarce:**` | Różnica w zachowaniu między Chrome a aplikacją macOS |
| `> **Niesprawdzone:**` | Zachowanie opisane z dokumentacji, nietestowane na żywo (np. VoiceOver) |

### 0. Start

| Nr | Moduł | Poziom | Opis |
|---|---|---|---|
| 0.1 | [Trzy drzewa i potok klatki w pigułce](06-zaawansowany-interfejs/00-start/01-w-pigulce.md) | beginner | `Widget`, `Element`, `RenderObject`, potok klatki i protokoły `RenderBox` / `RenderSliver` |
| 0.2 | [Projekt `interfejs`](06-zaawansowany-interfejs/00-start/02-projekt.md) | beginner | Szkielet projektu dla macOS i Chrome, ARB (`pl`, `en`, `ar`), rama przykładów i testy |

### 1. Animacje i fizyka

| Nr | Moduł | Poziom | Opis |
|---|---|---|---|
| 1.1 | [Animacje niejawne i jawne](06-zaawansowany-interfejs/01-animacje/01-animacje.md) | intermediate | `ThemeExtension` z czasami animacji, `disableAnimations`, `AnimatedContainer`, `AnimationController` |
| 1.2 | [Przejścia stron, `Hero` i fizyka gestów](06-zaawansowany-interfejs/01-animacje/02-przejscia-i-fizyka.md) | intermediate | `CustomTransitionPage` w `go_router`, `Hero`, `SpringSimulation` z `AnimationController.unbounded` |

### 2. Przewijanie i wirtualizacja

| Nr | Moduł | Poziom | Opis |
|---|---|---|---|
| 2.1 | [Slivery i `CustomScrollView`](06-zaawansowany-interfejs/02-przewijanie/01-slivery.md) | intermediate | `SliverAppBar`, `SliverPersistentHeader`, `SliverGrid` + `SliverList`, własny `RenderSliver` |
| 2.2 | [Wirtualizacja 2D: `TableView` i `TwoDimensionalScrollView`](06-zaawansowany-interfejs/02-przewijanie/02-wirtualizacja-2d.md) | intermediate | Tabela 500 × 30 ze stałymi nagłówkami (`two_dimensional_scrollables`) i własny `RenderTwoDimensionalViewport` |

### 3. Własne rysowanie i układ

| Nr | Moduł | Poziom | Opis |
|---|---|---|---|
| 3.1 | [`CustomPainter`: rysowanie na płótnie](06-zaawansowany-interfejs/03-rysowanie/01-custom-painter.md) | intermediate | Wykres na `Canvas`, `StylWykresu`, `shouldRepaint`, trafienia myszą i test golden |
| 3.2 | [Shadery `FragmentProgram`](06-zaawansowany-interfejs/03-rysowanie/02-shadery.md) | advanced | Własny shader GLSL, uniformy z motywu, zachowanie na macOS (Impeller) i w Chrome (CanvasKit, Skwasm) |
| 3.3 | [Własny `RenderObject`](06-zaawansowany-interfejs/03-rysowanie/03-render-object.md) | advanced | `MultiChildRenderObjectWidget`, `performLayout`, `paint`, `hitTestChildren` i obsługa RTL |

### 4. Dostępność

| Nr | Moduł | Poziom | Opis |
|---|---|---|---|
| 4.1 | [Dostępność i `Semantics`](06-zaawansowany-interfejs/04-dostepnosc/01-dostepnosc.md) | intermediate | Własny suwak na `Canvas` z `Semantics`, klawiaturą, testami `matchesSemantics` i Chrome AXTree |

### 5. Projekt końcowy

| Nr | Moduł | Poziom | Opis |
|---|---|---|---|
| 5.1 | [Projekt: edytor diagramów](06-zaawansowany-interfejs/05-projekt/01-edytor-diagramow.md) | advanced | Osobna aplikacja `diagramy` na macOS i w Chrome z `CustomPainter`, gestami, motywem i `Semantics` |

## Część 7. Testy i wydajność

Siódma, zamykająca część tutorialu. Uczy testowania całej aplikacji (zaawansowane testy widgetów, goldeny z tolerancją, `integration_test`, CI z pokryciem kodu) oraz wydajności mierzonej w trybie `profile` (przebudowy w Riverpodzie, oś czasu klatki i `saveLayer`, porównanie silników renderowania, pamięć z `leak_tracker`, isolate'y i optymalizacja aplikacji krok po kroku).

- **Dla kogo:** dla osób, które przeszły poprzednie części i chcą sprawdzać działanie i płynność aplikacji desktopowych i webowych testem i pomiarem.
- **Platformy docelowe:** **macOS**, **Linux** (w kontenerze Podman) oraz **Google Chrome**. Urządzenia mobilne i Windows są świadomie pominięte.
- **Zasady tutorialu:** żadnych tekstów ani kolorów na sztywno (ARB `pl`, `en`, `ar` + `ColorScheme`), Riverpod 3 jako jedyne narzędzie do zarządzania stanem. Wyniki i liczby pochodzą z uruchomień, a to, czego nie uruchomiono, jest oznaczone jako niesprawdzone.

### Środowisko

Przykłady i pomiary zweryfikowano na macOS (Apple Silicon) z następującymi narzędziami:

- **Flutter:** 3.50.2 (stable), pakiet `material_ui`, `integration_test` (SDK)
- **Dart:** 3.14.2
- **Przeglądarka:** Google Chrome 159 (Skwasm / CanvasKit)
- **Kontenery (Linux):** Podman z obrazami Debiana z Flutterem 3.50.2, budowanymi z własnych plików `Containerfile` (części 3 i 4)
- **Pakiety:** `flutter_riverpod` 3.5.0, `intl` 0.20.3, `leak_tracker_flutter_testing` 3.0.10

### Jak korzystać

- W [module 0.2](07-testy-i-wydajnosc/00-start/02-projekt.md) tworzysz aplikację `katalog_perf` z celowo wprowadzonymi problemami wydajnościowymi.
- W dziale 1 piszesz dla niej testy: własne `Finder`y/`Matcher`y, goldeny z tolerancją, `integration_test` i skrypt `tool/ci.sh` z pokryciem kodu.
- W dziale 2 mierzysz przebudowy, klatki, silniki renderowania, pamięć i czas obliczeń.
- W [projekcie 3.1](07-testy-i-wydajnosc/03-projekt/01-od-zaciecia-do-plynnosci.md) optymalizujesz aplikację krok po kroku i zabezpieczasz zmiany testami.

### Konwencje

| Oznaczenie | Znaczenie |
|---|---|
| `// plik: ścieżka` | Pełny plik projektu: zapisz go pod tą ścieżką |
| `> **Pułapka:**` | Realny problem wykryty podczas weryfikacji przykładów |
| `> **Na desktopie:**` / `> **W przeglądarce:**` | Różnica w zachowaniu między platformami |
| `> **Niesprawdzone:**` | Krok opisany z dokumentacji, nieuruchamiany lokalnie (np. workflow na serwerach GitHuba lub `chromedriver` 159) |

### 0. Start

| Nr | Moduł | Poziom | Opis |
|---|---|---|---|
| 0.1 | [Testy i wydajność we Flutterze w pigułce](07-testy-i-wydajnosc/00-start/01-w-pigulce.md) | beginner | Piramida testów, tryby `debug`/`profile`/`release`, budżet klatki i DevTools |
| 0.2 | [Projekt `katalog_perf`](07-testy-i-wydajnosc/00-start/02-projekt.md) | beginner | Aplikacja z celowymi problemami wydajnościowymi na macOS, Linuksa i Chrome |

### 1. Testy

| Nr | Moduł | Poziom | Opis |
|---|---|---|---|
| 1.1 | [Zaawansowane testy widgetów](07-testy-i-wydajnosc/01-testy/01-testy-widgetow.md) | intermediate | Własne `Finder`y i `Matcher`y, przewijanie, czas i nadpisywanie Riverpoda |
| 1.2 | [Golden i różnice fontów](07-testy-i-wydajnosc/01-testy/02-golden-i-fonty.md) | intermediate | Font testowy `FlutterTest` vs `FontLoader`, różnice macOS/Linux, `LocalFileComparator` z tolerancją |
| 1.3 | [`integration_test` na macOS, Linuksie i w Chrome](07-testy-i-wydajnosc/01-testy/03-integration-test.md) | intermediate | Testy end-to-end całej aplikacji na macOS, pod Xvfb i przez `flutter drive` |
| 1.4 | [CI i raport pokrycia](07-testy-i-wydajnosc/01-testy/04-ci.md) | intermediate | Jeden skrypt `tool/ci.sh`, `lcov.info` i GitHub Actions |

### 2. Wydajność mierzona

| Nr | Moduł | Poziom | Opis |
|---|---|---|---|
| 2.1 | [DevTools i przebudowy](07-testy-i-wydajnosc/02-wydajnosc/01-devtools-i-przebudowy.md) | intermediate | Licznik przebudów, szerokie `ref.watch` kontra `ref.watch(...select(...))` |
| 2.2 | [Klatka i zacięcia](07-testy-i-wydajnosc/02-wydajnosc/02-klatka-i-zaciecia.md) | intermediate | `FrameTiming`, `Opacity` i `saveLayer`, `const`, `RepaintBoundary` i tryb `profile` |
| 2.3 | [Silniki renderowania: Impeller, Skia, CanvasKit i Skwasm](07-testy-i-wydajnosc/02-wydajnosc/03-silniki-renderowania.md) | intermediate | Porównanie silników na macOS, Linuksie i w Chrome na realnych pomiarach |
| 2.4 | [Pamięć i `leak_tracker`](07-testy-i-wydajnosc/02-wydajnosc/04-pamiec.md) | intermediate | Automatyczne wykrywanie niezwolnionych obiektów w testach i Diff Snapshots w DevTools |
| 2.5 | [Isolate'y w aplikacji](07-testy-i-wydajnosc/02-wydajnosc/05-isolate.md) | intermediate | `Isolate.run` i `compute`, ograniczenia w przeglądarce, pułapka `unsendable` |

### 3. Projekt końcowy

| Nr | Moduł | Poziom | Opis |
|---|---|---|---|
| 3.1 | [Projekt: od zacinającej się aplikacji do płynnej](07-testy-i-wydajnosc/03-projekt/01-od-zaciecia-do-plynnosci.md) | advanced | Krok po kroku optymalizacja `katalog_perf` potwierdzona testami i liczbami |
