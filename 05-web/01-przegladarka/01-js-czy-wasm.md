---
id: "1.1"
title: "JavaScript czy WebAssembly"
difficulty: "intermediate"
section: "01-przegladarka"
prerequisites:
  - "Aplikacja webowa Fluttera w pigułce"
  - "Projekt strona"
---

# 1.1 JavaScript czy WebAssembly

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Aplikacja webowa Fluttera w pigułce](../00-start/01-w-pigulce.md), [Projekt strona](../00-start/02-projekt.md)
- **Cele nauki:**
  1. Zbudować aplikację z `--wasm`, znać pliki wyniku i ich rozmiary przed kompresją i po niej
  2. Wybierać wariant buildu w przeglądarce i rozumieć, kiedy loader wraca do JavaScriptu
  3. Zmierzyć czas do pierwszej klatki i płynność przewijania przez protokół DevTools i wiedzieć, czego wynik nie mówi
  4. Włączyć wielowątkowy Skwasm nagłówkami COOP i COEP i wiedzieć, co się dzieje bez nich
  5. Znać różnice w zachowaniu kodu Darta w JavaScripcie i w WebAssembly: liczby, `identical`, nazwy typów, stosy wywołań, isolate'y
  6. Sprawdzać, czy kod i pakiety skompilują się do WebAssembly (`dart:html` a `package:web`)

---

[Moduł 0.1](../00-start/01-w-pigulce.md#3-renderery-i-kompilatory) pokazał, że build `--wasm` zawiera dwa warianty aplikacji: program dart2wasm z rendererem Skwasm i zapasowy program dart2js z CanvasKit. Przed wyborem wariantu na produkcję trzeba jednak wiedzieć więcej. Który wariant jest mniejszy i szybciej startuje? Czy przewijanie jest płynniejsze? Co trzeba zrobić na serwerze, żeby Skwasm rysował w osobnym wątku? I czy ten sam kod Darta daje w obu wariantach te same wyniki?

Łatwo zbudować aplikację z `--wasm`, zobaczyć, że działa, i założyć, że wszyscy użytkownicy dostają to, co ty. Tymczasem loader wybiera wariant osobno w każdej przeglądarce, a bez nagłówków COOP i COEP Skwasm działa jednowątkowo i mówi o tym tylko ostrzeżeniem w konsoli.

Na te pytania odpowiedzą pomiary i testy w tym module. Zbudujesz długą listę przepisów i zmierzysz ją w Chrome przez protokół DevTools, a potem ekran, który pokazuje wyniki tych samych wyrażeń Darta w maszynie wirtualnej, w JavaScripcie i w WebAssembly. Przy okazji dodasz do projektu własny `web/flutter_bootstrap.js`, który pozwala wybrać wariant w adresie strony.

## 1. Build `--wasm`

### Lista przepisów do pomiarów

Do porównań potrzebny jest ekran, który ma trochę treści i da się przewijać: 2000 przepisów w `ListView.builder`. Nazwy przepisów powstają z kilku list, więc lista jest za każdym razem taka sama. To dane przykładowe, a nie teksty interfejsu, dlatego nie ma ich w ARB:

```dart nocheck
/// Długa, powtarzalna lista: tyle samo pracy w każdym buildzie.
final przepisy = List<PrzepisNaLiscie>.generate(
  2000,
  (i) => (
    nazwa:
        '${_dania[i % _dania.length]} ${_dodatki[i % _dodatki.length]} '
        '#${i + 1}',
    skladniki: 3 + i % 9,
    minuty: 10 + (i * 7) % 80,
  ),
);
```

Tytuł i podpis każdego przepisu przychodzą z ARB. Dopisz do `lib/l10n/app_pl.arb` (klucz `wasmRozniceTytul` przyda się w sekcji 5):

```json
  "wasmRozniceTytul": "Ten sam kod, różne wyniki",
  "@wasmRozniceTytul": {"description": "Tytuł ekranu porównującego wyniki w maszynie wirtualnej, JavaScripcie i WebAssembly (moduł 1.1)"},
  "wasmListaTytul": "Przepisy ({liczba})",
  "@wasmListaTytul": {"description": "Tytuł długiej listy przepisów do pomiarów (moduł 1.1)", "placeholders": {"liczba": {"type": "int"}}},
  "wasmOpisPrzepisu": "Składniki: {skladniki} · czas: {minuty} min",
  "@wasmOpisPrzepisu": {"description": "Podpis przepisu na liście (moduł 1.1)", "placeholders": {"skladniki": {"type": "int"}, "minuty": {"type": "int"}}}
```

i do `lib/l10n/app_en.arb`:

```json
  "wasmRozniceTytul": "Same code, different results",
  "wasmListaTytul": "Recipes ({liczba})",
  "wasmOpisPrzepisu": "Ingredients: {skladniki} · time: {minuty} min"
```

Po `flutter gen-l10n` utwórz ekran:

```dart
// plik: lib/m1_1/lista_przepisow.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: ListaPrzepisow())),
  );
}

/// Przepis do pomiarów: nazwa, liczba składników i czas przygotowania.
typedef PrzepisNaLiscie = ({String nazwa, int skladniki, int minuty});

const _dania = ['Zupa', 'Sałatka', 'Placki', 'Gulasz', 'Risotto', 'Tarta'];
const _dodatki = ['z dyni', 'z pieczarkami', 'z cukinii', 'po góralsku'];

/// Długa, powtarzalna lista: tyle samo pracy w każdym buildzie.
final przepisy = List<PrzepisNaLiscie>.generate(
  2000,
  (i) => (
    nazwa:
        '${_dania[i % _dania.length]} ${_dodatki[i % _dodatki.length]} '
        '#${i + 1}',
    skladniki: 3 + i % 9,
    minuty: 10 + (i * 7) % 80,
  ),
);

class ListaPrzepisow extends StatelessWidget {
  const ListaPrzepisow({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final schemat = ColorScheme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.wasmListaTytul(przepisy.length))),
      body: ListView.builder(
        itemCount: przepisy.length,
        itemBuilder: (context, i) {
          final przepis = przepisy[i];
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: schemat.primaryContainer,
              child: Text(przepis.nazwa.characters.first),
            ),
            title: Text(przepis.nazwa),
            subtitle: Text(
              l10n.wasmOpisPrzepisu(przepis.skladniki, przepis.minuty),
            ),
          );
        },
      ),
    );
  }
}
```

`ListView.builder` buduje tylko te wiersze, które widać, więc 2000 przepisów nie kosztuje 2000 widgetów. Sprawdza to test widgetów (bez adnotacji `@TestOn`, działa w maszynie wirtualnej):

```dart
// plik: test/m1_1/lista_przepisow_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/m1_1/lista_przepisow.dart';
import 'package:strona/wspolne/aplikacja.dart';

void main() {
  testWidgets('lista buduje tylko widoczne przepisy', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: ListaPrzepisow())),
    );
    expect(find.text('Recipes (2000)'), findsOneWidget);
    expect(find.text('Zupa z dyni #1'), findsOneWidget);
    expect(find.text('Ingredients: 3 · time: 10 min'), findsOneWidget);
    // 2000 przepisów, ale w drzewie tylko te, które mieszczą się na ekranie.
    expect(find.byType(ListTile).evaluate().length, lessThan(20));

    await tester.scrollUntilVisible(find.text('Tarta po góralsku #300'), 500);
    expect(find.text('Tarta po góralsku #300'), findsOneWidget);
  });
}
```

### Co powstaje

Zbuduj przykład z `--wasm`:

```console
$ flutter build web --wasm -t lib/m1_1/lista_przepisow.dart
┌─ New feature ────────────────────────────────────────────────────────────────────────────┐
│   WebAssembly compilation is new. Understand the details before deploying to production. │
│   See https://flutter.dev/to/wasm for more information.                                  │
└──────────────────────────────────────────────────────────────────────────────────────────┘
Compiling lib/m1_1/lista_przepisow.dart for the Web...
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 1336 bytes (99.9% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Compiling lib/m1_1/lista_przepisow.dart for the Web...             22.5s
✓ Built build/web
```

Ramka „New feature” to ostrzeżenie narzędzia, że kompilacja do WebAssembly jest nowa. Komunikatu „Wasm dry run” z [modułu 0.2](../00-start/02-projekt.md#5-build-i-lokalny-serwer) nie ma, bo tym razem build do WebAssembly jest prawdziwy. Kompilatory dart2wasm i dart2js działają równolegle, więc build trwa mniej więcej tyle samo co zwykły.

W `build/web` przybyły dwa pliki: `main.dart.wasm` (program) i `main.dart.mjs` (moduł JavaScript, który ładuje program i dostarcza mu funkcji przeglądarki). `main.dart.js` nadal jest na miejscu, bo to zapasowy wariant. Nic więcej się nie zmienia: `canvaskit/` zawsze zawiera oba renderery, a `index.html` i zasoby są takie same.

### Ile to waży

Rozmiary w bajtach. Kolumny `gzip -9` i `brotli -q 11` to wynik kompresji na twoim komputerze, czyli mniej więcej to, co prześle serwer z kompresją. `dhttpd` z [modułu 0.2](../00-start/02-projekt.md#lokalny-serwer) nie kompresuje, a serwer z kompresją napiszesz w [module 3.2](../03-wdrozenie/02-pwa-i-serwer.md). Pliki z `canvaskit/` domyślnie przychodzą z `www.gstatic.com`, który kompresuje je brotli (nagłówek `content-encoding: br`): `skwasm.wasm` przyszedł jako 1 233 848 bajtów, `chromium/canvaskit.wasm` jako 1 567 999.

| Plik | Rozmiar | `gzip -9` | `brotli -q 11` |
|---|---|---|---|
| `main.dart.js` | 2 403 763 | 693 965 | 536 388 |
| `canvaskit/chromium/canvaskit.js` | 86 270 | 27 318 | 24 185 |
| `canvaskit/chromium/canvaskit.wasm` | 5 463 539 | 2 075 275 | 1 551 284 |
| **wariant JavaScript razem** | **7 953 572** | **2 796 558** | **2 111 857** |
| `main.dart.wasm` | 1 819 073 | 664 682 | 523 432 |
| `main.dart.mjs` | 28 987 | 6 934 | 5 998 |
| `canvaskit/skwasm.js` | 63 987 | 17 061 | 15 008 |
| `canvaskit/skwasm.wasm` | 3 612 593 | 1 544 232 | 1 216 263 |
| **wariant WebAssembly razem** | **5 524 640** | **2 232 909** | **1 760 701** |

Bez kompresji program w WebAssembly jest o jedną czwartą mniejszy od programu w JavaScripcie, ale po kompresji różnica prawie znika (523 KB wobec 536 KB): tekst JavaScriptu kompresuje się lepiej niż binarny kod WebAssembly. O różnicy decyduje biblioteka graficzna: Skwasm jest o jedną trzecią mniejszy od CanvasKit. Cały wariant WebAssembly to po kompresji brotli około 1,76 MB, wariant JavaScript około 2,11 MB.

## 2. Który wariant dostaje przeglądarka

Loader bierze z listy `builds` pierwszy wariant, który przeglądarka obsłuży ([moduł 0.1](../00-start/01-w-pigulce.md#2-od-indexhtml-do-pierwszej-klatki)). Chrome 159 przechodzi test WebAssembly, więc zawsze dostaje dart2wasm. Do pomiarów i do sprawdzania wariantu zapasowego przyda się możliwość wyboru wariantu bez przebudowywania aplikacji.

### Jak to działa: powody odrzucenia

Dla każdego wariantu z listy loader (`loader.js` w `engine/src/flutter/lib/web_ui/flutter_js/src/`) szuka powodu, żeby go odrzucić. Wariant dart2wasm odpada, gdy przeglądarce brakuje rozszerzeń WebAssembly albo gdy WebAssembly jest wyłączony dla jej silnika. Każdy wariant odpada, gdy konfiguracja żąda innego renderera:

```js zrodlo
    const buildIncompatibilityReason = (build) => {
      if (build.compileTarget === "dart2wasm") {
        if (!supportsDart2Wasm) {
          return "dart2wasm requires WebAssembly features (WasmGC, SIMD, js-string builtins, try_table) that this browser does not support.";
        }
        if (!enableWasm) {
          if (config.wasmAllowList?.[browserEnvironment.browserEngine] === false) {
            return `WebAssembly is disabled by your wasmAllowList configuration for browser engine "${browserEnvironment.browserEngine}".`;
          }
          return `WebAssembly is disabled by default for browser engine "${browserEnvironment.browserEngine}".`;
        }
      }
      if (config.renderer && config.renderer != build.renderer) {
        return `The application is configured to use the "${config.renderer}" renderer; this build targets "${build.renderer}".`;
      }
      return rendererIncompatibilityReason(build.renderer);
    };
```

To jest cały mechanizm „powrotu do JavaScriptu”: przeglądarka, która nie przejdzie testu, dostaje następny wariant z listy, czyli dart2js z CanvasKit. Nie ma tu próby uruchomienia WebAssembly i wycofania się po błędzie. Decyzja zapada z góry, na podstawie testu możliwości przeglądarki i konfiguracji. Konfigurację przekazuje się w wywołaniu `_flutter.loader.load({config: …})` z pliku `flutter_bootstrap.js`.

### Własny `web/flutter_bootstrap.js`

Do tej pory `flutter build` generował `flutter_bootstrap.js` z szablonu. Jeśli w `web/` leży plik o tej nazwie, narzędzie używa go jako szablonu: w miejsce `{{flutter_js}}` wstawia kod ładujący, a w miejsce `{{flutter_build_config}}` opis buildu. Resztę pliku piszesz sam. Ten sam plik obsługuje też `flutter run` w trybie debug.

Utwórz plik, który czyta parametr `renderer` z adresu strony i przekazuje go loaderowi. `verboseBuildSelection: true` każe loaderowi wypisać w konsoli, dlaczego pominął wcześniejsze warianty:

```js
// plik: web/flutter_bootstrap.js
{{flutter_js}}
{{flutter_build_config}}

// Wariant buildu można wybrać w adresie strony:
//   ?renderer=canvaskit  JavaScript (dart2js + CanvasKit)
//   ?renderer=skwasm     WebAssembly (dart2wasm + Skwasm)
// Bez parametru loader bierze pierwszy wariant z listy builds,
// który ta przeglądarka obsłuży.
const renderer = new URLSearchParams(window.location.search).get('renderer');

_flutter.loader.load({
  config: {
    renderer: renderer ?? undefined,
    // Konsola wyjaśni, dlaczego loader pominął wcześniejsze warianty.
    verboseBuildSelection: true,
  },
});
```

Plik jest wspólny dla całego projektu, ale nie zmienia zachowania wcześniejszych przykładów: bez parametru w adresie `renderer` jest `undefined` i loader działa jak wcześniej. Różnica jest jedna. Wygenerowany plik przekazywał loaderowi ustawienia przestarzałego service workera (`serviceWorkerSettings`, [moduł 0.1](../00-start/01-w-pigulce.md#2-od-indexhtml-do-pierwszej-klatki)), a ten ich nie przekazuje, więc przeglądarka nie rejestruje `flutter_service_worker.js`. Service workerem i pracą bez sieci zajmie się [moduł 3.2](../03-wdrozenie/02-pwa-i-serwer.md). Szablon rozbudujesz też w [module 3.1](../03-wdrozenie/01-rozmiar-i-start.md) o ekran ładowania.

Zbuduj listę jeszcze raz z `--wasm`, wystaw `build/web` jak w [module 0.2](../00-start/02-projekt.md#lokalny-serwer) i otwórz `http://localhost:8001/?renderer=canvaskit`. Konsola Chrome pokazuje:

```console
Flutter Web: build dart2wasm/skwasm was skipped: The application is configured to use the "canvaskit" renderer; this build targets "skwasm".
Injecting <script> tag. Using callback.
```

Loader pominął wariant WebAssembly i wstawił `<script src="main.dart.js">`. Ten sam build pod adresem bez parametru uruchamia WebAssembly. W kodzie Darta odróżnisz warianty stałą `kIsWasm` ([moduł 0.2](../00-start/02-projekt.md#3-tłumaczenia-i-rama-przykładów)).

> **Tylko według źródeł:** loader domyślnie wyłącza WebAssembly dla silników innych niż Blink (`defaultWasmSupport` w `browser_environment.js`), więc w Safari i Firefoksie ten build uruchomi wariant JavaScript. Konfiguracja `wasmAllowList: {webkit: true}` zmienia to dla wybranego silnika. Ta część uruchamia przykłady tylko w Chrome.

## 3. Pomiar startu i klatek

Pomiary szybkości łatwo zrobić źle. Pierwsze uruchomienie bywa inne niż kolejne, wynik z serwera w internecie zależy od łącza, a z jednego pomiaru nie widać rozrzutu. Dlatego założenia są takie:

- **Ten sam build dla obu wariantów.** Jeden build `--wasm`, wariant JavaScript wybrany parametrem `?renderer=canvaskit` z sekcji 2.
- **Wszystko z lokalnego serwera.** Build z opcją `--no-web-resources-cdn` kopiuje CanvasKit, Skwasm i czcionkę zapasową Roboto do `build/web` i ładuje je stamtąd, a nie z serwerów Google. Łącze nie ma wpływu na wynik.
- **Pięć powtórzeń, mediana.** Każde powtórzenie to nowa karta z wyczyszczoną pamięcią podręczną przeglądarki (pierwsza wizyta), a potem przeładowanie tej samej karty (druga wizyta, pliki z pamięci podręcznej).
- **Sprzęt:** Mac z Apple Silicon, Chrome 159 w trybie headless, rysujący przez GPU (WebGL zgłasza renderer `ANGLE Metal Renderer`). Liczby z twojego komputera będą inne; ważne są proporcje.

### Jak mierzyć: zdarzenie pierwszej klatki

Silnik webowy daje wygodny punkt pomiaru. Gdy pierwsza klatka jest zbudowana i narysowana, wysyła do okna przeglądarki zdarzenie `flutter-first-frame` (`platform_dispatcher.dart` w `lib/web_ui`):

```dart zrodlo
  Future<void> _dispatchFirstFrameEventAfterRender() async {
    await _firstFrameCompleter?.future;
    domWindow.requestAnimationFrame((_) {
      domWindow.dispatchEvent(createDomEvent('Event', 'flutter-first-frame'));
    });
  }
```

Pomiary wykonuje skrypt w Node z biblioteką Puppeteer, który steruje Chrome przez protokół DevTools, tak jak robią to narzędzia deweloperskie przeglądarki. Przed załadowaniem strony wstrzykuje nasłuch na to zdarzenie i zapamiętuje `performance.now()`, czyli liczbę milisekund od początku nawigacji:

```js
    await p.evaluateOnNewDocument(() => {
      window.__klatka = new Promise(r => window.addEventListener('flutter-first-frame', () => r(performance.now())));
    });
```

Płynność przewijania mierzy tak: przez około 7 sekund kręci kółkiem myszy nad listą (150 ruchów po 100 pikseli), a w stronie liczy odstępy między kolejnymi wywołaniami `requestAnimationFrame`, czyli klatkami przeglądarki. Ekran 60 Hz daje odstęp 16,7 ms. Klatkę dłuższą niż 25 ms liczymy jako długą, czyli zauważalne szarpnięcie:

```js
      await p.evaluate(() => {
        window.__odstepy = []; let poprz = null;
        const krok = t => { if (poprz !== null) window.__odstepy.push(t - poprz); poprz = t; window.__rafId = requestAnimationFrame(krok); };
        window.__rafId = requestAnimationFrame(krok);
      });
```

Bez skryptu zmierzysz to samo w narzędziach deweloperskich Chrome. Panel Performance nagrywa start strony razem z przeładowaniem, a nagranie w trakcie przewijania pokazuje każdą klatkę i to, co ją opóźniło. Pierwszą wizytę mierzysz z wyłączoną pamięcią podręczną (opcja w panelu Network).

### Wyniki

Mediana z pięciu powtórzeń. Kolumna „Przesłane” to bajty pierwszej wizyty według protokołu DevTools, z lokalnego serwera bez kompresji. Wariant wielowątkowy wymaga nagłówków z sekcji 4.

| Wariant | Pierwsza klatka, pierwsza wizyta | Pierwsza klatka, druga wizyta | Przesłane | Przewijanie |
|---|---|---|---|---|
| JavaScript (dart2js + CanvasKit) | 240 ms | 126 ms | 8 154 922 B | 60 klatek/s, 0 długich |
| WebAssembly (dart2wasm + Skwasm), jeden wątek | 139 ms | 80 ms | 5 726 334 B | 60 klatek/s, 0 długich |
| WebAssembly, Skwasm wielowątkowy | 175 ms | 87 ms | 5 727 354 B | 60 klatek/s, 0 długich |

Szybki Mac słabo odróżnia warianty, więc druga tabela to ten sam pomiar z procesorem strony spowolnionym sześciokrotnie (`Emulation.setCPUThrottlingRate`, to samo spowolnienie, które oferuje panel Performance). Tak mniej więcej zachowuje się tani laptop albo telefon:

| Wariant, procesor 6× wolniejszy | Pierwsza klatka, pierwsza wizyta | Pierwsza klatka, druga wizyta | Przewijanie |
|---|---|---|---|
| JavaScript | 1220 ms | 558 ms | 60 klatek/s, 0 długich |
| WebAssembly, jeden wątek | 711 ms | 290 ms | 60 klatek/s, 0 długich |
| WebAssembly, wielowątkowy | 601 ms | 260 ms | 60 klatek/s, 0 długich |

Co z tego wynika:

- **Start:** wariant WebAssembly rysuje pierwszą klatkę wyraźnie wcześniej, przy wolnym procesorze prawie dwa razy wcześniej. Do pobrania i skompilowania jest mniej: mniejsza biblioteka graficzna i program, którego przeglądarka nie musi parsować jak tekstu JavaScriptu. Pomiar nie rozdziela tych przyczyn.
- **Wielowątkowość przy starcie:** na szybkim komputerze wariant wielowątkowy startuje trochę wolniej niż jednowątkowy, bo najpierw uruchamia wątek roboczy (Web Worker). Przy spowolnionym procesorze jest szybszy. Nie wiadomo jednak, czy spowolnienie z DevTools obejmuje wątek roboczy tak samo jak główny wątek strony, więc tę różnicę traktuj ostrożnie.
- **Przewijanie:** wszystkie warianty trzymają 60 klatek na sekundę bez długich klatek, także przy spowolnionym procesorze. Lista z tekstem i kółkami to dla Fluttera lekka praca. Różnice w płynności pojawią się dopiero przy ciężkim rysowaniu albo dużej pracy Darta w każdej klatce, a wtedy warto zmierzyć własny ekran, zamiast polegać na ogólnych liczbach.

> **Pułapka:** nie mierz trybu debug. `flutter run` kompiluje dartdevc i pobiera ponad tysiąc modułów ([moduł 0.2](../00-start/02-projekt.md#hot-reload-w-przeglądarce)), a `flutter run --wasm` nie ma nawet hot reload: klawisz `r` robi tam pełny restart. O szybkości mówi tylko build release wystawiony serwerem.

## 4. Wielowątkowy Skwasm: nagłówki COOP i COEP

Skwasm może rysować w osobnym wątku przeglądarki, czyli w Web Workerze. Wątek roboczy i główny wątek strony muszą wtedy dzielić pamięć przez `SharedArrayBuffer`. Chrome udostępnia `SharedArrayBuffer` tylko stronom, które są **odizolowane od innych źródeł** (cross-origin isolated). Właściwość `window.crossOriginIsolated` mówi, czy strona jest odizolowana.

Odizolowanie włączają dwa nagłówki odpowiedzi HTTP z dokumentem strony:

- **`Cross-Origin-Opener-Policy: same-origin`** (COOP): okno strony nie dzieli kontekstu przeglądania z oknami innych źródeł. Strona otwarta przez inną stronę albo otwierająca okno innego źródła traci do niego referencję (`window.opener`).
- **`Cross-Origin-Embedder-Policy: require-corp`** (COEP): strona wczyta zasób z innego źródła (skrypt, obraz, `.wasm`) tylko wtedy, gdy ten zasób na to pozwala nagłówkiem `Cross-Origin-Resource-Policy` albo przez CORS.

### Jak to działa: decyzja loadera

Loader Skwasm sprawdza tylko `crossOriginIsolated` (`skwasm_loader.js`). Bez odizolowania wypisuje ostrzeżenie znane z [modułu 0.1](../00-start/01-w-pigulce.md#renderery) i uruchamia Skwasm w trybie jednowątkowym:

```js zrodlo
    skwasmSingleThreaded: !browserEnvironment.crossOriginIsolated || browserEnvironment.isChromeExtension || config.forceSingleThreadedSkwasm,
```

Aplikacja działa więc w obu trybach. Bez nagłówków nic się nie psuje, tylko rysowanie odbywa się w głównym wątku strony, razem z twoim kodem Darta. Jednowątkowy tryb można też wymusić (`forceSingleThreadedSkwasm: true`) albo wyciszyć samo ostrzeżenie (`suppressMultithreadingWarning: true`), oba w obiekcie `config` z sekcji 2. CanvasKit z wariantu JavaScript zawsze działa w jednym wątku i nagłówków nie potrzebuje.

### Nagłówki z `dhttpd`

`dhttpd` dodaje nagłówki opcją `--headers`, z parami `nazwa=wartość` rozdzielonymi średnikiem:

```console
$ dart run dhttpd --path build/web --port 8001 --headers "Cross-Origin-Opener-Policy=same-origin;Cross-Origin-Embedder-Policy=require-corp"
$ curl -sI http://localhost:8001/
HTTP/1.1 200 OK
x-powered-by: Dart with package:shelf
last-modified: Mon, 21 Dec 2026 19:36:14 GMT
date: Mon, 21 Dec 2026 19:38:10 GMT
accept-ranges: bytes
content-length: 2085
etag: W/"2085-1797881774605"
cross-origin-opener-policy: same-origin
content-type: text/html
x-frame-options: SAMEORIGIN
x-xss-protection: 1; mode=block
cross-origin-embedder-policy: require-corp
x-content-type-options: nosniff
```

Otwórz stronę w Chrome. Ostrzeżenia o trybie jednowątkowym nie ma, a w konsoli narzędzi deweloperskich:

| Wyrażenie w konsoli | Bez nagłówków | Z COOP i COEP |
|---|---|---|
| `window.crossOriginIsolated` | `false` | `true` |
| `typeof SharedArrayBuffer` | `"undefined"` | `"function"` |
| Web Workery strony (protokół DevTools) | 0 | 1 |

Ten jeden wątek roboczy to wątek rysowania Skwasm.

**Co z zasobami z innych źródeł?** Przy domyślnym buildzie Skwasm i czcionka Roboto przychodzą z `www.gstatic.com` i `fonts.gstatic.com`. Z `require-corp` wczytują się bez błędów, bo serwery Google wysyłają `cross-origin-resource-policy: cross-origin` i `access-control-allow-origin: *` (nagłówki pokaże `curl -I`). Zasoby z serwera, który takich nagłówków nie wysyła, Chrome zablokuje. Łagodniejsza wartość `Cross-Origin-Embedder-Policy: credentialless` pozwala wczytać takie zasoby bez ciasteczek i także daje `crossOriginIsolated === true` oraz wielowątkowy Skwasm. Nagłówki ustawisz na stałe w serwerze z [modułu 3.2](../03-wdrozenie/02-pwa-i-serwer.md).

> **Tylko według dokumentacji:** według MDN `Cross-Origin-Opener-Policy: same-origin` zrywa połączenie z oknami innych źródeł, więc logowanie w wyskakującym oknie (OAuth), które odsyła wynik przez `window.opener`, przestaje działać. Ta część nie ma takiego logowania; sprawdź to we własnej aplikacji, zanim włączysz nagłówki.

## 5. Ten sam kod, różne wyniki

Dart obiecuje ten sam język na każdej platformie, ale liczby w JavaScripcie są inne niż w maszynie wirtualnej. JavaScript ma jeden typ liczbowy: 64-bitową liczbę zmiennoprzecinkową. dart2js i dartdevc reprezentują w niej zarówno `int`, jak i `double`. dart2wasm ma do dyspozycji prawdziwe 64-bitowe liczby całkowite WebAssembly, więc liczy jak maszyna wirtualna. Sprawdźmy to na kilku wyrażeniach.

### Wyrażenia

Plik `lib/m1_1/roznice.dart` zbiera wyrażenia w mapę „wyrażenie → wynik”. Najpierw liczby:

```dart nocheck
  'dwaDo53 + 1': '${dwaDo53 + 1}',
  'identical(1, 1.0)': '${identical(1, 1.0)}',
  '1.0.toString()': 1.0.toString(),
  '(1.0 as Object) is int': '${(1.0 as Object) is int}',
  '~0': '${~0}',
```

`dwaDo53` to 2^53 = 9007199254740992. Powyżej tej granicy liczba zmiennoprzecinkowa nie przechowuje już dokładnie każdej liczby całkowitej, więc w JavaScripcie `dwaDo53 + 1` zostaje równe `dwaDo53`. Rzutowanie `1.0 as Object` ukrywa typ przed kompilatorem, żeby sprawdzenie `is int` wykonało się w czasie działania programu.

Druga grupa to rzeczy, które kompilator release zmienia:

```dart nocheck
  "bool.fromEnvironment('dart.library.html')":
      '${const bool.fromEnvironment('dart.library.html')}',
  'Przepis(…).runtimeType': '${const Przepis('zupa').runtimeType}',
  'catch (_, stos)': liniaStosu(),
```

Stała `dart.library.html` mówi, czy biblioteka `dart:html` jest dostępna; korzystają z niej importy warunkowe w pakietach (sekcja 7). `Przepis` to zwykła klasa z tego pliku. `liniaStosu` wywołuje funkcję `rzucBlad`, łapie wyjątek razem ze stosem wywołań i zwraca linię stosu z nazwą `rzucBlad`, a gdy takiej nie ma, pierwszą linię stosu:

```dart nocheck
String liniaStosu() {
  try {
    rzucBlad();
  } catch (_, stos) {
```

Ostatnia grupa to isolate'y (sekcja 6). `sprobuj` zamienia wynik albo wyjątek na tekst:

```dart nocheck
  'compute(_kwadrat, 7)': await sprobuj(() => compute(_kwadrat, 7)),
  'Isolate.run(…)': await sprobuj(() => Isolate.run(() => _kwadrat(7))),
```

<details><summary>Pełny plik: <code>lib/m1_1/roznice.dart</code> (61 linii)</summary>

```dart
// plik: lib/m1_1/roznice.dart
import 'dart:isolate';

import 'package:flutter/foundation.dart';

/// Przepis jako zwykła klasa Darta: jej nazwę zobaczymy w runtimeType.
class Przepis {
  const Przepis(this.nazwa);
  final String nazwa;
}

/// 2^53: powyżej tej granicy liczba zmiennoprzecinkowa JavaScriptu (double)
/// nie przechowuje już dokładnie każdej liczby całkowitej.
const int dwaDo53 = 9007199254740992;

/// Funkcja, która zawsze rzuca: jej nazwa powinna być w stosie wywołań.
Never rzucBlad() => throw StateError('brak składnika');

/// Pierwsza linia stosu wywołań, w której jest „rzucBlad”, albo pierwsza
/// niepusta linia, gdy nazwy funkcji w stosie nie ma.
String liniaStosu() {
  try {
    rzucBlad();
  } catch (_, stos) {
    final linie = stos
        .toString()
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty);
    return linie.firstWhere(
      (l) => l.contains('rzucBlad'),
      orElse: () => linie.isEmpty ? '' : linie.first,
    );
  }
}

/// Wynik wywołania, które może rzucić: wartość albo typ wyjątku.
Future<String> sprobuj(Future<Object?> Function() wywolanie) async {
  try {
    return '${await wywolanie()}';
  } catch (e) {
    return '${e.runtimeType}: $e';
  }
}

int _kwadrat(int x) => x * x;

/// Te same wyrażenia dają w maszynie wirtualnej, w JavaScripcie
/// i w WebAssembly różne wyniki. Klucz to wyrażenie, wartość to wynik.
Future<Map<String, String>> zbadajRoznice() async => {
  'dwaDo53 + 1': '${dwaDo53 + 1}',
  'identical(1, 1.0)': '${identical(1, 1.0)}',
  '1.0.toString()': 1.0.toString(),
  '(1.0 as Object) is int': '${(1.0 as Object) is int}',
  '~0': '${~0}',
  "bool.fromEnvironment('dart.library.html')":
      '${const bool.fromEnvironment('dart.library.html')}',
  'Przepis(…).runtimeType': '${const Przepis('zupa').runtimeType}',
  'catch (_, stos)': liniaStosu(),
  'compute(_kwadrat, 7)': await sprobuj(() => compute(_kwadrat, 7)),
  'Isolate.run(…)': await sprobuj(() => Isolate.run(() => _kwadrat(7))),
};
```

</details>

Ekran wypisuje wyniki jako listę, a pod tytułem pokazuje zdanie `opisKompilatora` z [modułu 0.2](../00-start/02-projekt.md#3-tłumaczenia-i-rama-przykładów). Wyniki trafiają też do konsoli przeglądarki przez `debugPrint`, który w buildzie release na webie pisze do `console.log`. Wyniki są w `SelectableText`, więc da się je zaznaczyć i skopiować:

```dart
// plik: lib/m1_1/ekran_roznic.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../wspolne/aplikacja.dart';
import 'roznice.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranRoznic())));
}

class EkranRoznic extends StatefulWidget {
  const EkranRoznic({super.key});

  @override
  State<EkranRoznic> createState() => _EkranRoznicState();
}

class _EkranRoznicState extends State<EkranRoznic> {
  final _wyniki = zbadajRoznice();

  @override
  void initState() {
    super.initState();
    // Te same wyniki w konsoli przeglądarki: łatwo je skopiować.
    _wyniki.then(
      (w) => w.forEach((wyrazenie, wynik) {
        debugPrint('$wyrazenie → $wynik');
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.wasmRozniceTytul)),
      body: FutureBuilder(
        future: _wyniki,
        builder: (context, stan) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(opisKompilatora(l10n)),
            const SizedBox(height: 16),
            for (final MapEntry(key: wyrazenie, value: wynik)
                in stan.data?.entries ?? const <MapEntry<String, String>>[])
              ListTile(title: Text(wyrazenie), subtitle: SelectableText(wynik)),
          ],
        ),
      ),
    );
  }
}
```

### W trzech środowiskach

Test w maszynie wirtualnej zapisuje to, czego oczekujesz od Darta na komputerze. Numer linii w oczekiwanym stosie (`16:21`) zakłada, że w `roznice.dart` nie ma pierwszej linii z etykietą `// plik:`. Jeśli ją przepisujesz, wpisz `17:21`:

```dart
// plik: test/m1_1/roznice_test.dart
@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:strona/m1_1/roznice.dart';

void main() {
  test('maszyna wirtualna: 64-bitowe int, osobne double, pełny stos', () async {
    final wyniki = await zbadajRoznice();
    expect(wyniki['dwaDo53 + 1'], '9007199254740993');
    expect(wyniki['identical(1, 1.0)'], 'false');
    expect(wyniki['1.0.toString()'], '1.0');
    expect(wyniki['(1.0 as Object) is int'], 'false');
    expect(wyniki['~0'], '-1');
    expect(wyniki["bool.fromEnvironment('dart.library.html')"], 'false');
    expect(wyniki['Przepis(…).runtimeType'], 'Przepis');
    expect(
      wyniki['catch (_, stos)'],
      '#0      rzucBlad (package:strona/m1_1/roznice.dart:16:21)',
    );
    expect(wyniki['compute(_kwadrat, 7)'], '49');
    expect(wyniki['Isolate.run(…)'], '49');
  });
}
```

Test w przeglądarce ma dwa warianty oczekiwań, a `skip` wybiera właściwy według `kIsWasm`. Trzeci test sprawdza to, co jest wspólne dla JavaScriptu i WebAssembly:

```dart
// plik: test/m1_1/roznice_przegladarka_test.dart
@TestOn('browser')
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strona/m1_1/roznice.dart';

void main() {
  test('JavaScript: liczby to double, int ma 53 bity', () async {
    final wyniki = await zbadajRoznice();
    expect(wyniki['dwaDo53 + 1'], '9007199254740992');
    expect(wyniki['identical(1, 1.0)'], 'true');
    expect(wyniki['1.0.toString()'], '1');
    expect(wyniki['(1.0 as Object) is int'], 'true');
    expect(wyniki['~0'], '4294967295');
    expect(wyniki["bool.fromEnvironment('dart.library.html')"], 'true');
  }, skip: kIsWasm);

  test('WebAssembly: liczby jak w maszynie wirtualnej', () async {
    final wyniki = await zbadajRoznice();
    expect(wyniki['dwaDo53 + 1'], '9007199254740993');
    expect(wyniki['identical(1, 1.0)'], 'false');
    expect(wyniki['1.0.toString()'], '1.0');
    expect(wyniki['(1.0 as Object) is int'], 'false');
    expect(wyniki['~0'], '-1');
    expect(wyniki["bool.fromEnvironment('dart.library.html')"], 'false');
  }, skip: !kIsWasm);

  test('w przeglądarce compute działa, a Isolate.run rzuca', () async {
    final wyniki = await zbadajRoznice();
    expect(wyniki['compute(_kwadrat, 7)'], '49');
    expect(
      wyniki['Isolate.run(…)'],
      startsWith('UnsupportedError: Unsupported operation:'),
    );
    expect(wyniki['catch (_, stos)'], contains('rzucBlad'));
  });
}
```

`flutter test --platform chrome` kompiluje testy dartdevc, a z opcją `--wasm` kompilatorem dart2wasm. Uruchom ten plik w obu:

```console
$ flutter test --platform chrome test/m1_1/roznice_przegladarka_test.dart
…
00:00 +0: JavaScript: liczby to double, int ma 53 bity
00:00 +1: WebAssembly: liczby jak w maszynie wirtualnej
00:00 +1 ~1: w przeglądarce compute działa, a Isolate.run rzuca
00:00 +2 ~1: All tests passed!
$ flutter test --platform chrome --wasm test/m1_1/roznice_przegladarka_test.dart
…
00:00 +0: JavaScript: liczby to double, int ma 53 bity
00:00 +0 ~1: WebAssembly: liczby jak w maszynie wirtualnej
00:00 +1 ~1: w przeglądarce compute działa, a Isolate.run rzuca
00:00 +2 ~1: All tests passed!
```

`~1` to test pominięty przez `skip`. Pod koniec obu przebiegów konsola przeglądarki pokazuje ostrzeżenie „A message on the flutter/lifecycle channel was discarded before it could be handled.”. Plik używa zwykłego `test`, bez `testWidgets`, więc nikt nie słucha komunikatów silnika; na wynik to nie wpływa. `tool/testy.sh` uruchamia ten plik tylko jako JavaScript. Wariant `--wasm` uruchamiasz ręcznie, gdy chcesz sprawdzić kod pod kątem WebAssembly.

### W buildzie release

Testy w przeglądarce działają w trybie debug. Build release zmienia jeszcze nazwy. Zbuduj ekran z `--wasm`, wystaw i otwórz go raz bez parametru, raz z `?renderer=canvaskit`:

```console
$ flutter build web --wasm -t lib/m1_1/ekran_roznic.dart
```

![Ekran „Ten sam kod, różne wyniki” w wariancie WebAssembly: dwaDo53 + 1 = 9007199254740993, identical(1, 1.0) = false, 1.0.toString() = 1.0, ~0 = -1, runtimeType = minified:Class2123, stos z main.dart.wasm, Isolate.run rzuca UnsupportedError](img/m1_1_roznice_wasm.png)

![Ten sam ekran po angielsku w ciemnym motywie, w wariancie JavaScript: dwaDo53 + 1 = 9007199254740992, identical(1, 1.0) = true, 1.0.toString() = 1, ~0 = 4294967295, runtimeType = minified:aaO, stos z main.dart.js](img/m1_1_roznice_js.png)

Wszystkie wyniki obok siebie (stos wywołań w trybie debug pochodzi z testów):

| Wyrażenie | Maszyna wirtualna | JavaScript (dart2js) | WebAssembly (dart2wasm) |
|---|---|---|---|
| `dwaDo53 + 1` | 9007199254740993 | 9007199254740992 | 9007199254740993 |
| `identical(1, 1.0)` | `false` | `true` | `false` |
| `1.0.toString()` | `1.0` | `1` | `1.0` |
| `(1.0 as Object) is int` | `false` | `true` | `false` |
| `~0` | `-1` | `4294967295` | `-1` |
| `dart.library.html` | `false` | `true` | `false` |
| `runtimeType` w release | — | `minified:aaO` | `minified:Class2123` |
| stos, debug | `#0      rzucBlad (package:strona/m1_1/roznice.dart:16:21)` | `package:strona/m1_1/roznice.dart 16:21 (…spacje…) rzucBlad` | `at M.rzucBlad (http://localhost:65205/main.dart.wasm:wasm-function[7626]:0xb62e4)` |
| stos, release | — | `at Object.ag (http://localhost:8800/main.dart.js:4004:30)` | `at M (http://localhost:8800/main.dart.wasm:wasm-function[10789]:0x1c4103)` |

### Jak to działa

**Liczby.** W JavaScripcie `int` i `double` to ta sama liczba zmiennoprzecinkowa. Stąd `1` i `1.0` to ta sama wartość (`identical` zwraca `true`), `1.0` jest `int`, a `1.0.toString()` daje `1`, bo dart2js zamienia liczbę na tekst po javascriptowemu. Liczby całkowite są dokładne tylko do 2^53. Operacje bitowe działają jak w JavaScripcie na 32 bitach bez znaku, stąd `~0` = 4294967295. dart2wasm używa prawdziwych typów `i64` i `f64` z WebAssembly, więc jego wyniki zgadzają się z maszyną wirtualną. Kwoty w groszach mieszczą się w 2^53 z dużym zapasem. Kłopot sprawiają 64-bitowe identyfikatory (np. typu Snowflake), sumy kontrolne i maski bitowe: w wariancie JavaScript wyjdą inne niż w WebAssembly i na desktopie, bez żadnego błędu. Identyfikatory, które mogą przekroczyć 2^53, przesyłaj w JSON-ie jako tekst, bo liczba traci dokładność już przy parsowaniu.

**Nazwy typów.** W buildzie release oba kompilatory skracają nazwy klas, więc `runtimeType.toString()` daje `minified:…`. Porównanie `runtimeType == Przepis` nadal działa, ale tekst nazwy typu nie nadaje się do logiki, kluczy w mapie ani zapisu na dysku.

**Stosy wywołań.** Stos z buildu release wskazuje na skrócone nazwy w `main.dart.js` albo numery funkcji w `main.dart.wasm`, a nie na plik Darta. dart2js z opcją `--source-maps` daje mapę źródeł, z której narzędzia deweloperskie odtwarzają nazwy i linie Darta ([moduł 3.1](../03-wdrozenie/01-rozmiar-i-start.md)). Dla WebAssembly opcja `--no-strip-wasm` zostawia w pliku nazwy funkcji. Zbudowany tak `main.dart.wasm` urósł z 1,8 MB do 3,2 MB, a stos pokazał `at M.zbadajRoznice inner (…main.dart.wasm:wasm-function[10789]:0x1c402d)`: z nazwą funkcji wywołującej. Samej `rzucBlad` w stosie nie ma; kompilator najpewniej wbudował ją w miejsce wywołania. `runtimeType` pozostał skrócony.

> **Pułapka:** literał liczby całkowitej, której JavaScript nie przechowa dokładnie, kończy build JavaScript błędem, choć `flutter analyze` nic nie zgłasza:
>
> ```dart nocheck
> const duza = 9007199254740993; // ❌ BŁĄD KOMPILACJI dart2js
> ```
>
> ```console
> $ flutter build web -t lib/literal.dart
> Compiling lib/literal.dart for the Web...
> lib/literal.dart:4:16:
> Error: The integer literal 9007199254740993 can't be represented exactly in JavaScript.
>   const duza = 9007199254740993;
>                ^^^^^^^^^^^^^^^^
> Error: Compilation failed.
> Target dart2js failed: Error: Failed to compile application for the Web.
> ```
>
> Build `--wasm` też się nie uda, bo zawiera wariant JavaScript. Taki literał zapisz jako tekst i parsuj (`int.parse`) tylko w kodzie, który na pewno działa jako WebAssembly albo w maszynie wirtualnej, albo użyj `BigInt`.

## 6. Isolate'y na webie

Na desktopie ciężkie obliczenia przenosisz do osobnego isolate'u ([desktop 3.2, sekcja 4](../../04-desktop/03-natywne/02-ffi.md#4-wątek-ui-isolate-i-pomiar)). Na webie dodatkowych isolate'ów nie ma: ani dart2js, ani dart2wasm nie potrafią uruchomić drugiego isolate'u Darta. Wiersze z tabeli to pokazały.

**`compute` z `package:flutter/foundation.dart` działa, ale w głównym wątku.** Na webie Flutter podstawia własną implementację (`_isolates_web.dart`), która tylko odkłada wywołanie o jeden krok pętli zdarzeń i wykonuje funkcję na miejscu:

```dart zrodlo
  // To avoid blocking the UI immediately for an expensive function call, we
  // pump a single frame to allow the framework to complete the current set
  // of work.
  await null;
  return callback(message);
```

Kod z `compute` działa więc wszędzie, ale na webie długie obliczenie zatrzyma rysowanie i obsługę zdarzeń, a Chrome po kilku sekundach może zaproponować zamknięcie karty.

**`Isolate.run` z `dart:isolate` rzuca `UnsupportedError`.** Import `dart:isolate` się kompiluje, a wyjątek pojawia się dopiero przy wywołaniu. Komunikat zależy od kompilatora:

| Kompilator | Komunikat |
|---|---|
| dartdevc (test w Chrome) | `Unsupported operation: dart:isolate is not supported on dart4web` |
| dart2js (release) | `Unsupported operation: new RawReceivePort` |
| dart2wasm | `Unsupported operation: RawReceivePort` |

Wniosek dla kodu wspólnego z desktopem: używaj `compute`, a nie `Isolate.run`, gdy kod ma działać też na webie, i pamiętaj, że na webie nie zyskasz w ten sposób drugiego wątku. Obliczenie, które musi działać równolegle z interfejsem, wymaga na webie osobnego programu uruchomionego jako Web Worker; ta część tego nie robi.

## 7. Zgodność z WebAssembly: `dart:html` a `package:web`

Do API przeglądarki Dart miał kiedyś biblioteki `dart:html`, `dart:js` i `package:js`. dart2wasm ich nie obsługuje. Kod dla obu kompilatorów korzysta z `dart:js_interop` i `package:web` ([moduł 2.1](../02-interop/01-js-interop.md)). Co się dzieje z kodem, który importuje `dart:html`? Sprawdźmy to na kopii projektu.

> **Pułapka:** w starszych artykułach i odpowiedziach w internecie kod Fluttera na web sięga po API przeglądarki przez `dart:html`. Taki plik, zapisany w kopii projektu jako `lib/stary.dart` (nie dodawaj go do swojego), wygląda niewinnie:
>
> ```dart
> import 'dart:html';
>
> import 'package:material_ui/material_ui.dart';
>
> void main() {
>   window.console.log('dart:html działa');
>   runApp(const Placeholder());
> }
> ```
>
> Nie kompiluje się jednak do WebAssembly, co pokazują trzy kolejne polecenia.

Analizator ostrzega już przy imporcie:

```console
$ flutter analyze lib/stary.dart
   info • 'dart:html' is deprecated and shouldn't be used. Use package:web and dart:js_interop instead. Try replacing the use of the deprecated member with the replacement • lib/stary.dart:1:1 • deprecated_member_use
   info • Don't use web-only libraries outside Flutter web plugins. Try finding a different library for your needs • lib/stary.dart:1:1 • avoid_web_libraries_in_flutter
…
```

Zwykły `flutter build web` się udaje, ale próbna kompilacja do WebAssembly wypisuje, co jej przeszkadza:

```console
$ flutter build web -t lib/stary.dart
Compiling lib/stary.dart for the Web...
Wasm dry run findings:
Found incompatibilities with WebAssembly.

package:strona/stary.dart 1:1 - dart:html unsupported (0)

Consider addressing these issues to enable wasm builds. dart:html, dart:js, and legacy JS interop libraries are deprecated and planned for removal from the Dart SDK in a future release. Migrate your project to package:web and dart:js_interop.
See docs for more info: https://docs.flutter.dev/platform-integration/web/wasm
…
✓ Built build/web
```

Build `--wasm` kończy się błędem (kod wyjścia 1):

```console
$ flutter build web --wasm -t lib/stary.dart
…
lib/stary.dart:1:8: Error: Dart library 'dart:html' is not available on this platform.
import 'dart:html';
       ^
…
Note: WebAssembly compilation failed due to legacy web imports.
dart:html, dart:js, and legacy JS interop libraries are deprecated and planned for removal from the Dart SDK in a future release. Migrate your project to package:web and dart:js_interop.
See https://flutter.dev/to/wasm-errors for diagnostic and migration guidance.
Target dart2wasm failed: Error: Failed to compile application for the Web.
…
Error: Failed to compile application for the Web.
```

To samo dotyczy pakietów. Próbna kompilacja przy każdym `flutter build web` wymienia każdy plik, który importuje `dart:html`, z nazwą pakietu na początku (wyżej `package:strona/stary.dart`), więc wskaże też kłopotliwy pakiet. Przed dodaniem pakietu sprawdź na pub.dev znacznik „WASM ready”, w API pub.dev widoczny jako `is:wasm-ready`. Mają go na przykład `shared_preferences` i `go_router` z tego projektu.

Importy warunkowe psują się ciszej, bez błędu kompilacji. Pakiet, który wybiera implementację przez `if (dart.library.html)`, w WebAssembly dostanie implementację „nie dla przeglądarki”, bo stała jest tam fałszywa (tabela z sekcji 5). Warunek, który działa dla obu kompilatorów, to `if (dart.library.js_interop)`; tak samo zdefiniowano `kIsWeb` ([moduł 0.2](../00-start/02-projekt.md#3-tłumaczenia-i-rama-przykładów)).

## Ćwiczenia

### Ćwiczenie 1: Trzy liczby (Przewidź wynik)

Co dadzą te wyrażenia w maszynie wirtualnej, w JavaScripcie i w WebAssembly?

1. `'${10 / 2}'`
2. `'${0.1 + 0.2}'`
3. `2.0 == 2`

<details>
<summary>Odpowiedź</summary>

1. `5.0` w maszynie wirtualnej i w WebAssembly, `5` w JavaScripcie. Operator `/` zawsze daje `double`, a tylko JavaScript wypisuje całkowitą liczbę zmiennoprzecinkową bez `.0`.
2. Wszędzie `0.30000000000000004`. To zwykła arytmetyka zmiennoprzecinkowa, identyczna na każdej platformie.
3. Wszędzie `true`. Operator `==` porównuje wartości liczb, a nie ich typy.

Sprawdza to pierwszy test w `test/m1_1/cwiczenia_test.dart` z ćwiczenia 3: uruchom go poleceniami `flutter test`, `flutter test --platform chrome` i `flutter test --platform chrome --wasm`.

</details>

### Ćwiczenie 2: Wymuszony Skwasm (Przewidź wynik)

Budujesz listę przepisów zwykłym `flutter build web`, bez `--wasm`, i otwierasz `http://localhost:8001/?renderer=skwasm`. Co pokaże strona i konsola?

<details>
<summary>Odpowiedź</summary>

Strona zostanie pusta. Lista `builds` ma tylko wariant dart2js z CanvasKit i pusty wpis po próbnej kompilacji, a konfiguracja żąda Skwasm, więc loader odrzuca oba i rzuca wyjątek:

```console
Flutter Web: build dart2js/canvaskit was skipped: The application is configured to use the "skwasm" renderer; this build targets "canvaskit".
Flutter Web: build undefined/undefined was skipped: The application is configured to use the "skwasm" renderer; this build targets "undefined".
Flutter Web: no compatible build found for this browser.
Uncaught (in promise) Error: FlutterLoader could not find a build compatible with configuration and environment.
```

Parametr w adresie tylko wybiera spośród wariantów, które są w buildzie; nie zbuduje brakującego. W aplikacji produkcyjnej przyjmuj więc tylko te wartości, dla których build ma wariant, a pozostałe ignoruj, albo usuń przełącznik. Inaczej link ze złym parametrem otwiera pustą stronę.

</details>

### Ćwiczenie 3: Ilość składnika (Zadanie)

Przepis pokazuje ilość składnika: „2 jajka”, „2.5 szklanki mąki”. Ilości przychodzą jako `num`, czasem `2.0`. Naiwne `'$ilosc'` daje „2.0” na desktopie i w WebAssembly, a „2” w JavaScripcie. Napisz w `lib/m1_1/cwiczenie_ilosc.dart` funkcję `formatujIlosc(num)`, która wszędzie zwraca „2” dla `2.0` i „2.5” dla `2.5`, oraz test `test/m1_1/cwiczenia_test.dart`, który przejdzie w trzech środowiskach.

<details>
<summary>Rozwiązanie referencyjne</summary>

Liczba jest całkowita, gdy równa się swojej części całkowitej. `truncate()` zwraca `int`, a `int` wypisuje się wszędzie tak samo:

```dart
// plik: lib/m1_1/cwiczenie_ilosc.dart
/// Ilość składnika bez zbędnego „.0”, tak samo w maszynie wirtualnej,
/// w JavaScripcie i w WebAssembly: 2.0 → „2”, 2.5 → „2.5”.
String formatujIlosc(num ilosc) =>
    ilosc == ilosc.truncate() ? '${ilosc.truncate()}' : '$ilosc';
```

Test nie ma adnotacji `@TestOn`, bo ma działać w każdym środowisku. Stała `javaScript` wybiera oczekiwanie tam, gdzie wynik zależy od kompilatora:

```dart
// plik: test/m1_1/cwiczenia_test.dart
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strona/m1_1/cwiczenie_ilosc.dart';

/// Program z dart2js albo dartdevc: liczby to double JavaScriptu.
const javaScript = kIsWeb && !kIsWasm;

void main() {
  test('ćwiczenie 1: 10 / 2, 0.1 + 0.2 i 2.0 == 2', () {
    expect('${10 / 2}', javaScript ? '5' : '5.0');
    expect('${0.1 + 0.2}', '0.30000000000000004');
    expect(2.0 == 2, isTrue);
  });

  test('ćwiczenie 3: formatujIlosc wszędzie tak samo', () {
    expect(formatujIlosc(2.0), '2');
    expect(formatujIlosc(2), '2');
    expect(formatujIlosc(2.5), '2.5');
    expect(formatujIlosc(0.25), '0.25');
    // Naiwna wersja zależy od kompilatora.
    expect('${2.0}', javaScript ? '2' : '2.0');
  });
}
```

```console
$ flutter test test/m1_1/cwiczenia_test.dart
00:00 +2: All tests passed!
$ flutter test --platform chrome test/m1_1/cwiczenia_test.dart
…
00:00 +2: All tests passed!
$ flutter test --platform chrome --wasm test/m1_1/cwiczenia_test.dart
…
00:00 +2: All tests passed!
```

Plik bez adnotacji `tool/testy.sh` uruchamia tylko w maszynie wirtualnej. Dwa pozostałe przebiegi to twoje ręczne sprawdzenie, że funkcja nie zależy od kompilatora.

</details>

## Ściągawka

| Pojęcie / polecenie | Co robi / kiedy |
|---|---|
| `flutter build web --wasm` | dart2wasm + Skwasm (`main.dart.wasm`, `main.dart.mjs`) i zapasowy dart2js + CanvasKit |
| `--no-web-resources-cdn` | CanvasKit, Skwasm i czcionka zapasowa z własnego serwera zamiast z serwerów Google |
| `web/flutter_bootstrap.js` | własny szablon startu: `{{flutter_js}}`, `{{flutter_build_config}}`, `_flutter.loader.load({config})` |
| `config.renderer` | `"canvaskit"` lub `"skwasm"`: wymusza wariant spośród tych w buildzie |
| `verboseBuildSelection: true` | konsola wyjaśnia, dlaczego loader pominął wariant |
| `wasmAllowList` | włącza lub wyłącza WebAssembly dla silnika przeglądarki (`blink`, `gecko`, `webkit`) |
| zdarzenie `flutter-first-frame` | silnik wysyła je do `window` po pierwszej narysowanej klatce: punkt pomiaru startu |
| `COOP: same-origin` + `COEP: require-corp` (lub `credentialless`) | `crossOriginIsolated`, `SharedArrayBuffer`, wielowątkowy Skwasm |
| `forceSingleThreadedSkwasm`, `suppressMultithreadingWarning` | jednowątkowy Skwasm na życzenie, cisza w konsoli |
| liczby w JavaScripcie | `int` dokładny do 2^53, `1 == 1.0` identyczne, `1.0.toString()` = `1`, operacje bitowe 32-bitowe |
| liczby w WebAssembly | jak w maszynie wirtualnej |
| `runtimeType.toString()` w release | `minified:…`; nie używaj w logice |
| `--source-maps`, `--no-strip-wasm` | czytelniejsze stosy wywołań dla dart2js i dart2wasm |
| `compute` na webie | działa, ale w głównym wątku |
| `Isolate.run` na webie | `UnsupportedError` |
| `dart:html`, `dart:js`, `package:js` | nie kompilują się do WebAssembly; zamiast nich `dart:js_interop` i `package:web` |
| `if (dart.library.js_interop)` | import warunkowy dla obu kompilatorów webowych (`dart.library.html` jest w WebAssembly fałszywe) |

## Podsumowanie

1. `flutter build web --wasm` dodaje do buildu `main.dart.wasm` i `main.dart.mjs`. Po kompresji program WebAssembly waży prawie tyle samo co JavaScript, a cały wariant jest mniejszy głównie dzięki mniejszej bibliotece Skwasm.
2. Loader wybiera wariant z góry, na podstawie testu możliwości przeglądarki i konfiguracji. Własny `web/flutter_bootstrap.js` przekazuje mu konfigurację, np. `renderer` z adresu strony.
3. W pomiarach przez protokół DevTools wariant WebAssembly rysował pierwszą klatkę wyraźnie wcześniej, a przy spowolnionym procesorze prawie dwa razy wcześniej. Przewijanie lekkiej listy było płynne we wszystkich wariantach.
4. Skwasm rysuje w osobnym wątku tylko na stronie odizolowanej od innych źródeł, czyli z nagłówkami COOP i COEP. Bez nich działa jednowątkowo i ostrzega w konsoli.
5. W JavaScripcie `int` i `double` to ta sama liczba zmiennoprzecinkowa; WebAssembly liczy jak maszyna wirtualna. Nazwy typów i stosy wywołań w buildzie release są skrócone.
6. Na webie nie uruchomisz drugiego isolate'u: `compute` działa w głównym wątku, a `Isolate.run` rzuca `UnsupportedError`. Kod z `dart:html` nie skompiluje się do WebAssembly; zastępują go `dart:js_interop` i `package:web`.

<!-- nawigacja -->

---

**Poprzedni moduł:** [0.2 Projekt strona](../00-start/02-projekt.md) · **Następny moduł:** [1.2 Adresy i zachowanie przeglądarki](02-adres.md) · [Spis treści](../../README.md#część-5-flutter-w-przeglądarce)
