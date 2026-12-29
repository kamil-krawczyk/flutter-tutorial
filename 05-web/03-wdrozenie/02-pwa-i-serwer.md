---
id: "3.2"
title: "PWA i serwer"
difficulty: "advanced"
section: "03-wdrozenie"
prerequisites:
  - "Rozmiar i start"
  - "Adresy i zachowanie przeglądarki"
  - "Dane w przeglądarce"
---

# 3.2 PWA i serwer

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** [Rozmiar i start](01-rozmiar-i-start.md), [Adresy i zachowanie przeglądarki](../01-przegladarka/02-adres.md), [Dane w przeglądarce](../02-interop/04-dane.md); z części 4 [Ciągła integracja](../../04-desktop/04-dystrybucja/03-ci.md)
- **Cele nauki:**
  1. Wiedzieć, co Flutter 3.50 generuje dla aplikacji instalowanej z przeglądarki (PWA), a czego już nie robi
  2. Opisać aplikację w `manifest.json` nazwą z ARB i kolorami motywu, pilnowanymi testem, i sprawdzić, czy Chrome pozwoli ją zainstalować
  3. Rozumieć nazwy plików ze skrótem zawartości i ustawić pamięć podręczną: co przeglądarka może trzymać rok, a co musi sprawdzać przy każdej wizycie
  4. Napisać serwer plików na `shelf` i `shelf_static` z obsługą adresów aplikacji, nagłówkami pamięci podręcznej, kompresją, CSP oraz COOP i COEP, i zmierzyć, co zmienia
  5. Napisać własny service worker: aplikacja i linki bezpośrednie bez sieci, nowa wersja po wdrożeniu
  6. Uruchamiać kontrolę i build strony jednym skryptem, lokalnie i w GitHub Actions

---

Strona z przepisami działa, dopóki jest sieć i dopóki serwer z [modułu 1.2](../01-przegladarka/02-adres.md#2-serwer-który-zna-adresy-aplikacji) wysyła pliki. Ten serwer nie kompresuje i nie mówi przeglądarce, co może zapamiętać, więc każde przeładowanie pobiera 8,6 MB od nowa. Bez sieci strona się nie otworzy, a w oknie instalacji przedstawi się nazwą „strona” i kolorami z szablonu. W tym module naprawisz wszystkie trzy rzeczy: opiszesz aplikację w manifeście, napiszesz serwer, który wysyła pliki tak jak serwer produkcyjny, i dodasz service worker, czyli skrypt przeglądarki, który stoi między stroną a siecią i odpowiada z zapisanych plików, gdy sieci nie ma. Na koniec cały projekt sprawdzi jeden skrypt, ten sam lokalnie i w CI.

Starsze poradniki liczą tu na service worker z buildu, ale we Flutterze 3.50 `flutter_service_worker.js` już tylko usuwa dawne rejestracje. Ostrożnie trzeba też z pamięcią podręczną: źle ustawiona jest gorsza niż jej brak, bo przeglądarka trzyma starą wersję aplikacji i kolejne wdrożenie do niej nie dociera.

## 1. Co Flutter 3.50 daje do PWA

PWA (Progressive Web App) to zwykła strona, którą przeglądarka pozwala zainstalować jak aplikację: z ikoną w systemie i w osobnym oknie bez paska adresu. Do instalacji potrzebny jest plik manifestu, który opisuje aplikację (nazwa, ikony, kolory, adres startowy). Do pracy bez sieci potrzebny jest jeszcze service worker. Szablon projektu z [modułu 0.2](../00-start/02-projekt.md) ma w `web/` manifest i cztery ikony. Build dokłada trzy pliki:

| Plik | Rozmiar | Co to |
|---|---|---|
| `manifest.json`, `icons/*.png` | 908 B, 4 ikony | kopie z `web/` |
| `flutter_service_worker.js` | 784 B | przestarzały service worker, który sam się wyrejestrowuje |
| `version.json` | 82 B | nazwa i wersja z `pubspec.yaml` |

`flutter_service_worker.js` w Flutterze 3.50 niczego nie zapisuje. Przy instalacji od razu przechodzi do aktywacji, a przy aktywacji wyrejestrowuje sam siebie i przeładowuje otwarte karty. Tak wygląda cały plik z buildu:

```js
'use strict';

self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      try {
        await self.registration.unregister();
      } catch (e) {
        console.warn('Failed to unregister the service worker:', e);
      }

      try {
        const clients = await self.clients.matchAll({
          type: 'window',
        });
        // Reload clients to ensure they are not using the old service worker.
        clients.forEach((client) => {
          if (client.url && 'navigate' in client) {
            client.navigate(client.url);
          }
        });
      } catch (e) {
        console.warn('Failed to navigate some service worker clients:', e);
      }
    })()
  );
});
```

Plik istnieje dla stron zbudowanych starszym Flutterem, który rejestrował pod tą nazwą service worker zapisujący wszystkie pliki. Według specyfikacji Service Workers przeglądarka co jakiś czas pobiera skrypt zarejestrowanego service workera i instaluje nową wersję, gdy skrypt się zmienił. Ta wersja przy instalacji usuwa więc starą rejestrację u użytkowników, którzy ją mają. Reszta mechanizmu też jest wycofywana:

- Opcja `--pwa-strategy` jest ukryta w `flutter build web -h`. Podana jawnie drukuje: „The --pwa-strategy option is deprecated and will be removed in a future Flutter release.” z odnośnikiem do zgłoszenia flutter/flutter#156910.
- Loader w `flutter_bootstrap.js` przyjmuje jeszcze `serviceWorkerSettings`, ale komentarz w `loader.js` oznacza je jako „DEPRECATED”. Twój `web/flutter_bootstrap.js` z [modułu 1.1](../01-przegladarka/01-js-czy-wasm.md) go nie przekazuje, więc loader niczego nie rejestruje.
- `version.json` zawiera `{"app_name":"strona","version":"0.1.0","build_number":"1","package_name":"strona"}`. `flutter_tools` tworzy go „for package_info” (komentarz w `build_system/targets/web.dart`), czyli dla pakietów, które odczytują wersję aplikacji. Ani `main.dart.js`, ani bootstrap go nie czytają: w obu plikach nie ma napisu `version.json`.

Własny service worker napiszesz w sekcji 5. Najpierw manifest, bo do instalacji service worker nie jest potrzebny.

## 2. Manifest i instalacja

### Manifest z nazwą i kolorami aplikacji

Manifest z szablonu ma nazwę `strona`, opis „A new Flutter project.” i kolor `#0175C2`, niebieski Fluttera. Chrome pokaże je w oknie instalacji, na pasku tytułu zainstalowanej aplikacji (`theme_color`) i na ekranie, który system wyświetla przy jej uruchamianiu (`background_color`). Ta sama zasada co w [module 3.1](01-rozmiar-i-start.md#6-ekran-ładowania): JSON nie ma dostępu do ARB ani do motywu, więc wartości w manifeście są kopiami, a test sprawdza, czy zgadzają się z oryginałem.

Manifest ma jeden język. Tu jest to angielski, bo to też język zapasowy aplikacji (`preferred-supported-locales: [en]` w `l10n.yaml`) i ekranu ładowania z modułu 3.1. Pole `lang` mówi o tym przeglądarce, a test wybiera po nim tłumaczenia. Nazwa to istniejący klucz `tytulAplikacji` („Recipes”); opis dostaje nowy klucz. Drugi nowy klucz przyda się w sekcji 5, gdy aplikacja będzie pokazywać, że działa bez sieci. W `lib/l10n/app_pl.arb`:

```json
  "pwaOpis": "Przepisy kulinarne, które działają także bez sieci.",
  "@pwaOpis": {"description": "Opis aplikacji w manifest.json i w <meta name=\"description\"> (moduł 3.2)"},
  "pwaBezSieci": "Brak sieci. Widzisz wersję zapisaną w przeglądarce.",
  "@pwaBezSieci": {"description": "Pasek nad aplikacją, gdy przeglądarka nie ma sieci (moduł 3.2)"}
```

W `lib/l10n/app_en.arb`:

```json
  "pwaOpis": "Recipes that work offline too.",
  "pwaBezSieci": "You are offline. This is the copy saved in your browser."
```

Kolory to `surface` z motywu, czyli tło ekranu i paska aplikacji w Material 3, ten sam kolor tła, który ma ekran ładowania z modułu 3.1. Nowa zawartość `web/manifest.json`:

```json
{
  "name": "Recipes",
  "short_name": "Recipes",
  "description": "Recipes that work offline too.",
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

- **`start_url` i `scope`** są względne wobec adresu manifestu, więc działają także z `--base-href` z modułu 1.2. `scope` ogranicza, które adresy należą do zainstalowanej aplikacji; adres spoza niego otworzy się w zwykłej karcie.
- **`display: standalone`** to osobne okno bez paska adresu.
- **Ikony.** Zwykłe (bez `purpose`) i „maskable”: te drugie mają zapas wokół rysunku, bo system może je przyciąć do koła albo zaokrąglonego kwadratu. Ikony z szablonu to logo Fluttera; we własnej aplikacji podmienisz pliki, nie zmieniając manifestu.
- Z szablonu znikają `orientation: portrait-primary`, które według MDN ustala orientację zainstalowanej aplikacji (strona z przepisami nie ma powodu jej blokować), i `prefer_related_applications: false`, wartość domyślna.

W `web/index.html` zmieniają się tytuł karty przed startem, opis dla wyszukiwarek i kolor paska. `<meta name="theme-color">` z atrybutem `media` pozwala podać osobny kolor dla motywu jasnego i ciemnego; manifest ma tylko jeden:

```diff
 
   <meta charset="UTF-8">
   <meta content="IE=Edge" http-equiv="X-UA-Compatible">
-  <meta name="description" content="A new Flutter project.">
+  <meta name="description" content="Recipes that work offline too.">
+  <!-- Kolor paska tytułu (moduł 3.2): surface z motywu, jak background_color
+       w manifest.json. Pilnuje tego test/m3_2/manifest_test.dart. -->
+  <meta name="theme-color" content="#f9f9ff" media="(prefers-color-scheme: light)">
+  <meta name="theme-color" content="#111318" media="(prefers-color-scheme: dark)">
 
   <!--
     Uncomment the tag below to lay the app out underneath the parts of the
 …
   <!-- iOS meta tags & icons -->
   <meta name="mobile-web-app-capable" content="yes">
   <meta name="apple-mobile-web-app-status-bar-style" content="black">
-  <meta name="apple-mobile-web-app-title" content="strona">
+  <meta name="apple-mobile-web-app-title" content="Recipes">
   <link rel="apple-touch-icon" href="icons/Icon-192.png">
 
   <!-- Favicon -->
   <link rel="icon" type="image/png" href="favicon.png"/>
 
-  <title>strona</title>
+  <title>Recipes</title>
   <link rel="manifest" href="manifest.json">
 
   <!-- Wydruk listy zakupów (moduł 2.1): na papier idzie tylko element #wydruk,
```

### Test zgodności

Test czyta oba pliki jak test ekranu ładowania z modułu 3.1 i korzysta z jego funkcji `css()`, która zamienia `Color` na `#rrggbb`. Trzeci test pilnuje warunku instalacji, który łatwo zepsuć przy podmianie ikon (o nim za chwilę):

```dart
// plik: test/m3_2/manifest_test.dart
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/l10n/app_localizations.dart';
import 'package:strona/wspolne/motyw.dart';

import '../m3_1/ladowanie_test.dart' show css;

void main() {
  final manifest = jsonDecode(
    File('web/manifest.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final html = File('web/index.html').readAsStringSync();

  test('nazwa i opis to teksty z ARB w języku manifestu', () async {
    final l10n = await AppLocalizations.delegate.load(
      Locale(manifest['lang'] as String),
    );
    expect(manifest['name'], l10n.tytulAplikacji);
    expect(manifest['short_name'], l10n.tytulAplikacji);
    expect(manifest['description'], l10n.pwaOpis);
    expect(html, contains('<title>${l10n.tytulAplikacji}</title>'));
    expect(
      html,
      contains('<meta name="description" content="${l10n.pwaOpis}">'),
    );
  });

  test('kolory manifestu i paska tytułu to surface z motywu', () {
    final jasny = css(motyw(Brightness.light).colorScheme.surface);
    final ciemny = css(motyw(Brightness.dark).colorScheme.surface);
    expect(manifest['background_color'], jasny);
    expect(manifest['theme_color'], jasny);
    final paski = RegExp(
      r'<meta name="theme-color" content="(#\w{6})" '
      r'media="\(prefers-color-scheme: (\w+)\)">',
    ).allMatches(html).map((m) => (m[2], m[1])).toList();
    expect(paski, [('light', jasny), ('dark', ciemny)]);
  });

  test('ikona do instalacji: zwykła, co najmniej 144 px, plik istnieje', () {
    final ikony = (manifest['icons'] as List).cast<Map<String, dynamic>>();
    final zwykle = ikony.where((i) => i['purpose'] == null);
    expect(
      zwykle.map((i) => int.parse((i['sizes'] as String).split('x').first)),
      contains(greaterThanOrEqualTo(144)),
    );
    for (final ikona in ikony) {
      expect(File('web/${ikona['src']}').existsSync(), isTrue);
    }
  });
}
```

### Czy Chrome pozwoli zainstalować?

W zwykłym Chrome okno instalacji otwiera ikona w pasku adresu, a panel Application narzędzi deweloperskich pokazuje manifest i ewentualne błędy. Chrome bez okna nie ma paska adresu, ale te same informacje zwraca protokół DevTools: `Page.getInstallabilityErrors` podaje listę przeszkód, a `Page.getAppManifest` przeczytany manifest. Skrypt Puppeteera wysłał je na stronie zbudowanej z przykładu tego modułu (sekcja 5) i serwowanej z `localhost:8001`:

```
Page.getInstallabilityErrors {}
```

```json
{"installabilityErrors":[]}
```

Pusta lista znaczy, że aplikację można zainstalować. Tak samo było z manifestem z szablonu i z buildem, w którym `sw.js` nie istniał, więc żaden service worker nie był zarejestrowany: Chrome 159 nie wymaga go do instalacji. Tabela pokazuje, co się dzieje po celowym zepsuciu manifestu, za każdym razem w świeżym profilu:

| Zmiana w manifeście | `installabilityErrors` |
|---|---|
| brak `name` i `short_name` | `manifest-missing-name-or-short-name` |
| brak `start_url` | `start-url-not-valid` |
| `"display": "browser"` | `manifest-display-not-supported` |
| brak `icons` | `manifest-missing-suitable-icon`, `no-acceptable-icon` (`minimum-icon-size-in-pixels`: 144) |
| ścieżki ikon prowadzą do 404 | `no-acceptable-icon` |
| tylko ikona maskable 512×512 | `manifest-missing-suitable-icon`, `no-acceptable-icon` |
| tylko zwykła ikona 192×192 | brak błędów |

Ostatnie dwa wiersze to warunek z trzeciego testu: potrzebna jest zwykła ikona, czyli bez `purpose: maskable`, o boku co najmniej 144 pikseli. Sama ikona maskable nie wystarcza, nawet duża.

> **Tylko według dokumentacji:** okna instalacji ani zainstalowanej aplikacji nie widać na zrzutach strony z Chrome bez okna, więc ten moduł nie pokazuje, jak Chrome używa `theme_color` i `background_color`. Opis pól pochodzi z dokumentacji manifestu na MDN.

## 3. Nazwy ze skrótem i pamięć podręczna

Przeglądarka może trzymać pobrane pliki w pamięci podręcznej HTTP, a serwer decyduje nagłówkiem `Cache-Control`, jak długo. Żadna skrajność nie pasuje do aplikacji Fluttera. Długi czas oszczędza transfer, ale po wdrożeniu nowej wersji użytkownik dostałby stary `main.dart.js`. `no-cache` (wbrew nazwie: zapamiętaj, ale przed użyciem zapytaj serwer, czy plik jest aktualny) jest bezpieczne, ale każde pytanie to opóźnienie.

Rozwiązaniem są nazwy ze skrótem zawartości. Gdy nazwa pliku zmienia się razem z zawartością, plik pod daną nazwą nigdy się nie zmieni i można go trzymać rok. Dawniej robiło się to dopiskiem `?v=…` w adresie, np. `main.dart.js?v=1234`. Flutter 3.50 sam tak robi jeszcze w jednym miejscu: przy `--pwa-strategy=offline-first` bootstrap rejestruje `flutter_service_worker.js?v=<liczba>`, gdzie liczba jest losowana przy każdym buildzie, a komentarz w `build_system/targets/web.dart` przyznaje, że to „not a content hash”. Prawdziwy skrót w nazwie daje opcja `--web-content-hash`:

```console
$ flutter build web -t lib/m3_2/pwa.dart --no-web-resources-cdn --web-content-hash
…
✓ Built build/web

Serving tip: Configure your web host to serve "index.html" and "flutter_bootstrap.js"
with "Cache-Control: no-cache" (or revalidation) so browser clients immediately pick up new deployments.
Hashed entrypoint files (*.<hash>.*) can be served with long-term immutable caching (e.g. "Cache-Control: max-age=31536000, immutable").
When "--no-web-resources-cdn" is used, bundled "canvaskit/**" files are not content-hashed ("urlHashed: false" in "precache_manifest.json") and should not be served with "immutable" caching.
See https://docs.flutter.dev/deployment/web for caching guidance.
```

W `build/web` pojawiają się `main.dart.4fdb0937.js` zamiast `main.dart.js` i pliki w `assets/` ze skrótem (`assets/fonts/MaterialIcons-Regular.e051cf18.otf`, `assets/NOTICES.1992fc9e`), a bootstrap zna nowe nazwy dzięki `{{flutter_build_config}}`. Skrót to osiem znaków szesnastkowych. Nowy plik `precache_manifest.json` wymienia wszystkie pliki buildu z rozmiarem, skrótem i informacją, czy skrót jest w nazwie:

```json
{"url":"main.dart.4fdb0937.js","hash":"4fdb0937","size":2895558,"urlHashed":true}
{"url":"canvaskit/chromium/canvaskit.wasm","hash":"e269e717","size":5463539,"urlHashed":false}
{"url":"flutter_bootstrap.js","hash":"dcbc8872","size":16507,"urlHashed":false}
```

(trzy z 39 wpisów z listy `entries`). Z komunikatu i z tej listy wynikają trzy grupy plików:

| Pliki | `Cache-Control` | Dlaczego |
|---|---|---|
| ze skrótem w nazwie | `public, max-age=31536000, immutable` | zawartość pod tą nazwą się nie zmieni; `immutable` mówi, żeby nie pytać nawet przy przeładowaniu |
| `index.html`, `flutter_bootstrap.js` | `no-cache` | to one wskazują nowe nazwy po wdrożeniu |
| reszta (`canvaskit/`, `manifest.json`, `sw.js`, ikony) | `no-cache` | nazwy bez skrótu; z `--no-web-resources-cdn` także CanvasKit |

Skrót ma swoją cenę: [moduł 3.1](01-rozmiar-i-start.md#ćwiczenia) pokazał, że `--web-content-hash` nie działa z odroczonymi importami. Dlatego przykład tego modułu (sekcja 5) ich nie ma.

## 4. Serwer na `shelf`

`tool/serwer.dart` z modułu 1.2 dostaje nową wersję. Zostaje to, co działało: reguła „plik albo `index.html` dla adresu bez rozszerzenia”, argumenty wywołania i funkcja `uruchomSerwer`, której używa test z modułu 1.2. Dochodzą nagłówki pamięci podręcznej z sekcji 3, kompresja, opcjonalne nagłówki bezpieczeństwa i poprawne typy wszystkich plików. Serwer z modułu 1.2 oddawał np. `.webm` z [modułu 2.2](../02-interop/02-html-i-osadzanie.md) jako `application/octet-stream`, bo nie miał tego rozszerzenia w swojej mapie.

> **Jak czytać kod.** `shelf` to biblioteka serwerów HTTP w Darcie zbudowana z dwóch pojęć. `Handler` to funkcja, która dostaje `Request` i zwraca `Response` (albo `Future<Response>`). `Middleware` to funkcja, która dostaje handler i zwraca nowy handler, zwykle wywołujący poprzedni i zmieniający jego odpowiedź. `Pipeline().addMiddleware(a).addMiddleware(b).addHandler(h)` składa je w jeden handler: zapytanie przechodzi przez `a`, potem `b`, potem `h`, a odpowiedź wraca w odwrotnej kolejności. `Response.change(headers: …)` tworzy kopię odpowiedzi z dopisanymi nagłówkami; wartość `null` usuwa nagłówek.

Oba pakiety wydaje zespół Darta (wydawca `tools.dart.dev`, licencja BSD-3-Clause): `shelf` 1.4.3 z października 2026 i `shelf_static` 1.2.1 z grudnia 2026. Projekt miał je już pośrednio przez `dhttpd`; teraz są bezpośrednimi zależnościami deweloperskimi, bo serwer leży w `tool/`, a nie w `lib/`:

```console
$ flutter pub add dev:shelf dev:shelf_static
```

```diff
   source_map_stack_trace: ^2.1.2
   source_maps: ^0.10.14
   stack_trace: ^1.12.2
+  shelf: ^1.4.3
+  shelf_static: ^1.2.1
 
 flutter:
   generate: true
```

### Pliki i adresy aplikacji

`createStaticHandler` z `shelf_static` oddaje pliki z katalogu. Sam sprawdza, czy ścieżka nie wychodzi poza katalog, ustawia typ według rozszerzenia (pakiet `mime` 2.1.0 zna `wasm`, `mjs`, `webm`, `otf` i `ttf`), dodaje `Last-Modified` i `ETag` i odpowiada `304 Not Modified`, gdy przeglądarka ma aktualną kopię. Na adres katalogu oddaje `defaultDocument`. Funkcja `spa` dokłada regułę z modułu 1.2: jeśli pliku nie ma, a ostatni segment adresu nie ma kropki, wysyła plik startowy:

```dart nocheck
  final pliki = createStaticHandler(
    katalog.path,
    defaultDocument: 'index.html',
  );
  Future<Response> spa(Request zapytanie) async {
    final odpowiedz = await pliki(zapytanie);
    final segmenty = zapytanie.url.pathSegments;
    final ostatni = segmenty.isEmpty ? '' : segmenty.last;
    if (odpowiedz.statusCode != 404 || ostatni.contains('.')) return odpowiedz;
    final adres = zapytanie.requestedUri.resolve('/$plikStartowy');
    return pliki(Request(zapytanie.method, adres, headers: zapytanie.headers));
  }

  return const Pipeline()
      .addMiddleware(_kompresja)
      .addMiddleware(_naglowki(csp: csp, izolacja: izolacja))
      .addHandler(spa);
```

Plik startowy serwuje ten sam `createStaticHandler`, więc i on dostaje `ETag` i odpowiedź 304. Nowe zapytanie przenosi nagłówki oryginału, w tym `If-None-Match` przeglądarki.

### Nagłówki

Middleware `_naglowki` dopisuje nagłówki do każdej odpowiedzi. `Cache-Control` według tabeli z sekcji 3: wyrażenie `zeSkrotem` rozpoznaje skrót z `--web-content-hash` (kropka, osiem znaków szesnastkowych, potem kropka z rozszerzeniem albo koniec nazwy, jak w `NOTICES.1992fc9e`):

```dart nocheck
          'cache-control': zeSkrotem.hasMatch(zapytanie.url.path)
              ? 'public, max-age=31536000, immutable'
              : 'no-cache',
          if (csp) 'content-security-policy': politykaCsp,
          if (izolacja) ...{
            'cross-origin-opener-policy': 'same-origin',
            'cross-origin-embedder-policy': 'credentialless',
          },
```

`X-Content-Type-Options: nosniff`, `X-Frame-Options: SAMEORIGIN` i `X-XSS-Protection` dodaje sam `HttpServer` z `dart:io` (domyślne nagłówki każdej odpowiedzi), więc serwer ich nie powtarza. Nagłówki COOP i COEP włącza opcja `--izolacja`. Co robią, opisał [moduł 1.1](../01-przegladarka/01-js-czy-wasm.md#4-wielowątkowy-skwasm-nagłówki-coop-i-coep), a [moduł 2.4](../02-interop/04-dane.md#5-drift-w-przeglądarce) pokazał, że przełączają magazyn bazy `drift`, więc decyzję o nich podejmij przed pierwszym wdrożeniem. Wartości są takie jak w `flutter run --wasm`: `same-origin` i `credentialless`.

### CSP

Content Security Policy (CSP) to lista źródeł, z których strona może wczytywać skrypty, style, obrazy i inne zasoby. Gdyby ktoś wstrzyknął do strony obcy skrypt, przeglądarka go nie wykona. Polityka serwera pasuje do buildu z `--no-web-resources-cdn`, w którym wszystko przychodzi z własnego źródła:

```dart nocheck
const politykaCsp =
    "default-src 'self'; "
    "script-src 'self' 'wasm-unsafe-eval'; "
    "style-src 'self' 'unsafe-inline'; "
    "img-src 'self' data: blob:; "
    "object-src 'none'; base-uri 'self'; frame-ancestors 'none'";
```

Dwa wyjątki od `'self'` są konieczne, co pokazały próby z węższą polityką i nasłuchem zdarzenia `securitypolicyviolation`:

- **`'wasm-unsafe-eval'`**: bez niego CanvasKit się nie uruchomi, a strona zostaje pusta. Konsola: „WebAssembly.compileStreaming(): Compiling or instantiating WebAssembly module violates the following Content Security policy directive because 'unsafe-eval' is not an allowed source of script in the following Content Security Policy directive: "script-src 'self'".”
- **`style-src 'unsafe-inline'`**: bez niego Chrome blokuje oba bloki `<style>` z `index.html` (wydruk z modułu 2.1 i ekran ładowania z modułu 3.1) oraz style, które silnik Fluttera wstawia w trakcie działania (naruszenie zgłoszone z `main.dart.4fdb0937.js`). Komunikat zaczyna się od „Applying inline style violates the following Content Security Policy directive 'default-src 'self''.”
- **`img-src data: blob:`** zostawia miejsce na obrazy tworzone w stronie; tego wyjątku ten moduł nie sprawdzał osobno.

`connect-src` nie ma w polityce, więc `fetch` i WebSocket podlegają `default-src 'self'`. Gdy API leży pod innym originem, dopisz je tam (`connect-src 'self' https://api.example.com wss://api.example.com`), inaczej CSP zablokuje zapytania, zanim dojdzie do CORS.

Pełna polityka nie zgłosiła żadnego naruszenia. `flutter build web` ma opcję `--csp` („Disable dynamic generation of code in the generated output”), ale w Flutterze 3.50 build z nią dał bajt w bajt ten sam `main.dart.4fdb0937.js`, więc nie jest potrzebna.

> **Pułapka:** CSP jest w serwerze opcją (`--csp`), a nie zawsze włączona, bo strony `przepis.html` i `widoki.html` z modułu 2.2 mają skrypty wpisane w HTML. Z CSP ich skrypt się nie wykona: „Executing inline script violates the following Content Security Policy directive 'script-src 'self' 'wasm-unsafe-eval''. Either the 'unsafe-inline' keyword, a hash ('sha256-…'), or a nonce ('nonce-...') is required to enable inline execution. The action has been blocked.” Przy własnej stronie z CSP przenieś taki skrypt do pliku `.js` albo dopisz do `script-src` skrót z komunikatu.

### Kompresja

`HttpServer` z `dart:io` ma właściwość `autoCompress`, która kompresuje odpowiedzi gzipem. Z `shelf_static` nic nie daje: `dart:io` kompresuje tylko odpowiedzi wysyłane w kawałkach (`chunkedTransferEncoding`), bez znanej z góry długości (`_HttpOutgoing` w `http_impl.dart`). `shelf_static` zawsze podaje `Content-Length`. Serwer z `autoCompress = true` oddał 13 892-bajtowy plik JavaScript z `content-length: 13892` i bez `content-encoding`. Dlatego kompresuje middleware:

```dart nocheck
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
      'content-length': null, // długość po kompresji nie jest znana
      'accept-ranges': null, // zakresy bajtów dotyczyłyby pliku przed gzip
      'vary': 'accept-encoding',
    },
  );
```

- **Tylko 200.** 304 nie ma treści, a 206 (fragment pliku) dotyczy bajtów przed kompresją.
- **Tylko typy tekstowe, czcionki, JSON i WebAssembly** (`doKompresji`). PNG i WebM są już skompresowane.
- **`Vary: accept-encoding`** mówi pamięciom podręcznym po drodze, że odpowiedź zależy od tego nagłówka zapytania, więc klient bez gzipa nie dostanie skompresowanej kopii.

Brotli kompresuje mocniej ([moduł 1.1](../01-przegladarka/01-js-czy-wasm.md#ile-to-waży)), ale `dart:io` ma tylko gzip i zlib.

<details><summary>Pełny plik po zmianach: <code>tool/serwer.dart</code> (128 linii)</summary>

```dart
// plik: tool/serwer.dart
// Serwer plików aplikacji jednostronicowej (SPA) na shelf i shelf_static.
// Użycie: dart run tool/serwer.dart [katalog] [port] [plik_startowy] [opcje]
//   dart run tool/serwer.dart build/web 8001
//   dart run tool/serwer.dart ../www 8001 przepisy/index.html
//   dart run tool/serwer.dart build/web 8001 --csp --izolacja
// --csp       nagłówek Content-Security-Policy (blokuje skrypty wbudowane)
// --izolacja  nagłówki COOP i COEP (zmieniają magazyn drift, moduł 2.4)
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_static/shelf_static.dart';

/// Nazwa ze skrótem z --web-content-hash: main.dart.1a2b3c4d.js, NOTICES.1a2b3c4d.
final zeSkrotem = RegExp(r'\.[0-9a-f]{8}(\.\w+)?$');

/// Polityka dla buildu z --no-web-resources-cdn: wszystko z własnego
/// źródła, kompilacja WebAssembly dozwolona, style wbudowane też.
const politykaCsp =
    "default-src 'self'; "
    "script-src 'self' 'wasm-unsafe-eval'; "
    "style-src 'self' 'unsafe-inline'; "
    "img-src 'self' data: blob:; "
    "object-src 'none'; base-uri 'self'; frame-ancestors 'none'";

/// Typy, które warto kompresować; obrazy i wideo są już skompresowane.
bool doKompresji(String? typ) =>
    typ != null &&
    (typ.startsWith('text/') ||
        typ.startsWith('font/') ||
        typ == 'application/json' ||
        typ == 'application/wasm');

/// Pliki z [katalog]; adres bez rozszerzenia dostaje [plikStartowy].
Handler utworzHandler(
  Directory katalog, {
  String plikStartowy = 'index.html',
  bool csp = false,
  bool izolacja = false,
}) {
  final pliki = createStaticHandler(
    katalog.path,
    defaultDocument: 'index.html',
  );
  Future<Response> spa(Request zapytanie) async {
    final odpowiedz = await pliki(zapytanie);
    final segmenty = zapytanie.url.pathSegments;
    final ostatni = segmenty.isEmpty ? '' : segmenty.last;
    if (odpowiedz.statusCode != 404 || ostatni.contains('.')) return odpowiedz;
    final adres = zapytanie.requestedUri.resolve('/$plikStartowy');
    return pliki(Request(zapytanie.method, adres, headers: zapytanie.headers));
  }

  return const Pipeline()
      .addMiddleware(_kompresja)
      .addMiddleware(_naglowki(csp: csp, izolacja: izolacja))
      .addHandler(spa);
}

Middleware _naglowki({required bool csp, required bool izolacja}) =>
    (handler) => (zapytanie) async {
      final odpowiedz = await handler(zapytanie);
      return odpowiedz.change(
        headers: {
          'cache-control': zeSkrotem.hasMatch(zapytanie.url.path)
              ? 'public, max-age=31536000, immutable'
              : 'no-cache',
          if (csp) 'content-security-policy': politykaCsp,
          if (izolacja) ...{
            'cross-origin-opener-policy': 'same-origin',
            'cross-origin-embedder-policy': 'credentialless',
          },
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
      'content-length': null, // długość po kompresji nie jest znana
      'accept-ranges': null, // zakresy bajtów dotyczyłyby pliku przed gzip
      'vary': 'accept-encoding',
    },
  );
};

Future<HttpServer> uruchomSerwer(
  Directory katalog,
  int port, {
  String plikStartowy = 'index.html',
  bool csp = false,
  bool izolacja = false,
  bool dziennik = false,
}) {
  var handler = utworzHandler(
    katalog,
    plikStartowy: plikStartowy,
    csp: csp,
    izolacja: izolacja,
  );
  if (dziennik) handler = logRequests().addHandler(handler);
  return shelf_io.serve(handler, InternetAddress.loopbackIPv4, port);
}

Future<void> main(List<String> argumenty) async {
  final pozycyjne = argumenty.where((a) => !a.startsWith('--')).toList();
  final katalog = Directory(pozycyjne.elementAtOrNull(0) ?? 'build/web');
  final port = int.parse(pozycyjne.elementAtOrNull(1) ?? '8001');
  await uruchomSerwer(
    katalog,
    port,
    plikStartowy: pozycyjne.elementAtOrNull(2) ?? 'index.html',
    csp: argumenty.contains('--csp'),
    izolacja: argumenty.contains('--izolacja'),
    dziennik: true,
  );
  stdout.writeln('Serwuję ${katalog.path} na http://localhost:$port');
}
```

</details>

### Test serwera

`utworzHandler` zwraca zwykłą funkcję, więc test nie musi uruchamiać serwera ani otwierać portu: wywołuje handler z `Request` i sprawdza `Response`. Sprawdź typy plików (`.html`, `.js`, `.mjs`, `.json`, `.wasm`, `.webm`), adres aplikacji i brakujący plik, `Cache-Control`, gzip, 304 bez kompresji oraz CSP i izolację tylko na życzenie. Fragment testu kompresji pokazuje sposób (`pobierz` tworzy `Request` z podanym adresem i nagłówkami i woła handler):

```dart nocheck
    final skompresowana = await pobierz(
      '/main.dart.0a1b2c3d.js',
      naglowki: {'accept-encoding': 'gzip, deflate, br'},
    );
    expect(skompresowana.headers['content-encoding'], 'gzip');
    expect(skompresowana.headers['vary'], 'accept-encoding');
    expect(skompresowana.contentLength, isNull);
    final bajty = await skompresowana.read().expand((b) => b).toList();
    expect(bajty.length, lessThan(100));
    expect(utf8.decode(gzip.decode(bajty)), 'main();' * 100);
```

Test z modułu 1.2 (`test/m1_2/serwer_test.dart`) przechodzi bez zmian, bo `uruchomSerwer` zachował podpis.

### Ile to daje

Pomiar jak w [module 3.1](01-rozmiar-i-start.md#ile-to-daje): mediana z trzech powtórzeń, Chrome bez okna, wyczyszczona pamięć podręczna, potem przeładowanie strony. Ten sam build z `--web-content-hash` (bez service workera, żeby nie mieszał w wynikach), raz z serwerem z modułu 1.2, raz z nowym:

| | Serwer z 1.2 | Nowy serwer |
|---|---|---|
| przesłane, pierwsza wizyta | 8 651 326 B | 3 082 703 B |
| przesłane, przeładowanie | 8 651 326 B | 2 891 B |
| pierwsza klatka, pierwsza wizyta, lokalnie | 268 ms | 362 ms |
| pierwsza klatka, pierwsza wizyta, 10 Mb/s | 7255 ms | 2778 ms |
| pierwsza klatka, przeładowanie, 10 Mb/s | 7182 ms | 235 ms |

Gzip zmniejszył `canvaskit.wasm` z 5 463 539 do 2 096 494 B, a `main.dart.4fdb0937.js` z 2 895 558 do 845 050 B. Przy przeładowaniu pliki ze skrótem w ogóle nie poszły do serwera, a pozostałe dostały 304 po około 360 bajtów, same nagłówki. Lokalnie pierwsza wizyta jest wolniejsza o 94 ms. Najpewniej to koszt kompresji: serwer kompresuje 5,5 MB CanvasKitu przy każdym zapytaniu od nowa, a połączenie lokalne jest tak szybkie, że mniejszy transfer tego nie pokrywa.

> **Poza tym modułem:** serwery produkcyjne i sieci CDN zwykle kompresują pliki statyczne raz, z wyprzedzeniem (np. obok `main.dart.js` leży `main.dart.js.gz`), i potrafią brotli. Takiego wdrożenia moduł nie porównuje.

### Na serwer

Na serwerze nie musisz mieć Darta: `dart compile exe` kompiluje serwer do jednego pliku wykonywalnego (6 815 536 B na Macu z Apple Silicon; plik działa tylko w systemie i na procesorze, na którym go kompilujesz). Plik słucha tylko na `127.0.0.1`, więc na serwerze stoi za serwerem odwrotnym z HTTPS, który przekazuje mu zapytania; do pracy lokalnej i do skryptu CI (sekcja 6) to wystarcza:

```console
$ dart compile exe tool/serwer.dart -o build/serwer
Generated: …/strona/build/serwer
$ build/serwer build/web 8001 --csp
Serwuję build/web na http://localhost:8001
```

## 5. Service worker

Service worker to skrypt JavaScript, który przeglądarka uruchamia osobno od strony i który przechwytuje jej zapytania sieciowe (zdarzenie `fetch`). Może odpowiedzieć z pamięci Cache Storage (`caches`), z sieci albo jednym i drugim. Obsługuje wszystkie strony w swoim zakresie (`scope`, domyślnie katalog skryptu), jego rejestracja zostaje w przeglądarce po zamknięciu karty, a zarejestrować go można tylko w bezpiecznym kontekście: HTTPS albo `localhost`.

Strategia dla aplikacji Fluttera wynika z sekcji 3:

| Zapytanie | Strategia | Bez sieci |
|---|---|---|
| nawigacja na adres aplikacji (`/`, `/przepis/zupa-dyniowa`) | najpierw sieć, kopia pod adresem zakresu | zapisany `index.html` |
| plik ze skrótem w nazwie | najpierw pamięć | z pamięci |
| pozostałe pliki z własnego źródła | najpierw sieć | ostatnia zapisana kopia |
| inne źródła, inne metody niż GET | bez service workera | błąd sieci |

„Najpierw sieć” oznacza, że z siecią użytkownik zawsze dostaje aktualny `index.html` i bootstrap, czyli nową wersję zaraz po wdrożeniu. Pamięć służy tylko wtedy, gdy sieci nie ma.

Ta strategia ma słaby punkt: sieć, która jest, ale nie odpowiada (pociąg, przeciążone Wi-Fi). `fetch` nie kończy się wtedy błędem, tylko czeka, więc użytkownik patrzy na pustą stronę, choć kopia leży obok. W aplikacji używanej w ruchu dodaj limit czasu, np. `AbortSignal.timeout(3000)` w `fetch`, po którym odpowiedź przyjdzie z pamięci. Kod niżej tego nie robi.

### `web/sw.js`

Obsługa zapytań. Nawigacja na adres bez kropki w ostatnim segmencie to adres aplikacji, więc każdy zapisuje się pod jednym kluczem, adresem zakresu (`self.registration.scope`). Dzięki temu link bezpośredni do przepisu działa bez sieci, choć nikt go wcześniej nie otwierał:

```js nocheck
self.addEventListener('fetch', (zdarzenie) => {
  const zapytanie = zdarzenie.request;
  const adres = new URL(zapytanie.url);
  if (zapytanie.method !== 'GET' || adres.origin !== self.location.origin) {
    return; // przeglądarka obsłuży je sama, bez service workera
  }
  if (zapytanie.mode === 'navigate' && !adres.pathname.split('/').pop().includes('.')) {
    // Każdy adres aplikacji dostaje ten sam index.html, więc jedna kopia.
    zdarzenie.respondWith(najpierwSiec(zapytanie, self.registration.scope));
    zdarzenie.waitUntil(uzupelnij());
  } else if (ZE_SKROTEM.test(adres.pathname)) {
    zdarzenie.respondWith(najpierwPamiec(zapytanie));
  } else {
    zdarzenie.respondWith(najpierwSiec(zapytanie, zapytanie));
  }
});
```

Brak `respondWith` oddaje zapytanie przeglądarce. `fetch` wywołany w samym service workerze nie przechodzi przez jego własne zdarzenie `fetch`, więc nie powstaje pętla. Przechodzi za to przez pamięć podręczną HTTP, dlatego nagłówki `no-cache` z sekcji 3 są potrzebne także z service workerem. Po każdej nawigacji `uzupelnij` porządkuje pamięć według `precache_manifest.json` z sekcji 3:

```js nocheck
  const pamiec = await caches.open(PAMIEC);
  const obecne = new Set(
    lista.entries
      .filter((wpis) => wpis.urlHashed)
      .map((wpis) => new URL(wpis.url, self.registration.scope).href));
  for (const zapytanie of await pamiec.keys()) {
    if (ZE_SKROTEM.test(new URL(zapytanie.url).pathname) && !obecne.has(zapytanie.url)) {
      await pamiec.delete(zapytanie);
    }
  }
  for (const adres of obecne) {
    if (!(await pamiec.match(adres))) await pamiec.add(adres);
  }
```

Pliki ze skrótem, których nie ma na liście, pochodzą z poprzednich wersji i znikają; bez tego pamięć rosłaby z każdym wdrożeniem. Brakujące pliki ze skrótem są dopisywane, np. czcionki albo wideo, których aplikacja jeszcze nie użyła. Pliki bez skrótu nie są pobierane z wyprzedzeniem, bo w `precache_manifest.json` z `--no-web-resources-cdn` są wszystkie warianty silnika (`canvaskit/`, `skwasm`, `wimp`, `webparagraph`), razem około 30 MB, a strona używa jednego.

<details><summary>Pełny plik: <code>web/sw.js</code> (81 linii)</summary>

```js
// plik: web/sw.js
// Service worker strony z przepisami (moduł 3.2). Rejestruje go
// lib/m3_2/pwa.dart. Zasady:
// - adresy aplikacji (bez kropki w ostatnim segmencie) i pliki bez skrótu:
//   najpierw sieć, a bez sieci kopia z pamięci;
// - pliki ze skrótem w nazwie (--web-content-hash): najpierw pamięć,
//   bo pod tą nazwą zawartość nigdy się nie zmieni.
const PAMIEC = 'przepisy';
const ZE_SKROTEM = /\.[0-9a-f]{8}(\.\w+)?$/;

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (zdarzenie) =>
  zdarzenie.waitUntil(self.clients.claim()));

// Pierwsza wizyta: strona pobrała pliki, zanim service worker zaczął działać,
// więc przysyła ich listę (lib/m3_2/pwa.dart), a on zapisuje je w pamięci.
self.addEventListener('message', (zdarzenie) =>
  zdarzenie.waitUntil(caches.open(PAMIEC).then((pamiec) => pamiec.addAll(zdarzenie.data))));

self.addEventListener('fetch', (zdarzenie) => {
  const zapytanie = zdarzenie.request;
  const adres = new URL(zapytanie.url);
  if (zapytanie.method !== 'GET' || adres.origin !== self.location.origin) {
    return; // przeglądarka obsłuży je sama, bez service workera
  }
  if (zapytanie.mode === 'navigate' && !adres.pathname.split('/').pop().includes('.')) {
    // Każdy adres aplikacji dostaje ten sam index.html, więc jedna kopia.
    zdarzenie.respondWith(najpierwSiec(zapytanie, self.registration.scope));
    zdarzenie.waitUntil(uzupelnij());
  } else if (ZE_SKROTEM.test(adres.pathname)) {
    zdarzenie.respondWith(najpierwPamiec(zapytanie));
  } else {
    zdarzenie.respondWith(najpierwSiec(zapytanie, zapytanie));
  }
});

async function najpierwSiec(zapytanie, klucz) {
  const pamiec = await caches.open(PAMIEC);
  try {
    const odpowiedz = await fetch(zapytanie);
    if (odpowiedz.ok) await pamiec.put(klucz, odpowiedz.clone());
    return odpowiedz;
  } catch (blad) {
    return (await pamiec.match(klucz)) ?? Response.error();
  }
}

async function najpierwPamiec(zapytanie) {
  const pamiec = await caches.open(PAMIEC);
  const zapisana = await pamiec.match(zapytanie);
  if (zapisana) return zapisana;
  const odpowiedz = await fetch(zapytanie);
  if (odpowiedz.ok) await pamiec.put(zapytanie, odpowiedz.clone());
  return odpowiedz;
}

// Dopisuje do pamięci pliki obecnej wersji, których jeszcze nie ma
// (np. czcionki, których aplikacja nie użyła), i usuwa pliki ze skrótem
// z poprzednich wersji. Lista pochodzi z precache_manifest.json.
async function uzupelnij() {
  let lista;
  try {
    const odpowiedz = await fetch('precache_manifest.json', { cache: 'no-cache' });
    if (!odpowiedz.ok) return; // build bez --web-content-hash
    lista = await odpowiedz.json();
  } catch (blad) {
    return; // bez sieci nie ma czego uzupełniać
  }
  const pamiec = await caches.open(PAMIEC);
  const obecne = new Set(
    lista.entries
      .filter((wpis) => wpis.urlHashed)
      .map((wpis) => new URL(wpis.url, self.registration.scope).href));
  for (const zapytanie of await pamiec.keys()) {
    if (ZE_SKROTEM.test(new URL(zapytanie.url).pathname) && !obecne.has(zapytanie.url)) {
      await pamiec.delete(zapytanie);
    }
  }
  for (const adres of obecne) {
    if (!(await pamiec.match(adres))) await pamiec.add(adres);
  }
}
```

</details>

### Rejestracja w Darcie

Nowy przykład `lib/m3_2/pwa.dart` to strona przepisów z modułu 1.2 (ten sam router z `utworzRouter`) z dwoma dodatkami: paskiem stanu sieci i rejestracją service workera. Rejestracja jest w Darcie, a nie we wspólnym `flutter_bootstrap.js`, żeby service worker dostała tylko ta aplikacja. Stan sieci daje `stanSieci()`, rozwiązanie ćwiczenia z [modułu 2.1](../02-interop/01-js-interop.md#ćwiczenia):

```dart
// plik: lib/m3_2/pwa.dart
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../l10n/app_localizations.dart';
import '../m1_2/router.dart';
import '../m2_1/cwiczenie_siec.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/wybor_jezyka.dart';
import 'pasek_sieci.dart';

void main() {
  usePathUrlStrategy();
  final siec = stanSieci();
  final router = utworzRouter();
  runApp(
    ProviderScope(
      child: MaterialApp.router(
        routerConfig: router,
        builder: (context, child) => PasekSieci(siec: siec, child: child!),
        onGenerateTitle: (context) => context.l10n.tytulAplikacji,
        theme: motyw(Brightness.light),
        darkTheme: motyw(Brightness.dark),
        themeMode: trybMotywuUruchomienia(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: jezykUruchomienia(),
        localeListResolutionCallback: wybierzJezyk,
        debugShowCheckedModeBanner: false,
      ),
    ),
  );
  zarejestrujSerwisWorker();
}

/// Rejestruje web/sw.js. Tylko w buildzie release: w trybie debug pliki
/// zmieniają się co chwilę. Bez bezpiecznego kontekstu (http poza
/// localhost) navigator.serviceWorker nie istnieje.
Future<void> zarejestrujSerwisWorker() async {
  if (!kReleaseMode || !web.window.isSecureContext) return;
  final serwisy = web.window.navigator.serviceWorker;
  try {
    await serwisy.register('sw.js'.toJS).toDart;
    final rejestracja = await serwisy.ready.toDart;
    // Pliki pobrane, zanim service worker zaczął działać: dokument i zasoby
    // z własnego źródła. Service worker zapisze je w pamięci.
    final zrodlo = web.window.location.origin;
    final adresy = [
      web.document.baseURI,
      for (final wpis
          in web.window.performance.getEntriesByType('resource').toDart)
        if (wpis.name.startsWith(zrodlo)) wpis.name,
    ];
    rejestracja.active?.postMessage([for (final a in adresy) a.toJS].toJS);
  } catch (blad) {
    web.console.warn('Nie udało się zarejestrować sw.js: $blad'.toJS);
  }
}
```

- **`kReleaseMode`**: w trybie debug pliki zmieniają się przy każdym przeładowaniu, a service worker tylko by przeszkadzał.
- **`isSecureContext`**: na stronie z `http://` spoza `localhost` właściwość `navigator.serviceWorker` nie istnieje.
- **`ready`** czeka, aż service worker będzie aktywny. Potem strona wysyła mu listę plików, które pobrała, zanim zaczął działać: dokument (`document.baseURI`, adres zakresu) i zasoby z własnego źródła według `performance.getEntriesByType('resource')`, czyli `flutter_bootstrap.js`, `main.dart.4fdb0937.js`, CanvasKit i czcionki. Service worker zapisuje je w zdarzeniu `message`. Ćwiczenie 1 pokazuje, co się dzieje bez tego kroku.

Pasek dostaje strumień z zewnątrz, więc test podaje własny `StreamController` i nie potrzebuje przeglądarki. Kolory pochodzą z motywu (`tertiaryContainer`), tekst z ARB:

```dart
// plik: lib/m3_2/pasek_sieci.dart
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

/// Aplikacja z paskiem nad nią, widocznym tylko wtedy, gdy [siec] podała
/// false. Strumień tworzysz raz, poza build, żeby nie subskrybować go
/// od nowa przy każdej przebudowie.
class PasekSieci extends StatelessWidget {
  const PasekSieci({super.key, required this.siec, required this.child});

  final Stream<bool> siec;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final kolory = ColorScheme.of(context);
    return StreamBuilder<bool>(
      stream: siec,
      builder: (context, stan) => Column(
        children: [
          if (stan.data == false)
            Material(
              color: kolory.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(Icons.cloud_off, color: kolory.onTertiaryContainer),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        context.l10n.pwaBezSieci,
                        style: TextStyle(color: kolory.onTertiaryContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
```

<details><summary>Pełny plik: <code>test/m3_2/pasek_test.dart</code> (38 linii)</summary>

```dart
// plik: test/m3_2/pasek_test.dart
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/l10n/app_localizations.dart';
import 'package:strona/m3_2/pasek_sieci.dart';

void main() {
  testWidgets('pasek jest widoczny tylko bez sieci', (tester) async {
    final siec = StreamController<bool>();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('pl'),
        home: PasekSieci(siec: siec.stream, child: const Text('przepisy')),
      ),
    );
    await tester.pumpAndSettle(); // tłumaczenia ładują się asynchronicznie
    final pasek = find.text(
      'Brak sieci. Widzisz wersję zapisaną w przeglądarce.',
    );

    siec.add(true);
    await tester.pumpAndSettle();
    expect(pasek, findsNothing);

    siec.add(false);
    await tester.pumpAndSettle();
    expect(pasek, findsOneWidget);
    expect(find.text('przepisy'), findsOneWidget);

    siec.add(true);
    await tester.pumpAndSettle();
    expect(pasek, findsNothing);
    await siec.close();
  });
}
```

</details>

### Bez sieci

Zbuduj przykład i uruchom serwer z sekcji 4:

```console
$ flutter build web -t lib/m3_2/pwa.dart --no-web-resources-cdn --web-content-hash
$ dart run tool/serwer.dart build/web 8001
```

Po pierwszej wizycie w `caches` było trzynaście plików: `/`, `kuchnia.js`, `flutter_bootstrap.js`, `manifest.json`, oba pliki CanvasKitu, `main.dart.4fdb0937.js`, dwa manifesty zasobów, obie czcionki, favicon i ikona. Następnie skrypt Puppeteera odciął stronę i service workera od sieci i przeładował stronę. Aplikacja wystartowała z paskiem stanu sieci, a w dzienniku serwera nie pojawiło się ani jedno zapytanie:

![Lista przepisów bez sieci: nad nią pasek „Brak sieci. Widzisz wersję zapisaną w przeglądarce.”](img/m3_2_bez_sieci.png)

Link bezpośredni bez sieci też działa: wejście na `/przepis/zupa-dyniowa` dostało z pamięci kopię `index.html` spod adresu zakresu, a router otworzył przepis. Ten zrzut powstał z buildu angielskiego w ciemnym motywie, na serwerze `python3 -m http.server`, który z siecią w ogóle nie zna tego adresu (zwraca 404). Odpowiedź przyszła więc w całości od service workera:

![Strona przepisu „Zupa dyniowa” bez sieci, po angielsku, w ciemnym motywie, z paskiem „You are offline. This is the copy saved in your browser.”](img/m3_2_bez_sieci_en_ciemny.png)

> **Pułapka:** `page.setOfflineMode(true)` w Puppeteerze odcina od sieci kartę, ale nie service workera. Strona miała `navigator.onLine === false` i pokazywała pasek, a przeładowanie i tak przeszło: service worker pobrał wszystko z serwera, co było widać w jego dzienniku (m.in. `200 /przepis/zupa-dyniowa` po wejściu na link bezpośredni). Test pracy bez sieci był wtedy fałszywy. Service worker to osobny cel protokołu DevTools (typ `service_worker`): trzeba się do niego podłączyć i wysłać mu `Network.emulateNetworkConditions` z `offline: true` osobno. Dopiero wtedy dziennik serwera milczał.

> **Przy ręcznym teście** nie zakładaj, że pole „Offline” w panelu Network odcina też service workera. Pewny sposób: zatrzymaj serwer.

### Nowa wersja po wdrożeniu

Wdrożenie symuluje taki przebieg: strona z angielskim buildem jest otwarta w karcie, a potem `rsync -a --delete` nadpisuje katalog serwera buildem z `--dart-define=JEZYK=pl`. Oba buildy różnią się tylko jednym plikiem: `main.dart.4fdb0937.js` i `main.dart.b42dd872.js`. W pamięci service workera po każdym kroku:

| Krok | Pliki `main.dart.*.js` w pamięci | Aplikacja |
|---|---|---|
| pierwsza wizyta | `main.dart.4fdb0937.js` | angielska |
| wdrożenie, przeładowanie | `main.dart.b42dd872.js` | polska |
| bez sieci, przeładowanie | `main.dart.b42dd872.js` | polska, z paskiem |

Pierwsze przeładowanie po wdrożeniu pokazało nową wersję: nawigacja poszła do sieci, nowy bootstrap wskazał nowy plik, a `uzupelnij` usunął stary. Karta otwarta przed wdrożeniem działa jednak dalej ze starym programem, dopóki ktoś jej nie przeładuje (ćwiczenie 3). Jeśli w tym czasie inna karta przejdzie na nową wersję, `uzupelnij` usunie stare pliki ze wspólnej pamięci, a na serwerze też już ich nie ma. Zasób, którego stara karta potrzebuje dopiero teraz, nie wczyta się. Dlatego na produkcji zostawia się na serwerze pliki ze skrótem z kilku ostatnich wersji, zamiast nadpisywać katalog przez `rsync --delete`.

### Gdy service worker przeszkadza

Service worker zostaje w przeglądarce po zamknięciu karty i obsługuje cały zakres, czyli tu wszystko pod `http://localhost:8001/`. Jeśli potem uruchomisz na tym porcie przykład z innego modułu, zapytania nadal przejdą przez `sw.js`. Ta strategia jest dla nich nieszkodliwa (z siecią zawsze najpierw sieć, z pamięci tylko pliki ze skrótem), ale przy szukaniu błędu lepiej go usunąć. W konsoli strony:

```js
navigator.serviceWorker.getRegistrations().then(r => Promise.all(r.map(x => x.unregister()))).then(() => caches.delete("przepisy"))
```

Po tym `getRegistrations()` zwróciło pustą listę, a `caches.keys()` pustą tablicę. To samo jednym poleceniem protokołu DevTools:

```
Storage.clearDataForOrigin {"origin": "http://localhost:8001", "storageTypes": "service_workers,cache_storage"}
```

Przykład z tego modułu po przeładowaniu zarejestruje service workera od nowa.

## 6. CI: `tool/ci.sh` i GitHub Actions

[Moduł 4.3 części 4](../../04-desktop/04-dystrybucja/03-ci.md) wprowadził zasadę: jeden skrypt `tool/ci.sh` robi wszystko, a workflow GitHub Actions tylko instaluje Fluttera i go wywołuje. Ta sekcja opisuje tylko różnice dla weba. Kontrola jest taka sama (tłumaczenia, aktualność plików z `build_runner`, formatowanie, analiza), z jedną zmianą: testy uruchamia `tool/testy.sh` z [modułu 0.2](../00-start/02-projekt.md), czyli w maszynie wirtualnej i w Chrome. Zamiast paczki `.dmg` albo `.deb` jest build `build/web` i próba serwera na nim: skompilowany serwer, cztery zapytania przez `curl` i sprawdzenie nagłówków.

```bash
#!/bin/bash
# plik: tool/ci.sh
# Kontrola i build strony jednym poleceniem: lokalnie i w CI
# (.github/workflows/ci.yml). Uruchamiaj z katalogu projektu:
#   tool/ci.sh            kontrola, potem build
#   tool/ci.sh kontrola   generatory, formatowanie, analiza, testy (VM i Chrome)
#   tool/ci.sh build      build release do build/web i próba serwera na nim
set -euo pipefail

START=lib/m3_2/pwa.dart
TRYB=${1:-wszystko}
PORT=${PORT:-8001}

krok() { printf '\n== %s\n' "$1"; }

kontrola() {
  krok "Tłumaczenia"
  flutter gen-l10n
  krok "Pliki z build_runner aktualne"
  dart run build_runner build --only-check
  krok "Formatowanie"
  find lib test tool -name '*.dart' ! -name '*.g.dart' -print0 \
    | xargs -0 dart format --output=none --set-exit-if-changed
  krok "Analiza"
  flutter analyze
  krok "Testy"
  tool/testy.sh
}

# Pobiera adres z serwera i sprawdza nagłówek odpowiedzi.
sprawdz() {
  echo "$1: $2"
  naglowki=$(curl -sSfI "http://localhost:$PORT$1")
  grep -qi "^$2" <<< "$naglowki"
}

build() {
  krok "Build web"
  flutter build web -t "$START" --no-web-resources-cdn --web-content-hash \
    --no-wasm-dry-run
  krok "Serwer jako plik wykonywalny"
  dart compile exe tool/serwer.dart -o build/serwer
  krok "Próba serwera na buildzie"
  build/serwer build/web "$PORT" &
  trap 'kill $!' EXIT
  for _ in $(seq 20); do
    curl -s -o /dev/null "http://localhost:$PORT/" && break
    sleep 0.5
  done
  main=$(grep -o 'main\.dart\.[0-9a-f]\{8\}\.js' build/web/flutter_bootstrap.js)
  sprawdz /przepis/zupa-dyniowa 'content-type: text/html'
  sprawdz /przepis/zupa-dyniowa 'cache-control: no-cache'
  sprawdz "/$main" 'cache-control: public, max-age=31536000, immutable'
  sprawdz /canvaskit/chromium/canvaskit.wasm 'content-type: application/wasm'
}

case $TRYB in
  kontrola | build | wszystko) ;;
  *) echo "Użycie: tool/ci.sh [kontrola|build]" >&2; exit 2 ;;
esac

krok "Pakiety z pubspec.lock"
flutter pub get --enforce-lockfile

if [ "$TRYB" != build ]; then kontrola; fi
if [ "$TRYB" != kontrola ]; then build; fi
```

- **`trap 'kill $!' EXIT`** zatrzymuje serwer przy każdym wyjściu ze skryptu, także po nieudanym sprawdzeniu. `$!` to PID ostatniego procesu uruchomionego w tle.
- **`naglowki=$(…)` i `grep <<<`** zamiast `curl … | grep -q`: `grep -q` kończy się po pierwszym trafieniu, a `set -o pipefail` mógłby wtedy zgłosić błąd `curl`, któremu zamknięto potok.
- **`--no-wasm-dry-run`** wyłącza próbną kompilację do WebAssembly, którą `flutter build web` robi przy każdym buildzie JavaScript ([moduł 0.2](../00-start/02-projekt.md)); w CI to tylko strata czasu.

Workflow różni się od desktopowego jednym zadaniem na `ubuntu-24.04` zamiast macierzy maszyn i artefaktem z całym katalogiem `build/web`. Plik `.github/workflows/ci.yml`:

```yaml
# plik: .github/workflows/ci.yml
# Kontrola i build strony z przepisami. Zadanie uruchamia tool/ci.sh,
# ten sam skrypt co lokalnie, i zostawia build/web jako artefakt.
name: CI

on:
  push:
    branches: [main]
  pull_request:
  workflow_dispatch:

permissions:
  contents: read

concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true

jobs:
  web:
    runs-on: ubuntu-24.04
    timeout-minutes: 30
    steps:
      - uses: actions/checkout@v7
      - name: Flutter 3.50.2
        run: |
          git clone --depth 1 -b 3.50.2 https://github.com/flutter/flutter.git "$RUNNER_TEMP/flutter"
          echo "$RUNNER_TEMP/flutter/bin" >> "$GITHUB_PATH"
      - run: flutter --version
      - name: Kontrola
        run: tool/ci.sh kontrola
      - name: Build i próba serwera
        run: tool/ci.sh build
      - uses: actions/upload-artifact@v7
        with:
          name: strona-web
          path: build/web
          if-no-files-found: error
```


`actionlint` 1.7.12 i `shellcheck` nie zgłosiły uwag:

```console
$ nix-shell -p actionlint shellcheck --run "actionlint .github/workflows/ci.yml; shellcheck tool/ci.sh; echo kod \$?"
kod 0
```

Lokalnie cały skrypt przeszedł z kodem 0: testy w maszynie wirtualnej i w Chrome, build i próba serwera:

```console
$ tool/ci.sh
…
== Próba serwera na buildzie
Serwuję build/web na http://localhost:8001
…
/przepis/zupa-dyniowa: content-type: text/html
/przepis/zupa-dyniowa: cache-control: no-cache
/main.dart.4fdb0937.js: cache-control: public, max-age=31536000, immutable
/canvaskit/chromium/canvaskit.wasm: content-type: application/wasm
```

> **Przed pierwszym pushem:** workflow nie był uruchomiony na GitHubie. Testy w Chrome wymagają przeglądarki na maszynie `ubuntu-24.04`; według opisu obrazu w repozytorium `actions/runner-images` Google Chrome jest na niej zainstalowany, a `flutter test --platform chrome` szuka go sam. Potwierdzone są tylko polecenia skryptu (lokalnie) i składnia workflowu (`actionlint`).

## Ćwiczenia

### Ćwiczenie 1: Bez listy z pierwszej wizyty (Przewidź wynik)

Usuwasz z `zarejestrujSerwisWorker` linię z `postMessage`. Użytkownik otwiera stronę po raz pierwszy, czeka, aż się załaduje, traci sieć i przeładowuje stronę. Co zobaczy?

<details>
<summary>Odpowiedź</summary>

Błąd Chrome „This site can’t be reached” z kodem `ERR_FAILED`, a nie aplikację. Pierwsza wizyta nie przeszła przez service workera: strona pobrała wszystko, zanim go zarejestrowała. `clients.claim()` przejmuje stronę, ale tylko jej kolejne zapytania, a po starcie aplikacja niczego już nie pobierała. W tej próbie `caches.open('przepisy')` po pierwszej wizycie zawierało zero plików. Bez sieci nawigacja trafiła do `najpierwSiec`, `fetch` się nie udał, w pamięci nie było kopii, więc service worker zwrócił `Response.error()`. Z linią `postMessage` pamięć ma od razu trzynaście plików i to samo przeładowanie pokazuje aplikację.

</details>

### Ćwiczenie 2: Wszystko na rok (Znajdź błąd)

Ktoś uprościł serwer, żeby przeglądarka zawsze brała pliki z pamięci:

```
// Błąd: ten sam nagłówek dla każdego pliku.
'cache-control': 'public, max-age=31536000, immutable',
```

Wszystkie pliki mają przecież unikalne nazwy dzięki `--web-content-hash`. Co się stanie po wdrożeniu nowej wersji?

<details>
<summary>Odpowiedź</summary>

Użytkownicy, którzy już byli na stronie, nie dostaną nowej wersji. Skrót mają tylko pliki z `assets/` i `main.dart.<skrót>.js`, a nowy skrót zna tylko nowy `flutter_bootstrap.js`. Ten plik ma stałą nazwę, a przeglądarka trzyma go teraz rok i nie pyta o niego serwera. Próba z serwerem zmienionym tak jak wyżej i bez service workera: po wdrożeniu polskiego buildu i ponownym wejściu na stronę, a potem po przeładowaniu, strona dalej wczytywała `main.dart.4fdb0937.js` i była po angielsku. W dzienniku serwera nie było zapytania o `flutter_bootstrap.js`, mimo że Chrome pytał o `/` (odpowiedź 304). Stary program działał tylko dlatego, że był jeszcze w pamięci przeglądarki; gdyby przeglądarka go usunęła, stary bootstrap poprosiłby o plik, którego na serwerze już nie ma. Rok mogą dostać tylko nazwy ze skrótem; `index.html`, `flutter_bootstrap.js` i pliki bez skrótu potrzebują `no-cache`.

</details>

### Ćwiczenie 3: Karta otwarta od tygodnia (Pytanie)

Użytkownik trzyma kartę z aplikacją otwartą od tygodnia, a w tym czasie wyszły dwie nowe wersje. Service worker z sekcji 5 nie pomoże: nowa wersja przychodzi dopiero przy nawigacji. Jak aplikacja może sama zauważyć, że jest nowsza wersja, i zaproponować przeładowanie? Który plik z sekcji 1 się do tego nadaje?

<details>
<summary>Odpowiedź</summary>

`version.json`. Flutter zapisuje w nim `build_number` z `--build-number` albo z części po `+` w polu `version` w `pubspec.yaml` (`createVersionFile` w `build_system/targets/web.dart`). Ta sama wartość trafia do programu jako stała `appBuildNumber` z `package:flutter/services.dart`: `flutter_tools` przekazuje ją kompilatorowi jako `--dart-define=FLUTTER_BUILD_NUMBER` (`flutter_command.dart`). Aplikacja może co jakiś czas pobrać `version.json` i porównać `build_number` z `appBuildNumber`. Gdy się różnią, pokazuje komunikat z przyciskiem przeładowania. Serwer z sekcji 4 oddaje `version.json` z `no-cache`, więc przeglądarka zawsze zapyta o aktualną wersję, a service worker z sekcji 5 przepuszcza go strategią „najpierw sieć”. Opis mechanizmu wynika ze źródeł `flutter_tools`; przykład tego modułu go nie implementuje.

</details>

## Ściągawka

| Pojęcie / API | Co robi / kiedy |
|---|---|
| `flutter_service_worker.js` | w 3.50 tylko wyrejestrowuje stare service workery Fluttera |
| `--pwa-strategy`, `serviceWorkerSettings` | przestarzałe; nie używaj |
| `manifest.json` | nazwa, ikony, kolory, `start_url`, `display: standalone`; potrzebna zwykła ikona ≥ 144 px |
| `Page.getInstallabilityErrors` | DevTools: lista przeszkód w instalacji; pusta = można instalować |
| `--web-content-hash` | skrót w nazwach `main.dart.js` i `assets/`, plik `precache_manifest.json`; bez odroczonych importów |
| `Cache-Control` | skrót w nazwie: `public, max-age=31536000, immutable`; reszta: `no-cache` |
| `createStaticHandler` | pliki z katalogu, typ z pakietu `mime`, `ETag`, 304 |
| `Pipeline`, `Middleware` | składanie handlerów `shelf`; `Response.change` zmienia nagłówki i treść |
| `autoCompress` | nie działa z `shelf_static` (ustawiony `Content-Length`); gzip w middleware |
| CSP dla Fluttera | `script-src 'self' 'wasm-unsafe-eval'`, `style-src 'self' 'unsafe-inline'` |
| `dart compile exe` | serwer jako jeden plik wykonywalny |
| service worker | `fetch` przechwytuje zapytania; nawigacja i pliki bez skrótu najpierw z sieci, pliki ze skrótem z pamięci |
| `setOfflineMode` w Puppeteerze | nie odcina service workera |
| `tool/ci.sh` | kontrola (z testami w Chrome), build, próba serwera |

## Podsumowanie

1. Flutter 3.50 nie daje już service workera do pracy bez sieci: `flutter_service_worker.js` tylko usuwa stare rejestracje, a `--pwa-strategy` jest przestarzałe. Do instalacji w Chrome potrzebny jest manifest z nazwą, `start_url`, trybem `standalone` i zwykłą ikoną co najmniej 144 px.
2. Wartości w `manifest.json` i `index.html` są kopiami tekstów z ARB i kolorów motywu, a test pilnuje, żeby się zgadzały.
3. `--web-content-hash` pozwala trzymać program i zasoby rok w pamięci przeglądarki. `index.html`, `flutter_bootstrap.js` i pliki bez skrótu muszą dostać `no-cache`, inaczej użytkownicy utkną na starej wersji.
4. Serwer na `shelf` i `shelf_static` obsługuje adresy aplikacji, pamięć podręczną, gzip, CSP oraz COOP i COEP. Pierwsza wizyta przesłała 3,1 MB zamiast 8,7 MB, a przeładowanie 3 kB.
5. Własny service worker ze strategią „najpierw sieć” dla nawigacji i „najpierw pamięć” dla plików ze skrótem uruchamia aplikację i linki bezpośrednie bez sieci, a po wdrożeniu daje nową wersję przy pierwszym przeładowaniu. Testując pracę bez sieci, odetnij też service workera, nie tylko kartę.

<!-- nawigacja -->

---

**Poprzedni moduł:** [3.1 Rozmiar i start](01-rozmiar-i-start.md) · **Następny moduł:** [4.1 Tablica w przeglądarce](../04-projekt/01-tablica-w-przegladarce.md) · [Spis treści](../../README.md#część-5-flutter-w-przeglądarce)
