---
id: "0.1"
title: "Aplikacja webowa Fluttera w pigułce"
difficulty: "beginner"
section: "00-start"
prerequisites:
  - "Aplikacja desktopowa Fluttera w pigułce"
  - "Języki na webie"
---

# 0.1 Aplikacja webowa Fluttera w pigułce

## Informacje o module

- **Poziom trudności:** beginner
- **Wymagania wstępne:** z [części 4](../../README.md#część-4-flutter-na-desktopie-macos-i-linux) moduł [Aplikacja desktopowa Fluttera w pigułce](../../04-desktop/00-start/01-w-pigulce.md) (embedder, wątki, co robi Dart, a co platforma); z [części 3](../../README.md#część-3-języki-i-motywy) moduł [Języki na webie](../../03-jezyki-i-motywy/01-jezyki/06-web.md)
- **Cele nauki:**
  1. Wiedzieć, z czego składa się aplikacja Fluttera w przeglądarce: twój kod, framework i silnik webowy w jednym skompilowanym programie oraz biblioteka graficzna w WebAssembly
  2. Prześledzić start strony od `index.html` przez `flutter_bootstrap.js` do pierwszej klatki i znać pliki, które pobiera przeglądarka, z ich rozmiarami
  3. Znać renderery CanvasKit i Skwasm oraz kompilatory dartdevc, dart2js i dart2wasm i wiedzieć, który z nich działa w danym buildzie
  4. Rozumieć, co Flutter wstawia do DOM strony i kiedy pojawia się w nim tekst dla czytników ekranu
  5. Ocenić, kiedy Flutter na webie ma sens, a kiedy nie: wyszukiwarki, rozmiar, zaznaczanie tekstu, wejście
  6. Znać plan tej części

---

Z poprzednich części umiesz uruchomić aplikację w Chrome poleceniem `flutter run -d chrome`, a [moduł o językach na webie](../../03-jezyki-i-motywy/01-jezyki/06-web.md) pokazał już część tego, co dzieje się pod spodem: atrybut `lang`, tytuł karty, pliki z buildu i silnik graficzny pobierany z serwerów Google. Ta część traktuje przeglądarkę jako platformę docelową. Aplikacja ma adres, który można skopiować i otworzyć w nowej karcie, korzysta z API przeglądarki przez JavaScript, zapisuje dane w przeglądarce, działa bez sieci i trzeba ją gdzieś wdrożyć z właściwymi nagłówkami HTTP.

Większość tych tematów wynika z tego, czym aplikacja Fluttera jest dla przeglądarki. Strona w Reakcie albo w zwykłym HTML to drzewo elementów, które przeglądarka sama układa i rysuje. Aplikacja Fluttera to program, który rysuje każdy piksel na płótnie `<canvas>` i trzyma obok niego kilka ukrytych elementów HTML. Ten moduł pokazuje to na prawdziwym buildzie pustego projektu z `flutter create --empty`, otwartym w Chrome sterowanym przez Puppeteera, i na źródłach Fluttera 3.50.2. Projekt tej części utworzysz w [module 0.2](02-projekt.md).

Bez tego obrazu łatwo przenieść na Fluttera oczekiwania wobec zwykłej strony: że tekst da się zaznaczyć, że wyszukiwarka przeczyta treść, że Cmd+F znajdzie słowo. Żadna z tych rzeczy nie działa sama, a o tym, czy Flutter w ogóle pasuje do projektu, lepiej wiedzieć przed napisaniem pierwszego ekranu.

Mapa pojęć:

| Pojęcie | Jednym zdaniem | Gdzie dalej |
|---|---|---|
| silnik webowy | `dart:ui` napisane w Darcie, kompilowane razem z twoim kodem | sekcja 1 |
| `flutter_bootstrap.js` | skrypt startowy: kod ładujący i opis buildu | sekcja 2, [3.1](../03-wdrozenie/01-rozmiar-i-start.md) |
| CanvasKit | biblioteka graficzna Skia w WebAssembly, renderer buildu JavaScript | sekcja 3 |
| Skwasm | Skia w WebAssembly dla buildu `--wasm`, może rysować w osobnym wątku | sekcja 3, [1.1](../01-przegladarka/01-js-czy-wasm.md) |
| dartdevc, dart2js, dart2wasm | kompilatory Darta: wersja debug, build JavaScript, build WebAssembly | sekcja 3, [1.1](../01-przegladarka/01-js-czy-wasm.md) |
| `<flutter-view>` | element HTML, w którym żyje aplikacja: płótno, semantyka, pole tekstowe | sekcja 4, [2.2](../02-interop/02-html-i-osadzanie.md) |
| semantyka | ukryte elementy HTML z tekstem i rolami dla czytników ekranu | sekcja 4 |

## 1. Trzy warstwy w przeglądarce

[Flutter w pigułce](../../01-podstawy/00-start/01-flutter-w-pigulce.md#1-trzy-warstwy-framework-silnik-embedder) dzielił Fluttera na framework w Darcie, silnik w C++ i embedder platformy, a [desktop 0.1](../../04-desktop/00-start/01-w-pigulce.md#1-trzy-warstwy-z-bliska) pokazał, jak wygląda to na macOS i Linuksie. W przeglądarce ten podział wygląda inaczej, bo przeglądarka nie uruchomi kodu C++ i nie da dostępu do okna systemu.

**Silnik jest napisany w Darcie.** Biblioteka `dart:ui`, na której stoi cały framework, ma na webie własną implementację w `engine/src/flutter/lib/web_ui/` w repozytorium Fluttera. To kod Darta, który tworzy elementy HTML, nasłuchuje zdarzeń przeglądarki, zarządza widokami, buduje drzewo semantyki i układa tekst. Kompilator łączy go z frameworkiem i z twoim kodem w jeden program: `main.dart.js` w buildzie JavaScript albo `main.dart.wasm` w buildzie WebAssembly. Widać to po napisach w wyniku buildu pustego projektu: etykieta przycisku dostępności z silnika leży w tym samym pliku co tekst aplikacji.

```console
$ grep -o "flt-semantics-placeholder\|Enable accessibility\|Hello World" build/web/main.dart.js | sort | uniq -c
   2 Enable accessibility
   1 Hello World
   2 flt-semantics-placeholder
```

**Rysuje Skia skompilowana do WebAssembly.** Silnik webowy nie rysuje sam. Polecenia rysowania z frameworka przekazuje bibliotece graficznej Skia, tej samej rodziny co na innych platformach, tylko skompilowanej do WebAssembly. Są dwa warianty: CanvasKit i Skwasm (sekcja 3). Oba rysują przez WebGL na elemencie `<canvas>`. Biblioteka graficzna to osobny plik `.wasm`, pobierany przy starcie obok programu.

**Embedderem jest przeglądarka i kilka plików z `web/`.** Nie ma runnera w Swifcie ani w C++. Stronę zaczyna `web/index.html` z twojego projektu, a resztę startu załatwia skrypt `flutter_bootstrap.js`, który generuje build. Zdarzenia myszy, klawiatury i zmiany rozmiaru przychodzą od przeglądarki jako zdarzenia DOM, a silnik webowy zamienia je na zdarzenia Fluttera.

```mermaid
flowchart TB
    subgraph js["main.dart.js albo main.dart.wasm: jeden program skompilowany z Darta"]
        app["twój kod<br/>lib/main.dart"] --> fw["framework Fluttera<br/>widgets, rendering, material_ui"]
        fw --> ui["dart:ui<br/>silnik webowy w Darcie: widoki, zdarzenia, semantyka, tekst"]
    end
    ui --> gfx["biblioteka graficzna Skia w WebAssembly<br/>CanvasKit (canvaskit.wasm) albo Skwasm (skwasm.wasm)"]
    gfx --> canvas["&lt;canvas&gt; w &lt;flutter-view&gt;<br/>WebGL"]
    ui --> dom["elementy HTML obok płótna<br/>semantyka, pole do wpisywania tekstu"]
    przegl["przeglądarka: index.html, flutter_bootstrap.js,<br/>zdarzenia myszy i klawiatury, pasek adresu"] --> ui
```

> **Na desktopie:** twój Dart działa na wątku platformy razem z pętlą zdarzeń AppKit albo GTK ([desktop 0.1, sekcja 3](../../04-desktop/00-start/01-w-pigulce.md#3-wątki-i-rysowanie)). W przeglądarce jest podobnie: program Darta działa w głównym wątku strony, razem z obsługą zdarzeń DOM. Długie obliczenie zamraża całą kartę. Wyjątkiem jest rysowanie w Skwasm, które może iść w osobnym wątku przeglądarki (sekcja 3).

## 2. Od `index.html` do pierwszej klatki

Zbudujmy pusty projekt (`flutter create --empty`, ekran z napisem „Hello World!”) poleceniem `flutter build web` i otwórzmy wynik w Chrome. Skrypt z Puppeteerem wypisuje każdą odpowiedź serwera w kolejności, w jakiej przychodzą: kod odpowiedzi, liczbę bajtów przesłanych siecią, typ i adres. To ta sama informacja, którą pokazuje karta Network w narzędziach deweloperskich Chrome. Strona leży na lokalnym serwerze bez kompresji, więc przy plikach z `localhost` liczba bajtów to mniej więcej rozmiar pliku:

```console
[sieć] 200 2273 text/html http://localhost:8800/
[sieć] 200 14322 text/javascript http://localhost:8800/flutter_bootstrap.js
[sieć] 200 1102 application/json http://localhost:8800/manifest.json
[sieć] 200 1104 image/png http://localhost:8800/favicon.png
[sieć] 200 5480 image/png http://localhost:8800/icons/Icon-192.png
[sieć] 200 1823904 text/javascript http://localhost:8800/main.dart.js
[sieć] 200 275 application/json http://localhost:8800/assets/FontManifest.json
[sieć] 200 1191 font/otf http://localhost:8800/assets/fonts/MaterialIcons-Regular.otf
[sieć] 200 24836 text/javascript https://www.gstatic.com/flutter-canvaskit/243fd893673d44defeb76ee3f6d310a5f386b419/chromium/canvaskit.js
[sieć] 200 1567999 application/wasm https://www.gstatic.com/flutter-canvaskit/243fd893673d44defeb76ee3f6d310a5f386b419/chromium/canvaskit.wasm
[sieć] 200 63498 font/woff2 https://fonts.gstatic.com/s/roboto/v32/KFOmCnqEu92Fr1Me4GZLCzYlKw.woff2
```

Przejdźmy przez to po kolei.

**`index.html`** to plik `web/index.html` z projektu, skopiowany do buildu. Nie ma w nim treści aplikacji, tylko nagłówek (tytuł, ikony, odnośnik do `manifest.json`) i jedną linię w `<body>`:

```html
<script src="flutter_bootstrap.js" async></script>
```

**`flutter_bootstrap.js`** generuje `flutter build` z szablonu, jeśli projekt nie ma własnego pliku `web/flutter_bootstrap.js`. Szablon ma trzy linie (`generateDefaultFlutterBootstrapScript` w `flutter_tools/lib/src/web/bootstrap.dart`):

```dart zrodlo
  return '''
{{flutter_js}}
{{flutter_build_config}}
_flutter.loader.load($serviceWorkerSettings);
''';
```

W miejsce `{{flutter_js}}` build wstawia kod ładujący, ten sam co w pliku `flutter.js` (13 KB, zminifikowany). W miejsce `{{flutter_build_config}}` wstawia opis buildu. Koniec wygenerowanego pliku wygląda tak (skrót `wasmHashes` to sumy kontrolne plików `.wasm`, tu pominięte):

```js
_flutter.buildConfig = {"engineRevision":"243fd893673d44defeb76ee3f6d310a5f386b419","wasmHashes":{…},"builds":[{"compileTarget":"dart2js","renderer":"canvaskit","mainJsPath":"main.dart.js"},{}]};

_flutter.loader.load({
  serviceWorkerSettings: {
    serviceWorkerVersion: "1065282730" /* Flutter's service worker is deprecated and will be removed in a future Flutter release. */
  }
});
```

Najważniejsza jest lista `builds`. Każdy wpis opisuje jeden wariant aplikacji: czym go skompilowano (`compileTarget`) i czym rysuje (`renderer`). `_flutter.loader.load` przegląda listę po kolei i bierze pierwszy wpis, który ta przeglądarka obsłuży (`loader.js` w `engine/src/flutter/lib/web_ui/flutter_js/src/`). Zwykły build ma jeden prawdziwy wpis. Pusty obiekt `{}` na końcu zostawia próbna kompilacja do WebAssembly (sekcja 3), która przy zwykłym buildzie nic nie buduje (`getBuildConfig` zwraca pusty opis, gdy `compilerConfig.dryRun`). Ustawień service workera nie omawiamy tutaj: Flutter 3.50 sam oznacza je jako przestarzałe, a [moduł 3.2](../03-wdrozenie/02-pwa-i-serwer.md) pokaże, co z tego wynika.

**Program i biblioteka graficzna ładują się równolegle.** Gdy loader wybierze build, zaczyna pobierać bibliotekę graficzną i jednocześnie wstawia do strony `<script src="main.dart.js">` (stąd komunikat `Injecting <script> tag. Using callback.` w konsoli). `main.dart.js` po wczytaniu woła `_flutter.loader.didCreateEngineInitializer`. Bez własnej konfiguracji loader od razu wykonuje `initializeEngine(config)`, a potem `runApp()`:

```js zrodlo
    onEntrypointLoaded ??= (engineInitializer) => {
      engineInitializer.initializeEngine(config).then((appRunner) => appRunner.runApp())
    };
```

Ta kolejność ma znaczenie dla [modułu 3.1](../03-wdrozenie/01-rozmiar-i-start.md): własny `onEntrypointLoaded` pozwala pokazać ekran ładowania i schować go dopiero po starcie.

**CanvasKit przychodzi z serwerów Google.** Adres `www.gstatic.com/flutter-canvaskit/<wersja silnika>/` bierze się z `engineRevision` w opisie buildu. Loader tak wybiera bazowy adres, chyba że build ma `useLocalCanvasKit` (opcja `--no-web-resources-cdn`) albo strona poda własny `canvasKitBaseUrl` (`getCanvaskitBaseUrl` w `utils.js`). Domyślna czcionka Roboto też przychodzi z `fonts.gstatic.com`. Co z tego wynika, gdy serwery Google są niedostępne, pokazał już [moduł o językach na webie](../../03-jezyki-i-motywy/01-jezyki/06-web.md#5-bez-dostępu-do-serwerów-google).

Cały start w jednym diagramie:

```mermaid
sequenceDiagram
    participant P as Przeglądarka
    participant B as flutter_bootstrap.js
    participant S as Serwer aplikacji
    participant G as www.gstatic.com
    P->>S: GET / (index.html)
    P->>S: GET flutter_bootstrap.js
    Note over B: kod ładujący (flutter.js)<br/>+ _flutter.buildConfig
    B->>B: _flutter.loader.load(): wybór buildu z listy builds
    par równolegle
        B->>G: canvaskit.js + canvaskit.wasm (albo skwasm.*)
    and
        B->>S: main.dart.js (albo main.dart.mjs + main.dart.wasm)
    end
    Note over P: main.dart.js woła<br/>_flutter.loader.didCreateEngineInitializer
    B->>P: initializeEngine(config), potem runApp()
    P->>S: assets/FontManifest.json, czcionki
    Note over P: main() z twojego kodu,<br/>pierwsza klatka w #lt;flutter-view#gt;
```

### Ile to waży

Rozmiary plików z buildu pustego projektu i liczba bajtów, które Chrome faktycznie przesłał. Serwery Google kompresują odpowiedzi, lokalny serwer z przykładu nie. Kolumna `gzip -9` pokazuje, ile dałaby kompresja na twoim serwerze:

| Plik | Rozmiar | `gzip -9` | Przesłane w przykładzie |
|---|---|---|---|
| `main.dart.js` (twój kod, framework, silnik) | 1 823 707 | 540 569 | 1 823 904 |
| `canvaskit/chromium/canvaskit.wasm` | 5 463 539 | 2 071 205 | 1 567 999 (z gstatic) |
| `canvaskit/chromium/canvaskit.js` | 86 270 | | 24 836 (z gstatic) |
| `flutter_bootstrap.js` | 14 127 | 5 579 | 14 322 |
| Roboto (`fonts.gstatic.com`) | | | 63 498 |
| reszta (`index.html`, ikony, manifest, czcionka ikon) | 10 288 | | 11 425 |

Pusty ekran z jednym napisem to więc około 1,8 MB JavaScriptu i 5,5 MB WebAssembly przed kompresją, a po kompresji ponad 2 MB do pobrania przy pierwszej wizycie. Przy kolejnych wizytach przeglądarka bierze większość z pamięci podręcznej. Katalog `build/web/canvaskit/` ma 36 MB, ale to wszystkie warianty biblioteki naraz razem z plikami `.symbols` do odczytywania stosu wywołań; przeglądarka pobiera z nich jeden wariant. Jak to zmniejszać i mierzyć, pokażą moduły [1.1](../01-przegladarka/01-js-czy-wasm.md) i [3.1](../03-wdrozenie/01-rozmiar-i-start.md).

## 3. Renderery i kompilatory

Każdy build webowy to para: kompilator, który zamienia Darta na coś, co przeglądarka wykona, i renderer, czyli wariant biblioteki graficznej.

### Kompilatory

| Kompilator | Kiedy działa | Wynik |
|---|---|---|
| dartdevc (DDC) | `flutter run` w trybie debug, `flutter test --platform chrome` | wiele małych modułów JavaScript, szybka ponowna kompilacja, hot reload |
| dart2js | `flutter build web`, `flutter run --release` | jeden zoptymalizowany `main.dart.js` (plus części przy `deferred`) |
| dart2wasm | `flutter build web --wasm`, `flutter run --wasm` | `main.dart.wasm` i mały `main.dart.mjs` z kodem pomocniczym w JavaScripcie |

Wersja debug jest więc inna niż to, co dostanie użytkownik: inny kompilator, inny rozmiar, inne zachowanie w szczegółach. Dlatego w [module 0.2](02-projekt.md) obejrzysz też prawdziwy build, a każdy moduł tej części sprawdza przykłady na buildzie release.

WebAssembly z dart2wasm wymaga od przeglądarki obsługi kilku nowych rozszerzeń WebAssembly. Loader sprawdza je przy starcie, kompilując próbne bajty (`supports_dart2wasm.js`), a komunikat przy braku wsparcia je wymienia: „dart2wasm requires WebAssembly features (WasmGC, SIMD, js-string builtins, try_table)”. Chrome 159 ma je wszystkie.

### Renderery

W Flutterze 3.50 narzędzie `flutter` zna dwa renderery i każdy kompilator ma swój domyślny (`WebRendererMode` w `flutter_tools/lib/src/web/compile.dart`):

```dart zrodlo
  static const WebRendererMode defaultForJs = WebRendererMode.canvaskit;
  static const WebRendererMode defaultForWasm = WebRendererMode.skwasm;
```

- **CanvasKit** to Skia skompilowana do WebAssembly z cienką warstwą JavaScript. Działa z programem dart2js: silnik webowy w JavaScripcie wywołuje funkcje CanvasKit. To renderer zwykłego `flutter build web`.
- **Skwasm** to Skia skompilowana tak, żeby program dart2wasm wywoływał ją bezpośrednio, z WebAssembly do WebAssembly. Jest mniejsza (`skwasm.wasm` ma 3,6 MB wobec 5,5 MB `chromium/canvaskit.wasm`) i umie rysować w osobnym wątku przeglądarki (Web Worker). Do tego strona musi być „odizolowana od innych źródeł” (cross-origin isolated): serwer wysyła dwa nagłówki HTTP, COOP i COEP, które odcinają stronę od okien i zasobów innych serwerów, chyba że te wyraźnie się na to zgodzą. Bez nich Skwasm działa w jednym wątku i mówi o tym w konsoli (cytat niżej). Nagłówki ustawisz w [module 1.1](../01-przegladarka/01-js-czy-wasm.md).

Build `--wasm` zawiera oba warianty. W opisie buildu pustego projektu są dwa wpisy, najpierw WebAssembly, potem JavaScript jako zapas:

```js
"builds":[{"compileTarget":"dart2wasm","renderer":"skwasm","mainWasmPath":"main.dart.wasm","jsSupportRuntimePath":"main.dart.mjs"},{"compileTarget":"dart2js","renderer":"canvaskit","mainJsPath":"main.dart.js"}]
```

Chrome dostaje pierwszy wariant. Ten sam pusty projekt zbudowany z `--wasm` pobiera:

```console
[sieć] 200 29053 text/javascript http://localhost:8800/main.dart.mjs
[sieć] 200 1433811 application/wasm http://localhost:8800/main.dart.wasm
[sieć] 200 15629 text/javascript https://www.gstatic.com/flutter-canvaskit/243fd893673d44defeb76ee3f6d310a5f386b419/skwasm.js
[konsola] Flutter Web: Skwasm uses multi-threading and web workers for better performance, but your page needs to be cross-origin isolated to support multi-threading. Skwasm will run in single-threaded mode.
To enable multithreading, serve your app with these HTTP response headers:
  Cross-Origin-Opener-Policy: same-origin
  Cross-Origin-Embedder-Policy: require-corp
See https://web.dev/articles/coop-coep for guidance.
To silence this warning, set `suppressMultithreadingWarning: true` in your Flutter configuration.
[sieć] 200 1233848 application/wasm https://www.gstatic.com/flutter-canvaskit/243fd893673d44defeb76ee3f6d310a5f386b419/skwasm.wasm
```

`main.dart.js` leży w buildzie, ale Chrome go nie pobiera. Pobrałaby go przeglądarka, która nie przejdzie testu z dart2wasm. Dla przeglądarek innych niż oparte na Chromium loader domyślnie wyłącza WebAssembly (`defaultWasmSupport` w `browser_environment.js`) i bierze wariant JavaScript; tego zachowania ta część nie uruchamia, bo pracuje tylko w Chrome.

> **Pułapka:** starsze artykuły i odpowiedzi w internecie wybierają renderer opcją `--web-renderer`, często z wartością `html` (renderer z elementów HTML zamiast płótna). We Flutterze 3.50 tej opcji nie ma, a `WebRendererMode` zna tylko `canvaskit` i `skwasm`. Polecenie ze starego artykułu kończy się od razu:
>
> ```console
> $ flutter build web --web-renderer=html
> Could not find an option named "--web-renderer".
> ```
>
> Renderer wynika z kompilatora: dart2js rysuje przez CanvasKit, dart2wasm przez Skwasm.

### Warianty CanvasKit

W `build/web/canvaskit/` jest kilka wersji biblioteki. Loader (`canvaskit_loader.js` i `skwasm_loader.js`) wybiera je według tego, co umie przeglądarka:

| Katalog lub plik | Kiedy | Rozmiar `.wasm` |
|---|---|---|
| `chromium/canvaskit.*` | przeglądarka ma `Intl.v8BreakIterator`, `Intl.Segmenter` i `ImageDecoder`, czyli Chrome; wariant „zoptymalizowany dla przeglądarek Chromium” (opis `CanvasKitVariant.chromium` w `configuration.dart`) | 5 463 539 |
| `canvaskit.*` | pozostałe przeglądarki albo `canvasKitVariant: "full"` w konfiguracji | 7 315 452 |
| `webparagraph/canvaskit.*` | tylko z `preferWebParagraph: true` w konfiguracji (domyślnie `false`) i w przeglądarce z `TextCluster` | 3 753 480 |
| `skwasm.*` | build `--wasm` w Chrome | 3 612 593 |
| `skwasm_heavy.*` | build `--wasm` w przeglądarce bez tych API | 5 232 730 |
| `wimp.*` | tylko z `enableWimp: true` w konfiguracji: eksperymentalny wariant Skwasm, który nie ma jeszcze wersji „heavy” (loader pisze wtedy `wimp_heavy is required but it hasn't been implemented yet`) | 3 604 775 |

W tej części Chrome zawsze bierze `chromium/canvaskit` albo `skwasm`. Pozostałych wariantów nie używamy.

## 4. Co Flutter wstawia do strony

Zobaczmy DOM pustego projektu po starcie, tak jak w zakładce Elements narzędzi deweloperskich. Skrypt wypisał drzewo elementów z atrybutami (bez długich stylów):

```html
<body flt-embedding="full-page" flt-renderer="canvaskit" flt-build-mode="release" spellcheck="false">
  <flt-semantics-placeholder role="button" aria-live="polite" tabindex="0" aria-label="Enable accessibility">
  <script src="flutter_bootstrap.js" async="">
  <p aria-hidden="true">flutter typography measurement</p>
  <div flt-safe-area-probe="">
  <flutter-view flt-view-id="0" tabindex="-1">
    <flt-glass-pane>
      #shadow-root
        <flt-scene-host>
          <flt-scene>
            <flt-canvas-container>
              <canvas aria-hidden="true" width="900" height="600">
        <style id="flt-internals-stylesheet">
    <flt-text-editing-host>
    <flt-semantics-host>
    <style id="flt-text-editing-stylesheet">
  <flt-announcement-host>
    <flt-announcement-polite aria-live="polite">
    <flt-announcement-assertive aria-live="assertive">
```

Najważniejsze elementy:

- **`<body>`** dostaje atrybuty z informacją, jak aplikacja jest osadzona (`full-page`: cała strona), którym rendererem rysuje i w jakim trybie ją zbudowano. Build `--wasm` ma tu `flt-renderer="skwasm"`. Silnik ustawia też na `<body>` styl z `user-select: none`, więc przeglądarka nie zaznacza niczego na stronie.
- **`<flutter-view>`** to widok aplikacji. Na całej stronie jest jeden, z identyfikatorem 0. Aplikację można też osadzić w wybranym elemencie istniejącej strony, nawet w kilku widokach naraz ([moduł 2.2](../02-interop/02-html-i-osadzanie.md)).
- **`<canvas>`** w `flt-glass-pane` (za tzw. shadow root, czyli we własnym, odizolowanym poddrzewie DOM) to płótno, na którym Skia rysuje całą aplikację. Ma `aria-hidden="true"`: dla czytnika ekranu płótno jest puste.
- **`flt-text-editing-host`** jest pusty, dopóki nie klikniesz w pole tekstowe. Wtedy silnik wstawia tu prawdziwy, niewidoczny element `<input>` albo `<textarea>`, który odbiera klawiaturę, metodę wprowadzania tekstu i autouzupełnianie przeglądarki. Pole widzisz narysowane na płótnie, ale piszesz w ukrytym elemencie HTML.
- **`flt-semantics-host`** jest pusty. W nim pojawia się drzewo semantyki, ale dopiero po włączeniu dostępności.

### Semantyka: kiedy tekst trafia do DOM

Napis „Hello World!” istnieje tylko jako piksele na płótnie. Skrypt sprawdził to dwa razy: `document.body.innerText` nie zawiera tego napisu, a `window.find('Hello World')`, czyli wyszukiwanie w treści strony, zwraca `false`.

Tekst i role widgetów trafiają do DOM przez **semantykę**: silnik buduje z drzewa semantyki Fluttera elementy `<flt-semantics>` z atrybutami ARIA, które czyta czytnik ekranu. Budowanie tego drzewa kosztuje, więc na webie jest domyślnie wyłączone. Zamiast niego silnik wstawia na początek `<body>` jeden niewidoczny przycisk `flt-semantics-placeholder` z etykietą „Enable accessibility”. Jest pierwszym elementem, do którego dojdziesz klawiszem Tab, a czytnik ekranu przeczyta jego etykietę. Kliknięcie go (myszą, klawiaturą albo przez czytnik) włącza semantykę do końca działania strony i usuwa przycisk (`DesktopSemanticsEnabler.tryEnableSemantics` w `semantics/semantics_helper.dart`).

Po kliknięciu przycisku przez skrypt ten sam pusty projekt ma w `flt-semantics-host` pięć zagnieżdżonych elementów, a w najgłębszym napis:

```html
<flt-semantics id="flt-semantic-node-4" style="…; width: 78.4688px; height: 20px; transform: matrix(1, 0, 0, 1, 410.766, 290);">
  <span tabindex="-1" style="display: inline-block; …">Hello World!</span>
</flt-semantics>
```

Każdy element semantyki ma położenie i rozmiar widgetu, z którego powstał, i leży nad nim. Cała warstwa jest przezroczysta (`filter: opacity(0%)` na korzeniu), więc widzisz płótno, a czytnik ekranu i przeglądarka widzą tekst. Teraz `window.find('Hello World')` zwraca `true`.

Semantykę może też włączyć aplikacja, wywołując `SemanticsBinding.instance.ensureSemantics()` z `package:flutter/semantics.dart` po `runApp`. Pusty projekt z tym wywołaniem ma drzewo semantyki od startu i nie ma przycisku „Enable accessibility”. Ceną jest praca przy każdej klatce, która zmienia drzewo semantyki.

## 5. Kiedy web ma sens, a kiedy nie

Rysowanie na płótnie i duży program startowy mają konsekwencje, które decydują o tym, czy Flutter na webie w ogóle pasuje do projektu.

**Wyszukiwarki.** Serwer zwraca dla każdego adresu ten sam `index.html` bez treści, a tekst aplikacji pojawia się dopiero po pobraniu i wykonaniu kilku megabajtów kodu, w dodatku tylko na płótnie. Nawet z włączoną semantyką treść jest w przezroczystej warstwie zbudowanej przez JavaScript. Robot wyszukiwarki, który nie wykonuje JavaScriptu, nie zobaczy nic poza nagłówkiem `index.html`. Co da się z tym zrobić, a czego nie, opisze [moduł 1.2](../01-przegladarka/02-adres.md).

**Rozmiar i pierwszy start.** Pusty ekran to ponad 2 MB po kompresji (sekcja 2). Dla strony, na którą ktoś wchodzi raz z wyszukiwarki, to dużo. Dla aplikacji, której ktoś używa codziennie, pierwszy start jest jednorazowy, a reszta przychodzi z pamięci podręcznej.

**Zaznaczanie i wyszukiwanie tekstu.** Przeglądarka nie zaznacza niczego (`user-select: none`), a zwykłe `Text` to piksele. W pustym projekcie przeciągnięcie myszą po napisie i podwójne kliknięcie nie zaznaczają nic, a `window.getSelection()` jest pusty. Ten sam ekran z `SelectionArea` nad `Center` zaznacza napis po przeciągnięciu, a Cmd+C kopiuje do schowka „Hello World!” (odczytane przez `navigator.clipboard.readText()`). Zaznaczanie robi wtedy Flutter, nie przeglądarka: `window.getSelection()` nadal jest pusty, a podświetlenie jest narysowane na płótnie.

![Napis „Hello World!” zaznaczony myszą w aplikacji Fluttera z widgetem SelectionArea; podświetlenie zaznaczenia w kolorze motywu](img/m0_1_zaznaczanie.png)

Cmd+F przeglądarki szuka w DOM, więc bez semantyki nie znajdzie niczego. Zachowania przeglądarki, których użytkownik oczekuje (zaznaczanie, menu kontekstowe, otwieranie linku w nowej karcie), omówi [moduł 1.2](../01-przegladarka/02-adres.md).

**Wejście.** Klawiatura trafia najpierw do przeglądarki. Skróty przeglądarki (Cmd+F, Cmd+S, Cmd+L) mogą się zderzyć z twoimi ([część 1, moduł 3.2](../../01-podstawy/03-formularze/02-fokus-klawiatura.md)), a pola tekstowe działają przez ukryte elementy HTML z sekcji 4, więc autouzupełnianie i metody wprowadzania zależą od przeglądarki.

W skrócie:

| Flutter na webie pasuje | Lepiej zwykły HTML (albo framework HTML) |
|---|---|
| aplikacja po zalogowaniu: panel, edytor, narzędzie, gra | strona, która ma się znaleźć w wyszukiwarce: blog, sklep, dokumentacja |
| ten sam kod co aplikacja desktopowa albo mobilna | jednorazowe wizyty, gdzie liczy się każdy kilobajt |
| bogata grafika, animacje, własne kontrolki | dużo tekstu do czytania, zaznaczania i kopiowania |

Często działa połączenie: strona główna w HTML, a aplikacja Fluttera pod adresem `/app` albo osadzona w elemencie strony ([moduł 2.2](../02-interop/02-html-i-osadzanie.md)).

## 6. Plan tej części

Przykłady rosną w jednym projekcie `strona`, a ich dziedziną jest **strona z przepisami kulinarnymi**: lista przepisów, przepis pod własnym adresem, wyszukiwarka, ulubione zapisane w przeglądarce, udostępnianie linku, wydruk listy zakupów i wersja działająca bez sieci. Każda z tych funkcji dotyka czegoś, co jest typowe dla webu: adresu, historii przeglądarki, API JavaScriptu, danych w przeglądarce albo pracy offline.

| Część | Moduły | O czym |
|---|---|---|
| 0. Start | 0.1, [0.2](02-projekt.md) | ten przegląd i projekt `strona` |
| 1. Przeglądarka | [1.1](../01-przegladarka/01-js-czy-wasm.md), [1.2](../01-przegladarka/02-adres.md) | JavaScript czy WebAssembly; adresy, historia, zachowanie przeglądarki, SEO |
| 2. Współpraca z przeglądarką | [2.1](../02-interop/01-js-interop.md)–[2.4](../02-interop/04-dane.md) | `dart:js_interop` i `package:web`, HTML w aplikacji i aplikacja w HTML, sieć i CORS, dane w przeglądarce |
| 3. Wdrożenie | [3.1](../03-wdrozenie/01-rozmiar-i-start.md), [3.2](../03-wdrozenie/02-pwa-i-serwer.md) | rozmiar i start, PWA, serwer statyczny w Darcie, CI |
| 4. Projekt | [4.1](../04-projekt/01-tablica-w-przegladarce.md) | klient tablicy zadań jako aplikacja webowa „na produkcję” |

Ta część używa tylko przeglądarki Google Chrome i tylko macOS jako komputera do pracy. O innych przeglądarkach wspomina tylko krótko, na podstawie dokumentacji i źródeł. Desktop pojawia się w ramkach „Na desktopie”, dla porównania.

## Ćwiczenia

### Ćwiczenie 1: Co pobierze Chrome? (Przewidź wynik)

Budujesz pusty projekt poleceniem `flutter build web --wasm` i wystawiasz `build/web` zwykłym serwerem plików, bez żadnych dodatkowych nagłówków. Które z tych plików pobierze Chrome: `main.dart.js`, `main.dart.mjs`, `main.dart.wasm`, `canvaskit.wasm`, `skwasm.wasm`? Co pojawi się w konsoli?

<details>
<summary>Odpowiedź</summary>

`main.dart.mjs`, `main.dart.wasm` i `skwasm.wasm` (razem z `skwasm.js`), oba ostatnie z `www.gstatic.com`. Loader bierze pierwszy wpis z listy `builds`, czyli dart2wasm ze Skwasm, bo Chrome przechodzi test WebAssembly. `main.dart.js` i `canvaskit.wasm` należą do zapasowego wariantu JavaScript, którego Chrome nie potrzebuje. W konsoli pojawi się ostrzeżenie „Skwasm will run in single-threaded mode”, bo bez nagłówków COOP i COEP strona nie jest odizolowana (`window.crossOriginIsolated` to `false`).

</details>

### Ćwiczenie 2: Teksty dla wyszukiwarki (Pytanie)

Ktoś z zespołu twierdzi: „Flutter wstawia teksty do DOM dla czytników ekranu, więc wyszukiwarka zaindeksuje moją aplikację”. Co jest w tym prawdą, a co nie?

<details>
<summary>Odpowiedź</summary>

Prawdą jest, że silnik buduje z semantyki elementy HTML z tekstem (`flt-semantics` w `flt-semantics-host`). Ale na webie semantyka jest domyślnie wyłączona: włącza ją dopiero kliknięcie przycisku „Enable accessibility” albo `SemanticsBinding.instance.ensureSemantics()` w kodzie aplikacji. Nawet wtedy elementy powstają w JavaScripcie, po pobraniu i uruchomieniu aplikacji. Serwer wysyła tylko `index.html` bez treści, więc robot, który nie wykonuje JavaScriptu, nie widzi tekstów wcale. Semantyka służy dostępności, nie wyszukiwarkom.

</details>

### Ćwiczenie 3: Kto za to odpowiada? (Dopasuj)

Dopasuj rzecz do miejsca, z którego pochodzi: (A) twój kod Darta, (B) silnik webowy skompilowany w `main.dart.js`, (C) biblioteka graficzna w `.wasm`, (D) plik z katalogu `web/` projektu, (E) `flutter build`, który generuje plik.

1. Przycisk „Enable accessibility” na początku `<body>`.
2. Lista `builds` w `_flutter.buildConfig`.
3. Piksele napisu „Hello World!” na płótnie.
4. Tytuł karty, zanim aplikacja wystartuje.
5. Ukryty element `<input>` po kliknięciu w pole tekstowe.
6. Tekst „Hello World!”.

<details>
<summary>Odpowiedź</summary>

1 – B (`semantics_helper.dart` w `lib/web_ui`), 2 – E (`flutter_bootstrap.js` z szablonu, `WebTemplatedFiles` w `flutter_tools`), 3 – C (Skia w CanvasKit albo Skwasm, na zlecenie silnika), 4 – D (`<title>` w `web/index.html`; po starcie zmienia go `onGenerateTitle`, jak w [module o językach na webie](../../03-jezyki-i-motywy/01-jezyki/06-web.md#2-tytuł-karty)), 5 – B (`flt-text-editing-host`), 6 – A.

</details>

## Ściągawka

| Pojęcie / plik | Co to jest | Uwagi |
|---|---|---|
| `web/index.html` | strona startowa z projektu | bez treści aplikacji, ładuje `flutter_bootstrap.js` |
| `flutter_bootstrap.js` | kod ładujący + `_flutter.buildConfig` + `_flutter.loader.load()` | generowany, chyba że projekt ma własny w `web/` |
| `builds` | lista wariantów buildu: `compileTarget` i `renderer` | loader bierze pierwszy, który przeglądarka obsłuży |
| `main.dart.js` | twój kod + framework + silnik webowy (dart2js) | pusty projekt: 1,8 MB, 0,54 MB po `gzip -9` |
| `main.dart.wasm` + `main.dart.mjs` | to samo z dart2wasm | build `--wasm`, zapasowo zawiera też `main.dart.js` |
| CanvasKit | Skia w WebAssembly dla dart2js | domyślny renderer buildu JS, w Chrome wariant `chromium/` |
| Skwasm | Skia w WebAssembly dla dart2wasm | domyślny przy `--wasm`; wielowątkowy tylko z COOP/COEP |
| dartdevc | kompilator wersji debug | `flutter run`, `flutter test --platform chrome`, hot reload |
| `www.gstatic.com/flutter-canvaskit/` | domyślne źródło CanvasKit i Skwasm | lokalnie: `--no-web-resources-cdn` |
| `<flutter-view>` | widok aplikacji w DOM | płótno w `flt-glass-pane`, `flt-text-editing-host`, `flt-semantics-host` |
| `flt-semantics-placeholder` | przycisk „Enable accessibility” | włącza semantykę; programowo `ensureSemantics()` |
| `user-select: none` na `<body>` | przeglądarka niczego nie zaznacza | zaznaczanie tekstu daje `SelectionArea` |

## Podsumowanie

1. Na webie silnik Fluttera (`dart:ui`) jest napisany w Darcie i kompilowany razem z frameworkiem i twoim kodem do jednego programu: `main.dart.js` albo `main.dart.wasm`. Rysuje Skia skompilowana do WebAssembly, w osobnym pliku `.wasm`.
2. Start prowadzi od `index.html` przez `flutter_bootstrap.js`, który wybiera wariant z listy `builds`, równolegle pobiera bibliotekę graficzną i program, a potem uruchamia silnik i `runApp`. Domyślnie biblioteka graficzna i czcionka Roboto przychodzą z serwerów Google.
3. Build JavaScript używa kompilatora dart2js i renderera CanvasKit, build `--wasm` kompilatora dart2wasm i renderera Skwasm, z wariantem JavaScript jako zapasem. Wersja debug to dartdevc.
4. Aplikacja to płótno `<canvas>` w `<flutter-view>` i kilka ukrytych elementów HTML. Tekst trafia do DOM tylko przez semantykę, która jest domyślnie wyłączona i włącza się przyciskiem „Enable accessibility” albo `ensureSemantics()`.
5. Flutter na webie dobrze pasuje do aplikacji, a słabo do stron, które mają być znalezione, szybko otwarte raz i czytane. Zaznaczanie tekstu trzeba włączyć widgetem `SelectionArea`.

<!-- nawigacja -->

---

**Poprzednia część:** [4. Flutter na desktopie: macOS i Linux](../../04-desktop/05-projekt/01-tablica-na-pulpicie.md) · **Następny moduł:** [0.2 Projekt strona](02-projekt.md) · [Spis treści](../../README.md#część-5-flutter-w-przeglądarce)
