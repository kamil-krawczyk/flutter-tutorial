---
id: "0.1"
title: "Testy i wydajność we Flutterze w pigułce"
difficulty: "beginner"
section: "00-start"
prerequisites:
  - "Trzy drzewa i potok klatki w pigułce"
  - "Testy widgetów"
---

# 0.1 Testy i wydajność we Flutterze w pigułce

## Informacje o module

- **Poziom trudności:** beginner
- **Wymagania wstępne:** z [części 6](../../README.md#część-6-zaawansowany-interfejs) moduł [Trzy drzewa i potok klatki w pigułce](../../06-zaawansowany-interfejs/00-start/01-w-pigulce.md); z [części 1](../../README.md#część-1-flutter-od-podstaw) moduł [Testy widgetów](../../01-podstawy/06-testy/01-testy-widgetow.md)
- **Cele nauki:**
  1. Rozróżniać warstwy piramidy testów we Flutterze: testy jednostkowe, testy widgetów, goldeny oraz testy `integration_test`
  2. Znać różnicę między trybami uruchomienia `debug`, `profile` i `release` oraz wiedzieć, dlaczego wydajności nigdy nie mierzy się w `debug`
  3. Rozumieć, jakie metryki zbiera Flutter DevTools (czas budowy klatki, rasteryzacji, przebudowy widgetów, pamięć)
  4. Znać plan tej części i wiedzieć, które tematy opierają się na wcześniejszych częściach

---

Aplikacja, która dziś działa, może się zepsuć przy następnej refaktoryzacji, a płynność na twoim komputerze niewiele mówi o słabszej maszynie albo innej przeglądarce. Na pierwszy problem odpowiadają testy, na drugi pomiary.

Oba łatwo odkładać, bo ich brak długo nie boli. Bez testów każda większa zmiana kończy się ręcznym przeklikiwaniem ekranów, a po kilku miesiącach nikt nie ma odwagi ruszyć kodu, który „działa”. Bez pomiarów zacięcia zgłaszają dopiero użytkownicy, a poprawki powstają na wyczucie: ktoś dodaje `const` i `RepaintBoundary` tam, gdzie akurat patrzył, i nie potrafi powiedzieć, czy coś to dało. Ten moduł ustala słownik i reguły dla reszty części: jakie są rodzaje testów i ile który kosztuje, w jakim trybie wolno mierzyć oraz z jakim budżetem czasu porównywać wynik.

Ta siódma, ostatnia część tutorialu dzieli się na dwa uzupełniające się działy: **testowanie całej aplikacji** (od zaawansowanych testów widgetów i stabilnych goldenów po `integration_test` i CI z pokryciem kodu) oraz **wydajność mierzoną** (przebudowy, oś czasu klatki, silniki renderowania, pamięć i wycieki z `leak_tracker`, isolate'y oraz końcowa optymalizacja krok po kroku).

Mapa pojęć:

| Pojęcie | Jednym zdaniem | Gdzie dalej |
|---|---|---|
| piramida testów | jednostkowe → widgety → goldeny → `integration_test` | sekcja 1, dział 1 |
| tryby `debug` / `profile` / `release` | JIT z asercjami vs AOT z telemetrią DevTools vs AOT produkcyjne | sekcja 2 |
| `Finder` i `Matcher` | precyzyjne wyszukiwanie i asercje w testach widgetów | [1.1](../01-testy/01-testy-widgetow.md) |
| golden + `LocalFileComparator` | regresja wizualna z kontrolowaną tolerancją różnic pikseli | [1.2](../01-testy/02-golden-i-fonty.md) |
| `integration_test` | testy prawdziwej aplikacji na macOS, Linuksie i w Chrome | [1.3](../01-testy/03-integration-test.md) |
| `ref.watch(...select(...))` | zawężenie przebudów w Riverpodzie tylko do używanego pola | [2.1](../02-wydajnosc/01-devtools-i-przebudowy.md) |
| `FrameTiming` i `RepaintBoundary` | pomiar czasu `build`/`raster` klatki i izolacja warstw | [2.2](../02-wydajnosc/02-klatka-i-zaciecia.md) |
| `leak_tracker` | automatyczne wykrywanie obiektów, na których nie wywołano `dispose()` | [2.4](../02-wydajnosc/04-pamiec.md) |
| `Isolate.run` / `compute` | ciężkie obliczenia poza wątkiem UI (i ograniczenia w przeglądarce) | [2.5](../02-wydajnosc/05-isolate.md) |

## 1. Piramida testów we Flutterze

Każdy poziom testów daje inną relację między szybkością wykonania a pewnością, że cała aplikacja działa:

Diagram czyta się jak proporcję: im niżej, tym więcej testów. Test z dołu piramidy kończy się w ułamku sekundy, a gdy pada, wskazuje konkretną funkcję. Test z góry trwa dziesiątki sekund, potrzebuje systemu z oknem i mówi tylko tyle, że coś na całej ścieżce nie działa. Dlatego górę zostawiasz na to, czego niżej sprawdzić się nie da: czy aplikacja w ogóle startuje na danej platformie i czy jej najważniejsza ścieżka przechodzi od początku do końca.

```mermaid
flowchart TB
    E2E["integration_test (kilka ścieżek krytycznych)<br/>Prawdziwe okno macOS / Linux / Chrome, wolniejsze"]
    G["Testy golden (kluczowe ekrany i motywy)<br/>Porównanie wyrenderowanych pikseli"]
    W["Testy widgetów (dziesiątki / setki)<br/>Sztuczny zegar FakeAsync, gesty, Riverpod, Semantics"]
    U["Testy jednostkowe (setki)<br/>Czysty Dart, ułamki sekundy, brak UI"]
    E2E --> G --> W --> U
```

- **Testy jednostkowe** (`test(...)`) sprawdzają modele, obliczenia i logikę `Notifier`ów przez `ProviderContainer`. Wykonują się w milisekundach.
- **Testy widgetów** (`testWidgets(...)`) renderują poddrzewa UI w maszynie wirtualnej Darta bez uruchamiania prawdziwego okna systemu. Pozwalają sterować czasem (`tester.pump(Duration)`), gestami i nadpisywać providery Riverpoda. Czas jest tu sztuczny (`FakeAsync`): stoi w miejscu, dopóki test sam go nie przesunie, więc półsekundowa animacja nie spowalnia testu i za każdym razem przebiega tak samo.
- **Testy golden** (`matchesGoldenFile`) porównują obraz widgetu z zapisanym wcześniej plikiem PNG, czyli wzorcem. Wyłapują niezamierzone zmiany wyglądu (przesunięte marginesy, ucięty tekst, złe kolory na `Canvas`). Szerzej o kombinacjach język × motyw pisał [moduł 2.7 części 3](../../03-jezyki-i-motywy/02-motywy/07-golden.md) — tu skupimy się na czcionkach, tolerancji pikseli i stabilności w CI.
- **Testy integracyjne** (`integration_test`) uruchamiają pełną aplikację z prawdziwym silnikiem graficznym na docelowej platformie (macOS, Linux na Xvfb, Chrome).

## 2. Tryby `debug`, `profile` i `release`

Zwykłe `flutter run` uruchamia aplikację w trybie **`debug`**, a w nim czasy nie mówią nic o tym, co zobaczy użytkownik. Flutter ma trzy tryby:

| Tryb | Kompilacja | Asercje i hot reload | DevTools / `FrameTiming` | Kiedy używać |
|---|---|---|---|---|
| **`debug`** | JIT (desktop) / DDC (web) | włączone | tak, ale **czasy są niemiarodajne** | codzienny rozwój, debugowanie, testy |
| **`profile`** | AOT (desktop) / zoptymalizowany JS/Wasm | wyłączone | **włączone** (oś czasu, pamięć, CPU) | **wszystkie pomiary wydajności** |
| **`release`** | AOT z pełną optymalizacją i przycinaniem | wyłączone | DevTools nie (brak VM Service), `FrameTiming` tak | produkcja, pomiar rozmiaru paczki |

Skróty z tabeli wracają w całej części. **JIT** (*just-in-time*) kompiluje kod Darta w trakcie działania programu, dzięki czemu istnieje hot reload. **AOT** (*ahead-of-time*) kompiluje całość przed uruchomieniem, więc aplikacja startuje z gotowym kodem maszynowym. **DDC** (*Dart Development Compiler*) to deweloperski kompilator na web, który produkuje osobne, niezoptymalizowane moduły JavaScript. **Asercje** to sprawdzenia poprawności wykonywane tylko w `debug`. **VM Service** to serwer diagnostyczny w uruchomionej aplikacji, przez który DevTools czyta pamięć, oś czasu i profil CPU.

> **Pułapka:** w trybie `debug` aktywne są setki asercji frameworka, brak optymalizacji AOT, a na webie DDC ładuje osobne moduły JS. Klatka, która w `debug` trwa 38 ms, w `profile` potrafi zamknąć się w 3 ms. **Nie wyciągaj wniosków o wydajności z trybu `debug`.**

`FrameTiming` działa też w `release`, dzięki czemu czasy klatek możesz zbierać u użytkowników i wysyłać razem z resztą telemetrii. To jedyny sposób, żeby zobaczyć zacięcia na ich sprzęcie, a nie na swoim.

## 3. Co mierzy DevTools i jak wygląda budżet klatki

Przy odświeżaniu 60 Hz nowa klatka musi być gotowa co **16,67 ms** (przy 120 Hz na ekranach ProMotion co **8,33 ms**). Flutter przygotowuje ją na dwóch wątkach, jak na taśmie: **wątek UI** wykonuje kod Darta i tworzy opis klatki, a **wątek rasteryzacji** zamienia ten opis na polecenia dla karty graficznej. Gdy drugi pracuje nad klatką, pierwszy może już zaczynać następną. Dlatego z budżetem porównujesz każdy z tych czasów osobno. Oba znajdziesz w DevTools Performance i w obiekcie `FrameTiming`:
1. **Wątek UI (`buildDuration`)** — animacje, `build`, `layout`, zapisanie listy poleceń w `paint`. Tu uderzają zbyt szerokie `ref.watch`, brak `const` i ciężkie obliczenia synchroniczne.
2. **Wątek rasteryzacji (`rasterDuration`)** — zamiana listy poleceń na piksele na GPU (Impeller, czyli renderer Fluttera, na macOS i Linuksie; CanvasKit albo Skwasm w Chrome). Tu uderzają zbędne `saveLayer`, czyli rysowanie do tymczasowego bufora, który dopiero potem trafia na ekran (wymuszają je m.in. `Opacity`, `BackdropFilter` i niektóre rodzaje przycinania).

Jeśli którykolwiek z tych dwóch czasów przekroczy budżet klatki, monitor wyświetla poprzedni obraz dwa razy z rzędu i użytkownik widzi zacięcie (jank).

## 4. Plan tej części i odwołania do wcześniejszych części

Ta część domyka cały tutorial i odsyła do tematów już omówionych wcześniej, zamiast je powtarzać:
- goldeny język × motyw: [i18n 2.7](../../03-jezyki-i-motywy/02-motywy/07-golden.md);
- skrypty `tool/ci.sh` i GitHub Actions: [desktop 4.3](../../04-desktop/04-dystrybucja/03-ci.md) oraz [web 3.2](../../05-web/03-wdrozenie/02-pwa-i-serwer.md);
- FFI w osobnym isolacie i ograniczenia isolate'ów w przeglądarce: [desktop 3.2](../../04-desktop/03-natywne/02-ffi.md) oraz [web 1.1](../../05-web/01-przegladarka/01-js-czy-wasm.md).

W [module 0.2](02-projekt.md) utworzysz osobną aplikację ćwiczeniową **`katalog_perf`** z celowo wprowadzonymi problemami wydajnościowymi, na której przećwiczysz testy w dziale 1, pomiary i diagnozę w dziale 2 oraz pełną optymalizację w projekcie końcowym [3.1](../03-projekt/01-od-zaciecia-do-plynnosci.md).

## Ćwiczenia

### Ćwiczenie 1: Dlaczego `profile`, a nie `release`, do pomiaru klatek?

Skoro tryb `release` jest najszybszy, dlaczego Flutter ma osobny tryb `profile`?

<details><summary>Odpowiedź</summary>

Tryb `release` usuwa VM Service i zdarzenia osi czasu, aby zmniejszyć rozmiar pliku binarnego i nie wystawiać narzędzi diagnostycznych w produkcji. Same czasy klatek (`FrameTiming`) nadal odczytasz, ale nie dowiesz się, co je wydłużyło. Tryb `profile` kompiluje kod AOT tak jak `release` i zostawia punkty pomiarowe dla DevTools, więc czasy są bliskie produkcyjnym, a przyczynę da się znaleźć.

</details>

### Ćwiczenie 2: UI czy raster?

W raporcie DevTools widzisz klatkę, w której `buildDuration` wynosi 2,1 ms, a `rasterDuration` 28,4 ms. Czy optymalizacja `ref.watch(...select(...))` rozwiąże ten problem?

<details><summary>Odpowiedź</summary>

Nie — `buildDuration` jest bardzo niskie (2,1 ms), więc wątek UI nie jest wąskim gardłem. Problem leży po stronie rasteryzacji (np. kosztowne `Opacity` wywołujące `saveLayer`, `BackdropFilter` albo nadmiernie wielkie obrazy bez cache).

</details>

## Ściągawka

| Pojęcie | Kluczowa zasada |
|---|---|
| Piramida testów | Najwięcej szybkich testów jednostkowych i widgetów, mniej goldenów i `integration_test` |
| Tryb `debug` | Tylko do programowania — nigdy do pomiarów wydajności |
| Tryb `profile` | AOT + DevTools — jedyny właściwy tryb do pomiarów klatek i pamięci |
| Budżet klatki | 16,67 ms dla 60 Hz; 8,33 ms dla 120 Hz |
| `buildDuration` vs `rasterDuration` | Czas wątku UI (Dart) kontra czas rasteryzacji (GPU) |

## Podsumowanie

1. Skuteczna strategia jakości łączy szybkie testy jednostkowe i widgetów z goldenami oraz wybranymi ścieżkami `integration_test`.
2. Wydajność mierzymy wyłącznie w trybie `profile` (lub na buildzie produkcyjnym w Chrome przez DevTools), nigdy w `debug`.
3. Rozdzielenie czasu klatki na `buildDuration` i `rasterDuration` od razu wskazuje, czy problem leży w kodzie Darta, czy w efektach graficznych.
4. W [module 0.2](02-projekt.md) zbudujesz aplikację `katalog_perf` z czterema celowymi problemami, na których pracuje cała część.

<!-- nawigacja -->

---

**Poprzednia część:** [6. Zaawansowany interfejs](../../06-zaawansowany-interfejs/05-projekt/01-edytor-diagramow.md) · **Następny moduł:** [0.2 Projekt katalog_perf](02-projekt.md) · [Spis treści](../../README.md#część-7-testy-i-wydajność)
