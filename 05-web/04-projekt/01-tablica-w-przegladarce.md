---
id: "4.1"
title: "Tablica w przeglądarce"
difficulty: "advanced"
section: "04-projekt"
prerequisites:
  - "JavaScript czy WebAssembly"
  - "Adresy i zachowanie przeglądarki"
  - "Sieć z przeglądarki"
  - "Dane w przeglądarce"
  - "PWA i serwer"
---

# 4.1 Tablica w przeglądarce

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** cała ta część, a zwłaszcza [JavaScript czy WebAssembly](../01-przegladarka/01-js-czy-wasm.md), [Adresy i zachowanie przeglądarki](../01-przegladarka/02-adres.md), [Sieć z przeglądarki](../02-interop/03-siec.md), [Dane w przeglądarce](../02-interop/04-dane.md) i [PWA i serwer](../03-wdrozenie/02-pwa-i-serwer.md); klient tablicy po [module 5.1 części 4](../../04-desktop/05-projekt/01-tablica-na-pulpicie.md) i język w adresie z [modułu 1.6 części 3](../../03-jezyki-i-motywy/01-jezyki/06-web.md). Gdy nie masz projektu części 4, zacznij od [`tablica-po-czesci-4`](../../aplikacje-wzorcowe/README.md#aplikacja-tablica).
- **Cele nauki:**
  1. Utrzymać w jednym projekcie aplikację desktopową i webową: osobne punkty wejścia, importy warunkowe i kod wspólny, który nie wie, na czym działa
  2. Dać aplikacji adresy, którymi można się dzielić: język w pierwszym segmencie, link do projektu i zadania, tytuł karty z nazwą zadania
  3. Wystawić aplikację i API pod jednym originem: serwer plików w Darcie z proxy do API i do kanału WebSocket, bez CORS i preflightów
  4. Podjąć świadomie decyzję o nagłówkach COOP i COEP i uzasadnić ją magazynem danych
  5. Zbudować aplikację w wariantach Wasm i JS, sprawdzić powrót do JS i znaleźć błąd, który występuje tylko w WebAssembly
  6. Zamienić tablicę w PWA, która startuje i pokazuje projekty bez sieci

---

Klient tablicy działa w Chrome od części 2, ale tylko jako `flutter run -d chrome`: adres ma `#`, nie da się wysłać nikomu linku do zadania, karta nazywa się zawsze tak samo, a API musi wpuszczać origin aplikacji przez CORS. Buildu release w WebAssembly też jeszcze nikt nie uruchomił.

W tym module zrobisz z tablicy aplikację webową gotową do wdrożenia. Dostanie adresy z językiem i linki bezpośrednie do zadań, tytuł karty z nazwą zadania, własny serwer, który wystawia pliki i API pod jednym adresem, oraz service worker, dzięki któremu otworzy się bez sieci. Wersja desktopowa z poprzedniej części ma przy tym dalej działać. Każda część ma **specyfikację** (co ma działać), **wskazówki** (który moduł się przyda i na co uważać) i **rozwiązanie referencyjne** w rozwijanym bloku, z testami. Spróbuj najpierw bez niego. Tak wygląda zadanie otwarte z linku `/pl/projekty/1?zadanie=1`:

![Tablica w Chrome, jasny motyw: po lewej projekt „Dom” z polem „Nowe zadanie”, przyciskiem „Dodaj” i zadaniami „Mleko” (zaznaczone) i „Chleb”; po prawej szczegóły zadania „Mleko”: „Zrobione”, „Bez terminu”, „Ostatnia zmiana na serwerze: 27 grudnia 2026”](img/m4_1_zadanie_pl_jasny.png)

## 1. Jak pracować z tym modułem

Punktem wyjścia jest projekt `tablica` w przestrzeni roboczej `taskboard` po module 5.1 części 4 (184 testy). Rozwiązania referencyjne pokazują nowe pliki w całości, a zmienione pliki jako diff. Kolejność sekcji jest kolejnością pracy.

Rozwiązanie bierze z tej części sprawdzone pomysły w najprostszej postaci, która wystarcza tablicy:

- **Adresy** — `PathUrlStrategy` z [1.2](../01-przegladarka/02-adres.md) i język w pierwszym segmencie z [i18n 1.6](../../03-jezyki-i-motywy/01-jezyki/06-web.md#3-język-w-adresie), ale zrobiony inaczej: we własnej strategii adresów zamiast w routerze (sekcja 3).
- **Tytuł karty** — `onGenerateTitle` z [1.2](../01-przegladarka/02-adres.md#4-tytuł-karty-dla-każdego-ekranu), liczony z danych.
- **Serwer** — `tool/serwer.dart` z [3.2](../03-wdrozenie/02-pwa-i-serwer.md#4-serwer-na-shelf) z dodanym proxy do API; zamiast CORS z [2.3](../02-interop/03-siec.md) jeden origin.
- **Wasm i JS** — build z obu wariantami i loader z [1.1](../01-przegladarka/01-js-czy-wasm.md#2-który-wariant-dostaje-przeglądarka).
- **PWA** — manifest, `--web-content-hash` i `sw.js` z [3.2](../03-wdrozenie/02-pwa-i-serwer.md), `navigator.storage.persist()` obiecane w [2.4](../02-interop/04-dane.md#ochrona-przed-usunięciem).

Nowe i zmienione pliki:

```
tablica/
├── pubspec.yaml                  flutter_web_plugins, web; dev: shelf, shelf_static, shelf_proxy, shelf_web_socket
├── lib/
│   ├── main.dart                 strategia adresów, rama webowa, service worker
│   ├── web/                      adresy z językiem, przeglądarka (import warunkowy), rama (nowe)
│   ├── ui/nawigacja/             adres_ekranu (przeniesiony z pulpit/), tytul_karty (nowe)
│   ├── ui/projekty/projekty.dart lista projektów bez sieci
│   ├── ui/aplikacja.dart         tytuł karty
│   ├── ui/ustawienia/ustawienia.dart  JezykZAdresu
│   ├── dane/                     konfiguracja (adres względny), polaczenie_web, zapisane_projekty (nowy)
│   └── l10n/                     3 klucze web… w trzech językach
├── web/                          index.html, manifest.json, sw.js, flutter_bootstrap.js, fonty/ (nowe)
├── tool/                         serwer.dart (nowy), ci.sh
└── test/                         web/ (5 plików), ui/offline_test.dart (nowe), pulpit/polecenia_test.dart
```

Do pracy potrzebujesz serwera tablicy (gotowy leży w katalogu [`serwer/`](../../serwer/README.md) repozytorium) w wersji HTTP do ćwiczeń, z kontem Ali i projektem „Dom” z zadaniami „Mleko” i „Chleb”, jak w [module 2.3](../02-interop/03-siec.md#2-serwer-tablicy-na-drugim-porcie). Tym razem aplikacja będzie pod portem 8001, a jej serwer przedstawi się serwerowi tablicy jako zaufane proxy (sekcja 5):

```console
$ cd taskboard/packages/taskboard_server
$ CORS_ORIGINS=http://localhost:8001 TRUSTED_PROXIES=127.0.0.1 dart run bin/server.dart
```

Aplikację budujesz i uruchamiasz z katalogu `tablica` dwoma poleceniami, które powstaną w sekcjach 5 i 7:

```console
$ flutter build web --wasm --no-web-resources-cdn --web-content-hash --dart-define=TASKBOARD_SERVER=/
$ dart run tool/serwer.dart build/web 8001 --api=http://localhost:8080
Serwuję build/web na http://localhost:8001, API: http://localhost:8080
```

W trybie debug (`flutter run -d chrome --web-port=8000`) aplikacja rozmawia z API bezpośrednio, przez CORS, tak jak w module 2.3. Wtedy do `CORS_ORIGINS` dopisz `http://localhost:8000`, a w `--dart-define=TASKBOARD_SERVER` podaj pełny adres `http://localhost:8080`.

> **Jak czytać kod.** W diffach linia z `-` znika, a linia z `+` dochodzi. Linie bez znaku to kontekst, a ` …` oznacza pominięty fragment pliku.

## 2. Desktop i web w jednym projekcie

### Specyfikacja

- `flutter run -d chrome` i `flutter build web` budują `lib/main.dart`, a `flutter build macos -t lib/main_pulpit.dart` wersję desktopową z menu, zasobnikiem, oknem i upuszczaniem plików. Obie wersje kompilują się i przechodzą swoje testy.
- Kod webowy (adresy, service worker, trwałość danych) nie trafia do buildu desktopowego, a kod desktopowy (`tray_manager`, `window_manager`, kanały natywne) do buildu webowego.
- Wspólny kod woła funkcje przeglądarki bez sprawdzania platformy.

### Wskazówki

- Desktop 5.1 rozdzielił już punkty wejścia: `lib/main.dart` dla weba i `lib/main_pulpit.dart` z ramą desktopu ([5.1](../../04-desktop/05-projekt/01-tablica-na-pulpicie.md#2-punkt-wejścia-i-rama-desktopowa)). Sprawdź, skąd importowane są pakiety desktopowe, zanim cokolwiek zmienisz.
- Import warunkowy z [modułu 9.2 o backendzie w tutorialu Darta](../../../dart-tutorial/03-backend/09-capstone/02-aplikacja-flutter.md#2-połączenie-zależne-od-platformy) i z `lib/dane/polaczenie.dart` wybiera plik w czasie kompilacji. `kIsWeb` to stała, której używasz w kodzie, który i tak kompiluje się na obu platformach.
- Wtyczka Fluttera z implementacją webową trafia do buildu webowego, nawet jeśli `lib/main.dart` jej nie importuje. Zajrzyj do `.dart_tool/` po `flutter build web`.

<details><summary>Rozwiązanie referencyjne: desktop i web w jednym projekcie</summary>

Najpierw stan wyjściowy. W `lib/` pakiety desktopowe importują tylko pliki z `lib/pulpit/`, a importuje je wyłącznie `lib/main_pulpit.dart`:

```console
$ grep -rln "tray_manager\|window_manager\|desktop_drop" lib
lib/pulpit/zasobnik.dart
lib/pulpit/upuszczanie.dart
lib/pulpit/okno.dart
```

Kompilator buduje tylko to, do czego prowadzą importy z punktu wejścia, więc `flutter build web` (który kompiluje `lib/main.dart`) nigdy nie widzi `tray_manager` ani `window_manager`. To pierwszy mechanizm: **osobny punkt wejścia**. Dwa pozostałe były w projekcie od części 2:

- **Import warunkowy.** `lib/dane/polaczenie.dart` importuje `polaczenie_web.dart`, a gdy istnieje `dart:io`, czyli na desktopie, `polaczenie_io.dart` z własnym zaufanym CA. Kompilator weba nie widzi pliku z `dart:io` wcale.
- **`kIsWeb`.** `nazwaUrzadzenia()` w `lib/sesja/sesja.dart` zwraca `Tablica (web)` albo `Tablica (macOS)`. Ten kod kompiluje się na obu platformach, a stała tylko wybiera gałąź.

W tym module dochodzi kod, który potrzebuje przeglądarki: `dart:ui_web` (strategia adresów), `package:web` (service worker, `navigator.storage`). Wspólny kod, czyli `lib/main.dart` używany też przez `main_pulpit.dart` i rama aplikacji, ma go wołać bez sprawdzania platformy. Dlatego funkcje przeglądarki mają dwie implementacje za jednym plikiem z eksportem warunkowym:

```dart
// plik: lib/web/przegladarka.dart
// Przeglądarka z Darta: adresy, service worker i trwałość danych (web 4.1).
// Poza przeglądarką te same funkcje nic nie robią, więc wspólny kod
// (lib/main.dart, rama) woła je bez sprawdzania platformy.
export 'przegladarka_brak.dart'
    if (dart.library.js_interop) 'przegladarka_web.dart';
```

Wersja dla desktopu nic nie robi:

```dart
// plik: lib/web/przegladarka_brak.dart
/// Poza przeglądarką adresów stron nie ma.
String? uzyjAdresowZJezykiem() => null;

void ustawJezykAdresu(String kod) {}

/// Poza przeglądarką nie ma service workera.
Future<void> zarejestrujSerwisWorker() async {}

/// Na desktopie baza leży w katalogu aplikacji i nikt jej nie usunie.
Future<bool> chronDane() async => true;
```

Wersję webową, `lib/web/przegladarka_web.dart`, budują sekcje 3 i 8. Warunek to `dart.library.js_interop`, a nie `dart.library.html`: `dart:html` nie istnieje w WebAssembly ([1.1](../01-przegladarka/01-js-czy-wasm.md#7-zgodność-z-webassembly-darthtml-a-packageweb)), a `dart:js_interop` jest w obu wariantach weba.

Jedna rzecz z `lib/pulpit/` jest potrzebna w webie: `AdresEkranu`, provider z adresem ekranu na wierzchu, którego menu desktopu używa do wyłączania poleceń. Tytuł karty (sekcja 4) potrzebuje tego samego. Kod weba nie powinien importować z `lib/pulpit/`, więc `AdresEkranu`, `naWierzchu`, `projektZAdresu` i `zadanieZAdresu` przenieś bez zmian do nowego pliku `lib/ui/nawigacja/adres_ekranu.dart` (z `part 'adres_ekranu.g.dart'`). W `lib/pulpit/polecenia.dart` zostaje import:

```diff
 import 'package:flutter/services.dart';
 import 'package:flutter_riverpod/flutter_riverpod.dart';
-import 'package:go_router/go_router.dart';
 import 'package:material_ui/material_ui.dart';
-import 'package:riverpod_annotation/riverpod_annotation.dart';
 
 import '../dane/konfiguracja.dart';
 import '../domena/model.dart';
 import '../sesja/sesja.dart';
+import '../ui/nawigacja/adres_ekranu.dart';
 import '../ui/nawigacja/trasy.dart';
```

a `part 'polecenia.g.dart'` i stary plik `polecenia.g.dart` znikają. Ten sam import dostają `lib/pulpit/upuszczanie.dart` (zamiast `import 'polecenia.dart'`) i `test/pulpit/polecenia_test.dart`. Po `dart run build_runner build` testy desktopu przechodzą bez zmian.

Zostaje wtyczka, która trafia do weba mimo braku importu. `desktop_drop` 0.8.4 ma implementację webową, więc `flutter build web` rejestruje ją w wygenerowanym pliku `.dart_tool/…/web_plugin_registrant.dart`, choć `lib/main.dart` jej nie importuje:

```
void registerPlugins([final Registrar? pluginRegistrar]) {
  final Registrar registrar = pluginRegistrar ?? webPluginRegistrar;
  DesktopDropWeb.registerWith(registrar);
  SharedPreferencesPlugin.registerWith(registrar);
  registrar.registerMessageHandler();
}
```

Lista wtyczek pochodzi z `pubspec.yaml`, a nie z importów: Flutter rejestruje każdą zależność, która w `flutter.plugin.platforms` deklaruje `web`. `tray_manager` i `window_manager` tego nie robią, więc ich w buildzie webowym nie ma. `DesktopDropWeb.registerWith` ustawia w całym oknie przeglądarki `window.ondrop`, `ondragenter`, `ondragover` i `ondragleave` z `preventDefault()`. Skutek, wyczytany z kodu wtyczki: plik upuszczony na tablicę w przeglądarce nie otwiera się w karcie, jak na zwykłej stronie, ale też nic się z nim nie dzieje, bo w webie nikt nie słucha kanału `desktop_drop` (`DropTarget` jest tylko w ramie desktopu). Tablica może z tym żyć. Gdyby przeszkadzało, wtyczkę trzeba by przenieść do osobnego pakietu, od którego zależy tylko wersja desktopowa.

> **Pułapka:** `flutter build web` wypisuje ostrzeżenie `Expected to find fonts for {packages/cupertino_icons/CupertinoIcons}, but found (MaterialIcons).` W `lib/` tablicy nie ma żadnego odwołania do Cupertino. Webowa część `desktop_drop` importuje `package:flutter/cupertino.dart`, co może być źródłem (to tylko domysł). Aplikacja nie używa ikon Cupertino, więc ostrzeżenie niczego nie psuje.

Sprawdzenie, że desktop dalej się buduje:

```console
$ flutter build macos -t lib/main_pulpit.dart
✓ Built build/macos/Build/Products/Release/tablica.app (56.3MB)
```

</details>

## 3. Język w adresie i linki bezpośrednie

### Specyfikacja

- Adresy aplikacji nie mają `#` i zaczynają się od kodu języka: `/pl/projekty/1?zadanie=1` otwiera po polsku projekt 1 z zadaniem 1. Link otwarty bez sesji prowadzi przez logowanie z powrotem pod ten sam adres.
- Język z adresu wygrywa z zapisanym wyborem, ale go nie nadpisuje. Zmiana języka w ustawieniach zmienia kod w adresie bez nowego wpisu w historii.
- Adres bez języka albo z językiem, którego aplikacja nie zna (`/de/…`), dostaje język aplikacji; region (`/en-GB/…`) przepada.
- Trasy, przekierowania sesji, menu desktopu i testy z poprzednich części zostają bez zmian.

### Wskazówki

- `PathUrlStrategy` ([1.2](../01-przegladarka/02-adres.md)) tłumaczy adres przeglądarki na adres dla routera (`getPath`) i odwrotnie (`prepareExternalUrl`). Jeśli język odetniesz w tym miejscu, router w ogóle go nie zobaczy. W i18n 1.6 język był segmentem trasy i każda trasa musiała go znać.
- Silnik czyta adres startowy raz, przy pierwszej trasie, a strategię adresów można ustawić tylko przed pierwszym użyciem historii przeglądarki.
- Język aplikacji to `jezykAplikacjiProvider` z [i18n 3.1](../../03-jezyki-i-motywy/03-projekt/01-ustawienia-tablicy.md). Nadpisanie providera w kontenerze zmienia tylko tę kartę.
- Link bezpośredni do zadania już jest: od [desktopu 5.1](../../04-desktop/05-projekt/01-tablica-na-pulpicie.md) otwarte zadanie siedzi w parametrze `?zadanie=`, a przekierowanie sesji zapamiętuje cel w `?dalej=`.

<details><summary>Rozwiązanie referencyjne: język w adresie</summary>

Najpierw czysta logika adresu, bez przeglądarki, żeby dało się ją testować na maszynie wirtualnej. Pierwszy segment, który wygląda na znacznik języka (dwie albo trzy litery, ewentualnie z regionem), jest językiem; reszta to adres dla routera:

```dart
// plik: lib/web/adres_jezyka.dart
import '../l10n/app_localizations.dart';

/// Kody języków aplikacji: pl, en, ar.
final kodyJezykow = {
  for (final jezyk in AppLocalizations.supportedLocales) jezyk.languageCode,
};

/// Pierwszy segment, który wygląda na znacznik języka: pl, de, en-GB.
/// Żadna trasa pierwszego poziomu nie ma nazwy z dwóch albo trzech liter.
final _znacznikJezyka = RegExp(r'^[a-zA-Z]{2,3}([-_][a-zA-Z0-9]{2,8})*$');

/// Adres przeglądarki rozłożony na język (null: brak albo nieznany)
/// i adres w aplikacji, który dostaje router.
typedef AdresZJezykiem = ({String? jezyk, String adres});

/// `/pl/projekty/1?zadanie=3` → (pl, `/projekty/1?zadanie=3`),
/// `/en-GB/projekty` → (en, `/projekty`), `/de/projekty` → (null, `/projekty`),
/// `/projekty` → (null, `/projekty`).
AdresZJezykiem rozbierzAdres(String sciezka) {
  final koniec = sciezka.indexOf(RegExp('[/?#]'), 1);
  final pierwszy = sciezka.substring(1, koniec == -1 ? null : koniec);
  if (!_znacznikJezyka.hasMatch(pierwszy)) return (jezyk: null, adres: sciezka);
  final reszta = koniec == -1 ? '' : sciezka.substring(koniec);
  final kod = pierwszy.split(RegExp('[-_]')).first.toLowerCase();
  return (
    jezyk: kodyJezykow.contains(kod) ? kod : null,
    adres: reszta.startsWith('/') ? reszta : '/$reszta',
  );
}

/// Odwrotność [rozbierzAdres]: (pl, `/projekty/1`) → `/pl/projekty/1`.
String zlozAdres(String? jezyk, String adres) => switch (jezyk) {
  null => adres,
  _ when adres == '/' => '/$jezyk',
  _ => '/$jezyk$adres',
};
```

Znacznik nieznanego języka (`de`) też znika z adresu: zostawiony, trafiłby do routera jako `/de/projekty` i skończył na ekranie „Nie ma takiej strony”. W teście na maszynie wirtualnej sprawdź przykłady z komentarza nad `rozbierzAdres` i to, że `zlozAdres` odwraca rozbiór.

#### Strategia adresów

`PathUrlStrategy` z `flutter_web_plugins` dziedziczy po `HashUrlStrategy` z `dart:ui_web`. Silnik woła `getPath()` przy starcie i po każdym zdarzeniu `popstate` (Wstecz, Dalej), a każdy adres, który router zgłasza przeglądarce przez `pushState` i `replaceState`, przechodzi przez `prepareExternalUrl`. Trzeba więc nadpisać te dwie metody. `AdresyZJezykiem` pamięta bieżący język, odcina go w `getPath` i dokleja w `prepareExternalUrl`. `zmienJezyk` podmienia adres bieżącego wpisu historii przez `replaceState`, bez nowego wpisu.

Potrzebę trzeciej nadpisanej metody pokazały dopiero testy w Chrome. Ala otwiera `/en/projekty/1`, wchodzi w ustawienia, wybiera polski (adres zmienia się na `/pl/projekty/1`) i naciska Wstecz. Przeglądarka wraca do wpisu historii sprzed zmiany, a ten ma w adresie `/en/`. Bez poprawki pasek adresu pokazał `/en/projekty/1` przy polskiej aplikacji z tytułem „Dom – Tablica zadań”, a przeładowanie przełączyło ją z powrotem na angielski, bo adres wygrywa. Nadpisane `addPopStateListener` poprawia adres takiego wpisu w miejscu:

<details><summary>Pełny plik: <code>lib/web/przegladarka_web.dart</code> (98 linii)</summary>

```dart
// plik: lib/web/przegladarka_web.dart
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:web/web.dart' as web;

import 'adres_jezyka.dart';

/// Adresy bez `#`, z językiem w pierwszym segmencie: `/pl/projekty/1`.
/// Router widzi adres bez języka (`/projekty/1`), więc trasy, sesja
/// i menu desktopu zostają bez zmian. Język dopisuje się przy każdym
/// nowym adresie, który aplikacja zgłasza przeglądarce.
class AdresyZJezykiem extends PathUrlStrategy {
  AdresyZJezykiem([super.platformLocation]);

  /// Język dopisywany do adresów; null, dopóki aplikacja go nie zna.
  String? jezyk;

  /// Język z adresu, pod którym strona jest otwarta (null: brak).
  String? get jezykZAdresu => rozbierzAdres(super.getPath()).jezyk;

  @override
  String getPath() => rozbierzAdres(super.getPath()).adres;

  @override
  String prepareExternalUrl(String internalUrl) => super.prepareExternalUrl(
    zlozAdres(jezyk, internalUrl.isEmpty ? '/' : internalUrl),
  );

  /// Nowy język w adresie bieżącego wpisu historii, bez nowego wpisu.
  void zmienJezyk(String kod) {
    if (kod == jezyk) return;
    jezyk = kod;
    replaceState(getState(), '', getPath());
  }

  /// Wstecz i Dalej wracają do wpisów historii z dawnym językiem w adresie
  /// (`/en/…` po przełączeniu na polski). Taki adres poprawiamy w miejscu.
  @override
  VoidCallback addPopStateListener(ui_web.PopStateListener fn) =>
      super.addPopStateListener((stan) {
        fn(stan);
        if (jezyk != null && jezykZAdresu != jezyk) {
          replaceState(stan, '', getPath());
        }
      });
}

AdresyZJezykiem? _adresy;

/// Włącza [AdresyZJezykiem] i zwraca język z adresu startowego. Wywołaj
/// przed runApp: silnik czyta adres startowy raz, przy pierwszej trasie.
String? uzyjAdresowZJezykiem() {
  final adresy = _adresy = AdresyZJezykiem();
  setUrlStrategy(adresy);
  return adresy.jezyk = adresy.jezykZAdresu;
}

/// Język aplikacji się zmienił (albo właśnie się ustalił): adres też.
void ustawJezykAdresu(String kod) => _adresy?.zmienJezyk(kod);

/// Rejestruje web/sw.js (web 3.2). Tylko w buildzie release: w trybie
/// debug pliki zmieniają się co chwilę. Bez bezpiecznego kontekstu (http
/// poza localhost) navigator.serviceWorker nie istnieje.
Future<void> zarejestrujSerwisWorker() async {
  if (!kReleaseMode || !web.window.isSecureContext) return;
  final serwisy = web.window.navigator.serviceWorker;
  try {
    await serwisy.register('sw.js'.toJS).toDart;
    final rejestracja = await serwisy.ready.toDart;
    // Pliki pobrane, zanim service worker zaczął działać: dokument i zasoby
    // z własnego źródła, bez zapytań do API (przez serwer z tool/serwer.dart
    // też są z własnego źródła). Service worker zapisze je w pamięci.
    final zrodlo = web.window.location.origin;
    final adresy = [
      web.document.baseURI,
      for (final wpis
          in web.window.performance.getEntriesByType('resource').toDart)
        if (wpis.name.startsWith(zrodlo) &&
            !Uri.parse(wpis.name).path.startsWith('/api/'))
          wpis.name,
    ];
    rejestracja.active?.postMessage([for (final a in adresy) a.toJS].toJS);
  } catch (blad) {
    web.console.warn('Nie udało się zarejestrować sw.js: $blad'.toJS);
  }
}

/// Prosi przeglądarkę, żeby nie usuwała danych strony (kopii projektów
/// w drift) przy braku miejsca (web 2.4). Zwraca, czy dane są chronione.
Future<bool> chronDane() async {
  final magazyn = web.window.navigator.storage;
  if ((await magazyn.persisted().toDart).toDart) return true;
  final zgoda = (await magazyn.persist().toDart).toDart;
  debugPrint('navigator.storage.persist(): $zgoda');
  return zgoda;
}
```

</details>

`PopStateListener` pochodzi z `dart:ui_web`, a nie z `flutter_web_plugins/url_strategy.dart`. Analizator tego nie zauważy: na maszynie wirtualnej widzi zastępczą wersję biblioteki, która ten typ eksportuje. Dopiero kompilacja dla przeglądarki kończy się błędem:

```console
lib/web/przegladarka_web.dart:40:36: Error: Type 'PopStateListener' not found.
```

Dlatego `flutter analyze` to za mało dla kodu z `lib/web/`: test w Chrome go kompiluje. W takim teście (`@TestOn('browser')`, tutaj `test/web/adresy_test.dart`) podstaw strategii atrapę paska adresu: klasę `AtrapaAdresu implements PlatformLocation` z listą wpisów historii. Do sprawdzenia są trzy rzeczy: router dostaje adres bez języka, a nowy adres dostaje prefiks; zmiana języka podmienia wpis przez `replaceState` i zachowuje jego stan; Wstecz do wpisu z dawnym językiem poprawia adres. Fragment pokazuje ostatni z tych testów; `pasek.wstecz` wysyła w nim zdarzenie `PopStateEvent` z `package:web`:

```dart nocheck
  test('Wstecz do wpisu z dawnym językiem poprawia adres', () {
    final pasek = AtrapaAdresu('/pl/ustawienia');
    final adresy = AdresyZJezykiem(pasek)..jezyk = 'pl';
    final trasy = <String>[];
    adresy.addPopStateListener((_) => trasy.add(adresy.getPath()));

    pasek.wstecz('/en/projekty/1', 3);
    expect(trasy, ['/projekty/1']); // router widzi adres bez języka
    expect(pasek.wpisy, ['replace /pl/projekty/1']);
  });
```

```console
$ flutter test --platform chrome test/web/adresy_test.dart
00:00 +3: All tests passed!
```

#### Język w kontenerze i w adresie

Strategię trzeba ustawić, zanim ktokolwiek dotknie historii przeglądarki: setter `ui_web.urlStrategy` ma asercję, która blokuje zmianę po pierwszym dostępie silnika do historii. Dlatego `uzyjAdresowZJezykiem()` to pierwsza linia `main`, jeszcze przed `WidgetsFlutterBinding.ensureInitialized()`. Zwraca język z adresu startowego, a `kontenerAplikacji` nadpisuje nim provider języka. `main_pulpit.dart` woła `kontenerAplikacji()` bez argumentu, więc desktop się nie zmienia:

```dart
// plik: lib/main.dart
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'dane/api.dart';
import 'ui/aplikacja.dart';
import 'ui/ustawienia/ustawienia.dart';
import 'web/przegladarka.dart';
import 'web/rama_web.dart';

/// Tablica w przeglądarce (web 4.1). Desktop: lib/main_pulpit.dart.
Future<void> main() async {
  // Przed wszystkim innym: silnik czyta adres startowy przy pierwszej trasie.
  final jezykZAdresu = uzyjAdresowZJezykiem();
  // Wtyczki przed runApp potrzebują połączenia z silnikiem Fluttera,
  // które inaczej utworzyłby dopiero runApp.
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    UncontrolledProviderScope(
      container: await kontenerAplikacji(jezykZAdresu: jezykZAdresu),
      child: const AplikacjaTablicy(rama: ramaWeb),
    ),
  );
  unawaited(zarejestrujSerwisWorker());
}

/// Kontener providerów z wczytanymi ustawieniami. Wspólny dla aplikacji
/// webowej i desktopowej (lib/main_pulpit.dart). [jezykZAdresu] wygrywa
/// z zapisanym wyborem, ale tylko w tej karcie: link niesie język.
Future<ProviderContainer> kontenerAplikacji({String? jezykZAdresu}) async {
  final kontener = ProviderContainer(
    retry: bezPonawiania,
    overrides: [
      if (jezykZAdresu != null)
        jezykAplikacjiProvider.overrideWith(
          () => JezykZAdresu(Locale(jezykZAdresu)),
        ),
    ],
  );
  // Język, motyw i wygląd wczytane przed pierwszą klatką: aplikacja
  // nie mignie domyślnym wyglądem. Błąd odczytu nie blokuje startu.
  try {
    await kontener.read(jezykAplikacjiProvider.future);
    await kontener.read(trybMotywuProvider.future);
    await kontener.read(ustawieniaWygladuProvider.future);
  } on Exception catch (blad) {
    debugPrint('Ustawienia: $blad');
  }
  return kontener;
}
```

`JezykZAdresu` dziedziczy po notifierze `JezykAplikacji` i zmienia tylko `build`. Wybór w ustawieniach woła odziedziczoną metodę, która zapisuje go w preferencjach i ustawia stan, tak jak bez adresu. W `lib/ui/ustawienia/ustawienia.dart`:

```diff
   }
 }
 
+/// Język z adresu strony (web 4.1): wygrywa z zapisanym wyborem, ale go
+/// nie nadpisuje. Wybór w ustawieniach zapisuje się jak zwykle.
+class JezykZAdresu extends JezykAplikacji {
+  JezykZAdresu(this.jezyk);
+
+  final Locale jezyk;
+
+  @override
+  Future<Locale?> build() async => jezyk;
+}
+
 /// Tryb motywu wybrany w ustawieniach (system, jasny, ciemny).
```

Zostaje kierunek odwrotny: aplikacja zna język dopiero po wczytaniu ustawień i rozstrzygnięciu „jak w systemie”, a może go zmienić w każdej chwili. Ostateczny język zna `Localizations` pod `MaterialApp`, więc adres aktualizuje rama aplikacji (`MaterialApp.router(builder:)`), tak jak rama desktopu aktualizuje tytuł okna. `didChangeDependencies` wywołuje się przy pierwszym zbudowaniu i po każdej zmianie `Localizations`. Ta sama rama prosi o trwałe dane po zalogowaniu (sekcja 8):

```dart
// plik: lib/web/rama_web.dart
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../sesja/sesja.dart';
import 'przegladarka.dart';

/// Rama aplikacji webowej dla `MaterialApp.router(builder:)`, tak jak
/// rama desktopu (lib/pulpit/rama.dart): język w adresie strony i ochrona
/// lokalnej kopii przed usunięciem przez przeglądarkę.
Widget ramaWeb(BuildContext context, Widget? child) => RamaWeb(child: child!);

class RamaWeb extends ConsumerStatefulWidget {
  const RamaWeb({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<RamaWeb> createState() => _RamaWebState();
}

class _RamaWebState extends ConsumerState<RamaWeb> {
  var _chronione = false;

  @override
  void initState() {
    super.initState();
    // Kopia projektów powstaje po zalogowaniu (Riverpod 2.5). Wtedy
    // prosimy o trwałe dane, raz na uruchomienie.
    ref.listenManual(sesjaProvider, (_, sesja) {
      if (sesja.value is Zalogowany && !_chronione) {
        _chronione = true;
        unawaited(chronDane());
      }
    }, fireImmediately: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Pierwszy raz i po każdej zmianie języka: kod języka w adresie.
    ustawJezykAdresu(Localizations.localeOf(context).languageCode);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
```

Strategia ma dwie zależności. Do `pubspec.yaml` dochodzi `flutter_web_plugins` z SDK i `package:web` (service worker i `navigator.storage` w sekcji 8):

```diff
   flutter:
     sdk: flutter
   flutter_riverpod: ^3.5.0
+  flutter_web_plugins:
+    sdk: flutter
   go_router: ^18.2.0
 …
   tray_manager: ^0.9.2
+  web: ^1.1.2
   web_socket_channel: ^3.0.3
```

#### Jak to wygląda w Chrome

Build i serwer z sekcji 5 i 7, Chrome bez okna sterowany przez Puppeteera, nowy profil, przeglądarka z angielskim jako pierwszym językiem (`Accept-Language: en-GB`). Wpis `[stan]` to adres i tytuł karty po każdym kroku:

| Krok | Adres | Tytuł karty |
|---|---|---|
| link `/pl/projekty/1?zadanie=1` bez sesji | `/pl/logowanie?dalej=%2Fprojekty%2F1%3Fzadanie%3D1` | Logowanie – Tablica zadań |
| logowanie | `/pl/projekty/1?zadanie=1` | Mleko · Dom – Tablica zadań |
| `/en/projekty/1` | `/en/projekty/1` | Dom – Task board |
| `/de/projekty` | `/en/projekty` | Projects – Task board |
| `/en-GB/projekty` | `/en/projekty` | Projects – Task board |
| `/ustawienia` | `/en/ustawienia` | Settings – Task board |

`dalej` niesie adres bez języka, bo pochodzi z routera. `/de/…` i adres bez języka dostały język przeglądarki: zapisanego wyboru jeszcze nie było, a ustawienie „jak w systemie” w przeglądarce oznacza `navigator.languages`.

</details>

## 4. Tytuł karty

### Specyfikacja

- Karta nazywa się „ekran – aplikacja”: „Projekty – Tablica zadań”, „Dom – Tablica zadań”, z otwartym zadaniem „Mleko · Dom – Tablica zadań”, na liście członków „Członkowie · Dom – Tablica zadań”. Przed wczytaniem danych i na ekranie startu: sama nazwa aplikacji.
- Zmiana nazwy projektu albo tytułu zadania zmienia tytuł karty od razu.
- Wzorce tytułów są w ARB, także po arabsku.

### Wskazówki

- Tytuł liczy `MaterialApp.onGenerateTitle` przy każdym zbudowaniu `MaterialApp` ([1.2](../01-przegladarka/02-adres.md#4-tytuł-karty-dla-każdego-ekranu), [i18n 1.6](../../03-jezyki-i-motywy/01-jezyki/06-web.md#2-tytuł-karty)). Aplikacja ma się więc przebudować przy zmianie ekranu i danych, i tylko wtedy.
- `MaterialApp` stoi nad `Navigator`em, tak jak menu desktopu. Adres ekranu na wierzchu zna już `AdresEkranu` z sekcji 2.
- Rekord porównuje się wartościami: provider, który zwraca rekord, powiadamia słuchaczy tylko wtedy, gdy zmieniło się któreś pole.

<details><summary>Rozwiązanie referencyjne: tytuł karty</summary>

`opisEkranu` zbiera z adresu i danych to, czego potrzebuje tytuł: ścieżkę, nazwę projektu i tytuł zadania. Słucha projektu i zadania, więc zmiana nazwy przelicza opis, ale porównanie rekordu sprawia, że na przykład odznaczenie zadania (inne pole tego samego zadania) nie przebudowuje całej aplikacji. Sam tytuł składa czysta funkcja, łatwa do przetestowania:

```dart
// plik: lib/ui/nawigacja/tytul_karty.dart
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../l10n/app_localizations.dart';
import '../projekty/projekty.dart';
import '../zadania/zadania_projektu.dart';
import 'adres_ekranu.dart';

part 'tytul_karty.g.dart';

/// Tyle o ekranie na wierzchu, ile potrzeba do tytułu karty: ścieżka
/// i nazwy z danych (null, dopóki dane się wczytują albo ich nie ma).
typedef OpisEkranu = ({String sciezka, String? projekt, String? zadanie});

/// Opis ekranu na wierzchu. Zmienia się po nawigacji i po zmianie nazwy
/// projektu albo tytułu zadania; rekord porównuje pola, więc inne zmiany
/// danych nie przebudowują aplikacji.
@riverpod
OpisEkranu opisEkranu(Ref ref) {
  final adres = ref.watch(adresEkranuProvider);
  final projekt = projektZAdresu(adres);
  final zadanie = zadanieZAdresu(adres);
  return (
    sciezka: adres.path,
    projekt: projekt == null
        ? null
        : ref.watch(projektProvider(projekt)).value?.name,
    zadanie: projekt == null || zadanie == null
        ? null
        : ref.watch(zadanieProvider(projekt, zadanie)).value?.title,
  );
}

/// Tytuł karty przeglądarki: „ekran – aplikacja”. Liczony w jednym
/// miejscu, w onGenerateTitle (i18n 1.6), z bieżącego ekranu.
String tytulKarty(AppLocalizations l10n, OpisEkranu ekran) {
  final projekt = ekran.projekt;
  final nazwa = switch (ekran.sciezka.split('/').skip(1).toList()) {
    // Przed pierwszą trasą (pusta ścieżka) i przy wczytywaniu sesji.
    [] || ['start'] => null,
    ['projekty'] => l10n.projektyTytul,
    ['projekty', _] when ekran.zadanie != null && projekt != null =>
      l10n.webWProjekcie(ekran.zadanie!, projekt),
    ['projekty', _] => projekt,
    ['projekty', _, 'czlonkowie'] when projekt != null => l10n.webWProjekcie(
      l10n.czlonkowieTytul,
      projekt,
    ),
    ['projekty', _, 'czlonkowie'] => l10n.czlonkowieTytul,
    ['logowanie'] => l10n.logowanieTytul,
    ['logowanie', 'serwer'] => l10n.serwerTytul,
    ['ustawienia'] => l10n.ustawieniaTytul,
    ['aktualizacja'] => l10n.aktualizacjaTytul,
    _ => l10n.nawigacjaNieZnalezionoTytul,
  };
  return nazwa == null
      ? l10n.tytulAplikacji
      : l10n.webTytulKarty(nazwa, l10n.tytulAplikacji);
}
```

Gałąź `[]` doszła po pierwszym przebiegu testu: zanim router dopasuje pierwszą trasę, `AdresEkranu` ma pustą ścieżkę i karta nazywała się „Nie ma takiej strony – Tablica zadań”. W `lib/ui/aplikacja.dart` aplikacja słucha opisu i przekazuje go do `onGenerateTitle`:

```diff
     final motywy = ref.watch(motywyProvider);
+    // Ekran na wierzchu: po każdej nawigacji MaterialApp buduje się od nowa,
+    // a onGenerateTitle liczy nowy tytuł karty (web 4.1).
+    final ekran = ref.watch(opisEkranuProvider);
     return MediaQuery(
 …
         builder: rama,
-        onGenerateTitle: (context) => context.l10n.tytulAplikacji,
+        onGenerateTitle: (context) => tytulKarty(context.l10n, ekran),
         theme: motywy.jasny,
```

Tytuł okna na desktopie dalej ustawia rama desktopu z modułu 5.1. Nowe teksty dostają przedrostek `web` i w opisie numer modułu. W szablonie `app_pl.arb`:

```json
  "webTytulKarty": "{ekran} – {aplikacja}",
  "@webTytulKarty": {"description": "Tytuł karty przeglądarki: nazwa ekranu i nazwa aplikacji (web 4.1)", "placeholders": {"ekran": {"type": "String", "example": "Mleko · Dom"}, "aplikacja": {"type": "String"}}},
  "webWProjekcie": "{ekran} · {projekt}",
  "@webWProjekcie": {"description": "Nazwa ekranu w tytule karty: zadanie albo lista członków i nazwa projektu (web 4.1)", "placeholders": {"ekran": {"type": "String", "example": "Mleko"}, "projekt": {"type": "String", "example": "Dom"}}},
  "webOpis": "Projekty i zadania, także bez sieci.",
  "@webOpis": {"description": "Opis aplikacji w manifest.json i w <meta name=\"description\"> w index.html; kopiowany tam, test pilnuje zgodności (web 4.1)"}
```

W `app_en.arb`:

```json
  "webTytulKarty": "{ekran} – {aplikacja}",
  "webWProjekcie": "{ekran} · {projekt}",
  "webOpis": "Projects and tasks, also offline."
```

Plik `app_ar.arb` ma te same dwa wzorce i opis „المشاريع والمهام، حتى دون اتصال بالشبكة.”. `webOpis` przyda się w sekcji 8. Po zmianie plików ARB:

```console
$ flutter gen-l10n
$ dart run tool/generuj_pseudo.dart
$ dart run tool/sprawdz_arb.dart
Pliki ARB: 3, klucze w szablonie: 109, uwagi: 0
```

Funkcję `tytulKarty` sprawdź zwykłym testem dla każdego rodzaju ekranu. W teście widgetu możesz nagrać tytuły, które aplikacja wysyła przez `SystemChannels.platform` (`SystemChrome.setApplicationSwitcherDescription`, to samo, co robi widget `Title`). Oczekiwana kolejność: „Dom – Tablica zadań”, po kliknięciu „Szczegóły” „Mleko · Dom – Tablica zadań”, po przejściu do listy „Projekty – Tablica zadań”.

</details>

## 5. Serwer: pliki i API pod jednym adresem

### Specyfikacja

- `dart run tool/serwer.dart build/web 8001 --api=http://localhost:8080` serwuje aplikację jak serwer z modułu 3.2 (adresy aplikacji, pamięć podręczna według skrótu w nazwie, gzip, opcjonalnie CSP), a wszystko pod `/api/` przekazuje serwerowi tablicy, także kanał WebSocket `/api/live`.
- Aplikacja zbudowana z `TASKBOARD_SERVER=/` rozmawia z API pod własnym originem: przeglądarka nie wysyła żadnego zapytania wstępnego (preflight), a serwer tablicy nie potrzebuje CORS dla aplikacji.
- Serwer tablicy widzi w dzienniku i w limitach adres przeglądarki, a nie serwera aplikacji.
- Odmowa i zamknięcie kanału na żywo (kod i powód) dochodzą do aplikacji bez zmian.
- Ta sama aplikacja zbudowana z pełnym adresem API (`TASKBOARD_SERVER=http://localhost:8080`) nadal działa bezpośrednio, przez CORS.

### Wskazówki

- Serwer z modułu 3.2 to `Pipeline` z middleware i handlerem plików. Proxy to drugi handler, wybierany po ścieżce. `shelf_proxy` przekazuje zapytania HTTP, ale nie WebSocket.
- `TaskboardApi` buduje adresy jako `baseUrl.resolve('/api/…')`, a adres kanału przez zamianę `http` na `ws`. Względne `/` trzeba więc rozwiązać względem adresu strony, zanim dostanie je klient.
- Serwer tablicy czyta `X-Forwarded-For` tylko od adresów z `TRUSTED_PROXIES` ([moduł 8.3 o backendzie w tutorialu Darta](../../../dart-tutorial/03-backend/08-production/03-wdrozenie.md#3-adres-klienta-za-proxy)), a kanał na żywo sprawdza nagłówek `Origin` według `CORS_ORIGINS`.

<details><summary>Rozwiązanie referencyjne: serwer z proxy</summary>

Adres API w konfiguracji staje się względny wobec strony. `Uri.base` w przeglądarce to adres bieżącej strony, więc `/` daje `http://localhost:8001/`, a pełny adres zostaje pełnym adresem. Na desktopie `Uri.base` to katalog roboczy (`file:///…`), ale tam zawsze podajesz pełny adres. W `lib/dane/konfiguracja.dart`:

```diff
 /// Wartości z --dart-define albo z pliku --dart-define-from-file=local.json
-/// (te same nazwy co w aplikacji z modułu 9.2 backendu).
+/// (te same nazwy co w aplikacji z modułu 9.2 backendu). Adres względny,
+/// np. TASKBOARD_SERVER=/, odnosi się do adresu strony: aplikacja webowa
+/// i API pod jednym originem, za serwerem z tool/serwer.dart (web 4.1).
 @Riverpod(keepAlive: true)
 Konfiguracja konfiguracja(Ref ref) {
 …
   return (
-    adresSerwera: Uri.parse(adres),
+    adresSerwera: Uri.base.resolve(adres),
     zaufaneCa: utf8.decode(base64.decode(caBase64)),
```

Serwer bierze z modułu 3.2 obsługę plików, nagłówki i kompresję. Dochodzą trzy rzeczy:

- **Proxy HTTP.** `proxyHandler` z `shelf_proxy` przekazuje zapytanie pod adres API i oddaje odpowiedź z nagłówkami serwera tablicy (także `cache-control: no-store` i CSP dla JSON-a) oraz z `via: 1.1 tablica`. `zapytanie.change(path: 'api/')` przesuwa `api/` do części obsłużonej, więc proxy dokleja resztę ścieżki do `http://localhost:8080/api/`. Nagłówki pamięci podręcznej i kompresja dotyczą tylko plików, bo API ustawia je samo.
- **`X-Forwarded-For`.** Wszystkie zapytania do API przychodzą teraz z adresu serwera aplikacji. Proxy dopisuje adres przeglądarki z `shelf.io.connection_info`, a serwer tablicy uwierzy mu, bo `127.0.0.1` jest w `TRUSTED_PROXIES`. Bez tego limit zapytań z backendu liczyłby wszystkich użytkowników jako jednego klienta.
- **Kanał na żywo.** `shelf_proxy` nie umie przekazać uzgadniania WebSocket. Serwer najpierw sam łączy się z `/api/live` serwera tablicy, z nagłówkiem `Origin` przeglądarki (serwer tablicy sprawdza go według `CORS_ORIGINS`). Przekazuje też `X-Forwarded-For`, tak jak proxy HTTP. Jeśli serwer tablicy odmówi, przeglądarka dostaje jego kod, np. `403` dla obcego originu. Jeśli nie odpowiada wcale, dostaje `502`, więc w dzienniku odmowa różni się od awarii. Jeśli serwer się zgodzi, `webSocketHandler` z `shelf_web_socket` przyjmuje połączenie przeglądarki i przepina oba strumienie, a przy końcu przekazuje dalej kod i powód zamknięcia, np. `4401 Nieprawidłowy token`, na który `LiveWatcher` odświeża token ([Riverpod 2.6](../../02-riverpod/02-aplikacja/06-na-zywo.md)).

```console
$ flutter pub add --dev shelf shelf_static shelf_proxy shelf_web_socket
```

<details><summary>Pełny plik: <code>tool/serwer.dart</code> (184 linie)</summary>

```dart
// plik: tool/serwer.dart
// Serwer aplikacji webowej tablicy (web 4.1): pliki z build/web jak serwer
// z modułu 3.2 i API tablicy pod tym samym originem.
// Użycie: dart run tool/serwer.dart [katalog] [port] [opcje]
//   dart run tool/serwer.dart build/web 8001 --api=http://localhost:8080
// --api=ADRES  zapytania /api/… (także kanał WebSocket /api/live) idą do
//              serwera tablicy pod ADRES; bez tej opcji tylko pliki
// --csp        nagłówek Content-Security-Policy
// COOP i COEP celowo nie: decyzja z sekcji 6 modułu 4.1 (magazyn drift).
import 'dart:async';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_proxy/shelf_proxy.dart';
import 'package:shelf_static/shelf_static.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Nazwa ze skrótem z --web-content-hash: main.dart.1a2b3c4d.js.
final zeSkrotem = RegExp(r'\.[0-9a-f]{8}(\.\w+)?$');

/// Wszystko z własnego originu, także API i kanał WebSocket (przez
/// proxy); kompilacja WebAssembly i style wbudowane dozwolone (web 3.2).
const politykaCsp =
    "default-src 'self'; "
    "script-src 'self' 'wasm-unsafe-eval'; "
    "style-src 'self' 'unsafe-inline'; "
    "img-src 'self' data: blob:; "
    "object-src 'none'; base-uri 'self'; frame-ancestors 'none'";

/// Typy, które warto kompresować; obrazy są już skompresowane.
bool doKompresji(String? typ) =>
    typ != null &&
    (typ.startsWith('text/') ||
        typ.startsWith('font/') ||
        typ == 'application/json' ||
        typ == 'application/wasm');

/// Pliki z [katalog] z regułą adresów aplikacji, a pod `/api/` (gdy podano
/// [api]) serwer tablicy.
Handler utworzHandler(Directory katalog, {Uri? api, bool csp = false}) {
  final pliki = createStaticHandler(
    katalog.path,
    defaultDocument: 'index.html',
  );
  Future<Response> spa(Request zapytanie) async {
    final odpowiedz = await pliki(zapytanie);
    final segmenty = zapytanie.url.pathSegments;
    final ostatni = segmenty.isEmpty ? '' : segmenty.last;
    if (odpowiedz.statusCode != 404 || ostatni.contains('.')) return odpowiedz;
    final adres = zapytanie.requestedUri.resolve('/index.html');
    return pliki(Request(zapytanie.method, adres, headers: zapytanie.headers));
  }

  final statyczne = const Pipeline()
      .addMiddleware(_kompresja)
      .addMiddleware(_naglowki(csp: csp))
      .addHandler(spa);
  if (api == null) return statyczne;
  final proxy = proxyHandler(api.resolve('/api/'), proxyName: 'tablica');
  final kanal = _kanalNaZywo(api);
  return (zapytanie) {
    final sciezka = zapytanie.url.path;
    if (!sciezka.startsWith('api/')) return statyczne(zapytanie);
    if (sciezka == 'api/live') return kanal(zapytanie);
    // Adres klienta dla limitów i dziennika serwera tablicy: bez tego
    // wszystkie zapytania przyszłyby od 127.0.0.1 (TRUSTED_PROXIES).
    return proxy(
      zapytanie.change(
        path: 'api/',
        headers: {'x-forwarded-for': _adresKlienta(zapytanie)},
      ),
    );
  };
}

String _adresKlienta(Request zapytanie) =>
    (zapytanie.context['shelf.io.connection_info'] as HttpConnectionInfo?)
        ?.remoteAddress
        .address ??
    '';

/// Kanał na żywo: najpierw połączenie z serwerem tablicy, z nagłówkiem
/// Origin przeglądarki (serwer sprawdza go według CORS_ORIGINS), potem
/// przejęcie połączenia przeglądarki. Odmowa serwera wraca do przeglądarki
/// tym samym kodem; kod i powód zamknięcia kanału przechodzą w obie strony.
Handler _kanalNaZywo(Uri api) => (zapytanie) async {
  final serwer = IOWebSocketChannel.connect(
    api.replace(scheme: api.scheme == 'https' ? 'wss' : 'ws', path: 'api/live'),
    headers: {
      'origin': ?zapytanie.headers['origin'],
      'x-forwarded-for': _adresKlienta(zapytanie),
    },
  );
  try {
    await serwer.ready;
  } on WebSocketChannelException catch (blad) {
    // Kod odmowy serwera tablicy; bez odpowiedzi: 502 Bad Gateway.
    final kod = switch (blad.inner) {
      WebSocketException(:final httpStatusCode?) => httpStatusCode,
      _ => HttpStatus.badGateway,
    };
    return Response(kod);
  }
  return webSocketHandler((WebSocketChannel przegladarka, String? _) {
    serwer.stream.listen(
      przegladarka.sink.add,
      onDone: () =>
          przegladarka.sink.close(serwer.closeCode, serwer.closeReason),
    );
    przegladarka.stream.listen(
      serwer.sink.add,
      onDone: () =>
          serwer.sink.close(przegladarka.closeCode, przegladarka.closeReason),
    );
  })(zapytanie);
};

Middleware _naglowki({required bool csp}) =>
    (handler) => (zapytanie) async {
      final odpowiedz = await handler(zapytanie);
      return odpowiedz.change(
        headers: {
          'cache-control': zeSkrotem.hasMatch(zapytanie.url.path)
              ? 'public, max-age=31536000, immutable'
              : 'no-cache',
          if (csp) 'content-security-policy': politykaCsp,
        },
      );
    };

/// gzip dla odpowiedzi 200 o typie tekstowym, gdy klient go akceptuje.
Handler _kompresja(Handler handler) => (zapytanie) async {
  final odpowiedz = await handler(zapytanie);
  final akceptuje = zapytanie.headers['accept-encoding'] ?? '';
  if (odpowiedz.statusCode != 200 ||
      !doKompresji(odpowiedz.mimeType) ||
      !akceptuje.contains('gzip')) {
    return odpowiedz;
  }
  return odpowiedz.change(
    body: gzip.encoder.bind(odpowiedz.read()),
    headers: {
      'content-encoding': 'gzip',
      'content-length': null,
      'accept-ranges': null,
      'vary': 'accept-encoding',
    },
  );
};

Future<HttpServer> uruchomSerwer(
  Directory katalog,
  int port, {
  Uri? api,
  bool csp = false,
  bool dziennik = false,
}) {
  var handler = utworzHandler(katalog, api: api, csp: csp);
  if (dziennik) handler = logRequests().addHandler(handler);
  return shelf_io.serve(handler, InternetAddress.loopbackIPv4, port);
}

Future<void> main(List<String> argumenty) async {
  final pozycyjne = argumenty.where((a) => !a.startsWith('--')).toList();
  final katalog = Directory(pozycyjne.elementAtOrNull(0) ?? 'build/web');
  final port = int.parse(pozycyjne.elementAtOrNull(1) ?? '8001');
  final api = argumenty
      .where((a) => a.startsWith('--api='))
      .map((a) => Uri.parse(a.substring('--api='.length)))
      .firstOrNull;
  await uruchomSerwer(
    katalog,
    port,
    api: api,
    csp: argumenty.contains('--csp'),
    dziennik: true,
  );
  stdout.writeln(
    'Serwuję ${katalog.path} na http://localhost:$port'
    '${api == null ? '' : ', API: $api'}',
  );
}
```

</details>

Do testu uruchom obok serwera atrapę serwera tablicy na shelf (port 0), która odsyła, co do niej doszło, a kanał na żywo wpuszcza tylko origin `http://localhost:8001` i od razu zamyka kodem `4401` z powodem „Nieprawidłowy token”. Sprawdź trzy rzeczy: adres `/pl/projekty/1?zadanie=3` dostaje `index.html` z `no-cache` i bez COOP i COEP, a plik ze skrótem `immutable` na rok; zapytanie `/api/projects?strona=2` dochodzi do atrapy pod tym samym adresem, z `origin` i `x-forwarded-for: 127.0.0.1`, a odpowiedź wraca z `cache-control: no-store` i `via` z nazwą `tablica`; kanał na żywo dochodzi do atrapy z tym samym `x-forwarded-for`, oddaje kod `4401` i powód, a obcy origin kończy się wyjątkiem `WebSocketChannelException` z komunikatem `was not upgraded to websocket, HTTP status code: 403`. Po zatrzymaniu atrapy ten sam wyjątek ma kod `502`.

#### Jeden origin a dwa originy

Chrome bez okna, logowanie, otwarcie projektu, kliknięcie zadania. Najpierw aplikacja zbudowana z `TASKBOARD_SERVER=/` za serwerem z proxy (wpisy z `[żądanie]` to zapytania wysłane przez stronę):

```console
[żądanie] GET Fetch http://localhost:8001/api/projects
[żądanie] GET Fetch http://localhost:8001/api/projects/1/changes?since=2
[ws] utworzone ws://localhost:8001/api/live
[ws] odpowiedź 101 Upgrade: websocket | Sec-WebSocket-Accept: … | Connection: Upgrade
[ws] odebrano {"type":"welcome","protocolVersion":1}
```

Ani jednego `OPTIONS`. Potem ta sama aplikacja zbudowana z `TASKBOARD_SERVER=http://localhost:8080` i wystawiona przez ten sam serwer bez `--api`, czyli tak jak w module 2.3:

```console
[żądanie] POST Fetch http://localhost:8080/api/auth/login
[żądanie] OPTIONS Other http://localhost:8080/api/auth/login
[żądanie] GET Fetch http://localhost:8080/api/projects
[żądanie] OPTIONS Other http://localhost:8080/api/projects
[żądanie] GET Fetch http://localhost:8080/api/projects/1/changes?
[żądanie] OPTIONS Other http://localhost:8080/api/projects/1/changes?
[ws] utworzone ws://localhost:8080/api/live
[żądanie] PATCH Fetch http://localhost:8080/api/tasks/1
[żądanie] OPTIONS Other http://localhost:8080/api/tasks/1
```

W tym fragmencie są cztery zapytania wstępne na cztery zapytania, bo każde ma nagłówek `authorization` albo `x-app-version` ([2.3](../02-interop/03-siec.md#4-zapytanie-proste-i-preflight)). Serwer tablicy odpowiada `access-control-max-age: 600`, ale przeglądarka pamięta zgodę osobno dla każdego adresu, a adresy z identyfikatorami i parametrami prawie się nie powtarzają. Tryb bezpośredni działa i zostaje dla `flutter run`. W produkcji jeden origin oszczędza jedno okrążenie do serwera przy każdym nowym adresie, a `CORS_ORIGINS` może zostać pusty dla zapytań HTTP. Dla kanału na żywo serwer tablicy dalej sprawdza `Origin`, więc origin aplikacji musi w nim być.

#### Start serwera

Pierwsze `dart run tool/serwer.dart` w tablicy trwało 38 s, a następne około sekundy. Dziennik `dart run -v` wyjaśnia różnicę: przed uruchomieniem skryptu narzędzie wykonuje skrypty budowania natywnych zasobów (build hooks) pakietów z przestrzeni roboczej, w tablicy `objective_c` i `cnativeapi` od zasobnika desktopu, i kompiluje ich kod C i C++. Wynik trafia do `.dart_tool/hooks_runner/`, a kolejne uruchomienia piszą `Skipping build for …`. Ponowna kompilacja bywa potrzebna także po `flutter build web`. Serwer produkcyjny lepiej skompilować do jednego pliku wykonywalnego. `tool/serwer.dart` nie używa natywnych zasobów, więc wynik to jeden plik bez bibliotek obok:

```console
$ dart compile exe tool/serwer.dart -o build/serwer
$ build/serwer build/web 8001 --api=http://localhost:8080
Serwuję build/web na http://localhost:8001, API: http://localhost:8080
```

Kompilacja trwała 1,6 s, plik ma 7,4 MB, a serwer odpowiada po sekundzie od startu.

#### CSP

Z `--csp` serwer wysyła politykę z modułu 3.2. `default-src 'self'` obejmuje teraz także API i kanał WebSocket, bo są pod tym samym originem: logowanie, dane i `ws://localhost:8001/api/live` przeszły bez żadnego naruszenia polityki. W trybie bezpośrednim polityka musiałaby jeszcze wpuścić adres API w `connect-src`. Jedno naruszenie pojawiło się dopiero po arabsku; zajmuje się nim sekcja 6.

</details>

## 6. COOP i COEP: decyzja

### Specyfikacja

- Serwer aplikacji świadomie **nie** wysyła nagłówków `Cross-Origin-Opener-Policy` i `Cross-Origin-Embedder-Policy`. Decyzja i jej powód są zapisane w kodzie.
- Konsola przeglądarki nie pokazuje ostrzeżenia silnika o wielowątkowości.
- Aplikacja po arabsku działa bez dostępu do serwerów Google i z polityką CSP z sekcji 5.

### Wskazówki

- Nagłówki COOP i COEP dają stronie izolację między originami (`crossOriginIsolated`), a z nią `SharedArrayBuffer`. Z izolacji korzystają dwie rzeczy w tablicy: Skwasm, który rysuje wtedy w osobnym wątku ([1.1](../01-przegladarka/01-js-czy-wasm.md#4-wielowątkowy-skwasm-nagłówki-coop-i-coep)), i drift, który wybiera wtedy inny magazyn ([2.4](../02-interop/04-dane.md#dwa-magazyny)).
- Konfigurację loadera przyjmuje `web/flutter_bootstrap.js` ([1.1](../01-przegladarka/01-js-czy-wasm.md#własny-webflutter_bootstrapjs)). Czcionki zapasowe z własnego serwera opisał [i18n 1.6](../../03-jezyki-i-motywy/01-jezyki/06-web.md#5-bez-dostępu-do-serwerów-google).

<details><summary>Rozwiązanie referencyjne: bez izolacji, z czcionkami z własnego serwera</summary>

Tę decyzję trudno potem cofnąć, bo od niej zależy miejsce, w którym leżą dane użytkownika. Drift w przeglądarce sprawdza możliwości przeglądarki przy każdym otwarciu bazy i wybiera magazyn. Bez izolacji tablica dostaje w Chrome:

```console
[konsola] Baza: WasmStorageImplementation.sharedIndexedDb, brakuje: {MissingBrowserFeature.dedicatedWorkersInSharedWorkers, MissingBrowserFeature.sharedArrayBuffers}
```

Z nagłówkami COOP i COEP drift wybiera plik bazy w OPFS (`opfsLocks`), co moduł 2.4 sprawdził na stronie z przepisami ([Dwa magazyny](../02-interop/04-dane.md#dwa-magazyny)). Ten sam moduł pokazał, co się dzieje po włączeniu nagłówków w działającej aplikacji ([ćwiczenie 3](../02-interop/04-dane.md#ćwiczenie-3-nagłówki-dodane-później-pytanie)): użytkownik z istniejącą bazą zostaje przy `sharedIndexedDb`, a nowy dostaje `opfsLocks`. Od tej chwili dane użytkowników leżą w dwóch różnych magazynach i każdy błąd trzeba sprawdzać w obu. Dlatego wybór robi się raz, przed pierwszym wdrożeniem. Za brakiem izolacji przemawiają jeszcze trzy rzeczy:

- **Zysk z wielowątkowego Skwasm jest dla tablicy pomijalny.** W pomiarze z [1.1](../01-przegladarka/01-js-czy-wasm.md#wyniki) zimny start w wariancie jednowątkowym był krótszy (139 ms) niż w wielowątkowym (175 ms). Wątek rysujący pomaga przy ciężkich klatkach, a tablica to listy i formularze.
- **`flutter run` bez `--wasm` nie wysyła tych nagłówków** ([2.4](../02-interop/04-dane.md#dwa-magazyny)), więc w trybie debug drift pracuje na `sharedIndexedDb`, tak jak w produkcji. `flutter run --wasm` dodaje je sam; przy tablicy wyłącz je opcją `--no-cross-origin-isolation`, żeby debug nie założył bazy w innym magazynie.
- **COEP utrudnia osadzanie cudzych zasobów** (obrazki, czcionki z innych originów muszą się na to zgodzić), a tablica w przyszłości może pokazywać na przykład awatary z zewnątrz.

Dlatego komentarz na początku `tool/serwer.dart` mówi „COOP i COEP celowo nie”, a w teście serwera z sekcji 5 sprawdzasz, że ich nie ma.

Bez izolacji silnik przy każdym starcie wypisuje w konsoli ostrzeżenie, że Skwasm będzie działał w jednym wątku, i podpowiada nagłówki. Dla tablicy to szum, który zasłania prawdziwe błędy. Loader przyjmuje opcję `suppressMultithreadingWarning`. Ostrzeżenie pojawia się tylko wtedy, gdy strona nie jest izolowana i nie ustawiono ani tej opcji, ani `forceSingleThreadedSkwasm` (warunek w kodzie loadera w `flutter_bootstrap.js` z buildu).

Druga opcja w tym samym pliku rozwiązuje problem z CSP. Po arabsku silnik pobiera czcionkę `Noto Sans Arabic` z `fonts.gstatic.com`, a polityka `default-src 'self'` na to nie pozwala:

```console
[konsola] Fetch API cannot load https://fonts.gstatic.com/s/notosansarabic/v33/nwpxtLGrOAZMl5nJ_wfgRg3DrWFZWsnVBJ_sS6tlqHHFlhQ5l3sQWIHPqzCfyGyvvnCBFQLaig.woff2. Refused to connect because it violates the document's Content Security Policy.
[konsola] Font Noto Sans Arabic at https://fonts.gstatic.com/s/notosansarabic/v33/nwpxtLGrOAZMl5nJ_wfgRg3DrWFZWsnVBJ_sS6tlqHHFlhQ5l3sQWIHPqzCfyGyvvnCBFQLaig.woff2 is permanently unavailable.
```

Ten sam problem miałaby tablica bez sieci (sekcja 8). Rozwiązanie z i18n 1.6: plik czcionki pobrany raz do `web/fonty/notosansarabic/v33/…woff2` (z taką samą ścieżką jak w adresie powyżej i z licencją OFL obok) i `fontFallbackBaseUrl: 'fonty/'`. Adres względny działa także pod `/ar/projekty/1`, bo `index.html` ma `<base href="/">`, a przeglądarka rozwiązuje adresy zapytań względem niego. Cały plik:

```js
// plik: web/flutter_bootstrap.js
{{flutter_js}}
{{flutter_build_config}}
_flutter.loader.load({
  config: {
    // Tablica świadomie działa bez nagłówków COOP i COEP (web 4.1): Skwasm
    // rysuje w jednym wątku, a drift trzyma bazę w IndexedDB. Ostrzeżenie
    // silnika o wielowątkowości niczego tu nie zmieni, więc go wyciszamy.
    suppressMultithreadingWarning: true,
    // Czcionka dla arabskiego z serwera aplikacji (web/fonty/), nie
    // z fonts.gstatic.com: działa bez sieci i z polityką CSP 'self'.
    fontFallbackBaseUrl: 'fonty/',
  },
});
```

Z tym plikiem i `--csp` ekran logowania po arabsku pobiera czcionkę spod `http://localhost:8001/fonty/notosansarabic/v33/…woff2`, bez naruszeń polityki, a arabskie litery wyglądają normalnie. Jak w i18n 1.6: po aktualizacji Fluttera porównaj ścieżkę z tabelą `font_fallback_data.dart` w silniku.

</details>

## 7. Build: Wasm z powrotem do JS

### Specyfikacja

- Jeden build zawiera wariant WebAssembly (dart2wasm + Skwasm) i JavaScript (dart2js + CanvasKit). Chrome dostaje WebAssembly, przeglądarka bez WasmGC JavaScript.
- Build nie pobiera niczego z serwerów Google, a pliki mają skrót zawartości w nazwie.
- Aplikacja działa w obu wariantach: logowanie, dane, kanał na żywo.

### Wskazówki

- Opcje buildu znasz z [1.1](../01-przegladarka/01-js-czy-wasm.md#1-build---wasm) (`--wasm`), [i18n 1.6](../../03-jezyki-i-motywy/01-jezyki/06-web.md#5-bez-dostępu-do-serwerów-google) (`--no-web-resources-cdn`) i [3.2](../03-wdrozenie/02-pwa-i-serwer.md#3-nazwy-ze-skrótem-i-pamięć-podręczna) (`--web-content-hash`). Z [ćwiczenia 3 w 3.1](../03-wdrozenie/01-rozmiar-i-start.md#ćwiczenie-3-odroczony-import-i-skrót-w-nazwach-pytanie) wiesz, że odroczone importy i skróty w nazwach się wykluczają.
- Wariant JS sprawdzisz w Chrome, wymuszając go konfiguracją loadera (`renderer`) albo symulując przeglądarkę, której loader odmówi WebAssembly.
- Build release w WebAssembly powstaje innym kompilatorem niż testy, `flutter run` i wariant JS, więc żadne z nich go nie sprawdza. Klikaj aplikację w obu wariantach.

<details><summary>Rozwiązanie referencyjne: build i powrót do JS</summary>

Skróty w nazwach są potrzebne service workerowi z sekcji 8, a tablica nie ma odroczonych importów ([i18n 1.6](../../03-jezyki-i-motywy/01-jezyki/06-web.md#4-odroczone-ładowanie-tłumaczeń) pokazał, że odroczone tłumaczenia się nie opłacają), więc nic nie stoi na przeszkodzie:

```console
$ flutter build web --wasm --no-web-resources-cdn --web-content-hash --dart-define=TASKBOARD_SERVER=/
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 5916 bytes (99.6% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
✓ Built build/web
```

Build trwał 39 s. Najważniejsze pliki i to, ile przesyła serwer z sekcji 5 z gzip:

| Plik | Rozmiar | Przesłane (gzip) | Pamięć podręczna |
|---|---|---|---|
| `main.dart.6a917e5c.wasm` | 3 299 508 B | 1 225 941 B | rok |
| `main.dart.8f40dff6.mjs` | 46 588 B | 10 015 B | rok |
| `canvaskit/skwasm.wasm` | 3 612 593 B | 1 563 873 B | `no-cache` |
| `main.dart.ab5b72e8.js` | 3 830 215 B | 1 104 135 B | rok |
| `canvaskit/chromium/canvaskit.wasm` | 5 463 539 B | 2 095 441 B | `no-cache` |
| `sqlite3.wasm` | 758 836 B | 364 658 B | `no-cache` |
| `drift_worker.js` | 359 033 B | 109 016 B | `no-cache` |

Pierwsze trzy wiersze to wariant WebAssembly, dwa następne JavaScript, ostatnie dwa drift w obu. Pliki silnika z `canvaskit/` nie dostają skrótu przy `--no-web-resources-cdn` (build mówi to sam: „bundled "canvaskit/**" files are not content-hashed”), a `sqlite3.wasm` i `drift_worker.js` leżą w `web/` pod stałymi nazwami, więc serwer każe je sprawdzać przy każdej wizycie. Dzięki service workerowi „sprawdzać” znaczy jedno zapytanie warunkowe, a bez sieci kopię z pamięci.

#### Powrót do JS

Chrome 159 przechodzi test loadera, więc dostaje WebAssembly (`main.dart.*.wasm` na liście pobranych plików). Wymuszenie wariantu przez `renderer: 'canvaskit'` z modułu 1.1 sprawdza, czy wariant JS działa, ale nie to, czy loader sam do niego wróci. Do tego trzeba przeglądarki, której loader odmówi WebAssembly. Loader pyta o to `window._flutter?.supportsDart2Wasm ?? …`, więc pierwszy pomysł to ustawić tę wartość przed jego skryptem. W Flutterze 3.50 to nie działa. Konfiguracja buildu, którą `flutter build` wstawia w miejsce `{{flutter_build_config}}`, kończy się przypisaniem testu rozszerzeń WebAssembly z pliku `main.dart.support.js` (`buildConfigString` w `flutter_tools/lib/src/build_system/targets/web.dart`):

```dart zrodlo
    final supportsDart2WasmLine = (supportJs != null && supportJs.isNotEmpty)
        ? '_flutter.supportsDart2Wasm = $supportJs;\n'
        : '';
```

W `build/web/flutter_bootstrap.js` to linia `_flutter.supportsDart2Wasm = (WebAssembly.validate(…)&&…);`, która nadpisuje wartość ustawioną wcześniej. Pomaga właściwość tylko do odczytu, ustawiona przez Puppeteera przed skryptami strony (`evaluateOnNewDocument`). Przypisanie do niej w zwykłym skrypcie po cichu nic nie robi:

```js
window._flutter = {};
Object.defineProperty(window._flutter, 'supportsDart2Wasm', {value: false, writable: false});
```

Z `verboseBuildSelection: true` dopisanym na chwilę do konfiguracji loader tłumaczy, co zrobił:

```console
[konsola] Flutter Web: build dart2wasm/skwasm was skipped: dart2wasm requires WebAssembly features (WasmGC, SIMD, js-string builtins, try_table) that this browser does not support.
[konsola] Injecting <script> tag. Using callback.
[js] "http://localhost:8001/main.dart.db80e8e9.js"
```

i dalej wszystko działa po staremu: logowanie, link do zadania, tytuł karty „Mleko · Dom – Tablica zadań”, magazyn `sharedIndexedDb`. Taka sama decyzja zapadnie w prawdziwej przeglądarce bez WasmGC. W kodzie loadera z buildu jest też reguła, której ta symulacja nie obejmuje: Firefox w wersji niższej niż 147 dostaje JavaScript niezależnie od testu.

#### Błąd tylko w WebAssembly

Pierwsza próba logowania w wariancie WebAssembly skończyła się tak:

```console
[BŁĄD STRONY] unreachable
```

i aplikacja stanęła na ekranie logowania. W wariancie JS, w testach i w `flutter run` wszystko działało. Kolejne kroki pokazują, jak szukać błędu, który istnieje tylko w buildzie release Wasm.

**Krok 1: stos z nazwami.** Build release usuwa z pliku `.wasm` nazwy funkcji. `--no-strip-wasm` je zostawia, a `-O0` wyłącza optymalizacje, które składają funkcje razem. Z oboma opcjami stos (złapany przez `window.addEventListener('error', …)`) zaczyna się od:

```console
RuntimeError: unreachable
    at M._ByteCallbackSink.close tear-off trampoline (http://localhost:8001/main.dart.c66fa8f7.wasm:wasm-function[31237]:0x374e9c)
    at M.Zone._runZoned (…)
    at M.Zone.runGuarded (…)
    at M._BufferingStreamSubscription._sendDone closure sendDone at org-dartlang-sdk:///dart-sdk/lib/async/stream_impl.dart:429:18 (…)
```

`_ByteCallbackSink` to ujście z `ByteConversionSink.withCallback`, którego `package:http` używa w `ByteStream.toBytes()`: `listen(sink.add, …, onDone: sink.close, …)`. `BrowserClient.send` woła `toBytes()` na treści każdego zapytania, zanim wyśle je przez `fetch`, więc logowanie (POST) padało, zanim cokolwiek poszło do sieci. To samo w buildzie bez `-O0` (domyślnie `-O2`, czyli same bezpieczne optymalizacje) i z `-O1`.

**Krok 2: najmniejszy program.** Sam `toBytes()` w małej aplikacji Fluttera działał. Błąd wrócił dopiero, gdy ta sama aplikacja wywołała gdziekolwiek `close` z kodem na kanale WebSocket, tak jak `LiveWatcher` z pakietu wspólnego (`_socket?.sink.close(1000)`). Taki program, zbudowany `flutter build web --wasm`, kończy się w Chrome tym samym `unreachable`:

```
Future<void> main() async {
  runApp(const Center(child: Text('mini', textDirection: TextDirection.ltr)));
  final kanal = WebSocketChannel.connect(Uri.parse('ws://localhost:8001/ws'));
  kanal.ready.ignore();
  kanal.stream.listen(null, onError: (_) {});
  kanal.sink.close(1000).ignore();
  final bajty = await http.ByteStream.fromBytes([1, 2, 3]).toBytes();
  debugPrint('toBytes: $bajty');
}
```

**Krok 3: co zrobił kompilator.** Plik `.wasm` z nazwami można zamienić na tekst (`wasm-dis` z Binaryen). W dart2wasm wszystkie metody o tej samej nazwie (selektor `close`) dostają wspólną sygnaturę, żeby dało się je wołać przez jedną tablicę. Analiza typów całego programu zobaczyła, że kod zamknięcia (`closeCode` w `WebSocketSink.close([int? closeCode, String? closeReason])`) jest przekazywany wyłącznie jako liczba, i zrobiła z niego niezerowalne `i64`. Funkcja, która zamienia `sink.close` w obiekt funkcji (tear-off), musi przy wywołaniu bez argumentów podać coś w miejsce brakującego kodu. Dla niezerowalnego `i64` nie ma czego, więc kompilator wstawił `unreachable`:

```
(func $_ByteCallbackSink.close (param $this (ref $Object)) (param $1 i64) (param $2 (ref null $JSExternWrapper)) (result (ref null $_Future))
(func $"_ByteCallbackSink.close tear-off trampoline" (param $0 (ref struct)) (result (ref null $#Top))
  …
  (unreachable)
```

To błąd kompilatora dart2wasm w Darcie 3.14.2 (Flutter 3.50.2), nie błąd w kodzie tablicy ani w `package:http`.

**Krok 4: obejście.** Analiza musi zobaczyć gdzieś w programie `close` bez kodu. Wtedy parametr zostaje zerowalny (`(ref null $BoxedInt)`), a tear-off przekazuje `null`, co potwierdza tekstowa postać poprawionego buildu. Takie wywołanie ma w tablicy sens: kanał, który się nie połączył, zamykamy bez kodu. W `lib/dane/polaczenie_web.dart`:

```diff
+import 'dart:async';
+
 import 'package:http/http.dart' as http;
 import 'package:web_socket_channel/web_socket_channel.dart';
 
 …
 /// Przeglądarka: o zaufaniu do certyfikatów decyduje ona sama.
 Polaczenie utworzPolaczenie(String zaufaneCa) =>
-    (klient: http.Client(), otworzKanal: WebSocketChannel.connect);
+    (klient: http.Client(), otworzKanal: _otworzKanal);
+
+/// Kanał, który się nie połączył, zamykamy bez kodu zamknięcia.
+///
+/// To także obejście błędu dart2wasm z Dart 3.14 (web 4.1): gdy jedyne
+/// wywołanie z argumentem to close(1000) w LiveWatcher, kompilator uznaje,
+/// że kod zamknięcia nigdy nie jest null, i psuje każde `close` bez
+/// argumentów przekazane jako funkcja, także to w package:http przy
+/// każdym POST. Wywołanie bez kodu pokazuje mu, że null jest możliwy.
+WebSocketChannel _otworzKanal(Uri adres) {
+  final kanal = WebSocketChannel.connect(adres);
+  unawaited(kanal.ready.catchError((Object _) => kanal.sink.close()));
+  return kanal;
+}
```

Pakiet wspólny zostaje bez zmian: `close(1000)` jest poprawnym kodem, a moduły o backendzie w tutorialu Darta go cytują. Po tej zmianie logowanie w wariancie WebAssembly działa, a link `/pl/projekty/1?zadanie=1` kończy się tytułem „Mleko · Dom – Tablica zadań”. Obejście jest kruche: inny program może trafić na ten sam błąd przez inny selektor. Dlatego przed każdym wdrożeniem przejdź aplikację w buildzie release Wasm, a po aktualizacji Fluttera sprawdź, czy obejście jest jeszcze potrzebne.

> **Pułapka:** sygnałem tego rodzaju błędu jest `RuntimeError: unreachable` w konsoli zamiast wyjątku Darta z komunikatem. To instrukcja WebAssembly, którą kompilator wstawia tam, gdzie według niego wykonanie nigdy nie dojdzie. Takiego błędu nie złapie `try` w Darcie, a w wariancie JS i w testach go nie ma.

</details>

## 8. PWA i praca bez sieci

### Specyfikacja

- Chrome pozwala zainstalować tablicę jako aplikację: manifest z nazwą i opisem z ARB i kolorami motywu, ikony, kolor paska tytułu w obu motywach.
- Po pierwszej wizycie aplikacja otwiera się bez sieci, także z linku do zadania, i pokazuje projekt z kopii lokalnej z komunikatem o braku połączenia.
- Odpowiedzi API nigdy nie trafiają do pamięci service workera.
- Po zalogowaniu aplikacja prosi przeglądarkę o trwałe przechowywanie danych.

### Wskazówki

- Manifest, test zgodności z ARB i motywem oraz `sw.js` są w [3.2](../03-wdrozenie/02-pwa-i-serwer.md#5-service-worker). Strategia „najpierw sieć” dla adresów aplikacji i „najpierw pamięć” dla plików ze skrótem pasuje bez zmian. Pomyśl, co z zapytaniami do API pod tym samym originem.
- Kopia projektu w drift ([Riverpod 2.5](../../02-riverpod/02-aplikacja/05-offline.md)) ma zadania, ale ekran projektu potrzebuje jeszcze nazwy i roli z listy projektów. Sprawdź, skąd ją bierze.
- `persist()` opisał [2.4](../02-interop/04-dane.md#ochrona-przed-usunięciem). Kopia ma sens dopiero po zalogowaniu.

<details><summary>Rozwiązanie referencyjne: PWA i praca bez sieci</summary>

#### Manifest i strona

Manifest jak w 3.2: nazwa i opis z ARB w języku manifestu (`en`), adres startowy i zakres względne, kolory `surface` motywu tablicy. Zawartość `web/manifest.json`:

```json
{
  "name": "Task board",
  "short_name": "Task board",
  "description": "Projects and tasks, also offline.",
  "lang": "en",
  "start_url": ".",
  "scope": ".",
  "display": "standalone",
  "background_color": "#f9f9ff",
  "theme_color": "#f9f9ff",
  "icons": [
    {"src": "icons/Icon-192.png", "sizes": "192x192", "type": "image/png"},
    {"src": "icons/Icon-512.png", "sizes": "512x512", "type": "image/png"},
    {"src": "icons/Icon-maskable-192.png", "sizes": "192x192", "type": "image/png", "purpose": "maskable"},
    {"src": "icons/Icon-maskable-512.png", "sizes": "512x512", "type": "image/png", "purpose": "maskable"}
  ]
}
```

`start_url: "."` to `http://localhost:8001/`, a stamtąd router prowadzi pod `/en/projekty` albo do logowania. W `web/index.html` opis, kolor paska tytułu w obu motywach i tytuł przed startem aplikacji:

```diff
-  <meta name="description" content="A new Flutter project.">
+  <meta name="description" content="Projects and tasks, also offline.">
+  <!-- Kolor paska tytułu (web 4.1): surface z motywu, jak background_color
+       w manifest.json. Pilnuje tego test/web/manifest_test.dart. -->
+  <meta name="theme-color" content="#f9f9ff" media="(prefers-color-scheme: light)">
+  <meta name="theme-color" content="#111318" media="(prefers-color-scheme: dark)">
 …
-  <meta name="apple-mobile-web-app-title" content="tablica">
+  <meta name="apple-mobile-web-app-title" content="Task board">
 …
-  <title>tablica</title>
+  <title>Task board</title>
```

Te wartości są kopiami, więc pilnuj ich testem jak w 3.2: nazwę i opis porównaj z `tytulAplikacji` i `webOpis` z ARB, a kolory z `colorScheme.surface` jasnego i ciemnego motywu. Protokół DevTools potwierdza, że Chrome pozwoli zainstalować aplikację:

```
Page.getInstallabilityErrors {"installabilityErrors":[]}
```

#### Service worker bez API

`web/sw.js` to kopia pliku z 3.2 z jedną zmianą w działaniu: zapytania pod `/api/` przechodzą obok service workera. Za serwerem z proxy API jest pod tym samym originem, więc bez tego warunku `najpierwSiec` zapisywałby w Cache Storage odpowiedzi z danymi użytkownika, pod kluczem samego adresu, bez nagłówka `authorization`. Ścieżka jest stała, a nie liczona względem zakresu service workera, bo `TaskboardApi` zawsze buduje adresy od korzenia serwera:

```diff
-// Service worker strony z przepisami (moduł 3.2). Rejestruje go
-// lib/m3_2/pwa.dart. Zasady:
+// Service worker tablicy (web 4.1, strategia z modułu 3.2). Rejestruje go
+// lib/web/przegladarka_web.dart. Zasady:
 …
-//   bo pod tą nazwą zawartość nigdy się nie zmieni.
-const PAMIEC = 'przepisy';
+//   bo pod tą nazwą zawartość nigdy się nie zmieni;
+// - API (/api/ przez serwer z tool/serwer.dart) zawsze bez service workera:
+//   dane bez sieci daje kopia w drift, a odpowiedzi z tokenem nie trafiają
+//   do pamięci.
+const PAMIEC = 'tablica';
 const ZE_SKROTEM = /\.[0-9a-f]{8}(\.\w+)?$/;
+const API = '/api/'; // TaskboardApi: zawsze od korzenia serwera
 …
-  if (zapytanie.method !== 'GET' || adres.origin !== self.location.origin) {
+  if (zapytanie.method !== 'GET' || adres.origin !== self.location.origin ||
+      adres.pathname.startsWith(API)) {
     return; // przeglądarka obsłuży je sama, bez service workera
```

Rejestracja w Darcie to funkcja `zarejestrujSerwisWorker` z 3.2 w `lib/web/przegladarka_web.dart` (pełny plik w sekcji 3), z tym samym filtrem `/api/` dla listy plików z pierwszej wizyty. Adresy aplikacji z językiem nic tu nie zmieniają: nawigacje dostają jedną kopię `index.html` pod kluczem zakresu.

#### Lista projektów bez sieci

Pierwsza próba bez sieci: logowanie, link do zadania, wyłączenie sieci w karcie i w service workerach, przeładowanie. Aplikacja wystartowała z pamięci service workera, ale zamiast zadań pokazała „Could not load projects” i „Could not connect to the server”. Ekran projektu bierze nazwę i rolę z `projektProvider`, a ten z listy projektów, którą `projektyProvider` pobiera zawsze z API. Kopia w drift ma zadania, ale listy projektów nie ma. Aplikacja desktopowa zachowuje się tak samo po ponownym uruchomieniu bez sieci.

Poprawka: ostatnia lista projektów w preferencjach, osobno dla każdego użytkownika, zapisywana po każdym udanym pobraniu i czytana tylko przy braku połączenia. Brak połączenia to `http.ClientException` albo `TimeoutException`, które `TaskboardApi` rzuca po wyczerpaniu ponowień. Odpowiedź serwera, np. `403`, idzie dalej jak dotąd:

```dart
// plik: lib/dane/zapisane_projekty.dart
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

/// Ostatnia lista projektów użytkownika w preferencjach (web 4.1). Bez
/// sieci ekran projektu bierze z niej nazwę i rolę, a zadania z kopii
/// w drift: aplikacja otwiera się z pamięci podręcznej i ma co pokazać.
class ZapisaneProjekty {
  ZapisaneProjekty(this._preferencje, String uzytkownik)
    : _klucz = 'projekty:$uzytkownik';

  final SharedPreferencesAsync _preferencje;
  final String _klucz;

  Future<void> zapisz(List<Project> projekty) => _preferencje.setString(
    _klucz,
    jsonEncode([for (final projekt in projekty) projekt.toJson()]),
  );

  /// Null, gdy nic nie zapisano albo zapis jest nieczytelny.
  Future<List<Project>?> wczytaj() async {
    final json = await _preferencje.getString(_klucz);
    if (json == null) return null;
    try {
      return switch (jsonDecode(json)) {
        final List<Object?> lista => [
          for (final projekt in lista)
            Project.fromJson(projekt as Map<String, Object?>),
        ],
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }
}
```

```dart
// plik: lib/ui/projekty/projekty.dart
import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../dane/preferencje.dart';
import '../../dane/repozytoria_api.dart';
import '../../dane/zapisane_projekty.dart';
import '../../domena/model.dart';
import '../../sesja/sesja.dart';

part 'projekty.g.dart';

/// Projekty zalogowanego użytkownika. Bez sieci: ostatnia lista, jaką
/// dostaliśmy od serwera (web 4.1), o ile jest.
@riverpod
Future<List<Project>> projekty(Ref ref) async {
  // Inny użytkownik ma inne projekty: zmiana sesji przelicza listę.
  final zapisane = switch (ref.watch(sesjaProvider).value) {
    Zalogowany(:final email) => ZapisaneProjekty(
      ref.watch(preferencjeProvider),
      email,
    ),
    _ => null,
  };
  final repozytorium = ref.watch(repozytoriumProjektowProvider);
  try {
    final projekty = await repozytorium.pobierzProjekty();
    await zapisane?.zapisz(projekty);
    return projekty;
  } on Exception catch (blad) {
    // Tylko brak połączenia; odpowiedź serwera (np. 403) idzie dalej.
    final bezSieci = blad is http.ClientException || blad is TimeoutException;
    if (bezSieci) {
      if (await zapisane?.wczytaj() case final lista?) return lista;
    }
    rethrow;
  }
}

/// Jeden projekt z listy albo null, gdy go nie ma (lub nie masz dostępu).
@riverpod
Future<Project?> projekt(Ref ref, int id) async {
  final projekty = await ref.watch(projektyProvider.future);
  return projekty.where((p) => p.id == id).firstOrNull;
}
```

Test symuluje dwa uruchomienia z tą samą bazą: pierwsze z siecią otwiera projekt, drugie bez sieci, z sesją z preferencji, zaczyna od listy projektów. Bez poprawki drugi przebieg kończy się błędem, bo „Dom” się nie pojawia:

<details><summary>Pełny plik: <code>test/ui/offline_test.dart</code> (52 linie)</summary>

```dart
// plik: test/ui/offline_test.dart
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/dane/baza.dart';
import 'package:tablica/ui/aplikacja.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';
import 'aplikacja_test.dart' show otworzDom;

void main() {
  testWidgets('bez sieci po ponownym uruchomieniu: projekt z pamięci', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    // Ta sama baza w obu uruchomieniach, jak plik albo IndexedDB.
    final baza = BazaTablicy(NativeDatabase.memory());
    addTearDown(baza.close);

    Future<void> uruchom() async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(), // nowy kontener: nowe uruchomienie
          retry: bezPonawiania,
          overrides: [
            polaczenieTestowe(serwer.obsluz),
            bazaProvider.overrideWithValue(baza),
          ],
          child: const AplikacjaTablicy(),
        ),
      );
      await tester.pumpAndSettle();
    }

    await uruchom();
    await otworzDom(tester);
    expect(find.text('Mleko'), findsOneWidget);
    await rozbierz(tester);

    serwer.bezSieci = true;
    await uruchom(); // sesja z preferencji: od razu lista projektów
    await tester.tap(find.text('Dom'));
    await tester.pumpAndSettle();
    expect(find.text('Mleko'), findsOneWidget);
    expect(find.text('Nie udało się połączyć z serwerem'), findsOneWidget);
    await rozbierz(tester);
  });
}
```

</details>

Lista w preferencjach zostaje w przeglądarce po wylogowaniu, tak jak kopia w drift, i dokłada do niej nazwy projektów i role. Na wspólnym komputerze trzeba by przy wylogowaniu usuwać obie ([2.4, ćwiczenie 1](../02-interop/04-dane.md#ćwiczenie-1-wylogowanie-czyści-wszystko-przewidź-wynik)).

#### Ochrona danych

Kopia lokalna trzyma zmiany, które jeszcze nie dotarły na serwer. Moduł 2.4 obiecał dla niej `navigator.storage.persist()`: `chronDane` w `lib/web/przegladarka_web.dart` najpierw pyta `persisted()`, a dopiero gdy ochrony nie ma, prosi o nią. Woła ją `RamaWeb` (sekcja 3) po zalogowaniu, raz na uruchomienie, bo przed zalogowaniem nie ma czego chronić. W Chrome bez okna odpowiedź brzmi jak w 2.4:

```console
[konsola] navigator.storage.persist(): false
```

> **Tylko według dokumentacji:** Chrome powinien przyznać ochronę zainstalowanej tablicy, bo zainstalowana PWA to jeden z sygnałów. W Chrome bez okna widać tylko odmowę.

#### Bez sieci w Chrome

Ostatni przebieg: nowy profil, logowanie, projekt „Dom”, zadanie „Chleb”, w pamięci `tablica` 15 plików i żadnego spod `/api/`. Potem protokół DevTools wyłącza sieć w karcie i w service workerach, a karta się przeładowuje. Aplikacja wstaje z pamięci, adres i tytuł są te same (`/en/projekty/1?zadanie=2`, „Chleb · Dom – Task board”), a pasek nad listą mówi, że serwer jest nieosiągalny i że wszystkie zmiany są już na serwerze:

![Tablica bez sieci, ciemny motyw, po angielsku: projekt „Dom” z pomarańczową ikoną przekreślonej chmurki w pasku, nad listą komunikat „Could not connect to the server” i „All changes are on the server” z przyciskiem „Sync”, zadania „Mleko” i „Chleb” (zaznaczone), po prawej szczegóły „Chleb”: „Done”, „No due date”, „Last changed on the server: December 27, 2026”](img/m4_1_bez_sieci_en_ciemny.png)

Oba zrzuty w tym module pochodzą z buildu, który łączy się z API bezpośrednio, przez CORS, a nie przez proxy z sekcji 5. Na wygląd aplikacji nie ma to wpływu.

</details>

## 9. Czego nauczyła cię ta część

Tablica przeszła drogę od `flutter run -d chrome` do aplikacji, którą można wdrożyć. Każdy krok opierał się na module z tej części:

- **Wariant buildu** wybiera loader z góry, na podstawie testu przeglądarki ([1.1](../01-przegladarka/01-js-czy-wasm.md)). Wasm i JS to dwa różne kompilatory, więc oba warianty trzeba przejść ręcznie: w tym module dopiero Wasm pokazał błąd kompilatora.
- **Adres** należy do strategii adresów i routera ([1.2](../01-przegladarka/02-adres.md)). Język w strategii zamiast w trasach zostawił router, sesję i menu desktopu bez zmian.
- **Origin** decyduje o CORS i preflightach ([2.3](../02-interop/03-siec.md)). Jeden origin przez proxy usuwa oba problemy, a WebSocket wymaga osobnej obsługi.
- **Magazyny** zależą od nagłówków ([2.4](../02-interop/04-dane.md)). Decyzja o COOP i COEP to decyzja o tym, gdzie leżą dane użytkowników.
- **Pierwsza wizyta** to rozmiar i skróty w nazwach ([3.1](../03-wdrozenie/01-rozmiar-i-start.md)), **każda następna** to pamięć podręczna i service worker ([3.2](../03-wdrozenie/02-pwa-i-serwer.md)).

Ostatnia kontrola projektu, ta sama, którą uruchamia `tool/ci.sh` (z testem w Chrome dopisanym na końcu skryptu):

```console
$ flutter analyze
No issues found!
$ flutter test -j 2
00:32 +197: All tests passed!
$ flutter test --platform chrome test/web/adresy_test.dart
00:00 +3: All tests passed!
```

## Ćwiczenia

### Ćwiczenie 1: Link od kolegi z Niemiec (Przewidź wynik)

Ala wybrała kiedyś w ustawieniach polski. Olek, który ma przeglądarkę po niemiecku, przysyła jej link `/de/projekty/1?zadanie=2`. Ala ma aktywną sesję. Pod jakim adresem wyląduje, w jakim języku zobaczy zadanie i jaki będzie tytuł karty?

<details>
<summary>Odpowiedź</summary>

Pod `/pl/projekty/1?zadanie=2`, po polsku, z tytułem „Chleb · Dom – Tablica zadań”. `de` wygląda na znacznik języka, więc `rozbierzAdres` odcina go, ale aplikacja nie zna niemieckiego, więc zwraca język `null`. Bez języka z adresu `kontenerAplikacji` nie nadpisuje providera i działa zapisany wybór Ali, czyli polski. Rama wywołuje wtedy `ustawJezykAdresu('pl')`, a `zmienJezyk` podmienia adres przez `replaceState`. W Chrome bez zapisanego wyboru ten sam link prowadził pod `/en/projekty`, bo zadecydował język przeglądarki (tabela w sekcji 3). Router przez cały czas widzi `/projekty/1?zadanie=2`.

</details>

### Ćwiczenie 2: Service worker bez wyjątku dla API (Znajdź błąd)

Ktoś uznał warunek `adres.pathname.startsWith(API)` w `sw.js` za zbędny („przecież API ma `no-store`”) i go usunął. Ala używa tablicy na wspólnym komputerze, wylogowuje się, a potem na tym samym komputerze loguje się Olek i zaraz po zalogowaniu traci sieć. Co może zobaczyć Olek i dlaczego `no-store` nie pomogło?

<details>
<summary>Odpowiedź</summary>

Bez warunku `GET /api/projects` i `GET /api/projects/1/changes?…` idą przez `najpierwSiec`, który po udanej odpowiedzi woła `pamiec.put(klucz, odpowiedz.clone())`. `no-store` to instrukcja dla pamięci HTTP przeglądarki, a Cache Storage service workera jej nie czyta: zapisuje to, co skrypt mu każe. Kluczem jest samo zapytanie, porównywane po adresie, bez nagłówka `authorization`. Bez sieci `fetch` rzuca wyjątek, a `najpierwSiec` zwraca zapisaną odpowiedź spod tego samego adresu, czyli listę projektów i zmiany Ali, jeśli Olek wejdzie pod te same adresy. Wylogowanie Ali nie czyści Cache Storage. To wniosek z kodu `sw.js`, bez próby w przeglądarce. Drugi skutek dotyczy pierwszej wizyty: gdyby filtr zniknął też z listy w `zarejestrujSerwisWorker`, `cache.addAll` pobierałby adresy API jeszcze raz, bez tokenu, i według specyfikacji Cache API odrzuciłby całą listę, gdy któraś odpowiedź nie ma statusu 2xx, czyli tu `401`.

</details>

### Ćwiczenie 3: Udostępnij zadanie (Pytanie)

W szczegółach zadania ma się pojawić przycisk „Udostępnij link”, który kopiuje adres zadania do schowka albo otwiera systemowy arkusz udostępniania. Jaki adres powinien skopiować: z językiem czy bez? Skąd go wziąć w kodzie Darta, żeby działał też wtedy, gdy aplikacja leży w podkatalogu (`--base-href`), i co z wersją desktopową?

<details>
<summary>Odpowiedź</summary>

Bez języka. Odbiorca ma zobaczyć zadanie w swoim języku, a adres bez języka dostaje język z jego zapisanego wyboru albo przeglądarki (sekcja 3). Gdyby link miał `/pl/`, Olek z angielską przeglądarką dostałby polską aplikację, bo język z adresu wygrywa. Adres w aplikacji zna router (`AdresEkranu`, np. `/projekty/1?zadanie=2`), a pełny adres składa się z originu i base href: strategia adresów ma `prepareExternalUrl`, który dokleja base href, ale dokleja też język, więc lepiej złożyć adres z `Uri.base` (origin), `getBaseHref` i adresu z routera, bez strategii. Do udostępnienia służą `navigator.share` (arkusz systemowy, nie w każdej przeglądarce) i `navigator.clipboard.writeText` z `package:web`, wołane w odpowiedzi na kliknięcie. Na desktopie adres strony nie istnieje, więc przycisk w wersji desktopowej trzeba ukryć (`kIsWeb`) albo dać mu inną treść, np. tytuł zadania, a funkcję udostępniania umieścić w `przegladarka_web.dart` i `przegladarka_brak.dart`, tak jak pozostałe funkcje przeglądarki. Tego przycisku projekt nie implementuje.

</details>

## Ściągawka

| Potrzeba | Rozwiązanie |
|---|---|
| Kod tylko dla weba we wspólnym pliku | `export 'x_brak.dart' if (dart.library.js_interop) 'x_web.dart';` |
| Pakiet desktopowy poza buildem webowym | importowany tylko z `lib/main_pulpit.dart` i `lib/pulpit/` |
| Wtyczka z implementacją webową | rejestrowana z `pubspec.yaml`, nawet bez importu (`web_plugin_registrant.dart`) |
| Język w adresie bez zmian w routerze | własna `PathUrlStrategy`: `getPath` odcina, `prepareExternalUrl` dokleja |
| Strategia adresów | `setUrlStrategy` jako pierwsza linia `main` |
| Poprawka adresu po Wstecz | nadpisane `addPopStateListener` z `replaceState` |
| Tytuł karty z danych | provider zwracający rekord + `onGenerateTitle` |
| Adres API względny wobec strony | `Uri.base.resolve(adres)`, `--dart-define=TASKBOARD_SERVER=/` |
| Proxy HTTP | `proxyHandler` z `shelf_proxy`, `zapytanie.change(path: 'api/')` |
| Proxy WebSocket | `IOWebSocketChannel.connect` do API + `webSocketHandler`, kod zamknięcia dalej |
| Adres klienta za proxy | `x-forwarded-for` z `shelf.io.connection_info`, `TRUSTED_PROXIES` w API |
| Szybki start serwera | `dart compile exe tool/serwer.dart -o build/serwer` |
| Bez ostrzeżenia o wielowątkowości | `suppressMultithreadingWarning: true` w `flutter_bootstrap.js` |
| Czcionki zapasowe z własnego serwera | `fontFallbackBaseUrl: 'fonty/'` + plik w `web/fonty/…` |
| Build produkcyjny | `flutter build web --wasm --no-web-resources-cdn --web-content-hash` |
| Stos z nazwami w Wasm | `--no-strip-wasm`, przy potrzebie `-O0` |
| Symulacja przeglądarki bez WasmGC | `Object.defineProperty(window._flutter, 'supportsDart2Wasm', {value: false})` przed skryptami |
| API obok service workera | `if (adres.pathname.startsWith('/api/')) return;` w `fetch` |
| Lista projektów bez sieci | zapis w preferencjach po udanym pobraniu, odczyt przy `ClientException` |

## Podsumowanie

1. Wersja webowa i desktopowa żyją w jednym projekcie dzięki osobnym punktom wejścia, eksportom warunkowym (`dart.library.js_interop`) i `kIsWeb` w kodzie wspólnym. Wtyczki z implementacją webową trafiają do buildu z samego `pubspec.yaml`.
2. Język w adresie obsługuje własna strategia adresów: router widzi adresy bez języka, `JezykZAdresu` wygrywa z zapisanym wyborem tylko w tej karcie, a zmiana języka i Wstecz poprawiają adres przez `replaceState`.
3. Tytuł karty liczy `onGenerateTitle` z rekordu opisującego ekran: ścieżki, nazwy projektu i tytułu zadania.
4. `tool/serwer.dart` wystawia pliki i API pod jednym originem: proxy HTTP z `X-Forwarded-For`, osobne przekazanie WebSocket z kodem zamknięcia, zero preflightów. Tryb bezpośredni przez CORS zostaje dla `flutter run`.
5. Tablica świadomie działa bez COOP i COEP: drift trzyma dane w `sharedIndexedDb`, Skwasm rysuje w jednym wątku, a ostrzeżenie silnika jest wyciszone w `flutter_bootstrap.js`.
6. Build ma oba warianty, Wasm i JS, ze skrótami w nazwach i bez zależności od serwerów Google. Powrót do JS sprawdza się symulacją przeglądarki bez WasmGC, a błąd `unreachable` w Wasm był błędem kompilatora dart2wasm, obejściem w kodzie tablicy.
7. Tablica jako PWA instaluje się w Chrome, startuje bez sieci z pamięci service workera, który omija `/api/`, pokazuje projekt z kopii w drift i z zapisanej listy projektów, a po zalogowaniu prosi o trwałe dane.

<!-- nawigacja -->

---

**Poprzedni moduł:** [3.2 PWA i serwer](../03-wdrozenie/02-pwa-i-serwer.md) · **Następna część:** [6. Zaawansowany interfejs](../../06-zaawansowany-interfejs/00-start/01-w-pigulce.md) · [Spis treści](../../README.md#część-5-flutter-w-przeglądarce)
