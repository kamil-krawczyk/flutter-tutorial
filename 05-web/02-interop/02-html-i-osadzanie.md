---
id: "2.2"
title: "Elementy HTML i Flutter osadzony w stronie"
difficulty: "advanced"
section: "02-interop"
prerequisites:
  - "JavaScript z Darta: dart:js_interop i package:web"
---

# 2.2 Elementy HTML i Flutter osadzony w stronie

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** [JavaScript z Darta: dart:js_interop i package:web](01-js-interop.md)
- **Cele nauki:**
  1. Wstawić element HTML do drzewa widgetów: `HtmlElementView.fromTagName` i fabryka z `registerViewFactory`
  2. Rozumieć koszt takiego elementu: podział płótna na warstwy, `isVisible` i kliknięcia, które trafiają w element HTML zamiast we Fluttera
  3. Osadzić aplikację w jednym elemencie istniejącej strony (`hostElement`) i w kilku naraz (`multiViewEnabled`, `addView`, `runWidget`)
  4. Przekazywać dane między stroną a Flutterem: `initialData`, atrybut `data-*` i zdarzenia `CustomEvent`
  5. Testować te elementy: sam widget w maszynie wirtualnej, połączenie ze stroną w Chrome

---

Ten moduł działa w dwie strony. Najpierw element HTML trafia do aplikacji Fluttera: strona z przepisami pokazuje film z gotowania w zwykłym elemencie `<video>`, z kontrolkami przeglądarki, a nad filmem leży przycisk Fluttera. Potem Flutter trafia do strony HTML: istniejąca strona przepisu dostaje kalkulator porcji napisany we Flutterze, który zajmuje jeden prostokąt w środku tekstu i przelicza składniki w HTML-u obok.

Oba kierunki mają swoje koszty i pułapki, których nie widać w kodzie, tylko w przeglądarce. Każdą z nich zmierzysz w Chrome.

Przykładem jest przycisk nad filmem: w kodzie to zwykły `Stack`, a w przeglądarce kliknięcie w przycisk trafia w element HTML pod nim i nic się nie dzieje. Z kolei każdy element HTML, nad którym Flutter coś rysuje, dzieli płótno na warstwy, więc pomysł sprawdzony na jednym filmie może źle znieść długą listę.

## 1. Element HTML w drzewie widgetów

Flutter na webie rysuje wszystko na płótnie (moduł [0.1](../00-start/01-w-pigulce.md)). Niektórych rzeczy nie warto rysować od nowa, bo przeglądarka ma je gotowe: odtwarzacz filmu, ramkę z inną stroną (`<iframe>`, np. mapa albo film z serwisu wideo), link z prawdziwym `href`. Do tego służy `HtmlElementView`: widget, który zajmuje miejsce w układzie jak każdy inny, a w tym miejscu przeglądarka pokazuje element HTML. Ten sam mechanizm stoi za widgetem `Link` z [modułu 1.2](../01-przegladarka/02-adres.md#link-nowa-karta-i-menu-linku).

Element tworzysz na dwa sposoby:

| Sposób | Kiedy |
|---|---|
| `HtmlElementView.fromTagName(tagName: 'video', onElementCreated: …)` | jeden element znanego typu; ustawiasz go w `onElementCreated` |
| `platformViewRegistry.registerViewFactory('typ', fabryka)` + `HtmlElementView(viewType: 'typ')` | fabryka buduje element sama, może dostać parametry (`creationParams`); ćwiczenie 1 |

`fromTagName` to skrót do drugiego sposobu. W `_html_element_view_web.dart` wybiera jedną z dwóch fabryk, które silnik rejestruje sam, i przekazuje jej nazwę znacznika:

```dart zrodlo
    return HtmlElementView(
      key: key,
      viewType: isVisible
          ? ui_web.PlatformViewRegistry.defaultVisibleViewType
          : ui_web.PlatformViewRegistry.defaultInvisibleViewType,
      onPlatformViewCreated: _createPlatformViewCallbackForElementCallback(onElementCreated),
      creationParams: <dynamic, dynamic>{'tagName': tagName},
      hitTestBehavior: hitTestBehavior,
    );
```

`platformViewRegistry` i reszta API silnika dla aplikacji jest w bibliotece `dart:ui_web`, a nie w `dart:ui`. Importuj ją z prefiksem: `import 'dart:ui_web' as ui_web;`.

## 2. Film w elemencie `<video>`

### Plik filmu w zasobach

Film to zwykły zasób aplikacji, tak jak obrazki w [podstawach 2.2](../../01-podstawy/02-wyglad/02-zasoby.md). Nada się dowolny krótki plik WebM. Ten w przykładzie to sześć sekund planszy testowej (640×360, VP9, bez dźwięku, 109 524 bajty) z `ffmpeg`:

```console
$ ffmpeg -f lavfi -i testsrc2=size=640x360:rate=25 -t 6 -c:v libvpx-vp9 -b:v 150k -pix_fmt yuv420p -an assets/wideo/zupa-dyniowa.webm
```

Zapisz plik w `assets/wideo/` i dopisz katalog do `pubspec.yaml`:

```diff
 flutter:
   generate: true
   uses-material-design: true
+  assets:
+    - assets/wideo/
```

Element `<video>` potrzebuje adresu pliku, a nie nazwy zasobu. Adres zwraca `ui_web.assetManager.getAssetUrl`. W buildzie zasoby leżą w katalogu `assets/`, więc dla filmu z `assets/wideo/` funkcja zwraca adres względny `assets/assets/wideo/zupa-dyniowa.webm`, który przeglądarka liczy od `<base href>` strony; w Chrome `video.src` kończył się na `/assets/assets/wideo/zupa-dyniowa.webm`. Nie składaj adresu ręcznie: `getAssetUrl` (`asset_manager.dart`) uwzględnia też `assetBase` z konfiguracji silnika i nazwy plików z hashem treści.

### Widget z filmem

`onElementCreated` dostaje element jako `JSObject`. Rzutowanie na `web.HTMLVideoElement` niczego nie sprawdza (typ rozszerzenia z [modułu 2.1](01-js-interop.md#jak-to-działa-typ-rozszerzenia-nad-obiektem-js)), ale daje dostęp do właściwości filmu. Element wypełnia cały prostokąt widgetu dzięki `width` i `height` 100%; rozmiar prostokąta ustala układ Fluttera:

```dart nocheck
class Film extends StatelessWidget {
  const Film({super.key});

  @override
  Widget build(BuildContext context) {
    return HtmlElementView.fromTagName(
      tagName: 'video',
      onElementCreated: (element) {
        final video = element as web.HTMLVideoElement;
        video
          ..src = ui_web.assetManager.getAssetUrl(zasobFilmu)
          ..controls = true
          ..style.width = '100%'
          ..style.height = '100%';
      },
    );
  }
}
```

Dokumentacja `fromTagName` (`platform_view.dart`) mówi, kiedy `onElementCreated` jest wołane:

```dart zrodlo
  /// [onElementCreated] is called when the DOM element is created. It can be
  /// used by the app to customize the element by adding attributes and styles.
  /// This method is called *before* the element is attached to the DOM.
```

Element nie jest jeszcze w dokumencie, więc nie zmierzysz w tym miejscu jego rozmiaru ani nie znajdziesz go przez `document.querySelector`. Do ustawiania atrybutów i słuchaczy to wystarcza.

### Gdzie element ląduje w DOM

W Chrome element `<video>` jest w zwykłym DOM strony, w elemencie `<flt-platform-view>`. Płótna Fluttera leżą w shadow DOM elementu `<flt-glass-pane>`, a w miejscu filmu scena silnika ma tylko `<flt-platform-view-slot>`, przez który przeglądarka pokazuje element z zewnątrz. Dlatego `document.querySelectorAll('canvas')` na takiej stronie zwraca 0, a `document.querySelectorAll('flt-platform-view, video')` zwraca 2.

## 3. Warstwy płótna i kliknięcia

### Ile kosztuje element HTML

Element HTML może mieć coś Fluttera pod sobą i coś nad sobą. Silnik dzieli wtedy rysowanie na płótno pod elementem i płótno nad nim. Dokumentacja `HtmlElementView` nazywa każdy taki podział **nakładką** (overlay):

```dart zrodlo
/// In the Flutter web engine, each of these _splits of the canvas to sandwich
/// HTML content in between_ is referred to as an **overlay**.
///
/// Each _overlay_ present in a scene has implications both in memory and
/// execution performance, and it is best to minimize their amount; browsers
/// support a limited number of _overlays_ on a single scene at a given time.
```

W Chrome widać to w shadow DOM `<flt-glass-pane>`. Ekran z samym filmem i przyciskiem pod nim (w buildzie JavaScript) miał jedno płótno: przycisk nie zachodzi na film, więc trafia na płótno pod filmem. Po dodaniu przycisku Fluttera w rogu filmu scena miała kolejno `<flt-canvas-container>`, `<flt-platform-view-slot>` i drugi `<flt-canvas-container>`, czyli dwa płótna. Jeden film to niewiele, ale przy liście filmów, z czymś Fluttera nad każdym, liczba płócien rośnie z każdym widocznym elementem. Silnik ogranicza ją domyślnie do ośmiu (`canvasKitMaximumSurfaces` w konfiguracji). Powyżej limitu łączy rysunki z kilku płócien w jedno, więc treść Fluttera, która miała leżeć pod elementem HTML, może znaleźć się nad nim (`_modifyCompositionForMaxCanvases` w `platform_views/embedder.dart`; wynika to z kodu silnika, przykłady modułu tego limitu nie przekraczają).

### Gdzie trafia kliknięcie

Płótna Fluttera nie łapią myszy. Mają `pointer-events: none` (`getComputedStyle` w Chrome), a slot elementu HTML ma `auto`. Silnik dostaje zdarzenia wskaźnika dopiero wtedy, gdy wypłyną w górę drzewa DOM do jego elementu. Skutki widać w próbie z filmem i przyciskiem Fluttera nad nim:

| Kliknięcie | Co dostał element `<video>` | Co dostał Flutter |
|---|---|---|
| w środek filmu, który jest owinięty w `GestureDetector` | `click`, film rusza | nic: `onTap` się nie wywołał |
| w przycisk Fluttera nad filmem | `click`, film rusza | `onPressed` przycisku |
| w przycisk Fluttera z osłoną (niżej) | nic, film stoi | `onPressed` przycisku |

Druga linia to pułapka: użytkownik dodaje przepis do ulubionych, a film zaczyna grać. `document.elementFromPoint` w miejscu przycisku zwraca `VIDEO`, bo płótno nad filmem jest dla myszy przezroczyste. Dokumentacja opisuje oba problemy i dwa wyjścia:

```dart zrodlo
/// In order for the `HtmlElementView` contents to be interactive, they're allowed
/// to handle `pointer-events`. This may result in Flutter missing some events
/// because they've been handled by the `HtmlElementView`, and not seen by
/// Flutter.
///
/// [`package:pointer_interceptor`](https://pub.dev/packages/pointer_interceptor)
/// may help in some cases where Flutter content needs to be overlaid on top of
/// an `HtmlElementView`. Alternatively, the `pointer-events: none` property can
/// be set `onElementCreated`; but that will prevent **ALL** interactions with
/// the underlying HTML content.
```

`pointer-events: none` na filmie wyłączyłoby jego kontrolki, więc odpada. Pakiet `pointer_interceptor` robi to, co osłona niżej; tu piszesz ją sam, żeby było widać mechanizm.

### Osłona

Osłona to drugi `HtmlElementView`: pusty `<div>` pod przyciskiem, w tym samym prostokącie. Leży nad filmem, więc kliknięcie trafia w niego, a nie w film. Pusty `div` nie łapie zdarzenia na własność, więc zdarzenie wypływa do silnika i Flutter obsługuje przycisk jak zwykle. `isVisible: false` mówi silnikowi, że element nic nie rysuje:

```dart zrodlo
/// In general, `isVisible` should be left to its default value of `true`, but
/// in some `HtmlElementView`s (like the `pointer_interceptor` or `Link` widget),
/// it can be set to `false`, so the engine doesn't _waste_ an overlay to render
/// Flutter content on top of views that don't paint any pixels.
```

W Chrome scena z osłoną miała dwa sloty (film i osłona) i nadal dwa płótna, a nie trzy:

```dart nocheck
class Oslona extends StatelessWidget {
  const Oslona({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: HtmlElementView.fromTagName(tagName: 'div', isVisible: false),
        ),
        child,
      ],
    );
  }
}
```

### Ekran z filmem

Ekran składa film i przycisk „Dodaj do ulubionych” w `Stack`. Przełącznik pod filmem włącza i wyłącza osłonę, żeby obie wersje dało się porównać w przeglądarce. Stan ekranu jest lokalny (`setState`), tak jak w [podstawach 1.4](../../01-podstawy/01-widgety/04-stan-widgetu.md):

```dart nocheck
                child: Stack(
                  children: [
                    const Positioned.fill(child: Film()),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: _oslona ? Oslona(child: przycisk) : przycisk,
                    ),
                  ],
                ),
```

Dopisz do `lib/l10n/app_pl.arb` klucze całego modułu:

```json
  "osadzanieFilmTytul": "Film z przepisu",
  "@osadzanieFilmTytul": {"description": "Tytuł ekranu z filmem w elemencie <video> (moduł 2.2)"},
  "osadzanieUlubione": "Dodaj do ulubionych",
  "@osadzanieUlubione": {"description": "Podpowiedź przycisku Fluttera leżącego nad filmem (moduł 2.2)"},
  "osadzanieOslona": "Osłona pod przyciskiem",
  "@osadzanieOslona": {"description": "Przełącznik niewidocznego elementu HTML pod przyciskiem nad filmem (moduł 2.2)"},
  "osadzaniePorcje": "{liczba, plural, =1{1 porcja} few{{liczba} porcje} many{{liczba} porcji} other{{liczba} porcji}}",
  "@osadzaniePorcje": {"description": "Liczba porcji w kalkulatorze osadzonym w stronie (moduł 2.2)", "placeholders": {"liczba": {"type": "int"}}},
  "osadzanieMniej": "Mniej porcji",
  "@osadzanieMniej": {"description": "Podpowiedź przycisku zmniejszającego liczbę porcji (moduł 2.2)"},
  "osadzanieWiecej": "Więcej porcji",
  "@osadzanieWiecej": {"description": "Podpowiedź przycisku zwiększającego liczbę porcji (moduł 2.2)"}
```

i do `lib/l10n/app_en.arb`:

```json
  "osadzanieFilmTytul": "Recipe video",
  "osadzanieUlubione": "Add to favourites",
  "osadzanieOslona": "Shield under the button",
  "osadzaniePorcje": "{liczba, plural, =1{1 serving} other{{liczba} servings}}",
  "osadzanieMniej": "Fewer servings",
  "osadzanieWiecej": "More servings"
```

<details><summary>Pełny plik: <code>lib/m2_2/wideo.dart</code> (110 linii)</summary>

```dart
// plik: lib/m2_2/wideo.dart
import 'dart:ui_web' as ui_web;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../wspolne/aplikacja.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranFilmu())));
}

/// Film z zasobów aplikacji (pubspec.yaml, sekcja assets).
const zasobFilmu = 'assets/wideo/zupa-dyniowa.webm';

/// Element <video> z kontrolkami przeglądarki.
class Film extends StatelessWidget {
  const Film({super.key});

  @override
  Widget build(BuildContext context) {
    return HtmlElementView.fromTagName(
      tagName: 'video',
      onElementCreated: (element) {
        final video = element as web.HTMLVideoElement;
        video
          ..src = ui_web.assetManager.getAssetUrl(zasobFilmu)
          ..controls = true
          ..style.width = '100%'
          ..style.height = '100%';
      },
    );
  }
}

/// Niewidoczny element HTML pod widżetem Fluttera, który leży nad innym
/// elementem HTML. Kliknięcie trafia w osłonę, a nie w element pod spodem.
class Oslona extends StatelessWidget {
  const Oslona({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: HtmlElementView.fromTagName(tagName: 'div', isVisible: false),
        ),
        child,
      ],
    );
  }
}

/// Film z przyciskiem Fluttera w rogu i przełącznikiem osłony.
class EkranFilmu extends StatefulWidget {
  const EkranFilmu({super.key});

  @override
  State<EkranFilmu> createState() => _EkranFilmuState();
}

class _EkranFilmuState extends State<EkranFilmu> {
  var _ulubiony = false;
  var _oslona = true;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final przycisk = IconButton.filledTonal(
      tooltip: l10n.osadzanieUlubione,
      isSelected: _ulubiony,
      icon: const Icon(Icons.favorite_border),
      selectedIcon: const Icon(Icons.favorite),
      onPressed: () => setState(() => _ulubiony = !_ulubiony),
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.osadzanieFilmTytul)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  children: [
                    const Positioned.fill(child: Film()),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: _oslona ? Oslona(child: przycisk) : przycisk,
                    ),
                  ],
                ),
              ),
              SwitchListTile(
                title: Text(l10n.osadzanieOslona),
                value: _oslona,
                onChanged: (wartosc) => setState(() => _oslona = wartosc),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```

</details>

```console
$ flutter run -d chrome -t lib/m2_2/wideo.dart
```

![Film w elemencie video z kontrolkami przeglądarki, w prawym górnym rogu zaznaczony przycisk serca Fluttera, pod filmem przełącznik osłony](img/m2_2_film.png)

Zrzut zrobiono po kliknięciu serca z włączoną osłoną: serce jest zaznaczone, a film stoi na 0:00 (`video.paused` w Chrome: `true`). Po wyłączeniu osłony to samo kliknięcie uruchomiło film (`paused`: `false`), a `elementFromPoint` w miejscu serca zwracał `VIDEO` zamiast `DIV`. Kontrolki filmu są widoczne, bo kursor stał nad filmem.

> **Pułapka:** `GestureDetector` wokół `HtmlElementView` niczego nie łapie, gdy element obsługuje kliknięcia sam, jak `<video>` z kontrolkami. Reakcję na kliknięcie w element HTML podłącz w `onElementCreated` słuchaczem zdarzeń DOM (`addEventListener('click', …)`), tak jak w [module 2.1](01-js-interop.md).

## 4. Flutter w jednym elemencie strony

Teraz odwrotnie. Strona przepisu jest zwykłym dokumentem HTML: nagłówek, akapit, lista składników. W środku ma kalkulator porcji, który jest aplikacją Fluttera. Flutter dostaje jeden element strony i rysuje tylko w nim; resztę strony przeglądarka pokazuje jak zawsze, z zaznaczaniem tekstu, wyszukiwaniem i czytnikiem ekranu.

### Konfiguracja silnika: `hostElement`

Element wskazuje opcja `hostElement` w konfiguracji silnika (`configuration.dart`):

```dart zrodlo
  /// Returns the [hostElement] in which the Flutter Application is supposed
  /// to render, or `null` if the user hasn't specified anything.
  DomElement? get hostElement => _configuration?.hostElement;
```

Konfigurację dostaje `_flutter.loader.load` w `web/flutter_bootstrap.js`. Ten plik jest wspólny dla całego projektu, a wszystkie wcześniejsze przykłady mają nadal działać na pełnej stronie z `index.html`. Dlatego bootstrap nie wpisuje `hostElement` na sztywno. Czyta opcjonalny obiekt `window.osadzenie`, który strona może ustawić przed nim: `config` dokleja do konfiguracji, a `poStarcie` dostaje obiekt aplikacji (przyda się w sekcji 5). `index.html` tego obiektu nie ustawia, więc dla niego konfiguracja jest taka jak wcześniej.

Do uruchomienia aplikacji służy `onEntrypointLoaded`, czyli ręczna wersja tego, co loader robi sam (`entrypoint_loader.js`):

```js zrodlo
    onEntrypointLoaded ??= (engineInitializer) => {
      engineInitializer.initializeEngine(config).then((appRunner) => appRunner.runApp())
```

Ręczna wersja jest potrzebna, bo tylko w niej widać wynik `runApp()`, czyli obiekt aplikacji. Konfigurację trzeba wtedy przekazać do `initializeEngine` samemu: loader podaje ją tylko w swojej domyślnej funkcji.

```diff
 // który ta przeglądarka obsłuży.
 const renderer = new URLSearchParams(window.location.search).get('renderer');
 
+// Strona, która osadza aplikację (moduł 2.2), może przed tym skryptem
+// ustawić window.osadzenie = { config: {...}, poStarcie(app) {...} }.
+// index.html tego nie robi, więc dla niego nic się nie zmienia.
+const osadzenie = window.osadzenie ?? {};
+const config = {
+  renderer: renderer ?? undefined,
+  // Konsola wyjaśni, dlaczego loader pominął wcześniejsze warianty.
+  verboseBuildSelection: true,
+  ...osadzenie.config,
+};
+
 _flutter.loader.load({
-  config: {
-    renderer: renderer ?? undefined,
-    // Konsola wyjaśni, dlaczego loader pominął wcześniejsze warianty.
-    verboseBuildSelection: true,
+  config,
+  onEntrypointLoaded: async (engineInitializer) => {
+    const appRunner = await engineInitializer.initializeEngine(config);
+    const app = await appRunner.runApp();
+    osadzenie.poStarcie?.(app);
   },
 });
```

<details><summary>Pełny plik po zmianach: <code>web/flutter_bootstrap.js</code> (29 linii)</summary>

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

// Strona, która osadza aplikację (moduł 2.2), może przed tym skryptem
// ustawić window.osadzenie = { config: {...}, poStarcie(app) {...} }.
// index.html tego nie robi, więc dla niego nic się nie zmienia.
const osadzenie = window.osadzenie ?? {};
const config = {
  renderer: renderer ?? undefined,
  // Konsola wyjaśni, dlaczego loader pominął wcześniejsze warianty.
  verboseBuildSelection: true,
  ...osadzenie.config,
};

_flutter.loader.load({
  config,
  onEntrypointLoaded: async (engineInitializer) => {
    const appRunner = await engineInitializer.initializeEngine(config);
    const app = await appRunner.runApp();
    osadzenie.poStarcie?.(app);
  },
});
```

</details>

Po tej zmianie przykład z [modułu 2.1](01-js-interop.md) zbudowany do JavaScriptu startuje w Chrome jak wcześniej, na całej stronie i z `window.kuchnia`. Ten bootstrap działa też w `flutter run` (debug, DDC): strona osadzająca z sekcji niżej, otwarta z serwera `flutter run -d web-server`, pokazała kalkulator w swoim elemencie.

### Strona przepisu

Strona osadzająca to nowy plik w `web/`. `flutter build web` kopiuje go do wyniku bez zmian, tak jak `kuchnia.js`, więc `index.html` zostaje nietknięty. Od trzech rzeczy zależy, czy osadzenie zadziała:

- Element `#kalkulator` ma wysokość z CSS. Flutter wypełnia element, a nie ustala jego rozmiaru; w Chrome widok miał dokładnie 640×64 pikseli, czyli rozmiar elementu.
- Skrypt, który ustawia `window.osadzenie`, stoi na końcu `<body>`, po `#kalkulator`. `hostElement` to element DOM, więc musi już istnieć.
- Strona nie ma `<base href>`. Ścieżki `flutter_bootstrap.js` i zasobów są względne wobec samej strony, która leży obok `index.html`.

Atrybut `data-porcje` to dane startowe dla Fluttera. Zdarzenie `porcje` to odpowiedź Fluttera: strona przelicza ilości w liście. Ilości w `data-ilosc` są podane na 4 porcje:

```html
<!-- plik: web/przepis.html -->
<!DOCTYPE html>
<html lang="pl">
<head>
  <meta charset="UTF-8">
  <link rel="icon" type="image/png" href="favicon.png">
  <title>Zupa dyniowa – przepis</title>
  <!-- Zwykła strona HTML (moduł 2.2). Flutter zajmuje tylko #kalkulator,
       więc ten element musi mieć wysokość. -->
  <style>
    body { font-family: system-ui, sans-serif; max-width: 40rem; margin: 2rem auto; padding: 0 1rem; }
    #kalkulator { height: 64px; }
  </style>
</head>
<body>
  <h1>Zupa dyniowa</h1>
  <p>Ten tekst i lista składników to zwykły HTML. Licznik porcji to
    aplikacja Fluttera osadzona w jednym elemencie strony.</p>
  <div id="kalkulator" data-porcje="4"></div>
  <h2>Składniki</h2>
  <ul id="skladniki">
    <li><span data-ilosc="1">1</span> kg dyni</li>
    <li><span data-ilosc="1">1</span> cebula</li>
    <li><span data-ilosc="2">2</span> marchewki</li>
    <li><span data-ilosc="1">1</span> l bulionu</li>
  </ul>
  <script>
    const kalkulator = document.querySelector('#kalkulator');

    // Flutter → strona: aplikacja wysyła zdarzenie „porcje” z liczbą w detail.
    // data-ilosc to ilość na 4 porcje.
    kalkulator.addEventListener('porcje', (zdarzenie) => {
      for (const ilosc of document.querySelectorAll('[data-ilosc]')) {
        const wartosc = ilosc.dataset.ilosc * zdarzenie.detail / 4;
        ilosc.textContent = wartosc.toLocaleString('pl', { maximumFractionDigits: 2 });
      }
    });

    // Konfiguracja dla flutter_bootstrap.js: rysuj w #kalkulator.
    window.osadzenie = { config: { hostElement: kalkulator } };
  </script>
  <script src="flutter_bootstrap.js" async></script>
</body>
</html>
```

> **Pułapka:** atrybut nazwany `data-na-4` i odczytany przez `dataset.na4` daje na liście „NaN kg dyni”. `dataset` zamienia na wielką literę tylko małą literę po myślniku, więc `data-na-4` to w JavaScripcie `dataset['na-4']`, a `dataset.na4` jest `undefined`. Nazwy atrybutów `data-*` pisz bez cyfr po myślniku.

### Widok i element strony w Darcie

Dart widzi element strony przez `ui_web.views.getHostElement(viewId)`, gdzie `viewId` to numer widoku Fluttera (`View.of(context).viewId` albo `implicitView.viewId`). Dokumentacja ostrzega, żeby nie mylić go z numerem elementu HTML w `HtmlElementView`:

```dart zrodlo
/// **Important:** `FlutterView.viewId` and the `viewId` parameter passed to
/// the `viewFactory` identify **different objects**:
```

Licznik porcji to zwykły widget, który nie wie nic o stronie: dostaje liczbę i funkcję wołaną przy zmianie. Dzięki temu testujesz go w maszynie wirtualnej. Całe połączenie ze stroną jest w `KalkulatorNaStronie`:

- liczba na start: `initialData` widoku (sekcja 5), a bez niej atrybut `data-porcje`;
- Flutter → strona: `CustomEvent('porcje')` z liczbą w `detail`, wysłany na elemencie widoku;
- strona → Flutter: słuchacz zdarzenia `ustaw-porcje` na tym samym elemencie. Funkcja JS słuchacza powstaje raz, w `initState`, żeby `removeEventListener` w `dispose` dostał tę samą funkcję (ćwiczenie 1 z [modułu 2.1](01-js-interop.md#ćwiczenie-1-dwa-razy-tojs-przewidź-wynik)).

```dart nocheck
  @override
  void initState() {
    super.initState();
    _host = ui_web.views.getHostElement(widget.viewId)! as web.HTMLElement;
    _porcje = _porcjeNaStart();
    _sluchacz = _ustawZeStrony.toJS;
    _host.addEventListener('ustaw-porcje', _sluchacz);
  }
```

Zdarzenie dla strony ma `bubbles: true`, więc strona może słuchać go też wyżej, np. na `document`. Liczba przechodzi jako `JSNumber` (`porcje.toJS`), a w drugą stronę `detail.dartify()` daje `num`: w dart2js liczby całkowite JS to `int`, w dart2wasm `double`, dlatego wzorzec sprawdza `num` i woła `toInt()`:

```dart nocheck
  /// Strona → Flutter: zdarzenie „ustaw-porcje” na elemencie widoku.
  void _ustawZeStrony(web.CustomEvent zdarzenie) {
    if (zdarzenie.detail.dartify() case final num porcje) {
      _zmien(porcje.toInt());
    }
  }

  /// Flutter → strona: zdarzenie „porcje”, które wypływa w górę drzewa.
  void _zmien(int porcje) {
    setState(() => _porcje = porcje);
    _host.dispatchEvent(
      web.CustomEvent(
        'porcje',
        web.CustomEventInit(detail: porcje.toJS, bubbles: true),
      ),
    );
  }
```

Liczba ze strony nie przechodzi żadnej kontroli zakresu: `detail: 100` ustawi 100 porcji, choć przyciski licznika kończą się na 12. Zdarzenie może wysłać każdy skrypt na stronie, więc w prawdziwym komponencie sprawdzaj takie dane jak każde wejście z zewnątrz.

Parametr słuchacza ma typ `web.CustomEvent`, a nie `web.Event`. Funkcja Darta zamieniana przez `toJS` może mieć parametry typów JS, a typ rozszerzenia jest takim typem.

### Tytuł karty należy do strony

Osadzona aplikacja nie powinna zmieniać `<title>` strony. `WidgetsApp` na webie pomija widget `Title`, gdy nie ma ani `title`, ani `onGenerateTitle` (`app.dart`):

```dart zrodlo
    } else if (widget.title == null && kIsWeb) {
      // Updating the <title /> element in the DOM is problematic in embedded
      // and multiview modes as title should be managed by host apps.
      // Refer to https://github.com/flutter/flutter/pull/152003 for more info.
      title = null;
```

> **Pułapka:** `MaterialApp` ma domyślnie `title = ''`, a nie `null`. Bez jawnego `title: null` osadzony kalkulator wyczyścił tytuł strony przepisu: w Chrome `document.title` było pustym napisem zamiast „Zupa dyniowa – przepis”. Dlatego `KalkulatorNaStronie` buduje własny `MaterialApp` z `title: null`, a nie `AplikacjaPrzykladu`, która ustawia tytuł przez `onGenerateTitle`.

Pełny plik z trybem wielu widoków omówionym w następnej sekcji:

<details><summary>Pełny plik: <code>lib/m2_2/osadzanie.dart</code> (152 linie)</summary>

```dart
// plik: lib/m2_2/osadzanie.dart
import 'dart:js_interop';
import 'dart:ui' show FlutterView;
import 'dart:ui_web' as ui_web;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/wybor_jezyka.dart';
import 'licznik_porcji.dart';

void main() {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final widok = binding.platformDispatcher.implicitView;
  if (widok != null) {
    // Jeden widok: cała strona albo element z config.hostElement.
    runApp(ProviderScope(child: KalkulatorNaStronie(viewId: widok.viewId)));
  } else {
    // multiViewEnabled: widoki dodaje strona przez app.addView(…).
    runWidget(
      ProviderScope(
        child: WszystkieWidoki(
          budujWidok: (widok) => KalkulatorNaStronie(viewId: widok.viewId),
        ),
      ),
    );
  }
}

/// Po jednym [View] dla każdego widoku, który strona dodała.
class WszystkieWidoki extends StatefulWidget {
  const WszystkieWidoki({super.key, required this.budujWidok});

  final Widget Function(FlutterView widok) budujWidok;

  @override
  State<WszystkieWidoki> createState() => _WszystkieWidokiState();
}

class _WszystkieWidokiState extends State<WszystkieWidoki>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Silnik zgłasza tu także dodanie i usunięcie widoku.
  @override
  void didChangeMetrics() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final widoki = WidgetsBinding.instance.platformDispatcher.views;
    return ViewCollection(
      views: [
        for (final widok in widoki)
          View(
            key: ValueKey(widok.viewId),
            view: widok,
            child: widget.budujWidok(widok),
          ),
      ],
    );
  }
}

/// Licznik porcji połączony z elementem strony, w którym siedzi widok.
class KalkulatorNaStronie extends StatefulWidget {
  const KalkulatorNaStronie({super.key, required this.viewId});

  final int viewId;

  @override
  State<KalkulatorNaStronie> createState() => _KalkulatorNaStronieState();
}

class _KalkulatorNaStronieState extends State<KalkulatorNaStronie> {
  late final web.HTMLElement _host;
  late final JSFunction _sluchacz;
  late int _porcje;

  @override
  void initState() {
    super.initState();
    _host = ui_web.views.getHostElement(widget.viewId)! as web.HTMLElement;
    _porcje = _porcjeNaStart();
    _sluchacz = _ustawZeStrony.toJS;
    _host.addEventListener('ustaw-porcje', _sluchacz);
  }

  @override
  void dispose() {
    _host.removeEventListener('ustaw-porcje', _sluchacz);
    super.dispose();
  }

  /// initialData z app.addView(…), a bez niej atrybut data-porcje.
  int _porcjeNaStart() {
    final dane = ui_web.views.getInitialData(widget.viewId).dartify();
    if (dane case {'porcje': final num porcje}) return porcje.toInt();
    return int.tryParse(_host.getAttribute('data-porcje') ?? '') ?? 4;
  }

  /// Strona → Flutter: zdarzenie „ustaw-porcje” na elemencie widoku.
  void _ustawZeStrony(web.CustomEvent zdarzenie) {
    if (zdarzenie.detail.dartify() case final num porcje) {
      _zmien(porcje.toInt());
    }
  }

  /// Flutter → strona: zdarzenie „porcje”, które wypływa w górę drzewa.
  void _zmien(int porcje) {
    setState(() => _porcje = porcje);
    _host.dispatchEvent(
      web.CustomEvent(
        'porcje',
        web.CustomEventInit(detail: porcje.toJS, bubbles: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // Bez tytułu: <title> należy do strony, nie do osadzonej aplikacji.
      title: null,
      theme: motyw(Brightness.light),
      darkTheme: motyw(Brightness.dark),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: jezykUruchomienia(),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
      home: Material(
        child: Center(
          child: LicznikPorcji(porcje: _porcje, poZmianie: _zmien),
        ),
      ),
    );
  }
}
```

</details>

<details><summary>Pełny plik: <code>lib/m2_2/licznik_porcji.dart</code> (51 linii)</summary>

```dart
// plik: lib/m2_2/licznik_porcji.dart
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

/// Najmniej i najwięcej porcji, które można wybrać.
const najmniejPorcji = 1;
const najwiecejPorcji = 12;

/// Licznik porcji: zwykły widżet Fluttera, nic nie wie o stronie HTML.
class LicznikPorcji extends StatelessWidget {
  const LicznikPorcji({
    super.key,
    required this.porcje,
    required this.poZmianie,
  });

  final int porcje;
  final ValueChanged<int> poZmianie;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton.outlined(
          tooltip: l10n.osadzanieMniej,
          icon: const Icon(Icons.remove),
          onPressed: porcje > najmniejPorcji
              ? () => poZmianie(porcje - 1)
              : null,
        ),
        SizedBox(
          width: 120,
          child: Text(
            l10n.osadzaniePorcje(porcje),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton.outlined(
          tooltip: l10n.osadzanieWiecej,
          icon: const Icon(Icons.add),
          onPressed: porcje < najwiecejPorcji
              ? () => poZmianie(porcje + 1)
              : null,
        ),
      ],
    );
  }
}
```

</details>

```console
$ flutter build web -t lib/m2_2/osadzanie.dart
$ dart run tool/serwer.dart
```

Otwórz w Chrome `http://localhost:8001/przepis.html`. W trybie debug serwer `flutter run` też oddaje tę stronę: po `flutter run -d web-server -t lib/m2_2/osadzanie.dart` kalkulator pojawił się pod adresem `/przepis.html`.

![Strona HTML przepisu zupy dyniowej: nagłówek, akapit, pod nim osadzony licznik Fluttera z napisem 6 porcji, niżej lista składników przeliczona na 6 porcji](img/m2_2_przepis.png)

Po dwóch kliknięciach plusa licznik pokazuje „6 porcji”, a lista w HTML-u „1,5 kg dyni”, „1,5 cebula”, „3 marchewki”, „1,5 l bulionu”. Tytuł karty został „Zupa dyniowa – przepis”. Ten sam plik `main` na `index.html` rysuje licznik na całej stronie, bo bez `hostElement` silnik bierze `<body>`.

## 5. Kilka widoków jednej aplikacji

Strona z planem obiadów ma kalkulator przy każdym dniu. Dwie osobne aplikacje Fluttera to dwa silniki i dwa razy pobrany kod. Zamiast tego jedna aplikacja może mieć kilka **widoków** (`FlutterView`), każdy w innym elemencie strony. Włącza to opcja `multiViewEnabled` (`configuration.dart`):

```dart zrodlo
  /// Multi-view mode allows apps to:
  ///
  ///  * Start without a `hostElement`.
  ///  * Add/remove views (`hostElements`) from JS while the application is running.
```

### Strona: `addView` i `removeView`

W trybie wielu widoków aplikacja startuje bez żadnego widoku. Widoki dodaje strona metodą `addView` obiektu aplikacji, który `poStarcie` dostaje z bootstrapu. Każdy widok ma swój element (`hostElement`) i może dostać dane startowe (`initialData`), dowolny obiekt JSON. `addView` zwraca numer widoku, a `removeView(numer)` usuwa widok ze strony. Przycisk „Wszystko na 4 porcje” wysyła `ustaw-porcje` do każdego widoku:

```html
<!-- plik: web/widoki.html -->
<!DOCTYPE html>
<html lang="pl">
<head>
  <meta charset="UTF-8">
  <link rel="icon" type="image/png" href="favicon.png">
  <title>Plan obiadów</title>
  <!-- Jedna aplikacja Fluttera, kilka widoków w różnych miejscach strony
       (moduł 2.2). Każdy element widoku musi mieć wysokość. -->
  <style>
    body { font-family: system-ui, sans-serif; max-width: 40rem; margin: 2rem auto; padding: 0 1rem; }
    .kalkulator { height: 64px; }
  </style>
</head>
<body>
  <h1>Plan obiadów</h1>
  <h2>Poniedziałek: zupa dyniowa</h2>
  <div class="kalkulator" data-start="2"></div>
  <p>Wybrano: <output>2</output></p>
  <h2>Wtorek: placki z cukinii</h2>
  <div class="kalkulator" data-start="6"></div>
  <p>Wybrano: <output>6</output></p>
  <p>
    <button id="wszystkie">Wszystko na 4 porcje</button>
    <button id="usun">Usuń wtorek</button>
  </p>
  <script>
    const widoki = new Map(); // element strony → viewId

    window.osadzenie = {
      config: { multiViewEnabled: true },
      // Wywoływane po starcie aplikacji; app to obiekt z addView i removeView.
      poStarcie(app) {
        for (const host of document.querySelectorAll('.kalkulator')) {
          const viewId = app.addView({
            hostElement: host,
            initialData: { porcje: Number(host.dataset.start) },
          });
          widoki.set(host, viewId);
          // Flutter → strona.
          host.addEventListener('porcje', (zdarzenie) => {
            host.nextElementSibling.querySelector('output').value = zdarzenie.detail;
          });
        }
        document.querySelector('#usun').onclick = () => {
          const wtorek = document.querySelectorAll('.kalkulator')[1];
          app.removeView(widoki.get(wtorek));
          widoki.delete(wtorek);
        };
      },
    };

    // Strona → Flutter: zdarzenie „ustaw-porcje” na elemencie każdego widoku.
    document.querySelector('#wszystkie').onclick = () => {
      for (const host of widoki.keys()) {
        host.dispatchEvent(new CustomEvent('ustaw-porcje', { detail: 4 }));
      }
    };
  </script>
  <script src="flutter_bootstrap.js" async></script>
</body>
</html>
```

### Dart: `runWidget` i `View` dla każdego widoku

`runApp` rysuje w widoku domyślnym (`implicitView`), a w trybie wielu widoków takiego nie ma: `platformDispatcher.implicitView` jest `null`. `main` sprawdza to i wybiera jedno z dwóch:

```dart nocheck
void main() {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final widok = binding.platformDispatcher.implicitView;
  if (widok != null) {
    // Jeden widok: cała strona albo element z config.hostElement.
    runApp(ProviderScope(child: KalkulatorNaStronie(viewId: widok.viewId)));
  } else {
    // multiViewEnabled: widoki dodaje strona przez app.addView(…).
    runWidget(
      ProviderScope(
        child: WszystkieWidoki(
          budujWidok: (widok) => KalkulatorNaStronie(viewId: widok.viewId),
        ),
      ),
    );
  }
}
```

`runWidget` nie wiąże drzewa z żadnym widokiem. Drzewo samo mówi, gdzie rysować: `ViewCollection` z widgetem `View` dla każdego `FlutterView` z `platformDispatcher.views`. Gdy strona doda albo usunie widok, silnik woła `didChangeMetrics` obserwatorów, a `WszystkieWidoki` przebudowuje listę. Klucz `ValueKey(widok.viewId)` trzyma stan każdego kalkulatora przy jego widoku, gdy inny widok zniknie z listy:

```dart nocheck
  // Silnik zgłasza tu także dodanie i usunięcie widoku.
  @override
  void didChangeMetrics() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final widoki = WidgetsBinding.instance.platformDispatcher.views;
    return ViewCollection(
      views: [
        for (final widok in widoki)
          View(
            key: ValueKey(widok.viewId),
            view: widok,
            child: widget.budujWidok(widok),
          ),
      ],
    );
  }
```

Każdy widok ma własny `MaterialApp`, bo motyw, języki i `Navigator` są częścią drzewa pod `View`. `ProviderScope` jest jeden, nad wszystkimi widokami, więc providery Riverpoda byłyby wspólne dla wszystkich kalkulatorów.

Otwórz `http://localhost:8001/widoki.html` (ten sam build co dla `przepis.html`):

![Strona Plan obiadów z dwoma osadzonymi licznikami: poniedziałek 3 porcje, wtorek 6 porcji, pod każdym tekst Wybrano z tą samą liczbą, na dole przyciski Wszystko na 4 porcje i Usuń wtorek](img/m2_2_widoki.png)

Przebieg w Chrome, taki sam w buildzie JavaScript i WebAssembly (Skwasm):

| Krok | Wynik |
|---|---|
| start | dwa elementy `<flutter-view>`, liczniki 2 i 6 porcji z `initialData`, tytuł „Plan obiadów” |
| plus w poniedziałku | poniedziałek 3, `<output>` „3” |
| „Wszystko na 4 porcje” | oba liczniki 4, oba `<output>` „4” |
| „Usuń wtorek” | jeden `<flutter-view>`, element wtorku pusty, poniedziałek dalej reaguje na plus i na przycisk |

## 6. Testy

### Licznik w maszynie wirtualnej

`LicznikPorcji` nie importuje `package:web`, więc test widgetu działa w zwykłym `flutter test`. Sprawdź w nim, że licznik zgłasza nową liczbę, ale sam jej nie zmienia, i że przyciski na granicach są wyłączone. Trzeci test pilnuje polskiej odmiany. Pomocnicza funkcja `uruchom` (niepokazana) buduje `MaterialApp` z delegatami `AppLocalizations` i wybranym `locale`, a zwraca listę liczb, które zgłosił licznik:

```dart nocheck
  testWidgets('polska odmiana: 1 porcja, 3 porcje, 5 porcji', (tester) async {
    for (final (porcje, tekst) in [
      (1, '1 porcja'),
      (3, '3 porcje'),
      (5, '5 porcji'),
      (12, '12 porcji'),
    ]) {
      await uruchom(tester, porcje: porcje, jezyk: const Locale('pl'));
      expect(find.text(tekst), findsOneWidget);
    }
  });
```

```console
$ flutter test test/m2_2/licznik_porcji_test.dart
00:00 +3: All tests passed!
```

### Połączenie ze stroną w Chrome

W teście w Chrome widok testu też ma element strony: `ui_web.views.getHostElement(tester.view.viewId)` go zwraca. Test słucha na nim zdarzenia `porcje` i sam wysyła `ustaw-porcje`, czyli robi to, co strona przepisu:

```dart
// plik: test/m2_2/osadzanie_test.dart
@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter_test/flutter_test.dart';
import 'package:strona/m2_2/osadzanie.dart';
import 'package:web/web.dart' as web;

void main() {
  testWidgets('zdarzenia między stroną a widokiem', (tester) async {
    final host =
        ui_web.views.getHostElement(tester.view.viewId)! as web.HTMLElement;
    final odebrane = <int>[];
    final sluchacz = ((web.CustomEvent zdarzenie) {
      odebrane.add((zdarzenie.detail! as JSNumber).toDartInt);
    }).toJS;
    host.addEventListener('porcje', sluchacz);
    addTearDown(() => host.removeEventListener('porcje', sluchacz));

    await tester.pumpWidget(KalkulatorNaStronie(viewId: tester.view.viewId));
    await tester.pumpAndSettle();
    // Bez initialData i bez data-porcje: 4.
    expect(find.text('4 servings'), findsOneWidget);

    // Flutter → strona.
    await tester.tap(find.byTooltip('More servings'));
    await tester.pump();
    expect(odebrane, [5]);

    // Strona → Flutter (widok odsyła nową liczbę z powrotem).
    host.dispatchEvent(
      web.CustomEvent('ustaw-porcje', web.CustomEventInit(detail: 2.toJS)),
    );
    await tester.pump();
    expect(find.text('2 servings'), findsOneWidget);
    expect(odebrane, [5, 2]);
  });
}
```

Ekran filmu sprawdzisz podobnie: z osłoną są dwa `HtmlElementView`, bez niej jeden, a serce przełącza się po kliknięciu (`find.byIcon(Icons.favorite)`). W wyniku niżej ten test (moduł go nie pokazuje) to `wideo_test.dart`, a `cwiczenia_test.dart` pochodzi z ćwiczenia 1:

```console
$ flutter test --platform chrome test/m2_2/osadzanie_test.dart test/m2_2/wideo_test.dart test/m2_2/cwiczenia_test.dart
…
00:01 +3: All tests passed!
$ flutter test --platform chrome --wasm test/m2_2/osadzanie_test.dart test/m2_2/wideo_test.dart test/m2_2/cwiczenia_test.dart
…
00:00 +3: All tests passed!
```

Testy widgetów nie klikają w prawdziwe elementy HTML: `tester.tap` wysyła zdarzenie prosto do Fluttera. Kolizji kliknięć z sekcji 3 nie wykryją, ona jest widoczna tylko w przeglądarce.

## Ćwiczenia

### Ćwiczenie 1: Ramka z notatką (Zadanie)

Napisz w `lib/m2_2/cwiczenie_ramka.dart` fabrykę widoku `ramka`, która tworzy `<iframe>` bez ramki, na cały prostokąt, z akapitem tekstu w `srcdoc`. Tekst ma przyjść z `creationParams` widgetu `HtmlElementView`, a znaki `&` i `<` mają się zamienić na encje. Zarejestruj fabrykę pod nazwą `ramka-notatki` i pokaż ramkę na całym ekranie. Dopisz test w Chrome `test/m2_2/cwiczenia_test.dart`.

<details>
<summary>Rozwiązanie referencyjne</summary>

Fabryka ma kształt z dokumentacji `HtmlElementView` (`platform_view.dart`):

```dart zrodlo
///   ui_web.platformViewRegistry.registerViewFactory(
///     'my-view-type',
///     (int viewId, {Object? params}) {
```

`params` to wartość `creationParams`. Rejestracja musi się odbyć przed pierwszym `build`, więc stoi w `main` przed `runApp`. `srcdoc` ma w `package:web` typ `JSAny` (napis albo `TrustedHTML`), stąd `toJS`:

```dart
// plik: lib/m2_2/cwiczenie_ramka.dart
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../wspolne/aplikacja.dart';

const typRamki = 'ramka-notatki';

/// Fabryka widoku: element <iframe> z tekstem z creationParams.
/// srcdoc ma w package:web typ JSAny (napis albo TrustedHTML), stąd toJS.
web.HTMLElement ramka(int viewId, {Object? params}) {
  final tekst = (params as String? ?? '')
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;');
  return web.HTMLIFrameElement()
    ..srcdoc = '<p style="font-family: sans-serif">$tekst</p>'.toJS
    ..style.border = 'none'
    ..style.width = '100%'
    ..style.height = '100%';
}

void main() {
  ui_web.platformViewRegistry.registerViewFactory(typRamki, ramka);
  runApp(
    const ProviderScope(
      child: AplikacjaPrzykladu(
        ekran: Scaffold(
          body: HtmlElementView(
            viewType: typRamki,
            creationParams: 'Notatka z <iframe>: dynia musi być dojrzała.',
          ),
        ),
      ),
    ),
  );
}
```

Test woła samą fabrykę, bez widgetu:

```dart
// plik: test/m2_2/cwiczenia_test.dart
@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:flutter_test/flutter_test.dart';
import 'package:strona/m2_2/cwiczenie_ramka.dart';
import 'package:web/web.dart' as web;

void main() {
  test(
    'ramka: tekst z creationParams trafia do srcdoc, znaki są zamienione',
    () {
      final element = ramka(1, params: 'sól < pieprz & zioła');
      expect(element.isA<web.HTMLIFrameElement>(), isTrue);
      final srcdoc =
          ((element as web.HTMLIFrameElement).srcdoc as JSString).toDart;
      expect(srcdoc, contains('sól &lt; pieprz &amp; zioła'));
    },
  );
}
```

W Chrome ramka zajęła cały ekran (wysokość 200 pikseli przy oknie 600×200), a `contentDocument.body.textContent` to `Notatka z <iframe>: dynia musi być dojrzała.`. Według dokumentacji `HtmlElementView` kliknięcia w ramce trafiają do jej własnego dokumentu, więc Flutter ich nie zobaczy.

</details>

### Ćwiczenie 2: Trzeci dzień (Zadanie)

Dopisz do planu obiadów środę: makaron na 3 porcje. Co trzeba zmienić w Darcie?

<details>
<summary>Odpowiedź</summary>

Nic. Dodaj tylko element z klasą `kalkulator` w `web/widoki.html`, np. po wtorku:

```html
  <h2>Środa: makaron</h2>
  <div class="kalkulator" data-start="3"></div>
  <p>Wybrano: <output>3</output></p>
```

`poStarcie` dodaje widok dla każdego elementu `.kalkulator`, a `WszystkieWidoki` buduje `View` dla każdego widoku, którego zażądała strona. W Chrome strona z trzecim elementem miała trzy `<flutter-view>`, a środa startowała z „3 porcje”. Przycisk „Usuń wtorek” nadal działa, bo bierze drugi element `.kalkulator`.

</details>

### Ćwiczenie 3: Pusty tytuł (Przewidź wynik)

Ktoś usunął z `KalkulatorNaStronie` linię `title: null,`, bo „`null` to i tak wartość domyślna”. Co zobaczy użytkownik `przepis.html` na karcie przeglądarki?

<details>
<summary>Odpowiedź</summary>

Kartę bez tytułu. Domyślna wartość w `MaterialApp` to `''`, więc `WidgetsApp` dostaje napis, a nie `null`, i wstawia widget `Title`, który na webie ustawia `document.title`. W Chrome build bez tej linii zmienił tytuł `przepis.html` z „Zupa dyniowa – przepis” na pusty napis. Z `title: null` tytuł strony został, tak samo „strona” na `index.html`.

</details>

## Ściągawka

| Pojęcie / API | Co robi / kiedy |
|---|---|
| `HtmlElementView.fromTagName(tagName:, onElementCreated:)` | element HTML w drzewie widgetów; `onElementCreated` przed wstawieniem do DOM |
| `ui_web.platformViewRegistry.registerViewFactory(typ, fabryka)` | własna fabryka elementu; `HtmlElementView(viewType:, creationParams:)` |
| `ui_web.assetManager.getAssetUrl('assets/…')` | adres zasobu dla elementu HTML (`/assets/assets/…`) |
| nakładka (overlay) | dodatkowe płótno nad elementem HTML; każda kosztuje pamięć i czas |
| `isVisible: false` | element nic nie rysuje, silnik nie dodaje dla niego płótna |
| osłona (`<div>` pod widgetem) | kliknięcie w widget Fluttera nad elementem HTML nie trafia w element; gotowe w `pointer_interceptor` |
| `<iframe>` | zdarzenia w ramce nie docierają do Fluttera |
| `config.hostElement` | aplikacja rysuje w jednym elemencie strony |
| `config.multiViewEnabled` + `app.addView({hostElement, initialData})` | kilka widoków jednej aplikacji; `removeView(id)` usuwa |
| `onEntrypointLoaded` | ręczny start: `initializeEngine(config)` → `runApp()` → obiekt aplikacji |
| `runWidget(ViewCollection(views: [View(…)]))` | drzewo dla trybu wielu widoków; `implicitView` jest wtedy `null` |
| `ui_web.views.getHostElement(viewId)` / `getInitialData(viewId)` | element strony i dane startowe widoku |
| `CustomEvent` na elemencie widoku | zdarzenia strona ↔ Flutter z danymi w `detail` |
| `MaterialApp(title: null)` | osadzona aplikacja nie zmienia `<title>` strony |

## Podsumowanie

1. `HtmlElementView` pokazuje element HTML w prostokącie z układu Fluttera. `fromTagName` wystarcza dla jednego elementu, `registerViewFactory` daje fabrykę z parametrami. API jest w `dart:ui_web`.
2. Element HTML z czymś Fluttera nad sobą dzieli płótno na warstwy, więc używaj go oszczędnie. Kliknięcia w widget Fluttera nad elementem trafiają w element; pomaga niewidoczna osłona (`isVisible: false`), a `<iframe>` połyka zdarzenia zawsze.
3. Flutter osadzasz w stronie przez `hostElement` w konfiguracji silnika. Wspólny bootstrap czyta opcjonalny `window.osadzenie`, więc `index.html` i wcześniejsze przykłady działają bez zmian, a strony osadzające są osobnymi plikami w `web/`.
4. `multiViewEnabled` daje jedną aplikację w wielu elementach: strona woła `addView` i `removeView`, a Dart startuje przez `runWidget` z `View` dla każdego widoku.
5. Dane płyną przez `initialData`, atrybuty `data-*` i zdarzenia `CustomEvent` na elemencie widoku. Widget bez `package:web` testujesz w maszynie wirtualnej, połączenie ze stroną w Chrome z JavaScriptem i WebAssembly.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.1 JavaScript z Darta: dart:js_interop i package:web](01-js-interop.md) · **Następny moduł:** [2.3 Sieć z przeglądarki](03-siec.md) · [Spis treści](../../README.md#część-5-flutter-w-przeglądarce)
