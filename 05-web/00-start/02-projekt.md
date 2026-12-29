---
id: "0.2"
title: "Projekt strona"
difficulty: "beginner"
section: "00-start"
prerequisites:
  - "Aplikacja webowa Fluttera w pigułce"
---

# 0.2 Projekt `strona`

## Informacje o module

- **Poziom trudności:** beginner
- **Wymagania wstępne:** [Aplikacja webowa Fluttera w pigułce](01-w-pigulce.md); z części 4 [Projekt pulpit](../../04-desktop/00-start/02-projekt.md); z części 1 [Narzędzia i pierwszy projekt](../../01-podstawy/00-start/02-narzedzia-i-projekt.md)
- **Cele nauki:**
  1. Utworzyć projekt `strona` tylko dla webu, z pakietami tej części i ramą przykładów z poprzednich części
  2. Uruchamiać aplikację w trybie debug przez `flutter run -d chrome` i `-d web-server`, z hot reload, i wiedzieć, czym ten tryb różni się od buildu
  3. Zbudować aplikację poleceniem `flutter build web`, rozpoznać pliki w `build/web` i wystawić je lokalnym serwerem
  4. Pisać testy w maszynie wirtualnej Darta i w Chrome i rozdzielać je adnotacją `@TestOn`

---

W tym module przygotujesz projekt `strona`, w którym powstaną wszystkie przykłady działów 1–3. Układ jest taki sam jak w poprzednich częściach: każdy moduł dokłada katalog `lib/mX_Y/` z przykładami, które mają własne `main`, i katalog `test/mX_Y/` z testami. Rolę kodu natywnego z części 4 przejmuje katalog `web/`: `index.html`, `manifest.json`, ikony, a później własne pliki JavaScript. Te pliki są wspólne dla wszystkich przykładów, więc każda ich zmiana pojawi się w tekście jako diff z objaśnieniem i nie może zepsuć wcześniejszych przykładów.

Kroki, które znasz, moduł tylko wymienia, z linkami do miejsc, gdzie je objaśniono. Nowe są trzy rzeczy: dwa sposoby uruchamiania w przeglądarce, build, który można wystawić na serwerze, i testy uruchamiane w Chrome.

## 1. Tworzymy projekt

Tym razem `--platforms` zawiera tylko web. Instalację Fluttera i `flutter doctor` z wierszem `Chrome - develop for the web` opisuje [część 1](../../01-podstawy/00-start/02-narzedzia-i-projekt.md#1-instalacja-i-sprawdzenie).

```console
$ flutter create --empty --platforms web --org pl.tutorial strona
Creating project strona...
Got dependencies in `strona`.
Wrote 18 files.

All done!
You can find general documentation for Flutter at: https://docs.flutter.dev/
Detailed API documentation is available at: https://api.flutter.dev/
If you prefer video documentation, consider: https://www.youtube.com/c/flutterdev

In order to run your empty application, type:

  $ cd strona
  $ flutter run

Your empty application code is in strona/lib/main.dart.
```

Opcja `--org` nie ma na webie takiego znaczenia jak na desktopie, bo nie ma identyfikatora pakietu aplikacji. Tożsamość strony w przeglądarce wyznacza jej **źródło** (origin): schemat, host i port, np. `http://localhost:8000`. Od źródła zależy, które dane w przeglądarce widzi aplikacja i odpowiedzi których serwerów wolno jej odczytać ([moduły 2.3](../02-interop/03-siec.md) i [2.4](../02-interop/04-dane.md)).

Katalog `web/` wygląda tak:

```
web/
├── index.html                   strona startowa (moduł 0.1, sekcja 2)
├── manifest.json                opis aplikacji do instalacji (PWA, moduł 3.2)
├── favicon.png                  ikona karty
└── icons/
    ├── Icon-192.png             ikony aplikacji zainstalowanej
    ├── Icon-512.png
    ├── Icon-maskable-192.png    wersje z marginesem na przycięcie do kształtu
    └── Icon-maskable-512.png
```

W tych plikach są teksty i kolory wpisane na sztywno: `<title>strona</title>` i opis `A new Flutter project.` w `index.html`, `background_color` i `theme_color` `#0175C2` w `manifest.json`. Tytuł karty zmienia po starcie `onGenerateTitle`, a pozostałe zastąpimy w modułach [3.1](../03-wdrozenie/01-rozmiar-i-start.md) i [3.2](../03-wdrozenie/02-pwa-i-serwer.md), gdy będą do czegoś potrzebne. Szablon wyklucza katalog `web/` z analizy (`analysis_options.yaml`), bo nie ma w nim kodu Darta.

## 2. Pakiety

Wejdź do katalogu projektu i dodaj pakiety. Te same co w części 4, a do tego `go_router`, bo na webie adres strony jest częścią interfejsu:

```console
$ cd strona
$ flutter pub add flutter_riverpod riverpod_annotation intl shared_preferences go_router
Resolving dependencies...
Downloading packages...
…
+ flutter_riverpod 3.5.0
+ flutter_web_plugins 0.0.0 from sdk flutter
+ go_router 18.2.1
…
  intl 0.20.3 (from transitive dependency to direct dependency)
…
+ riverpod 3.5.0
+ riverpod_annotation 4.0.8
+ shared_preferences 2.5.6
…
+ shared_preferences_web 2.4.3
…
+ web 1.1.2
…
Changed 38 dependencies!
3 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
$ flutter pub add dev:build_runner dev:riverpod_generator
Resolving dependencies...
Downloading packages...
…
Changed 32 dependencies!
3 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

Rolę każdego pakietu opisuje [moduł 0.2 części 3](../../03-jezyki-i-motywy/00-start/02-projekt.md#2-pakiety), a `go_router` [moduł 4.2 części 1](../../01-podstawy/04-nawigacja/02-go-router.md). Trzy pakiety z wyniku przyszły jako zależności pośrednie. `shared_preferences_web` to webowa implementacja `shared_preferences`; `flutter_web_plugins` to część SDK, przez którą pakiety rejestrują swoje implementacje webowe; `web` to `package:web`, czyli API przeglądarki dla Darta, z którego skorzystasz w [module 2.1](../02-interop/01-js-interop.md).

Trzecie polecenie dodaje mały serwer plików do wystawiania buildu (sekcja 5):

```console
$ flutter pub add dev:dhttpd
Resolving dependencies...
Downloading packages...
…
+ build_cli_annotations 2.1.1
+ dhttpd 4.3.0
+ shelf_static 1.2.1
Changed 3 dependencies!
3 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

`dhttpd` to serwer plików statycznych w Darcie na pakietach `shelf` i `shelf_static`. Wersja 4.3.0 z marca 2026, licencja BSD-3-Clause, źródła w repozytorium `kevmoo/dhttpd` na GitHubie. Przemawiają za nim trzy rzeczy: działa tam, gdzie Dart, więc nie potrzebujesz Pythona ani Node; jako zależność deweloperska (`dev:`) uruchamia się przez `dart run` bez instalowania czegokolwiek globalnie i nie trafia do buildu; ma opcję `--headers`, która w [module 1.1](../01-przegladarka/01-js-czy-wasm.md) doda nagłówki potrzebne Skwasm. Własny serwer z `index.html` dla nieznanych ścieżek, kompresją i nagłówkami bezpieczeństwa napiszesz w [module 3.2](../03-wdrozenie/02-pwa-i-serwer.md).

Dalej tak samo jak w [desktop 0.2](../../04-desktop/00-start/02-projekt.md#2-pakiety): `generate: true` w `pubspec.yaml` i wtyczka `riverpod_lint` w `analysis_options.yaml`.

```diff
 dependencies:
   flutter:
     sdk: flutter
+  flutter_riverpod: ^3.5.0
+  go_router: ^18.2.1
+  intl: ^0.20.3
   material_ui: ^1.1.0
+  riverpod_annotation: ^4.0.8
+  shared_preferences: ^2.5.6
 
 dev_dependencies:
   flutter_test:
     sdk: flutter
   flutter_lints: ^6.0.0
+  build_runner: ^2.17.2
+  riverpod_generator: ^4.0.10
+  dhttpd: ^4.3.0
 
 flutter:
+  generate: true
   uses-material-design: true
```

```diff
   exclude:
     - build/**
     - web/**
+
+plugins:
+  riverpod_lint: ^3.2.0
```

<details><summary>Pełne pliki po zmianach: <code>pubspec.yaml</code> i <code>analysis_options.yaml</code></summary>

```yaml
name: strona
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
  intl: ^0.20.3
  material_ui: ^1.1.0
  riverpod_annotation: ^4.0.8
  shared_preferences: ^2.5.6

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^6.0.0
  build_runner: ^2.17.2
  riverpod_generator: ^4.0.10
  dhttpd: ^4.3.0

flutter:
  generate: true
  uses-material-design: true
```

```yaml
include: package:flutter_lints/flutter.yaml

analyzer:
  exclude:
    - build/**
    - web/**

plugins:
  riverpod_lint: ^3.2.0
```

</details>

## 3. Tłumaczenia i rama przykładów

Plik `l10n.yaml` jest identyczny jak w [desktop 0.2, sekcja 3](../../04-desktop/00-start/02-projekt.md#3-tłumaczenia) (tam objaśnienie każdej opcji):

```yaml
arb-dir: lib/l10n
template-arb-file: app_pl.arb
output-localization-file: app_localizations.dart
nullable-getter: false
preferred-supported-locales: [en]
required-resource-attributes: true
```

Utwórz `lib/l10n/app_pl.arb` (szablon):

```json
{
  "@@locale": "pl",
  "tytulAplikacji": "Przepisy",
  "@tytulAplikacji": {"description": "Nazwa aplikacji: pasek aplikacji i tytuł karty przeglądarki"},
  "startPowitanie": "Projekt gotowy. Działa w przeglądarce!",
  "@startPowitanie": {"description": "Pierwszy tekst ekranu startowego (moduł 0.2)"},
  "startDdc": "Kod działa jako JavaScript z kompilatora deweloperskiego dartdevc.",
  "@startDdc": {"description": "Ekran startowy: wersja debug w przeglądarce (moduł 0.2)"},
  "startDart2js": "Kod działa jako JavaScript z kompilatora dart2js.",
  "@startDart2js": {"description": "Ekran startowy: build JavaScript (moduł 0.2)"},
  "startWasm": "Kod działa jako WebAssembly z kompilatora dart2wasm.",
  "@startWasm": {"description": "Ekran startowy: build WebAssembly (moduł 0.2)"},
  "startVm": "Kod działa w maszynie wirtualnej Darta, poza przeglądarką.",
  "@startVm": {"description": "Ekran startowy: testy w maszynie wirtualnej (moduł 0.2)"}
}
```

i `lib/l10n/app_en.arb`:

```json
{
  "@@locale": "en",
  "tytulAplikacji": "Recipes",
  "startPowitanie": "The project is ready. It runs in the browser!",
  "startDdc": "The code runs as JavaScript from the dartdevc development compiler.",
  "startDart2js": "The code runs as JavaScript compiled by dart2js.",
  "startWasm": "The code runs as WebAssembly compiled by dart2wasm.",
  "startVm": "The code runs in the Dart VM, outside the browser."
}
```

`tytulAplikacji` to nazwa aplikacji: na pasku aplikacji i, przez `onGenerateTitle`, w tytule karty przeglądarki. Klucze kolejnych modułów mają przedrostek modułu (`wasm…` w 1.1, `adres…` w 1.2 i tak dalej), teksty wspólne są bez przedrostka. Cztery klucze `start…` z nazwą kompilatora opisują, w czym działa kod Darta; zaraz zobaczysz, po co. Wygeneruj klasy:

```console
$ flutter gen-l10n
Because l10n.yaml exists, the options defined there will be used instead.
To use the command line arguments, delete the l10n.yaml file in the Flutter project.
```

Rama przykładów to te same trzy pliki co w [desktop 0.2, sekcja 4](../../04-desktop/00-start/02-projekt.md#4-rama-przykładów), bajt w bajt: `lib/wspolne/motyw.dart`, `lib/wspolne/wybor_jezyka.dart` i `lib/wspolne/aplikacja.dart` z `AplikacjaPrzykladu`, wymuszaniem języka i motywu przez `--dart-define=JEZYK=…` i `--dart-define=MOTYW=…` oraz skrótem `context.l10n`. Przepisz je stamtąd.

> **W przeglądarce:** `wybierzJezyk` z `wybor_jezyka.dart` dostaje tu listę języków przeglądarki (`navigator.languages`), a nie systemu. Headless Chrome, w którym powstają zrzuty tej części, zgłasza `["en-GB","en-US","en"]` i ciemny motyw (`prefers-color-scheme: dark`), dlatego zrzuty wymuszają język i motyw przez `--dart-define`.

Ekran startowy pokazuje tytuł, powitanie i zdanie o tym, w czym działa kod. Funkcja `opisKompilatora` czyta trzy stałe z `package:flutter/foundation.dart` (`material_ui` ich nie eksportuje, stąd osobny import):

- `kIsWeb` to `bool.fromEnvironment('dart.library.js_interop')`: prawda, gdy program skompilowano na web, dowolnym kompilatorem;
- `kIsWasm` to `bool.fromEnvironment('dart.tool.dart2wasm')`: prawda tylko w programie z dart2wasm;
- `kDebugMode` odróżnia wersję debug, którą na webie kompiluje dartdevc, od buildu dart2js.

Wszystkie trzy to stałe czasu kompilacji, więc kompilator zostawia w programie jedną gałąź `if`, a nieużywane teksty usuwa. W `main.dart.js` z buildu (sekcja 5) jest tylko polskie i angielskie zdanie o dart2js; zdań o dartdevc, dart2wasm i maszynie wirtualnej nie ma wcale. Zastąp wygenerowany `lib/main.dart`:

```dart
// plik: lib/main.dart
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'wspolne/aplikacja.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
  );
}

/// Opis tego, w czym działa kod Darta. Stałe kIsWeb, kIsWasm i kDebugMode
/// ustala kompilator, więc w każdym buildzie zostaje tylko jedna gałąź.
String opisKompilatora(AppLocalizations l10n) {
  if (kIsWasm) return l10n.startWasm;
  if (!kIsWeb) return l10n.startVm;
  return kDebugMode ? l10n.startDdc : l10n.startDart2js;
}

class EkranStartowy extends StatelessWidget {
  const EkranStartowy({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tytulAplikacji)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.startPowitanie,
              style: TextTheme.of(context).headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(opisKompilatora(l10n)),
          ],
        ),
      ),
    );
  }
}
```

## 4. Uruchamianie w trybie debug

### `flutter run -d chrome`

Znasz to z poprzednich części:

```console
$ flutter run -d chrome --web-port 8000
Launching lib/main.dart on Chrome in debug mode...
Waiting for connection from debug service on Chrome...             10.5s

Flutter run key commands.
r Hot reload. 🔥🔥🔥
R Hot restart.
h List all available interactive commands.
d Detach (terminate "flutter run" but leave application running).
c Clear the screen
q Quit (terminate the application on the device).

This app is linked to the debug service: ws://127.0.0.1:64084/1GcsjO8VqYw=/ws
Debug service listening on ws://127.0.0.1:64084/1GcsjO8VqYw=/ws
A Dart VM Service on Chrome is available at: http://127.0.0.1:64084/1GcsjO8VqYw=
The Flutter DevTools debugger and profiler on Chrome is available at: http://127.0.0.1:64084/1GcsjO8VqYw=/devtools/?uri=ws://127.0.0.1:64084/1GcsjO8VqYw=/ws
Starting application from main method in: org-dartlang-app:///web_entrypoint.dart.
```

Wynik pochodzi z uruchomienia z dodatkową, ukrytą opcją `--web-run-headless`, która startuje ten sam Chrome bez okna; poza tym jest taki sam. Narzędzie uruchamia osobną instancję Chrome z własnym profilem, bez twoich rozszerzeń i zalogowanych kont. Profil nie jest jednak zupełnie jednorazowy: po zakończeniu `flutter run` kopiuje jego dane do `.dart_tool/chrome-device/` w projekcie, a przy następnym uruchomieniu odtwarza je (`cacheDir` w `web/web_device.dart`, `_restoreUserSessionInformation` w `web/chrome.dart`). Dane, które aplikacja zapisała w przeglądarce, mogą więc przetrwać do następnego uruchomienia. Wyczyścisz je, usuwając ten katalog.

Opcja `--web-port 8000` ustala port serwera deweloperskiego. Bez niej `flutter run` wybiera losowy wolny port, a każdy port to inne źródło strony, czyli osobne dane w przeglądarce i inny adres do wpisania w konfiguracji CORS serwera. Opcja należy do ukrytych, widać ją dopiero w `flutter run -h -v`.

> **Pułapka:** na macOS port 5000, popularny w przykładach z internetu, zajmuje odbiornik AirPlay: nasłuchuje na nim proces `AirPlay`, a zapytanie HTTP dostaje odpowiedź `403 Forbidden` z nagłówkiem `Server: AirTunes/1015.8.1`. `flutter run` nie uruchomi wtedy serwera:
>
> ```console
> $ flutter run -d web-server --web-port 5000
> Launching lib/main.dart on Web Server in debug mode...
> Failed to bind web development server:
> SocketException: Failed to create server socket (OS Error: Address already in use, errno = 48), address = 0.0.0.0, port = 5000
> …
> ```
>
> Dlatego ta część używa portów 8000 (tryb debug) i 8001 (build, sekcja 5).

### `flutter run -d web-server`

Drugie urządzenie webowe nie otwiera przeglądarki. Uruchamia tylko serwer deweloperski, a stronę otwierasz ręcznie, w dowolnej karcie Chrome:

```console
$ flutter run -d web-server --web-port 8000
Launching lib/main.dart on Web Server in debug mode...
Waiting for connection from debug service on Web Server...         10.3s
lib/main.dart is being served at http://localhost:8000
The web-server device requires the Dart Debug Chrome extension for debugging. Consider using the Chrome or Edge devices for an improved development workflow.

Flutter run key commands.
r Hot reload. 🔥🔥🔥
R Hot restart.
h List all available interactive commands.
d Detach (terminate "flutter run" but leave application running).
c Clear the screen
q Quit (terminate the application on the device).

Debug service listening on ws://127.0.0.1:64273/FNNRQYPn5LU=/ws
A Dart VM Service on Web Server is available at: http://127.0.0.1:64273/FNNRQYPn5LU=
The Flutter DevTools debugger and profiler on Web Server is available at: http://127.0.0.1:64273/FNNRQYPn5LU=/devtools/?uri=ws://127.0.0.1:64273/FNNRQYPn5LU=/ws
```

Przyda się w dwóch sytuacjach: gdy chcesz testować w swoim zwykłym profilu Chrome (z rozszerzeniami, w trybie incognito, z własnymi ustawieniami języka) i gdy stronę obsługuje automat, jak Puppeteer w tej części. Komunikat o rozszerzeniu „Dart Debug” dotyczy punktów przerwania i debugera z edytora: do nich `web-server` potrzebuje rozszerzenia w przeglądarce. Hot reload działa bez niego.

### Hot reload w przeglądarce

Hot reload na webie działa tak, jak opisał [część 1](../../01-podstawy/00-start/02-narzedzia-i-projekt.md#9-hot-reload-i-hot-restart), także przy `web-server`. Przy otwartej stronie zmień w `lib/main.dart` styl powitania z `headlineSmall` na `headlineLarge`, zapisz plik i naciśnij `r`:

```console
Performing hot reload...                                            88ms
Reloaded application in 88ms.
```

Napis na stronie od razu się powiększa. Przeglądarka pobrała w tym czasie dwa pliki: listę zmienionych modułów `reloaded_sources.json` i nową wersję jednego modułu `packages/strona/main.dart.lib.js`. Na tym polega kompilator dartdevc: każda biblioteka Darta to osobny moduł JavaScript, więc po zmianie wystarczy przesłać jeden. Wróć potem do `headlineSmall`.

Ten sam mechanizm ma swoją cenę. Pierwsze otwarcie strony w trybie debug pobrało 1584 pliki, razem około 160 MB, w tym `dart_sdk.js` o rozmiarze 17 MB i 1566 modułów z katalogu `packages/`. Wersja debug nie mówi więc nic o tym, jak szybko strona ładuje się u użytkownika. Do tego służy build.

> **Pułapka:** przy hot restarcie (`R`) w `flutter run -d chrome` w konsoli pojawiła się przy każdej próbie asercja z silnika, mimo że aplikacja uruchomiła się od nowa poprawnie:
>
> ```console
> Performing hot restart...
> ══╡ EXCEPTION CAUGHT BY SCHEDULER LIBRARY ╞═════════════════════════════════════════════════════════
> The following assertion was thrown during a scheduler callback:
> Assertion failed: org-dartlang-sdk:///lib/_engine/engine/window.dart:121:12
> !isDisposed
> "Trying to render a disposed EngineFlutterView."
> …
> Restarted application in 185ms.
> ```
>
> Asercja mówi, że silnik próbował narysować klatkę w widoku, który przy restarcie został już usunięty. Nie dotyczy twojego kodu, a w buildzie release asercji nie ma.

## 5. Build i lokalny serwer

`flutter build web` kompiluje aplikację dart2js w trybie release i składa wszystko w `build/web`:

```console
$ flutter build web
Compiling lib/main.dart for the Web...
Wasm dry run succeeded. Consider building and testing your application with the `--wasm` flag. See docs for more info: https://docs.flutter.dev/platform-integration/web/wasm
Use --no-wasm-dry-run to disable these warnings.
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 1152 bytes (99.9% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Compiling lib/main.dart for the Web...                             22.6s
✓ Built build/web
```

„Wasm dry run” to próbna kompilacja do WebAssembly, którą `flutter build web` wykonuje przy okazji zwykłego buildu, żeby uprzedzić cię, jeśli kod albo pakiety nie skompilują się z dart2wasm. Wynik próby nie trafia do `build/web` (pusty wpis `{}` w opisie buildu z [modułu 0.1](01-w-pigulce.md#2-od-indexhtml-do-pierwszej-klatki)). Druga wiadomość mówi o przycinaniu czcionki ikon: w buildzie zostają tylko ikony, których kod używa.

Zawartość `build/web` bez katalogu `canvaskit/` (rozmiary w bajtach):

```
build/web/
├── index.html                    2 085   web/index.html z <base href="/">
├── flutter_bootstrap.js         14 126   kod ładujący i opis buildu
├── flutter.js                   13 169   sam kod ładujący (dla własnych skryptów startowych)
├── flutter.js.map               58 794
├── main.dart.js              2 246 551   twój kod, pakiety, framework i silnik webowy
├── flutter_service_worker.js       784   przestarzały service worker (moduł 3.2)
├── manifest.json, favicon.png, icons/    skopiowane z web/
├── version.json                     82   nazwa i wersja z pubspec.yaml
├── .last_build_id
├── assets/
│   ├── AssetManifest.bin, AssetManifest.bin.json, FontManifest.json
│   ├── NOTICES               1 395 896   licencje pakietów (showLicensePage)
│   ├── fonts/MaterialIcons-Regular.otf   1 152
│   ├── shaders/                          shadery efektów Material
│   └── packages/material_ui/shaders/
└── canvaskit/                            18 plików, 36 MB: wszystkie warianty CanvasKit i Skwasm
```

`main.dart.js` ma 2,2 MB, o 0,4 MB więcej niż pusty projekt z [modułu 0.1](01-w-pigulce.md#ile-to-waży): to Riverpod, tłumaczenia z `intl` i rama przykładów. Plik `index.html` różni się od `web/index.html` jedną linią: znacznik `$FLUTTER_BASE_HREF` zamienił się na `/`, czyli „aplikacja leży w katalogu głównym serwera”. Opcja `--base-href` zmienia tę wartość ([moduł 1.2](../01-przegladarka/02-adres.md)).

### Lokalny serwer

Wystaw `build/web` serwerem `dhttpd` na porcie 8001:

```console
$ dart run dhttpd --path build/web --port 8001
Serving build/web at http://localhost:8001
…
```

i otwórz `http://localhost:8001` w Chrome. Każde zapytanie serwer zapisuje w terminalu. W drugim terminalu możesz obejrzeć nagłówki odpowiedzi:

```console
$ curl -sI http://localhost:8001/
HTTP/1.1 200 OK
x-powered-by: Dart with package:shelf
last-modified: Mon, 21 Dec 2026 19:04:53 GMT
date: Mon, 21 Dec 2026 19:05:00 GMT
accept-ranges: bytes
content-length: 2085
etag: W/"2085-1797879893405"
content-type: text/html
x-frame-options: SAMEORIGIN
x-xss-protection: 1; mode=block
x-content-type-options: nosniff
```

`dhttpd` nie kompresuje odpowiedzi: `main.dart.js` przychodzi w całości, 2 246 551 bajtów. Do pracy na swoim komputerze to nie przeszkadza; serwer produkcyjny z kompresją napiszesz w [module 3.2](../03-wdrozenie/02-pwa-i-serwer.md). Tak wygląda strona z buildu z `--dart-define=JEZYK=pl --dart-define=MOTYW=jasny`:

![Ekran startowy w Chrome: pasek aplikacji „Przepisy”, powitanie „Projekt gotowy. Działa w przeglądarce!” i zdanie „Kod działa jako JavaScript z kompilatora dart2js.” w jasnym motywie](img/m0_2_start_js.png)

Tytuł karty to „Przepisy”: `document.title` odczytany po starcie przez Puppeteera. Przed startem aplikacji karta nosi tytuł „strona” z `<title>` w `index.html`.

Ten sam projekt zbudowany z `--wasm` (opis w [module 1.1](../01-przegladarka/01-js-czy-wasm.md)) pokazuje drugie zdanie z ARB, tu po angielsku i w ciemnym motywie:

![Ekran startowy z buildu WebAssembly: pasek aplikacji „Recipes”, powitanie „The project is ready. It runs in the browser!” i zdanie „The code runs as WebAssembly compiled by dart2wasm.” w ciemnym motywie](img/m0_2_start_wasm.png)

> **Pułapka:** pliku `build/web/index.html` nie otworzysz dwuklikiem w Finderze. Strona otwarta z adresu `file://` zostaje pusta, a konsola Chrome pokazuje między innymi:
>
> ```console
> Failed to load resource: net::ERR_FILE_NOT_FOUND
> Access to manifest at 'file:///manifest.json' from origin 'null' has been blocked by CORS policy: Cross origin requests are only supported for protocol schemes: chrome, chrome-experimental-site-token-provider, chrome-extension, chrome-untrusted, data, http, https, isolated-app.
> ```
>
> `<base href="/">` każe szukać plików w katalogu głównym dysku (`file:///flutter_bootstrap.js`), a strony z `file://` nie mogą pobierać plików jak strony z serwera. Build zawsze wystawiaj serwerem HTTP.

## 6. Pierwsze testy

Testy na webie mają dwa środowiska. `flutter test` uruchamia je w maszynie wirtualnej Darta na twoim komputerze, jak w poprzednich częściach: szybko, bez przeglądarki. `flutter test --platform chrome` kompiluje je kompilatorem dartdevc i uruchamia w Chrome bez okna, z tymczasowym profilem. Tylko tam działa kod, który korzysta z API przeglądarki (`dart:js_interop`, `package:web` od [modułu 2.1](../02-interop/01-js-interop.md)), i tylko tam `kIsWeb` ma wartość `true`.

Plik testów deklaruje, gdzie ma działać, adnotacją `@TestOn` z pakietu `test` na początku pliku. Program uruchamiający testy czyta ją przed kompilacją i pomija plik, który nie pasuje do platformy: plik z `@TestOn('browser')` w maszynie wirtualnej nie jest nawet kompilowany, więc może importować `dart:js_interop`. Utwórz katalog `test/m0_2/` i w nim test w maszynie wirtualnej. Sprawdza ekran startowy w obu językach, razem ze zdaniem o maszynie wirtualnej; polski test ustawia język platformy jak w [desktop 0.2](../../04-desktop/00-start/02-projekt.md#7-pierwszy-test):

```dart
// plik: test/m0_2/start_test.dart
@TestOn('vm')
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/main.dart';
import 'package:strona/wspolne/aplikacja.dart';

void main() {
  testWidgets('ekran startowy po polsku', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl', 'PL')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    expect(find.text('Przepisy'), findsOneWidget);
    expect(find.text('Projekt gotowy. Działa w przeglądarce!'), findsOneWidget);
    expect(
      find.text('Kod działa w maszynie wirtualnej Darta, poza przeglądarką.'),
      findsOneWidget,
    );
  });

  testWidgets('ekran startowy po angielsku', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    expect(find.text('Recipes'), findsOneWidget);
    expect(
      find.text('The project is ready. It runs in the browser!'),
      findsOneWidget,
    );
    expect(
      find.text('The code runs in the Dart VM, outside the browser.'),
      findsOneWidget,
    );
  });
}
```

Druga linia, `library;`, jest potrzebna, bo adnotacja musi stać przed deklaracją biblioteki, a nie przed importem. Test w przeglądarce sprawdza to, czego maszyna wirtualna sprawdzić nie może: że kod skompilowano na web, i to dartdevc, a nie dart2wasm:

```dart
// plik: test/m0_2/przegladarka_test.dart
@TestOn('browser')
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strona/main.dart';
import 'package:strona/wspolne/aplikacja.dart';

void main() {
  testWidgets('w Chrome kod działa jako JavaScript z dartdevc', (tester) async {
    expect(kIsWeb, isTrue);
    expect(kIsWasm, isFalse);
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    expect(find.text('Recipes'), findsOneWidget);
    expect(
      find.text(
        'The code runs as JavaScript from the dartdevc development compiler.',
      ),
      findsOneWidget,
    );
  });
}
```

Uruchom oba rodzaje:

```console
$ flutter test -j 2
00:00 +0: loading …/strona/test/m0_2/start_test.dart
00:00 +0: …/strona/test/m0_2/start_test.dart: ekran startowy po polsku
00:00 +1: …/strona/test/m0_2/start_test.dart: ekran startowy po angielsku
00:00 +2: All tests passed!
$ flutter test --platform chrome test/m0_2/przegladarka_test.dart
00:00 +0: loading …/strona/test/m0_2/przegladarka_test.dart
[BROWSER CONSOLE] [log]: Dart test runner browser host running
…
[BROWSER CONSOLE] [info]: DDC is about to load 1367/1367 scripts with pool size = 1000
…
[BROWSER CONSOLE] [warning]: Font manifest does not exist at `assets/FontManifest.json` - ignoring.
…
00:00 +0: w Chrome kod działa jako JavaScript z dartdevc
00:00 +1: All tests passed!
```

`flutter test` w maszynie wirtualnej pominął `przegladarka_test.dart` bez żadnego komunikatu. Test w Chrome wypisuje dużo wierszy `[BROWSER CONSOLE]` z konsoli przeglądarki. To normalne: dartdevc ładuje moduły pojedynczo, a test nie ma zasobów aplikacji, więc silnik nie znajduje `FontManifest.json`. Trzy zachowania, które zaskakują za pierwszym razem:

- `-j` (liczba plików testów naraz) nie działa w przeglądarce. `flutter test --platform chrome -j 2` wypisuje `-j/--concurrency was parsed but will be ignored, this option is not supported when running Integration Tests or web tests.`
- Plik z `@TestOn('vm')` w Chrome jest pomijany, a gdy nie zostaje żaden test, polecenie kończy się wynikiem `No tests ran.` i kodem wyjścia 79.
- Plik bez `@TestOn` działa w obu środowiskach. `flutter test --platform chrome` bez listy plików uruchomiłby więc w Chrome wszystkie zwykłe testy widgetów, wolniej niż w maszynie wirtualnej, a sprawdziłby prawie to samo.

Stąd konwencja tego projektu: testy, które potrzebują przeglądarki, mają `@TestOn('browser')`, testy zależne od maszyny wirtualnej `@TestOn('vm')`, a pozostałe nie mają adnotacji i działają w maszynie wirtualnej. Wszystkie testy uruchamia jeden skrypt, który najpierw wykonuje `flutter test`, a potem przekazuje Chrome tylko pliki z `@TestOn('browser')`:

```bash
#!/bin/bash
# plik: tool/testy.sh
# Wszystkie testy projektu. Uruchamiaj z katalogu projektu: tool/testy.sh
# 1. flutter test: maszyna wirtualna Darta; pliki z @TestOn('browser') są pomijane.
# 2. flutter test --platform chrome: tylko pliki z @TestOn('browser').
set -euo pipefail

echo '== Testy w maszynie wirtualnej Darta'
flutter test -j 2

echo '== Testy w Chrome'
pliki=$(grep -rl --include='*_test.dart' "^@TestOn('browser')" test | sort)
if [ -z "$pliki" ]; then
  echo "Brak plików z @TestOn('browser')."
  exit 0
fi
# shellcheck disable=SC2086 # lista plików ma się rozdzielić na argumenty
flutter test --platform chrome $pliki
```

```console
$ chmod +x tool/testy.sh
$ tool/testy.sh
== Testy w maszynie wirtualnej Darta
…
00:00 +2: All tests passed!
== Testy w Chrome
…
00:00 +1: All tests passed!
```

Na koniec analiza:

```console
$ flutter analyze
Analyzing strona...
No issues found! (ran in 6.3s)
```

Projekt ma teraz taki układ (bez `web/`, opisanego w sekcji 1):

```
lib/
├── l10n/
│   ├── app_en.arb
│   ├── app_pl.arb
│   └── app_localizations*.dart      wygenerowane
├── wspolne/
│   ├── aplikacja.dart
│   ├── motyw.dart
│   └── wybor_jezyka.dart
└── main.dart
test/
└── m0_2/
    ├── przegladarka_test.dart
    └── start_test.dart
tool/
└── testy.sh
analysis_options.yaml
l10n.yaml
pubspec.yaml
```

Generator providerów jeszcze nie ma czego generować; uruchomisz go przy pierwszym providerze, jak w [Riverpod 0.2](../../02-riverpod/00-start/02-projekt.md#5-build_runner).

Gdy twój kod zacznie zachowywać się inaczej niż w tekście, porównaj go z [aplikacją wzorcową](../../aplikacje-wzorcowe/README.md): to stan po całej części, z kompletem testów.

## Ćwiczenia

### Ćwiczenie 1: Które zdanie? (Przewidź wynik)

Które zdanie pod powitaniem zobaczysz po każdym z tych poleceń?

1. `flutter run -d chrome`
2. `flutter run -d chrome --release`
3. `flutter build web --wasm` i serwer z sekcji 5

<details>
<summary>Odpowiedź</summary>

1. „Kod działa jako JavaScript z kompilatora deweloperskiego dartdevc.”: tryb debug, więc `kDebugMode` jest prawdą, a `kIsWasm` fałszem.
2. „Kod działa jako JavaScript z kompilatora dart2js.”: `flutter run --release` buduje aplikację dart2js do `build/web` (opis buildu ma wtedy jeden wpis `dart2js`/`canvaskit`) i wystawia ją swoim serwerem; `kDebugMode` jest fałszem.
3. „Kod działa jako WebAssembly z kompilatora dart2wasm.”: Chrome bierze pierwszy wpis z listy `builds`, czyli wariant dart2wasm, w którym `kIsWasm` jest prawdą.

</details>

### Ćwiczenie 2: Gdzie są moje ulubione? (Pytanie)

Aplikacja zapisuje ulubione przepisy w `localStorage` przeglądarki. Uruchamiasz ją dwa razy z rzędu poleceniem `flutter run -d chrome`, bez `--web-port`. Za drugim razem ulubionych nie ma, choć `flutter run` przenosi profil Chrome między uruchomieniami. Dlaczego? Jak to naprawić?

<details>
<summary>Odpowiedź</summary>

Bez `--web-port` każde uruchomienie dostaje losowy port, np. `http://localhost:62117`, a potem `http://localhost:62240`. Przeglądarka trzyma `localStorage` osobno dla każdego źródła, czyli schematu, hosta i portu, więc druga strona nie widzi danych pierwszej, mimo że leżą w tym samym profilu w `.dart_tool/chrome-device/`. Stały port (`--web-port 8000`) daje to samo źródło przy każdym uruchomieniu. Dane w przeglądarce omówi [moduł 2.4](../02-interop/04-dane.md).

</details>

### Ćwiczenie 3: Jaka platforma w Chrome? (Zadanie)

W prawdziwym Chrome na Macu `defaultTargetPlatform` to `TargetPlatform.macOS`: tak `AppBar` wie, że ma wyśrodkować tytuł. Testy widgetów w maszynie wirtualnej udają Androida z ekranem 800 × 600. Napisz test `test/m0_2/cwiczenia_test.dart`, który w Chrome sprawdzi, jaki rozmiar widoku i jaką platformę widzi `EkranStartowy`. Przewidź wynik przed uruchomieniem.

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: test/m0_2/cwiczenia_test.dart
@TestOn('browser')
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/main.dart';
import 'package:strona/wspolne/aplikacja.dart';

void main() {
  testWidgets('w Chrome test widzi 800 × 600 i platformę android', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    final kontekst = tester.element(find.byType(EkranStartowy));
    expect(MediaQuery.sizeOf(kontekst), const Size(800, 600));
    expect(defaultTargetPlatform, TargetPlatform.android);
    expect(Theme.of(kontekst).platform, TargetPlatform.android);
  });
}
```

```console
$ flutter test --platform chrome test/m0_2/cwiczenia_test.dart
…
00:00 +0: w Chrome test widzi 800 × 600 i platformę android
00:00 +1: All tests passed!
```

W Chrome test widzi to samo co w maszynie wirtualnej: 800 × 600 i Androida. Platformę na webie wybiera `_platform_web.dart` z `package:flutter/foundation.dart`: w trybie debug pod `flutter test` zwraca `TargetPlatform.android`, chyba że test ustawi inny system przez `ui_web.browser.debugOperatingSystemOverride`; w zwykłej aplikacji zamienia system z przeglądarki (`ui_web.browser.operatingSystem`) na platformę. Testy są więc takie same w obu środowiskach, a różnice między systemami sprawdzasz, ustawiając `debugDefaultTargetPlatformOverride`, jak w poprzednich częściach. Plik ma `@TestOn('browser')`, więc `tool/testy.sh` uruchomi go w Chrome.

</details>

## Ściągawka

| Zadanie | Polecenie / plik |
|---|---|
| nowy projekt | `flutter create --empty --platforms web --org pl.tutorial strona` |
| pakiety | jak w desktop 0.2 + `go_router`; `flutter pub add dev:dhttpd` |
| rama i tłumaczenia | `lib/wspolne/*`, `l10n.yaml`, ARB pl + en jak w desktop 0.2 |
| debug w osobnym Chrome | `flutter run -d chrome --web-port 8000 [-t lib/mX_Y/plik.dart]`; profil w `.dart_tool/chrome-device/` |
| debug bez przeglądarki | `flutter run -d web-server --web-port 8000`, strona `http://localhost:8000` |
| hot reload / restart | `r` / `R`; przesyła tylko zmienione moduły dartdevc |
| build | `flutter build web` → `build/web` (dart2js + CanvasKit); `--wasm` dokłada dart2wasm + Skwasm |
| lokalny serwer buildu | `dart run dhttpd --path build/web --port 8001` |
| porty projektu | 8000 debug, 8001 build; 5000 na macOS zajmuje AirPlay |
| test w maszynie wirtualnej | `@TestOn('vm')` albo bez adnotacji; `flutter test` |
| test w przeglądarce | `@TestOn('browser')` + `library;`; `flutter test --platform chrome PLIKI` (bez `-j`) |
| wszystkie testy | `tool/testy.sh` |
| stałe kompilacji | `kIsWeb`, `kIsWasm`, `kDebugMode` z `package:flutter/foundation.dart` |

## Podsumowanie

1. Projekt `strona` powstaje z szablonu `--empty` tylko dla webu, z pakietami z części 4, `go_router` i serwerem `dhttpd` jako zależnością deweloperską. Rama przykładów jest bajt w bajt taka sama jak w poprzednich częściach.
2. Katalog `web/` z `index.html`, `manifest.json` i ikonami jest wspólny dla wszystkich przykładów; jego zmiany będą zawsze diffem z pełnym plikiem.
3. Tryb debug (`flutter run -d chrome` albo `-d web-server`) kompiluje dartdevc, obsługuje hot reload i pobiera ponad tysiąc modułów; o szybkości strony mówi dopiero build. Stały port (`--web-port 8000`) daje stałe źródło strony.
4. `flutter build web` daje w `build/web` program dart2js, kod ładujący i zasoby. Build wystawiasz serwerem HTTP, nie z `file://`.
5. Testy w maszynie wirtualnej i w Chrome rozdziela adnotacja `@TestOn`. `tool/testy.sh` uruchamia jedne i drugie, przekazując Chrome tylko pliki z `@TestOn('browser')`.

<!-- nawigacja -->

---

**Poprzedni moduł:** [0.1 Aplikacja webowa Fluttera w pigułce](01-w-pigulce.md) · **Następny moduł:** [1.1 JavaScript czy WebAssembly](../01-przegladarka/01-js-czy-wasm.md) · [Spis treści](../../README.md#część-5-flutter-w-przeglądarce)
