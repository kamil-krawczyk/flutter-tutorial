---
id: "0.1"
title: "Aplikacja desktopowa Fluttera w pigułce"
difficulty: "beginner"
section: "00-start"
prerequisites:
  - "Flutter w pigułce"
  - "Projekt jezyki_i_motywy"
---

# 0.1 Aplikacja desktopowa Fluttera w pigułce

## Informacje o module

- **Poziom trudności:** beginner
- **Wymagania wstępne:** z [części 1](../../README.md#część-1-flutter-od-podstaw) moduł [Flutter w pigułce](../../01-podstawy/00-start/01-flutter-w-pigulce.md) (framework, silnik, embedder); z [części 3](../../README.md#część-3-języki-i-motywy) moduł [Projekt jezyki_i_motywy](../../03-jezyki-i-motywy/00-start/02-projekt.md)
- **Cele nauki:**
  1. Wiedzieć, co robi embedder na macOS (AppKit, `FlutterViewController`, Metal) i na Linuksie (GTK, `FlView`, OpenGL) i gdzie w projekcie jest jego część, którą możesz zmieniać
  2. Prześledzić start aplikacji od `main` w Swifcie albo C++ do pierwszej klatki narysowanej przez Darta
  3. Wiedzieć, na którym wątku działa twój kod Darta i co z tego wynika dla interfejsu
  4. Odróżniać, co w aplikacji desktopowej robi Dart, a co kod natywny, i dlaczego część rzeczy (okno, menu, zasobnik) wymaga jednego i drugiego
  5. Znać plan tej części

---

Z poprzednich części umiesz napisać aplikację, która działa w przeglądarce i w oknie macOS albo Linuksa, mówi po polsku i po angielsku i ma jasny i ciemny motyw. Okno było w nich czymś danym z góry, jak karta przeglądarki. Aplikacja desktopowa potrzebuje więcej. Okno ma rozmiar startowy i najmniejszy, pamięta położenie i pyta o niezapisane zmiany przy zamykaniu. Aplikacja ma menu na pasku menu macOS, skróty klawiszowe Cmd albo Ctrl, przyjmuje pliki przeciągnięte z Findera, czyta i zapisuje pliki użytkownika, czasem siedzi w zasobniku systemowym, a na końcu trzeba ją podpisać i spakować dla dwóch systemów.

Część tych rzeczy robi Flutter w Darcie, część tylko kod platformy, a część wymaga obu stron. Ten moduł pokazuje, gdzie przebiega ta granica. Projekt utworzysz dopiero w [module 0.2](02-projekt.md), ale opis budowy aplikacji odwołuje się do konkretnych plików: z projektu wygenerowanego przez `flutter create` albo ze źródeł silnika Fluttera 3.50.

Bez wiedzy, po której stronie leży dana funkcja, łatwo stracić popołudnie na szukanie w dokumentacji widgetów czegoś, czego tam nie ma: embedder nie przyjmuje z Darta ani tytułu okna, ani jego rozmiaru. Drugi częsty błąd to traktowanie katalogów `macos/` i `linux/` jak plików generatora, których się nie dotyka. Tymczasem runner należy do twojego projektu i to w nim zapada wiele decyzji o zachowaniu aplikacji.

Mapa pojęć:

| Pojęcie | Jednym zdaniem | Gdzie dalej |
|---|---|---|
| embedder | część silnika napisana dla jednej platformy: okno, zdarzenia, wątki, rysowanie | sekcje 1–3 |
| runner | mały program z twojego projektu (`macos/Runner`, `linux/runner`), który tworzy okno i uruchamia embedder | sekcja 2, [1.1](../01-okno/01-okno.md) |
| `FlutterViewController` | kontroler AppKit, który tworzy silnik i widok Fluttera na macOS | sekcja 2 |
| `FlView` | widget GTK, który tworzy silnik i rysuje Fluttera na Linuksie | sekcja 2 |
| wątek platformy | główny wątek procesu z pętlą zdarzeń AppKit albo GTK; na nim działa też twój Dart | sekcja 3 |
| Impeller | silnik renderowania Fluttera: na macOS przez Metal, na Linuksie przez OpenGL | sekcja 3 |
| kanał platformowy | wymiana wiadomości między Dartem a kodem natywnym | sekcja 4, [3.1](../03-natywne/01-kanaly.md) |
| bundle | to, co dostaje użytkownik: `pulpit.app` albo katalog z plikiem wykonywalnym i bibliotekami | sekcja 5, [4.1](../04-dystrybucja/01-macos.md), [4.2](../04-dystrybucja/02-linux.md) |

## 1. Trzy warstwy, z bliska

Moduł [Flutter w pigułce](../../01-podstawy/00-start/01-flutter-w-pigulce.md#1-trzy-warstwy-framework-silnik-embedder) dzielił Fluttera na framework (Dart), silnik (C++) i embedder (kod platformy). W tej części interesuje nas głównie ta ostatnia warstwa, bo to ona decyduje, co aplikacja desktopowa potrafi.

Embedder też ma dwie części. Pierwsza jest gotowa i przychodzi z Flutterem: na macOS to `FlutterMacOS.framework` (Objective-C++ na AppKit), na Linuksie biblioteka `libflutter_linux_gtk.so` (C na GTK 3). Jej źródła leżą w repozytorium Fluttera w `engine/src/flutter/shell/platform/darwin/macos` i `engine/src/flutter/shell/platform/linux` (po instalacji z Homebrew w `/opt/homebrew/share/flutter/engine/src/flutter/shell/platform/`). Druga część to **runner**: kilka plików, które `flutter create` kopiuje do twojego projektu, w katalogach `macos/Runner/` i `linux/runner/`. Runner to zwykły program w Swifcie albo C++, który tworzy okno, wkłada do niego widok Fluttera i oddaje sterowanie embedderowi.

Ten podział jest ważny dla całej części. Embeddera nie zmieniasz, ale runner należy do ciebie: jest w repozytorium projektu, możesz go edytować i od modułu [1.1](../01-okno/01-okno.md) będziesz to robić. Rozmiar startowy okna, reakcja na przycisk zamknięcia, kanały platformowe w [module 3.1](../03-natywne/01-kanaly.md): wszystko to zaczyna się w runnerze.

## 2. Od `main` do pierwszej klatki

Prześledźmy start aplikacji na obu platformach. Pliki runnera pochodzą z projektu utworzonego w module 0.2 poleceniem `flutter create --empty --platforms macos,linux`, cytaty z embeddera ze źródeł Fluttera 3.50.2.

```mermaid
flowchart TB
    subgraph mac["macOS: macos/Runner"]
        m1["AppDelegate.swift<br/>@main, FlutterAppDelegate"] --> m2["MainMenu.xib<br/>menu i okno MainFlutterWindow"]
        m2 --> m3["MainFlutterWindow.swift<br/>FlutterViewController()"]
    end
    subgraph lin["Linux: linux/runner"]
        l1["main.cc<br/>g_application_run"] --> l2["my_application.cc<br/>okno GtkApplicationWindow"]
        l2 --> l3["fl_view_new(project)<br/>widok FlView"]
    end
    m3 --> silnik["silnik Fluttera (C++)<br/>maszyna wirtualna Darta, Impeller"]
    l3 --> silnik
    silnik --> dart["main() z lib/main.dart<br/>runApp(…)"]
    dart --> klatka["pierwsza klatka<br/>w oknie"]
```

### macOS

Aplikacja macOS zaczyna się w `macos/Runner/AppDelegate.swift`. Atrybut `@main` mówi Swiftowi, że to punkt wejścia, a klasa dziedziczy po `FlutterAppDelegate` z embeddera:

```swift nocheck
@main
class AppDelegate: FlutterAppDelegate {
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }
```

`applicationShouldTerminateAfterLastWindowClosed` zwraca `true`, więc zamknięcie jedynego okna kończy aplikację. Na macOS to nie jest domyślne zachowanie (aplikacje AppKit zwykle żyją bez okien, z samym menu), a w [module 1.1](../01-okno/01-okno.md) zobaczysz, jaki ma to skutek dla pytania o niezapisane zmiany.

Co dalej, mówi `macos/Runner/Info.plist`: `NSMainNibFile` równe `MainMenu`. AppKit wczytuje przy starcie `Base.lproj/MainMenu.xib`, opis interfejsu z menu aplikacji (po angielsku: `APP_NAME`, `Edit`, `View`, `Window`, `Help`; zastąpi je [moduł 1.2](../01-okno/02-menu.md)) i z jednym oknem klasy `MainFlutterWindow` o obszarze treści 800 × 600 punktów:

```xml nocheck
        <window title="APP_NAME" allowsToolTipsWhenApplicationIsInactive="NO" autorecalculatesKeyViewLoop="NO" releasedWhenClosed="NO" animationBehavior="default" id="QvC-M9-y7g" customClass="MainFlutterWindow" customModule="Runner" customModuleProvider="target">
            <windowStyleMask key="styleMask" titled="YES" closable="YES" miniaturizable="YES" resizable="YES"/>
            <rect key="contentRect" x="335" y="390" width="800" height="600"/>
```

Tytuł `APP_NAME` to znacznik. Zanim aplikacja skończy start, `FlutterAppDelegate` podmienia go w tytule okna i w menu na nazwę z `Info.plist` (`CFBundleDisplayName` albo `CFBundleName`, czyli `PRODUCT_NAME = pulpit` z `macos/Runner/Configs/AppInfo.xcconfig`):

```objc zrodlo
- (void)applicationWillFinishLaunching:(NSNotification*)notification {
  // Update UI elements to match the application name.
  NSString* applicationName = [self applicationName];
  _mainFlutterWindow.title = applicationName;
```

To jest ten „tytuł z projektu natywnego”, o którym wspominały poprzednie części. Okno wczytane z pliku nib dostaje komunikat `awakeFromNib`, a `MainFlutterWindow.swift` w nim tworzy kontroler Fluttera:

```swift nocheck
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
```

`FlutterViewController()` bez argumentów sam tworzy silnik (`FlutterEngine`) z domyślnym projektem Darta, czyli z kodem z `App.framework`:

```objc zrodlo
static void CommonInit(FlutterViewController* controller, FlutterEngine* engine) {
  if (!engine) {
    engine = [[FlutterEngine alloc] initWithName:@"io.flutter"
                                         project:controller->_project
                          allowHeadlessExecution:NO];
  }
```

Silnik rusza, gdy widok kontrolera ma się pokazać (`viewWillAppear` w `FlutterViewController.mm` woła `launchEngine`). Wtedy maszyna wirtualna Darta wykonuje twoje `main()`. Zapamiętanie `windowFrame` i `setFrame` w runnerze ma jeden cel: przypisanie `contentViewController` zmienia rozmiar okna na rozmiar widoku kontrolera, a runner chce zachować rozmiar z pliku nib. `RegisterGeneratedPlugins` rejestruje natywne części pakietów (pluginów) wymienionych w `pubspec.yaml`; ten plik generuje `flutter pub get` w `macos/Flutter/GeneratedPluginRegistrant.swift`.

### Linux

Na Linuksie wszystko zaczyna się w `linux/runner/main.cc`, w zwykłej funkcji `main` z C++:

```cpp nocheck
int main(int argc, char** argv) {
  g_autoptr(MyApplication) app = my_application_new();
  return g_application_run(G_APPLICATION(app), argc, argv);
}
```

`MyApplication` z `linux/runner/my_application.cc` to podklasa `GtkApplication`, czyli obiekt aplikacji GTK z identyfikatorem `pl.tutorial.pulpit` (`APPLICATION_ID` z `linux/CMakeLists.txt`) i flagą `G_APPLICATION_NON_UNIQUE`: każde uruchomienie to osobny proces, nawet gdy jeden już działa. `g_application_run` uruchamia pętlę zdarzeń GTK i woła `my_application_activate`, która buduje okno:

```cpp nocheck
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  gtk_window_set_default_size(window, 1280, 720);
```

Kilka linii niżej ten sam plik ustawia tytuł okna na sztywno (`gtk_window_set_title(window, "pulpit");`) i tworzy widok Fluttera. `fl_dart_project_new()` opisuje, gdzie leży skompilowany Dart, a `fl_view_new(project)` tworzy widget GTK `FlView`, który sam tworzy silnik (`fl_engine_new(project)` w `fl_view.cc`):

```cpp nocheck
  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));
```

Okno GTK już istnieje, ale nie jest jeszcze pokazane. `gtk_widget_realize` przygotowuje widok do rysowania i embedder uruchamia wtedy silnik (`fl_engine_start` w obsłudze sygnału `realize` w `fl_view.cc`), czyli twoje `main()`. Okno pokazuje dopiero funkcja `first_frame_cb`, podłączona do sygnału `first-frame`, gdy Flutter narysuje pierwszą klatkę. Dzięki temu użytkownik nie widzi pustego, czarnego okna. Na macOS jest inaczej: okno z pliku nib jest widoczne od początku startu. Ta różnica wróci w [module 1.1](../01-okno/01-okno.md), przy przywracaniu położenia okna.

## 3. Wątki i rysowanie

W aplikacji Fluttera działa kilka wątków silnika: wątek platformy (pętla zdarzeń systemu), wątek interfejsu (UI, na którym wykonuje się Dart), wątek rasteryzacji (zamienia listę poleceń rysowania z Darta na polecenia dla karty graficznej) i wątek wejścia-wyjścia (np. dekodowanie obrazów). Embedder może przekazać silnikowi własne **task runnery** (wykonawców zadań), czyli obiekty, które decydują, na jakim wątku wykona się zadanie. Dla ról, których embedder nie obsadzi, silnik tworzy wątki sam. W `embedder_thread_host.cc` widać, że wątek wejścia-wyjścia tworzy zawsze silnik, a wątek UI tylko wtedy, gdy embedder nie podał własnego.

Oba desktopowe embeddery we Flutterze 3.50 **podają własny task runner UI, ten sam co dla platformy**. Na macOS przesądza o tym klucz `FLTEnableMergedPlatformUIThread` w `Info.plist`; gdy go nie ma, a w projekcie z `flutter create` go nie ma, wątki są połączone (`FlutterEngine.mm`, zmienna `mergedPlatformUIThread` z wartością początkową `YES`). Na Linuksie decyduje polityka z `FlDartProject`; domyślna wykonuje Darta na wątku platformy:

```cpp zrodlo
  switch (fl_dart_project_get_ui_thread_policy(self->project)) {
    case FL_UI_THREAD_POLICY_RUN_ON_SEPARATE_THREAD:
      break;
    case FL_UI_THREAD_POLICY_DEFAULT:
    case FL_UI_THREAD_POLICY_RUN_ON_PLATFORM_THREAD:
      custom_task_runners.ui_task_runner = &platform_task_runner;
      break;
  }
```

Co z tego wynika dla ciebie? Twój kod Darta działa na **głównym wątku procesu**, tym samym, na którym AppKit albo GTK obsługują zdarzenia okna. Dwie konsekwencje:

- Długie obliczenie w Darcie nie tylko zamraża twój interfejs, ale wstrzymuje całą pętlę zdarzeń okna: system nie dostanie odpowiedzi na zmianę rozmiaru ani kliknięcie w menu, dopóki Dart nie skończy. Zasada „ciężka praca w osobnym isolate'cie” z [modułu o isolate'ach w tutorialu Darta](../../../dart-tutorial/01-jezyk/08-async/04-isolates.md) jest na desktopie jeszcze ważniejsza.
- Wywołania między Dartem a kodem natywnym (kanały platformowe w [module 3.1](../03-natywne/01-kanaly.md), FFI w [module 3.2](../03-natywne/02-ffi.md)) nie przeskakują między wątkami: kod Swifta albo C++ obsługujący wiadomość z Darta działa na tym samym wątku. To upraszcza kod natywny, bo AppKit i GTK wymagają, żeby okna dotykać tylko z wątku głównego.

Rysowaniem zajmuje się **Impeller**, silnik renderowania Fluttera. Na obu platformach jest domyślnie włączony: na macOS brak klucza `FLTEnableImpeller` w `Info.plist` oznacza `YES` (`FlutterDartProject.mm`), na Linuksie `fl_dart_project_new` ustawia `enable_impeller = TRUE`. Różni je interfejs karty graficznej. Na macOS to Metal: embedder bierze urządzenie z `MTLCreateSystemDefaultDevice()` (`FlutterRenderer.mm`) i rysuje do powierzchni `IOSurface`, które pokazuje warstwa widoku. Na Linuksie to OpenGL (przez bibliotekę libepoxy), a pod Waylandem embedder rysuje przez osobną podpowierzchnię (`fl_view_renderer_subsurface`). Zmienna środowiskowa `FLUTTER_LINUX_RENDERER=software` przełącza Linuksa na rysowanie programowe, które sam embedder nazywa niezalecanym (`fl_engine.cc`). Który wariant działa, widać w logu przy starcie wersji release:

```console
[IMPORTANT:flutter/shell/platform/embedder/embedder_surface_metal_impeller.mm(53)] Using the Impeller rendering backend (MetalSDF).
```

Na Linuksie (w kontenerze, z programowym sterownikiem Mesa) ten sam log brzmi `Using the Impeller rendering backend (OpenGLESSDF).`

> **Na webie:** nie ma tu wątku platformy ani runnera. Przeglądarka ma własną pętlę zdarzeń, a Dart działa jako JavaScript albo WebAssembly. Ta część wspomina web tylko tam, gdzie trzeba wyjaśnić, czemu jakiejś funkcji desktopowej w nim brak.

## 4. Co robi Dart, a co kod natywny

Framework w Darcie nie wywołuje AppKit ani GTK bezpośrednio. Każda prośba do systemu, której Flutter nie załatwia sam rysowaniem, to wiadomość na **kanale platformowym**: nazwanej linii komunikacji między Dartem a embedderem. Schowek, dźwięk systemowy, kursor myszy, pole tekstowe z metodą wprowadzania, prośba o zamknięcie aplikacji: każda z tych rzeczy ma swój kanał i swoją obsługę w embedderze. Na Linuksie listę metod kanału `flutter/platform` widać w jednej funkcji:

```cpp zrodlo
  if (strcmp(method, kSetClipboardDataMethod) == 0) {
    response = clipboard_set_data(self, method_call);
  } else if (strcmp(method, kGetClipboardDataMethod) == 0) {
    response = clipboard_get_data(self, method_call);
  } else if (strcmp(method, kClipboardHasStringsMethod) == 0) {
    response = clipboard_has_strings(self, method_call);
  } else if (strcmp(method, kExitApplicationMethod) == 0) {
    response = system_exit_application(self, method_call);
  } else if (strcmp(method, kInitializationCompleteMethod) == 0) {
    response = system_initialization_complete(self);
  } else if (strcmp(method, kPlaySoundMethod) == 0) {
    response = system_sound_play(self, args);
  } else if (strcmp(method, kSystemNavigatorPopMethod) == 0) {
    response = system_navigator_pop(self);
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }
```

Wszystko inne dostaje odpowiedź „nie zaimplementowano”. To wyjaśnia zachowanie znane z poprzednich części: `onGenerateTitle` w `MaterialApp` wysyła wiadomość `SystemChrome.setApplicationSwitcherDescription`, przeglądarka zmienia według niej tytuł karty, ale ani embedder Linuksa, ani macOS jej nie obsługują (nie ma jej w `fl_platform_channel.cc` ani w `FlutterEngine.mm`). Tytuł okna zostaje taki, jaki ustawił runner.

Z tego wynika podział, który przewija się przez całą tę część:

| Co | Kto to robi | Przykład w tutorialu |
|---|---|---|
| wygląd, układ, tekst, animacje, motyw | Dart (framework) | wszystkie moduły |
| klawiatura, mysz, schowek, pole tekstowe | embedder, Dart dostaje zdarzenia | [1.3](../01-okno/03-skroty.md), [1.4](../01-okno/04-mysz.md) |
| menu na pasku menu macOS | embedder, ale tylko dla menu opisanego w Darcie (`PlatformMenuBar`) | [1.2](../01-okno/02-menu.md) |
| rozmiar, położenie i tytuł okna | runner albo pakiet z kodem natywnym | [1.1](../01-okno/01-okno.md) |
| pliki, katalogi, sandbox macOS | pakiety z kodem natywnym, uprawnienia w runnerze | [2.1](../02-dane/01-pliki.md), [2.2](../02-dane/02-dane-lokalne.md) |
| ikona w zasobniku, powiadomienia, dane systemu | pakiet albo twój kod natywny przez kanał lub FFI | [2.3](../02-dane/03-zasobnik-okna.md), [3.1](../03-natywne/01-kanaly.md), [3.2](../03-natywne/02-ffi.md) |
| podpis, notaryzacja, paczki | narzędzia systemu poza Flutterem | [4.1](../04-dystrybucja/01-macos.md)–[4.3](../04-dystrybucja/03-ci.md) |

Zasada z poprzednich części obowiązuje także w kodzie natywnym: **żadnych tekstów dla użytkownika w Swifcie ani w C++**. Gdy kod natywny musi coś pokazać (tytuł okna, pozycję menu, dymek ikony w zasobniku), dostaje tekst z Darta, przetłumaczony przez `context.l10n`. Tytuł „pulpit” wpisany w runnerze to wyjątek, który usuniemy w module 1.1.

## 5. Co dostaje użytkownik

`flutter build macos` i `flutter build linux` dają dwa bardzo różne wyniki. Na macOS to pakiet aplikacji `build/macos/Build/Products/Release/pulpit.app`, czyli katalog, który Finder pokazuje jako jeden plik:

```
pulpit.app/Contents/
├── Info.plist                       nazwa, identyfikator, wersja, plik nib
├── MacOS/pulpit                     runner (Swift)
├── Frameworks/
│   ├── FlutterMacOS.framework       silnik i embedder
│   └── App.framework                twój Dart skompilowany do kodu maszynowego (AOT) i zasoby
└── Resources/                       ikona, MainMenu.nib
```

Na Linuksie to katalog `build/linux/arm64/release/bundle/` (albo `x64` na komputerze z procesorem Intel lub AMD), który rozprowadza się w całości:

```
bundle/
├── pulpit                           runner (C++)
├── lib/
│   ├── libflutter_linux_gtk.so      silnik i embedder
│   └── libapp.so                    twój Dart skompilowany AOT
└── data/
    ├── flutter_assets/              zasoby z pubspec.yaml, czcionki, NOTICES
    └── icudtl.dat                   dane ICU (granice słów, kierunek pisma)
```

Ścieżki w bundlu linuksowym są zapisane w kodzie embeddera: `fl_dart_project_new` szuka `lib/libapp.so`, `data/flutter_assets` i `data/icudtl.dat` obok pliku wykonywalnego. Dlatego katalogu `bundle/` nie wolno rozdzielać. Biblioteki systemowe (GTK, OpenGL) nie są w bundlu: musi je mieć system użytkownika. Pakiety z kodem natywnym dokładają swoje biblioteki do `Frameworks/` albo `lib/`. Jak z tego zrobić `.dmg`, `.deb`, Flatpak i AppImage, pokaże dział 4.

## 6. Plan tej części

Ta część ma sześć działów. Przykłady rosną w jednym projekcie `pulpit`, a ich dziedziną jest **notatnik tekstowy**: okno z otwartymi notatkami (pliki `.txt` i `.md` z dysku), edycja i zapis, ostatnio otwierane pliki, menu Plik, Edycja i Widok, skróty, przeciąganie plików i ikona w zasobniku.

| Dział | Moduły | O czym |
|---|---|---|
| 0. Start | 0.1, [0.2](02-projekt.md) | ten przegląd i projekt `pulpit` |
| 1. Okno i wejście | [1.1](../01-okno/01-okno.md)–[1.5](../01-okno/05-przeciagnij.md) | okno, menu, skróty, mysz i menu kontekstowe, przeciągnij i upuść |
| 2. Dane i system | [2.1](../02-dane/01-pliki.md)–[2.3](../02-dane/03-zasobnik-okna.md) | pliki i sandbox, dane lokalne, zasobnik i wiele okien |
| 3. Kod natywny | [3.1](../03-natywne/01-kanaly.md), [3.2](../03-natywne/02-ffi.md) | kanały platformowe i Pigeon w Swifcie i C++, FFI |
| 4. Dystrybucja | [4.1](../04-dystrybucja/01-macos.md)–[4.3](../04-dystrybucja/03-ci.md) | podpis i notaryzacja macOS, paczki linuksowe, CI |
| 5. Projekt | [5.1](../05-projekt/01-tablica-na-pulpicie.md) | klient tablicy zadań jako natywna aplikacja desktopowa |

Ta część dotyczy macOS i Linuksa. Windows i urządzenia mobilne są świadomie pominięte, a web pojawia się tylko w ramkach „Na webie”.

## Ćwiczenia

### Ćwiczenie 1: Kto za to odpowiada? (Dopasuj)

Dopasuj każdą rzecz do miejsca, w którym powstaje: (A) twój kod Darta, (B) runner w projekcie, (C) embedder z Fluttera.

1. Kolor przycisku „Zapisz”.
2. Rozmiar okna 1280 × 720 przy pierwszym uruchomieniu na Linuksie.
3. Zamiana `APP_NAME` w menu macOS na „pulpit”.
4. Pokazanie okna na Linuksie dopiero po pierwszej klatce.
5. Tekst „Notatnik” na pasku aplikacji.
6. Wybór Metalu do rysowania na macOS.

<details>
<summary>Odpowiedź</summary>

1 – A (motyw), 2 – B (`gtk_window_set_default_size` w `my_application.cc`), 3 – C (`applicationWillFinishLaunching` w `FlutterAppDelegate.mm`; runner tylko dziedziczy po tej klasie), 4 – B (runner podłącza `first_frame_cb` do sygnału `first-frame`; sam sygnał wysyła embedder), 5 – A (`AppBar` z tekstem z ARB), 6 – C (`FlutterRenderer.mm`).

</details>

### Ćwiczenie 2: Zamrożone okno (Przewidź wynik)

Przycisk w aplikacji wywołuje synchronicznie funkcję w Darcie, która liczy coś przez pięć sekund. W tym czasie użytkownik próbuje przeciągnąć krawędź okna, żeby je powiększyć. Co zobaczy na macOS i Linuksie? Czy zmieniłoby się coś, gdyby obliczenie odbywało się w osobnym isolate'cie (`Isolate.run`)?

<details>
<summary>Odpowiedź</summary>

Dart działa na wątku platformy, więc przez pięć sekund pętla zdarzeń AppKit albo GTK nie dostaje czasu: okno nie przerysuje się w nowym rozmiarze, a system po chwili może uznać aplikację za niereagującą. Zdarzenia czekają w kolejce i zostaną obsłużone dopiero po zakończeniu obliczenia. Z `Isolate.run` obliczenie idzie na osobny wątek z własną pamięcią, a wątek platformy dalej obsługuje okno i rysuje klatki; wynik wraca do głównego isolate'u jako wiadomość.

</details>

### Ćwiczenie 3: Bundle w kawałkach (Pytanie)

Kolega skopiował z `build/linux/arm64/release/bundle/` sam plik `pulpit` do `~/bin` i uruchomił go stamtąd. Aplikacja nie wystartowała. Dlaczego? Co trzeba rozprowadzać zamiast tego?

<details>
<summary>Odpowiedź</summary>

`fl_dart_project_new` szuka skompilowanego Darta i zasobów względem katalogu pliku wykonywalnego: `lib/libapp.so`, `data/flutter_assets`, `data/icudtl.dat`. Do tego plik `pulpit` ma zapisaną ścieżkę wyszukiwania bibliotek `$ORIGIN/lib` (`CMAKE_INSTALL_RPATH` w `linux/CMakeLists.txt`), więc nie znajdzie `libflutter_linux_gtk.so` poza bundlem. Rozprowadza się cały katalog `bundle/` (np. w `/opt/pulpit/`), a do `~/bin` co najwyżej dowiązanie do `/opt/pulpit/pulpit`. Paczki z działu 4 robią właśnie to.

</details>

## Ściągawka

| Pojęcie / plik | Co to jest | Uwagi |
|---|---|---|
| embedder | `FlutterMacOS.framework`, `libflutter_linux_gtk.so` | źródła w `engine/src/flutter/shell/platform/{darwin/macos,linux}` |
| runner | `macos/Runner/`, `linux/runner/` | twój kod, możesz go zmieniać |
| `AppDelegate.swift` | punkt wejścia macOS (`@main`), dziedziczy po `FlutterAppDelegate` | zamknięcie ostatniego okna kończy aplikację |
| `MainMenu.xib` | menu i okno `MainFlutterWindow` | `APP_NAME` zamienia embedder |
| `MainFlutterWindow.swift` | tworzy `FlutterViewController`, a ten silnik | silnik rusza w `viewWillAppear` |
| `main.cc`, `my_application.cc` | `GtkApplication`, okno, `FlView` | okno widoczne po pierwszej klatce |
| wątek platformy | pętla AppKit/GTK i twój Dart | długie obliczenia do isolate'u |
| Impeller | renderowanie: Metal (macOS), OpenGL (Linux) | `FLTEnableImpeller`, `FLUTTER_LINUX_RENDERER` |
| kanał `flutter/platform` | schowek, dźwięk, wyjście z aplikacji | tytułu okna nie obsługuje |
| `pulpit.app` | bundle macOS | `FlutterMacOS.framework`, `App.framework` |
| `bundle/` | bundle Linuksa | `lib/libapp.so`, `data/flutter_assets`, rozprowadzać w całości |

## Podsumowanie

1. Embedder to część Fluttera napisana dla jednej platformy. Gotową część dostajesz z Flutterem, a runner w `macos/Runner/` i `linux/runner/` należy do twojego projektu i możesz go zmieniać.
2. Na macOS start prowadzi przez `AppDelegate` (`FlutterAppDelegate`), `MainMenu.xib` i `MainFlutterWindow`, który tworzy `FlutterViewController` i silnik. Na Linuksie przez `main.cc`, `GtkApplication` i `FlView`; okno pokazuje się dopiero po pierwszej klatce.
3. Twój Dart działa na głównym wątku procesu, razem z pętlą zdarzeń AppKit albo GTK. Długa praca w Darcie zamraża całe okno, a wywołania kodu natywnego nie zmieniają wątku.
4. Rysuje Impeller: przez Metal na macOS i OpenGL na Linuksie.
5. Dart rozmawia z systemem przez kanały platformowe. Embeddery obsługują ograniczony zestaw wiadomości i nie ma wśród nich tytułu ani rozmiaru okna. To, czego brakuje, dopisuje runner, pakiet albo twój kod natywny.

<!-- nawigacja -->

---

**Poprzednia część:** [3. Języki i motywy](../../03-jezyki-i-motywy/03-projekt/01-ustawienia-tablicy.md) · **Następny moduł:** [0.2 Projekt pulpit](02-projekt.md) · [Spis treści](../../README.md#część-4-flutter-na-desktopie-macos-i-linux)
