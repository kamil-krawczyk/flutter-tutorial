---
id: "1.1"
title: "Okno"
difficulty: "intermediate"
section: "01-okno"
prerequisites:
  - "Projekt pulpit"
---

# 1.1 Okno

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Projekt pulpit](../00-start/02-projekt.md); z części 2 [Ustawienia: język i motyw jako providery](../../02-riverpod/02-aplikacja/07-ustawienia.md); z części 3 [Przełączanie języka w trakcie działania](../../03-jezyki-i-motywy/01-jezyki/04-przelaczanie.md) (preferencje z pamięcią podręczną)
- **Cele nauki:**
  1. Wiedzieć, co o oknie wie i może Dart we Flutterze 3.50, a co trzeba zrobić w kodzie natywnym
  2. Ustawić rozmiar startowy i najmniejszy okna w `MainFlutterWindow.swift` i `my_application.cc`
  3. Ocenić pakiet `window_manager` i używać go do tytułu, położenia i pełnego ekranu
  4. Zapamiętywać rozmiar i położenie okna między uruchomieniami przez Riverpoda i `shared_preferences`
  5. Pytać o niezapisane zmiany przy zamykaniu aplikacji przez `AppLifecycleListener.onExitRequested` i wiedzieć, jak ta prośba przechodzi przez embedder macOS i Linuksa

---

Okno aplikacji z modułu 0.2 ma rozmiar wpisany w szablon (800 × 600 na macOS, 1280 × 720 na Linuksie), da się je zmniejszyć do kilku pikseli, nosi tytuł „pulpit” w każdym języku, przy każdym uruchomieniu pojawia się w tym samym miejscu i zamyka się bez słowa, nawet gdy użytkownik właśnie coś napisał. W przykładzie to nie przeszkadza, w notatniku używanym na co dzień już tak.

Pierwszy odruch to dopisać `AppLifecycleListener`, który przy wyjściu pyta o niezapisane zmiany, i uznać sprawę za załatwioną. Sprawdzony tylko skrótem Cmd+Q działa, ale przycisk zamknięcia okna na macOS idzie inną drogą: okno znika, zanim pytanie zdąży się na nim pokazać.

W tym module zbudujesz ekran `lib/m1_1/okno.dart`: pole notatki ze znacznikiem niezapisanych zmian i informacją o oknie. Okno będzie mieć własny rozmiar startowy i najmniejszy, przetłumaczony tytuł i przycisk pełnego ekranu, zapamięta swój rozmiar i położenie, a przy zamykaniu z niezapisanymi zmianami zapyta użytkownika. Po drodze zobaczysz, które z tych rzeczy robi Dart, które runner, a które pakiet `window_manager`, i jedną pułapkę macOS, przez którą aplikacja może zostać bez okna.

## 1. Co Dart wie o oknie

Zacznijmy od tego, co daje sam Flutter. Rozmiar obszaru, w którym rysuje Flutter, i gęstość pikseli znasz z części 1: `MediaQuery.sizeOf(context)` w punktach logicznych i `MediaQuery.devicePixelRatioOf(context)`. Pochodzą z `FlutterView`, czyli z widoku, który embedder zgłosił silnikowi, i zmieniają się, gdy użytkownik zmienia rozmiar okna. Ekran z tego modułu pokazuje ten rozmiar na bieżąco.

To jednak tylko odczyt, i to tylko obszaru Fluttera, bez ramki i paska tytułu. We Flutterze 3.50 na kanale stable Dart **nie ma API**, które ustawia rozmiar, położenie, tytuł albo tryb pełnoekranowy okna. Eksperymentalne API wielu okien (`WindowController` w `widgets/_window.dart`) jest oznaczone jako `@internal`, a działa dopiero po włączeniu flagi funkcji `windowing`, dostępnej tylko na kanale `master`; wrócimy do niego w [module 2.3](../02-dane/03-zasobnik-okna.md). Z modułu 0.1 wiesz też, że `onGenerateTitle` nie zmienia tytułu okna, bo embeddery desktopowe nie obsługują wiadomości `SystemChrome.setApplicationSwitcherDescription`. Jedyną rzeczą związaną z oknem, którą Flutter obsługuje w Darcie na obu platformach, jest **prośba o zamknięcie aplikacji**: embedder pyta Darta, czy może zakończyć działanie. Tym zajmie się sekcja 6.

Zostają trzy drogi:

| Droga | Kiedy | W tym module |
|---|---|---|
| kod natywny w runnerze | wszystko, co ma obowiązywać, zanim Dart wystartuje | rozmiar startowy i najmniejszy, przycisk zamknięcia na macOS |
| pakiet z kodem natywnym | to, co Dart ma zmieniać w trakcie działania | tytuł, położenie, rozmiar, pełny ekran (`window_manager`) |
| własny kanał platformowy | gdy pakiet nie istnieje albo nie pasuje | [moduł 3.1](../03-natywne/01-kanaly.md) |

## 2. Rozmiar startowy i najmniejszy: w runnerze

Rozmiar startowy dotyczy chwili, w której Dart jeszcze nic nie wie. Na macOS okno istnieje i jest widoczne, zanim silnik uruchomi `main()` ([moduł 0.1](../00-start/01-w-pigulce.md#macos)). Gdyby rozmiar ustawiał dopiero Dart, użytkownik zobaczyłby najpierw okno 800 × 600, a potem skok. Najmniejszy rozmiar ustawiony natywnie obowiązuje z kolei w każdym przykładzie projektu, także w tych, które o oknie nic nie wiedzą. Oba ustawienia należą więc do runnera.

Na macOS rozmiar ustawia się w `MainFlutterWindow.awakeFromNib`, po przypisaniu kontrolera Fluttera. `setContentSize` ustala rozmiar **obszaru treści**, czyli bez paska tytułu: to samo, co Flutter zobaczy jako `MediaQuery.sizeOf`. `contentMinSize` to najmniejszy obszar treści, na jaki AppKit pozwoli przy zmianie rozmiaru. Wartości są w punktach, nie w pikselach: na ekranie Retina okno 1000 × 700 punktów ma 2000 × 1400 pikseli. `center()` stawia okno na środku ekranu.

> **Jak czytać kod.** Zmiany w znanych plikach są pokazane jako diff: linie z `+` dodajesz, z `-` usuwasz, pozostałe to kontekst, który pomaga znaleźć miejsce. `…` oznacza pominięty fragment pliku. Pełny plik po zmianach jest pod diffem, w rozwijanej sekcji. W Swifcie i C++ pierwszy wiersz bloku `// plik: …` to tylko etykieta, tak jak w Darcie.

Zmień `macos/Runner/MainFlutterWindow.swift`:

```diff
     let flutterViewController = FlutterViewController()
-    let windowFrame = self.frame
     self.contentViewController = flutterViewController
-    self.setFrame(windowFrame, display: true)
+
+    // Rozmiar startowy i najmniejszy obszaru Fluttera, w punktach.
+    // Obowiązują od pierwszej chwili, zanim Dart cokolwiek narysuje.
+    self.setContentSize(NSSize(width: 1000, height: 700))
+    self.contentMinSize = NSSize(width: 480, height: 360)
+    self.center()
```

Szablon zapamiętywał ramkę okna i przywracał ją po przypisaniu kontrolera, żeby zachować rozmiar z pliku `MainMenu.xib`. Skoro rozmiar ustawiasz sam, te dwie linie są zbędne. Pełny plik jest w sekcji 7, bo dojdzie do niego jeszcze jedna metoda.

Na Linuksie rozmiar startowy ustawia w `my_application_activate` już istniejące wywołanie `gtk_window_set_default_size`. Zmień w nim liczby. Najmniejszy rozmiar najprościej wyrazić przez widget Fluttera: `gtk_widget_set_size_request` mówi GTK, że `FlView` potrzebuje co najmniej 480 × 360 punktów, a GTK nie pozwoli zmniejszyć okna poniżej tego, czego potrzebuje jego zawartość, i przekaże to menedżerowi okien. Tu także jednostką są punkty: przy skalowaniu ekranu 2× GTK sam przeliczy je na piksele. Zmień `linux/runner/my_application.cc`:

```diff
 
   GtkWindow* window =
       GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
-  gtk_window_set_default_size(window, 1280, 720);
+  // Rozmiar startowy okna, jak setContentSize na macOS.
+  gtk_window_set_default_size(window, 1000, 700);
 
   // If you want to use a header bar, uncomment the following lines.
   // Header bars are commonly used in GNOME based desktop environments and
 …
   // for transparent.
   gdk_rgba_parse(&background_color, "#000000");
   fl_view_set_background_color(view, &background_color);
+  // Najmniejszy rozmiar obszaru Fluttera: okno nie zmieści mniejszego.
+  gtk_widget_set_size_request(GTK_WIDGET(view), 480, 360);
   gtk_widget_show(GTK_WIDGET(view));
   gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));
 
```

<details><summary>Pełny plik po zmianach: <code>linux/runner/my_application.cc</code> (132 linie)</summary>

```cpp
// plik: linux/runner/my_application.cc
#include "my_application.h"

#include <flutter_linux/flutter_linux.h>

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);

  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  // Rozmiar startowy okna, jak setContentSize na macOS.
  gtk_window_set_default_size(window, 1000, 700);

  // If you want to use a header bar, uncomment the following lines.
  // Header bars are commonly used in GNOME based desktop environments and
  // allow additional widgets to be added to the title bar.
  // See https://docs.gtk.org/gtk3/class.HeaderBar.html
  // GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
  // gtk_widget_show(GTK_WIDGET(header_bar));
  // gtk_header_bar_set_show_close_button(header_bar, TRUE);
  // gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));

  gtk_window_set_title(window, "pulpit");

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  // Najmniejszy rozmiar obszaru Fluttera: okno nie zmieści mniejszego.
  gtk_widget_set_size_request(GTK_WIDGET(view), 480, 360);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_NON_UNIQUE, nullptr));
}
```

</details>

Kod natywny zmienia się dla wszystkich przykładów naraz. Po zmianie zbuduj aplikację na obu platformach i sprawdź, czy wcześniejsze przykłady działają jak dotąd (`flutter build macos` i `flutter build linux`). Na Linuksie okno startuje w rozmiarze 1000 × 700, a próba zmniejszenia go do 200 × 200 (np. poleceniem `xdotool windowsize`) kończy się na 480 × 360.

> **Na desktopie:** rozmiar okna jest prośbą, nie rozkazem. Ostateczny rozmiar i położenie ustala menedżer okien (na Linuksie) albo system (na macOS), który bierze pod uwagę wielkość ekranu, pasek menu i Dock. Okno 1000 × 700 na ekranie 1280 × 800 zmieści się, ale na mniejszym system albo menedżer okien je dopasuje.

## 3. Pakiet `window_manager`: ocena

Do zmian okna w trakcie działania potrzebny jest kod natywny, który Dart może wywołać. Najpopularniejszym pakietem do tego jest `window_manager`. Zanim go dodasz, oceń go jak każdy pakiet z kodem natywnym, który będzie działać w procesie twojej aplikacji:

| Cecha | `window_manager` 0.7.2 |
|---|---|
| autorzy, licencja | LeanFlutter (leanflutter.dev), MIT |
| wersja i data | 0.7.2 z 1 grudnia 2026; wymaga Fluttera 3.50 i Darta 3.14 |
| platformy | macOS, Linux, Windows |
| popularność (pub.dev) | 160/160 punktów, ponad milion pobrań w 30 dni |
| budowa | od wersji 0.6.0 (listopad 2026) cienka warstwa nad pakietem `nativeapi` 0.6.3: jedna biblioteka C++ dla wszystkich platform wywoływana przez FFI |
| budowanie | pakiet `cnativeapi` kompiluje bibliotekę C++ przy każdym czystym buildzie (hook `hook/build.dart` z `native_toolchain_c`); na Linuksie potrzebuje nagłówków GTK 3, X11 i Xi (`libgtk-3-dev libx11-dev libxi-dev`) |
| co dokłada do bundla | `cnativeapi.framework` na macOS, `lib/libcnativeapi.so` na Linuksie (ok. 2 MB) |
| konfiguracja | żadnej w runnerze (wersje 0.5.x wymagały zmian w `MainFlutterWindow.swift` i `my_application.cc`) |

Dwie rzeczy z tej tabeli wymagają komentarza. Po pierwsze, pakiet jest świeżo przepisany: wersja 0.6.0 z listopada 2026 zastąpiła kod natywny dla każdej platformy wspólnym rdzeniem `nativeapi`, a stare API przeniosła do `package:window_manager/legacy.dart` i oznaczyła jako `@Deprecated`. Przykłady z internetu z `windowManager.ensureInitialized()` i `WindowOptions` dotyczą starego API. W tej części używamy nowego (`WindowManager.instance.getCurrent()` i obiekt `Window`). Po drugie, rdzeń na macOS podmienia w czasie działania implementacje kilku metod AppKit (m.in. `performClose:` okna i `applicationShouldTerminate:` delegata aplikacji), żeby zgłaszać zdarzenia okna; widać to w `cxx_impl/src/platform/macos/window_close_macos.mm` i `application_macos.mm` pakietu `cnativeapi`. Autorzy zadbali o to, żeby `AppLifecycleListener.onExitRequested` dalej działał (piszą o tym w komentarzu w `application_macos.mm`), i w sekcji 6 sprawdzisz to w praktyce. Pamiętaj jednak o tym kodzie, gdy będziesz szukać przyczyny dziwnego zachowania okna: zmienia aplikację spoza twojego projektu.

Alternatywą jest własny kanał platformowy z kilkoma metodami w Swifcie i C++. To więcej pracy (i temat [modułu 3.1](../03-natywne/01-kanaly.md)), za to pełna kontrola. Tutaj korzyść z pakietu przeważa: jedno API dla obu platform, bez zmian w runnerze. Dodaj go:

```console
$ flutter pub add window_manager
Resolving dependencies...
Downloading packages...
+ cnativeapi 0.6.3
  material_color_utilities 0.13.0 (0.13.1 available)
+ native_toolchain_c 0.19.7
+ nativeapi 0.6.3
+ nativeapi_flutter 0.6.3
+ process 5.0.6
  test_api 0.7.14 (0.7.16 available)
+ window_manager 0.7.2
Changed 6 dependencies!
2 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

Pierwszy `flutter build macos` po dodaniu pakietu trwa dłużej, bo kompiluje rdzeń C++. Żeby dostęp do okna dało się w testach zastąpić, cały projekt sięga po nie przez jeden provider:

```dart nocheck
/// Natywne okno aplikacji albo null (np. w testach, gdzie okna nie ma).
@Riverpod(keepAlive: true)
Window? okno(Ref ref) => WindowManager.instance.getCurrent();
```

`getCurrent()` zwraca okno aplikacji: na macOS główne okno `NSApplication` (albo pierwsze z jej okien), na Linuksie aktywne okno GTK, a gdy go nie ma, pierwsze widoczne, w ostateczności także okno jeszcze niepokazane. Ostatni przypadek jest dla nas ważny: komentarz w `window_manager_linux.cpp` wyjaśnia, że runner Fluttera pokazuje okno dopiero po pierwszej klatce, a kod Darta, który chce je przygotować, działa wcześniej. W testach widgetów nie ma okna, więc testy podstawiają `null`.

## 4. Ekran i teksty

Ekran `EkranOkna` to `ConsumerStatefulWidget`: stan lokalny widgetu (słuchacz cyklu życia z sekcji 6) trzyma w `State`, a stan aplikacji czyta z providerów. Ma dwa przyciski na pasku aplikacji (wyśrodkuj, pełny ekran), dwa wiersze informacji o oknie, pole notatki i przycisk „Zapisz”, który na razie tylko zdejmuje znacznik niezapisanych zmian; prawdziwy zapis do pliku dojdzie w [module 2.1](../02-dane/01-pliki.md). Znacznik to najprostszy możliwy provider:

```dart nocheck
/// Czy notatka ma zmiany, których użytkownik nie zapisał.
@riverpod
class Niezapisane extends _$Niezapisane {
  @override
  bool build() => false;

  void ustaw(bool wartosc) => state = wartosc;
}
```

Pole tekstowe ustawia go przy każdej zmianie, a przycisk „Zapisz” go zdejmuje:

```dart nocheck
                onChanged: (_) =>
                    ref.read(niezapisaneProvider.notifier).ustaw(true),
```

Wszystkie teksty ekranu, dialogu i podpowiedzi przycisków są w ARB. Dopisz do `lib/l10n/app_pl.arb`:

```json
  "anuluj": "Anuluj",
  "@anuluj": {"description": "Przycisk zamykający dialog bez zmian"},
  "oknoRozmiar": "Obszar okna: {szerokosc} × {wysokosc} punktów",
  "@oknoRozmiar": {
    "description": "Rozmiar obszaru, w którym rysuje Flutter, w punktach logicznych",
    "placeholders": {"szerokosc": {"type": "int"}, "wysokosc": {"type": "int"}}
  },
  "oknoGeometria": "Zapamiętana treść okna: x {x}, y {y}, {szerokosc} × {wysokosc}",
  "@oknoGeometria": {
    "description": "Zapamiętane położenie i rozmiar obszaru treści okna (bez ramki i paska tytułu)",
    "placeholders": {
      "x": {"type": "int"},
      "y": {"type": "int"},
      "szerokosc": {"type": "int"},
      "wysokosc": {"type": "int"}
    }
  },
  "oknoBrakGeometrii": "Okno jeszcze się nie ruszyło: brak zapamiętanej geometrii",
  "@oknoBrakGeometrii": {"description": "Gdy nic nie zapisano z poprzednich uruchomień"},
  "oknoWysrodkuj": "Wyśrodkuj okno",
  "@oknoWysrodkuj": {"description": "Podpowiedź przycisku, który przesuwa okno na środek ekranu"},
  "oknoPelnyEkran": "Pełny ekran",
  "@oknoPelnyEkran": {"description": "Podpowiedź przycisku, który włącza i wyłącza pełny ekran"},
  "oknoPodpowiedz": "Pisz tutaj. Potem spróbuj zamknąć okno.",
  "@oknoPodpowiedz": {"description": "Podpowiedź w pustym polu notatki"},
  "oknoZapisz": "Zapisz",
  "@oknoZapisz": {"description": "Przycisk zapisu notatki"},
  "oknoNiezapisane": "Niezapisane zmiany",
  "@oknoNiezapisane": {"description": "Stan notatki zmienionej od ostatniego zapisu"},
  "oknoZapisane": "Wszystko zapisane",
  "@oknoZapisane": {"description": "Stan notatki bez zmian od ostatniego zapisu"},
  "oknoZamknacTytul": "Zamknąć bez zapisywania?",
  "@oknoZamknacTytul": {"description": "Tytuł dialogu przy zamykaniu aplikacji z niezapisanymi zmianami"},
  "oknoZamknacTresc": "Notatka ma niezapisane zmiany. Po zamknięciu przepadną.",
  "@oknoZamknacTresc": {"description": "Treść dialogu przy zamykaniu aplikacji z niezapisanymi zmianami"},
  "oknoZamknijBezZapisu": "Zamknij bez zapisu",
  "@oknoZamknijBezZapisu": {"description": "Przycisk dialogu: zamyka aplikację i porzuca zmiany"},
  "oknoZamknij": "Zamknij aplikację",
  "@oknoZamknij": {"description": "Podpowiedź przycisku, który zamyka aplikację z pytaniem o niezapisane zmiany (ćwiczenie 1.1)"}
```

i do `lib/l10n/app_en.arb`:

```json
  "anuluj": "Cancel",
  "oknoRozmiar": "Window area: {szerokosc} × {wysokosc} points",
  "oknoGeometria": "Saved window content: x {x}, y {y}, {szerokosc} × {wysokosc}",
  "oknoBrakGeometrii": "The window has not moved yet: no saved geometry",
  "oknoWysrodkuj": "Center window",
  "oknoPelnyEkran": "Full screen",
  "oknoPodpowiedz": "Type here. Then try to close the window.",
  "oknoZapisz": "Save",
  "oknoNiezapisane": "Unsaved changes",
  "oknoZapisane": "All saved",
  "oknoZamknacTytul": "Close without saving?",
  "oknoZamknacTresc": "The note has unsaved changes. They will be lost when you close.",
  "oknoZamknijBezZapisu": "Close without saving",
  "oknoZamknij": "Close the app"
```

`anuluj` nie ma przedrostka, bo przyda się w wielu modułach. `oknoZamknij` będzie potrzebny w ćwiczeniu 1. Po zmianie ARB uruchom `flutter gen-l10n`.

## 5. Tytuł okna z tłumaczeń

Tytuł okna to tekst dla użytkownika, więc musi pochodzić z ARB i zmieniać się razem z językiem aplikacji. `Window` z pakietu ma właściwość `title`. Gdzie ją ustawić? Nie w `build`: `build` ma opisywać interfejs, a nie wykonywać efektów ubocznych, i Flutter może go wołać często, nawet w każdej klatce animacji. Właściwym miejscem jest `didChangeDependencies` w `State`. Flutter wywołuje je po `initState` i potem za każdym razem, gdy zmieni się coś, od czego widget zależy przez `context`. `context.l10n` to wyszukanie `Localizations` w drzewie, więc zmiana języka wywoła tę metodę ponownie:

```dart nocheck
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Tytuł okna z tłumaczeń; zmieni się razem z językiem aplikacji.
    ref.read(oknoProvider)?.title = context.l10n.tytulAplikacji;
  }
```

`ref.read`, a nie `ref.watch`, bo nie chcemy przebudowy, tylko jednorazowego odczytu okna. Znak `?.` obsługuje testy, w których okna nie ma.

Do chwili, gdy Dart ustawi tytuł, okno nosi nazwę z projektu natywnego. Na Linuksie użytkownik jej nie zobaczy, bo okno pokazuje się dopiero po pierwszej klatce, a `didChangeDependencies` działa przed nią. Na macOS okno jest widoczne od początku, więc tytuł „pulpit” istnieje przez krótką chwilę startu. Jeśli to przeszkadza, zmień `PRODUCT_NAME` w `macos/Runner/Configs/AppInfo.xcconfig` na nazwę, która nie wymaga tłumaczenia; zmienisz przy tym jednak nazwę pakietu `.app` ([moduł 4.1](../04-dystrybucja/01-macos.md)).

Czy `onGenerateTitle` z ramy przykładów jest w takim razie bezużyteczne? Nie: Flutter wysyła tytuł kanałem platformy, tylko embeddery desktopowe go ignorują. Pokazuje to test faktów, który przechwytuje wiadomości kanału `flutter/platform`:

```dart
// plik: test/m1_1/fakty_test.dart
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/wspolne/aplikacja.dart';

void main() {
  testWidgets('onGenerateTitle wysyła tytuł kanałem platformy', (tester) async {
    final wywolania = <MethodCall>[];
    final komunikator = tester.binding.defaultBinaryMessenger;
    komunikator.setMockMethodCallHandler(SystemChannels.platform, (
      wywolanie,
    ) async {
      wywolania.add(wywolanie);
      return null;
    });
    addTearDown(
      () => komunikator.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: Placeholder())),
    );

    // Tę wiadomość obsługuje web (tytuł karty); embeddery macOS i Linuksa
    // jej nie znają, więc tytuł okna się nie zmienia.
    final tytul = wywolania.singleWhere(
      (wywolanie) =>
          wywolanie.method == 'SystemChrome.setApplicationSwitcherDescription',
    );
    expect((tytul.arguments as Map)['label'], 'Notepad');
  });
}
```

## 6. Zamykanie z pytaniem: `AppLifecycleListener.onExitRequested`

Użytkownik napisał coś w notatce i zamyka aplikację: przyciskiem okna, skrótem Cmd+Q albo z menu. Aplikacja powinna zapytać, czy porzucić zmiany. We Flutterze robi to `AppLifecycleListener` z parametrem `onExitRequested`: funkcją asynchroniczną, która zwraca `AppExitResponse.exit` (zamknij) albo `AppExitResponse.cancel` (zostań). Funkcja może najpierw pokazać dialog i poczekać na odpowiedź, bo embedder czeka na wynik.

### Jak to działa

Prośba o zamknięcie zaczyna się w embedderze i idzie do Darta kanałem `flutter/platform` jako wywołanie `System.requestAppExit` z typem `cancelable`. Framework (`ServicesBinding`) przekazuje ją do `WidgetsBinding.handleRequestAppExit`, które pyta wszystkich obserwatorów, w tym każdy `AppLifecycleListener`. Jeśli choć jeden odpowie `cancel`, wynikiem jest `cancel`, a embedder nie kończy procesu.

```mermaid
sequenceDiagram
    actor U as Użytkownik
    participant E as Embedder (AppKit / GTK)
    participant F as Framework Fluttera
    participant L as AppLifecycleListener
    U->>E: zamyka okno albo aplikację
    E->>F: System.requestAppExit (cancelable)
    F->>L: onExitRequested()
    L->>U: dialog „Zamknąć bez zapisywania?”
    U->>L: Anuluj albo Zamknij bez zapisu
    L-->>F: AppExitResponse.cancel / exit
    F-->>E: {"response": "cancel" / "exit"}
    E->>E: exit: kończy aplikację
```

Skąd embedder wie, że ma zapytać? Na Linuksie `FlView` przy pierwszym przygotowaniu do rysowania podłącza się do sygnału `delete-event` okna, który GTK wysyła, gdy użytkownik zamyka okno (przycisk na ramce, Alt+F4, polecenie menedżera okien). Obsługa zatrzymuje domyślne zamknięcie i pyta Darta:

```cpp zrodlo
// Signal handler for GtkWidget::delete-event
static gboolean window_delete_event_cb(FlView* self) {
  fl_engine_request_app_exit(self->engine);
  // Stop the event from propagating.
  return TRUE;
}
```

Na macOS pytanie zadaje `FlutterAppDelegate` w `applicationShouldTerminate:`, czyli przy każdej prośbie o zakończenie aplikacji (Cmd+Q, „Zakończ” z menu, wylogowanie). Od razu odpowiada systemowi „nie teraz” (`NSTerminateCancel`), wysyła pytanie do Darta, a gdy Dart odpowie `exit`, sam ponownie wywołuje zakończenie, tym razem już bez pytania (`FlutterAppDelegate.mm` i `FlutterEngineTerminationHandler` w `FlutterEngine.mm`).

Na obu platformach jest jeden warunek: Dart musi wcześniej zgłosić gotowość wiadomością `System.initializationComplete`. Do tego czasu embedder zamyka aplikację bez pytania (`request_app_exit` w `fl_platform_handler.cc`, `acceptingRequests` w `FlutterEngine.mm`). Wysyła ją `ServicesBinding` przy inicjalizacji, czyli w praktyce przy `WidgetsFlutterBinding.ensureInitialized()` albo `runApp`.

### Kod

Słuchacz powstaje w `initState` i musi zostać zwolniony w `dispose`, jak każdy obiekt, który rejestruje się w `WidgetsBinding`:

```dart nocheck
  late final AppLifecycleListener _cyklZycia;

  @override
  void initState() {
    super.initState();
    _cyklZycia = AppLifecycleListener(onExitRequested: _pytajPrzedWyjsciem);
  }
```

Sama decyzja: bez niezapisanych zmian zamykamy od razu, inaczej pokazujemy dialog. Dialog zwraca `true` dla „Zamknij bez zapisu”, `false` dla „Anuluj” i `null`, gdy użytkownik zamknie go klawiszem Escape albo kliknięciem obok; dwa ostatnie przypadki znaczą „zostań”:

```dart nocheck
  Future<AppExitResponse> _pytajPrzedWyjsciem() async {
    if (!ref.read(niezapisaneProvider)) return AppExitResponse.exit;
    final zamknac = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.oknoZamknacTytul),
        content: Text(context.l10n.oknoZamknacTresc),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.anuluj),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.oknoZamknijBezZapisu),
          ),
        ],
      ),
    );
    return zamknac == true ? AppExitResponse.exit : AppExitResponse.cancel;
  }
```

> **Pułapka:** `AppExitResponse` nie przychodzi z `package:material_ui/material_ui.dart` ani z `package:flutter/services.dart`. To typ z `dart:ui`, którego żadna biblioteka frameworka nie eksportuje dalej. Bez osobnego importu analizator zgłasza `The name 'AppExitResponse' isn't a type, so it can't be used as a type argument.` Dlatego `okno.dart` zaczyna się od `import 'dart:ui' show AppExitResponse;`.

W prawdziwej aplikacji dodaj jeszcze zabezpieczenie przed drugą prośbą. Framework woła `onExitRequested` przy każdej próbie zamknięcia, więc drugie Cmd+Q w czasie pytania otworzy drugi dialog na pierwszym. Zapamiętaj w stanie `Future` pierwszego pytania i zwracaj go, dopóki użytkownik nie odpowie.

Tak wygląda pytanie po próbie zamknięcia aplikacji z niezapisaną notatką, na macOS (ciemny motyw systemu) i na Linuksie:

![Okno macOS „Notatnik” w ciemnym motywie z dialogiem „Zamknąć bez zapisywania?”, treścią „Notatka ma niezapisane zmiany. Po zamknięciu przepadną.” i przyciskami „Anuluj” i „Zamknij bez zapisu”](img/m1_1_zamykanie_macos.png)

![Okno Linuksa z ramką prostego menedżera okien i tytułem „Notatnik”, w polu notatki tekst „Lista zakupow”, na wierzchu ten sam dialog w jasnym motywie](img/m1_1_zamykanie_linux.png)

Na Linuksie zamknięcie okna możesz wywołać także z terminala poleceniem `wmctrl -c Notatnik`, które prosi menedżera okien o zamknięcie okna tak samo jak przycisk na ramce. Bez zmian w notatce aplikacja kończy działanie od razu, z niezapisaną notatką pokazuje dialog i działa dalej, dopóki użytkownik nie wybierze. Na macOS tę samą prośbę wyśle z terminala AppleScript (`osascript -e 'tell application id "pl.tutorial.pulpit" to quit'`), czyli tą samą drogą co Cmd+Q. Nie zdziw się, że `osascript` kończy się wtedy błędem o kodzie -128 (anulowane przez użytkownika), także gdy aplikacja się zamknie, bo `FlutterAppDelegate` najpierw zawsze odpowiada systemowi „nie teraz”, a dopiero potem, po odpowiedzi Darta, kończy aplikację sam.

Prośby z zewnątrz, których nie da się anulować, omijają to wszystko: `kill` z terminala, „Wymuś koniec” w macOS albo `exit()` z `dart:io` kończą proces bez pytania. Dlatego pytanie o niezapisane zmiany chroni przed pomyłką użytkownika, ale nie zastępuje zapisu automatycznego.

### Test

Embeddera w teście nie ma, ale prośbę o zamknięcie można wywołać ręcznie: `tester.binding.handleRequestAppExit()` to ta sama metoda, którą framework woła po otrzymaniu `System.requestAppExit`. Zwraca `Future`, który skończy się dopiero po odpowiedzi słuchacza, więc test najpierw ją wywołuje, potem pompuje klatki i klika w dialog, a na końcu czeka na wynik. Preferencje w testach to magazyn w pamięci z `test/flutter_test_config.dart` (sekcja 8):

```dart
// plik: test/m1_1/zamykanie_test.dart
import 'dart:ui' show AppExitResponse;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_1/okno.dart';
import 'package:pulpit/m1_1/preferencje.dart';
import 'package:pulpit/wspolne/aplikacja.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pokazEkran(WidgetTester tester) async {
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencjeProvider.overrideWithValue(preferencje),
        // W teście nie ma natywnego okna.
        oknoProvider.overrideWithValue(null),
      ],
      child: const AplikacjaPrzykladu(ekran: EkranOkna()),
    ),
  );
}

void main() {
  testWidgets('bez zmian: wyjście bez pytania', (tester) async {
    await pokazEkran(tester);
    expect(await tester.binding.handleRequestAppExit(), AppExitResponse.exit);
  });

  testWidgets('niezapisane zmiany: pytanie, Anuluj zatrzymuje wyjście', (
    tester,
  ) async {
    await pokazEkran(tester);
    await tester.enterText(find.byType(TextField), 'Lista zakupów');
    await tester.pump();

    final odpowiedz = tester.binding.handleRequestAppExit();
    await tester.pumpAndSettle();
    expect(find.text('Close without saving?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await odpowiedz, AppExitResponse.cancel);
    expect(find.text('Unsaved changes'), findsOneWidget);
  });

  testWidgets('niezapisane zmiany: „Zamknij bez zapisu” pozwala wyjść', (
    tester,
  ) async {
    await pokazEkran(tester);
    await tester.enterText(find.byType(TextField), 'Lista zakupów');
    await tester.pump();

    final odpowiedz = tester.binding.handleRequestAppExit();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close without saving'));
    await tester.pumpAndSettle();
    expect(await odpowiedz, AppExitResponse.exit);
  });
}
```

## 7. Pułapka macOS: przycisk zamknięcia okna

Na Linuksie przycisk zamknięcia okna przechodzi przez `delete-event`, więc pyta Darta. Na macOS kolejność jest inna.

> **Pułapka:** na macOS przycisk zamknięcia okna (czerwone kółko) najpierw zamyka okno, a dopiero potem `AppDelegate` z szablonu kończy aplikację, bo `applicationShouldTerminateAfterLastWindowClosed` zwraca `true`. Pytanie do Darta pada więc wtedy, gdy okna już nie ma. Widać to na przykładzie z samym `AppLifecycleListener`, który zawsze odpowiada `cancel`: po kliknięciu przycisku zamknięcia (można je wywołać z kodu przez `performClose`) w logu pojawia się `onExitRequested`, okno znika, a proces działa dalej, bez żadnego okna. Dialog z pytaniem nie miałby gdzie się pokazać.

Rozwiązaniem jest odwrócenie kolejności: przycisk okna ma najpierw zapytać, a dopiero potem zamknąć. AppKit przed zamknięciem okna pyta jego delegata metodą `windowShouldClose(_:)`. `MainFlutterWindow` może być delegatem samego siebie, a w tej metodzie zamiast zamykać okno poprosić o zakończenie całej aplikacji i zwrócić `false`. Prośba `NSApp.terminate` trafia do `applicationShouldTerminate:`, czyli do tej samej drogi co Cmd+Q: okno zostaje, Dart pyta użytkownika, a przy odpowiedzi `exit` aplikacja kończy się razem z oknem.

```diff
-class MainFlutterWindow: NSWindow {
+class MainFlutterWindow: NSWindow, NSWindowDelegate {
   override func awakeFromNib() {
 …
     self.center()
+    self.delegate = self
 …
     super.awakeFromNib()
   }
+
+  // Przycisk zamknięcia okna zamyka całą aplikację, więc najpierw pyta
+  // aplikację (AppLifecycleListener.onExitRequested). Okno zostaje otwarte,
+  // dopóki Dart nie odpowie; zamknie się razem z aplikacją.
+  func windowShouldClose(_ sender: NSWindow) -> Bool {
+    NSApp.terminate(sender)
+    return false
+  }
 }
```

<details><summary>Pełny plik po zmianach: <code>macos/Runner/MainFlutterWindow.swift</code> (28 linii)</summary>

```swift
// plik: macos/Runner/MainFlutterWindow.swift
import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow, NSWindowDelegate {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController

    // Rozmiar startowy i najmniejszy obszaru Fluttera, w punktach.
    // Obowiązują od pierwszej chwili, zanim Dart cokolwiek narysuje.
    self.setContentSize(NSSize(width: 1000, height: 700))
    self.contentMinSize = NSSize(width: 480, height: 360)
    self.center()
    self.delegate = self

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }

  // Przycisk zamknięcia okna zamyka całą aplikację, więc najpierw pyta
  // aplikację (AppLifecycleListener.onExitRequested). Okno zostaje otwarte,
  // dopóki Dart nie odpowie; zamknie się razem z aplikacją.
  func windowShouldClose(_ sender: NSWindow) -> Bool {
    NSApp.terminate(sender)
    return false
  }
}
```

</details>

Po tej zmianie ta sama próba (`performClose` z niezapisaną notatką) daje okno z dialogiem z pierwszego zrzutu w sekcji 6. To rozwiązanie pasuje do aplikacji z jednym oknem, w której zamknięcie okna i zamknięcie aplikacji to to samo. Aplikacja z wieloma oknami (albo z ikoną w zasobniku, [moduł 2.3](../02-dane/03-zasobnik-okna.md)) potrzebuje innego podziału: pytania o zmiany w danym oknie przy jego zamknięciu i osobnej decyzji, czy zamknięcie ostatniego okna kończy aplikację.

## 8. Położenie i rozmiar między uruchomieniami

Użytkownik ustawił okno notatnika na prawej połowie ekranu i powiększył je. Przy następnym uruchomieniu spodziewa się go w tym samym miejscu. Potrzebne są trzy elementy: miejsce zapisu (preferencje), stan w Riverpodzie (geometria okna) i połączenie z oknem (odczyt przy starcie, zapis przy zmianie).

### Preferencje i provider geometrii

Preferencje to `SharedPreferencesWithCache` tworzone raz w `main` przed `runApp` i podstawiane do providera. Ten wzorzec znasz z [modułu 1.4 części 3](../../03-jezyki-i-motywy/01-jezyki/04-przelaczanie.md): odczyt jest potem synchroniczny, więc geometria jest znana, zanim powstanie pierwsza klatka. Plik jest identyczny jak tam:

```dart
// plik: lib/m1_1/preferencje.dart
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'preferencje.g.dart';

/// Preferencje z pamięcią podręczną: odczyt jest synchroniczny.
/// Tworzy je main() przed runApp i podstawia przez overrideWithValue.
@Riverpod(keepAlive: true)
SharedPreferencesWithCache preferencje(Ref ref) =>
    throw UnimplementedError('Podstaw preferencje w ProviderScope(overrides:)');
```

Geometrię zapisujemy jako cztery liczby w liście tekstów (`shared_preferences` nie ma typu dla prostokąta). Odczyt jest ostrożny: uszkodzony zapis (inna liczba elementów, coś, co nie jest liczbą) daje `null`, czyli „brak zapisanej geometrii”, a nie wyjątek przy starcie aplikacji. Zapis najpierw zmienia stan, żeby ekran pokazał nową wartość od razu, a potem zapisuje ją na dysk:

```dart
// plik: lib/m1_1/geometria.dart
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'preferencje.dart';

part 'geometria.g.dart';

/// Położenie i rozmiar treści okna z poprzedniego uruchomienia albo null.
@Riverpod(keepAlive: true)
class GeometriaOkna extends _$GeometriaOkna {
  static const klucz = 'okno.geometria';

  @override
  Rect? build() {
    final zapisana = ref.watch(preferencjeProvider).getStringList(klucz);
    final liczby = zapisana?.map(double.tryParse).toList();
    if (liczby == null || liczby.length != 4 || liczby.contains(null)) {
      return null;
    }
    final [x, y, szerokosc, wysokosc] = liczby.cast<double>();
    return Rect.fromLTWH(x, y, szerokosc, wysokosc);
  }

  Future<void> zapamietaj(Rect geometria) async {
    state = geometria;
    await ref.read(preferencjeProvider).setStringList(klucz, [
      for (final liczba in [
        geometria.left,
        geometria.top,
        geometria.width,
        geometria.height,
      ])
        '$liczba',
    ]);
  }
}
```

Uruchom generator providerów (pierwszy raz w tym projekcie):

```console
$ dart run build_runner build
```

Test sprawdza, że geometria przeżywa „ponowne uruchomienie”, czyli nowy `ProviderContainer` na tych samych preferencjach. Do testów potrzebny jest magazyn preferencji w pamięci, taki sam jak w części 3: dodaj zależność deweloperską i plik `test/flutter_test_config.dart`, który ustawia pusty magazyn przed każdym testem.

```console
$ flutter pub add dev:shared_preferences_platform_interface
```

```dart
// plik: test/flutter_test_config.dart
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Wspólne dla wszystkich testów: shared_preferences w pamięci, puste
/// przed każdym testem.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  await testMain();
}
```

```dart
// plik: test/m1_1/geometria_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_1/geometria.dart';
import 'package:pulpit/m1_1/preferencje.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SharedPreferencesWithCache> preferencjeOkna() =>
    SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {GeometriaOkna.klucz},
      ),
    );

void main() {
  test('geometria przeżywa „ponowne uruchomienie”', () async {
    final preferencje = await preferencjeOkna();
    ProviderContainer uruchomienie() => ProviderContainer.test(
      overrides: [preferencjeProvider.overrideWithValue(preferencje)],
    );
    const tresc = Rect.fromLTWH(100, 80, 1000, 700);

    final pierwsze = uruchomienie();
    expect(pierwsze.read(geometriaOknaProvider), isNull);
    await pierwsze.read(geometriaOknaProvider.notifier).zapamietaj(tresc);

    // Nowy kontener to jak nowe uruchomienie: stan tylko z preferencji.
    expect(uruchomienie().read(geometriaOknaProvider), tresc);
  });

  test('uszkodzony zapis to brak geometrii, a nie wyjątek', () async {
    final preferencje = await preferencjeOkna();
    await preferencje.setStringList(GeometriaOkna.klucz, ['10', 'x', '3']);
    final kontener = ProviderContainer.test(
      overrides: [preferencjeProvider.overrideWithValue(preferencje)],
    );
    expect(kontener.read(geometriaOknaProvider), isNull);
  });
}
```

### Połączenie z oknem

`main` tworzy preferencje i `ProviderContainer` ręcznie, przed `runApp`, i podaje kontener do `UncontrolledProviderScope` (wzorzec z [Riverpod 2.7](../../02-riverpod/02-aplikacja/07-ustawienia.md)). Dzięki temu może przygotować okno, zanim powstanie pierwsza klatka:

```dart nocheck
  final kontener = ProviderContainer(
    overrides: [preferencjeProvider.overrideWithValue(preferencje)],
  );
  final okno = kontener.read(oknoProvider);
  if (okno != null) przygotujOkno(okno, kontener);
```

`przygotujOkno` przywraca zapisaną geometrię i od tej chwili słucha zdarzeń okna. `addListener` dostaje każde zdarzenie (`WindowEvent`); interesują nas dwa: przesunięcie (`WindowMovedEvent`) i zmiana rozmiaru (`WindowResizedEvent`). Przeciąganie okna myszą daje ich dziesiątki na sekundę, więc zapis czeka, aż przez pół sekundy nic się nie zmieni (każde nowe zdarzenie anuluje poprzedni `Timer`):

```dart nocheck
void przygotujOkno(Window okno, ProviderContainer kontener) {
  final zapisana = kontener.read(geometriaOknaProvider);
  if (zapisana != null) okno.contentBounds = zapisana.toNative();
  Timer? zapis;
  okno.addListener((zdarzenie) {
    if (zdarzenie is! WindowMovedEvent && zdarzenie is! WindowResizedEvent) {
      return;
    }
    // Zapis po chwili spokoju: przeciąganie okna to dziesiątki zdarzeń.
    zapis?.cancel();
    zapis = Timer(zwlokaZapisu, () {
      // Pełny ekran i minimalizacja to nie geometria, do której wracamy.
      if (okno.isFullScreen || okno.isMinimized) return;
      kontener
          .read(geometriaOknaProvider.notifier)
          .zapamietaj(okno.contentBounds.toRect());
    });
  });
}
```

`toNative()` i `toRect()` to rozszerzenia z `window_manager`, które zamieniają `Rect` Fluttera na prostokąt `nativeapi` i z powrotem. Dwie decyzje w tym kodzie biorą się z pułapek, które wychodzą dopiero przy uruchomieniu na obu platformach.

> **Pułapka:** `Window` ma dwie geometrie: `bounds` (całe okno z ramką i paskiem tytułu) i `contentBounds` (sam obszar treści). Kod, który zapisuje i przywraca `bounds`, na macOS działa poprawnie, ale na Linuksie okno rośnie przy każdym uruchomieniu: zapisane 902 × 625, po ponownym starcie 904 × 650. Przyczyna jest w `window_linux.cpp` pakietu `cnativeapi`: `bounds` odejmuje od rozmiaru grubość ramki menedżera okien, a przed pierwszym pokazaniem okna ramki jeszcze nie ma, więc cały rozmiar z ramką staje się rozmiarem treści. `contentBounds` nie zależy od ramki i daje ten sam rozmiar przy każdym starcie.

> **Pułapka:** przejście w pełny ekran to kilka kroków: okno najpierw dostaje zdarzenia przesunięcia i zmiany rozmiaru, a `isFullScreen` zmienia się na `true` dopiero po nich. Kod, który sprawdza `isFullScreen` od razu po zdarzeniu, zapisuje na Linuksie geometrię „w połowie drogi” (położenie 0, 0 ze starym rozmiarem). Sprawdzenie w chwili zapisu, pół sekundy później, widzi już ustalony stan.

### Zachowanie na obu platformach

Na macOS zapisane położenie i rozmiar wracają bez zmian: okno przesunięte do punktu (150, 120) z obszarem 900 × 640 punktów otworzyło się przy następnym starcie w tym samym miejscu i rozmiarze. Na Linuksie (X11, prosty menedżer okien) rozmiar wraca dokładnie, ale położenie nie: menedżer okien umieścił okno według własnych reguł, ignorując prośbę aplikacji. To nie jest błąd kodu, tylko zasada Linuksa: o położeniu okna ostatecznie decyduje menedżer okien albo kompozytor i aplikacja może tylko prosić. Dlatego zapamiętane położenie traktuj jako wskazówkę, a rozmiar jako coś, na czym można polegać.

## 9. Pełny ekran i środek ekranu

Dwa przyciski na pasku aplikacji korzystają z okna z providera. Pełny ekran to właściwość `isFullScreen`, którą można odczytać i ustawić; „Wyśrodkuj” to metoda `center()`:

```dart nocheck
          IconButton(
            tooltip: l10n.oknoPelnyEkran,
            onPressed: okno == null
                ? null
                : () => okno.isFullScreen = !okno.isFullScreen,
            icon: const Icon(Icons.fullscreen),
          ),
```

Gdy okna nie ma (`okno == null`, w testach), przycisk jest wyłączony, bo `onPressed: null` to we Flutterze przycisk nieaktywny. Pod spodem pakiet wywołuje na macOS `toggleFullScreen:` okna AppKit, czyli systemowy pełny ekran z animacją i osobnym pulpitem, a na Linuksie `gtk_window_fullscreen` i `gtk_window_unfullscreen`. Na Linuksie okno po kliknięciu zajęło cały ekran 1280 × 800, a po drugim kliknięciu wróciło do 900 × 600. Pełny ekran na Linuksie także jest prośbą do menedżera okien: bez menedżera okien (np. na gołym serwerze X) nic się nie stanie.

Cały plik przykładu:

<details><summary>Pełny plik: <code>lib/m1_1/okno.dart</code> (200 linii)</summary>

```dart
// plik: lib/m1_1/okno.dart
import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import '../wspolne/aplikacja.dart';
import 'geometria.dart';
import 'preferencje.dart';

part 'okno.g.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {GeometriaOkna.klucz},
    ),
  );
  final kontener = ProviderContainer(
    overrides: [preferencjeProvider.overrideWithValue(preferencje)],
  );
  final okno = kontener.read(oknoProvider);
  if (okno != null) przygotujOkno(okno, kontener);
  runApp(
    UncontrolledProviderScope(
      container: kontener,
      child: const AplikacjaPrzykladu(ekran: EkranOkna()),
    ),
  );
}

/// Natywne okno aplikacji albo null (np. w testach, gdzie okna nie ma).
@Riverpod(keepAlive: true)
Window? okno(Ref ref) => WindowManager.instance.getCurrent();

/// Ile czekać po ostatnim ruchu okna, zanim zapiszemy geometrię.
const zwlokaZapisu = Duration(milliseconds: 500);

/// Przywraca geometrię z poprzedniego uruchomienia i śledzi jej zmiany.
void przygotujOkno(Window okno, ProviderContainer kontener) {
  final zapisana = kontener.read(geometriaOknaProvider);
  if (zapisana != null) okno.contentBounds = zapisana.toNative();
  Timer? zapis;
  okno.addListener((zdarzenie) {
    if (zdarzenie is! WindowMovedEvent && zdarzenie is! WindowResizedEvent) {
      return;
    }
    // Zapis po chwili spokoju: przeciąganie okna to dziesiątki zdarzeń.
    zapis?.cancel();
    zapis = Timer(zwlokaZapisu, () {
      // Pełny ekran i minimalizacja to nie geometria, do której wracamy.
      if (okno.isFullScreen || okno.isMinimized) return;
      kontener
          .read(geometriaOknaProvider.notifier)
          .zapamietaj(okno.contentBounds.toRect());
    });
  });
}

/// Czy notatka ma zmiany, których użytkownik nie zapisał.
@riverpod
class Niezapisane extends _$Niezapisane {
  @override
  bool build() => false;

  void ustaw(bool wartosc) => state = wartosc;
}

class EkranOkna extends ConsumerStatefulWidget {
  const EkranOkna({super.key});

  @override
  ConsumerState<EkranOkna> createState() => _EkranOknaState();
}

class _EkranOknaState extends ConsumerState<EkranOkna> {
  late final AppLifecycleListener _cyklZycia;

  @override
  void initState() {
    super.initState();
    _cyklZycia = AppLifecycleListener(onExitRequested: _pytajPrzedWyjsciem);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Tytuł okna z tłumaczeń; zmieni się razem z językiem aplikacji.
    ref.read(oknoProvider)?.title = context.l10n.tytulAplikacji;
  }

  @override
  void dispose() {
    _cyklZycia.dispose();
    super.dispose();
  }

  Future<AppExitResponse> _pytajPrzedWyjsciem() async {
    if (!ref.read(niezapisaneProvider)) return AppExitResponse.exit;
    final zamknac = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.oknoZamknacTytul),
        content: Text(context.l10n.oknoZamknacTresc),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.anuluj),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.oknoZamknijBezZapisu),
          ),
        ],
      ),
    );
    return zamknac == true ? AppExitResponse.exit : AppExitResponse.cancel;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final okno = ref.watch(oknoProvider);
    final geometria = ref.watch(geometriaOknaProvider);
    final niezapisane = ref.watch(niezapisaneProvider);
    final rozmiar = MediaQuery.sizeOf(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tytulAplikacji),
        actions: [
          IconButton(
            tooltip: l10n.oknoWysrodkuj,
            onPressed: okno?.center,
            icon: const Icon(Icons.center_focus_strong),
          ),
          IconButton(
            tooltip: l10n.oknoPelnyEkran,
            onPressed: okno == null
                ? null
                : () => okno.isFullScreen = !okno.isFullScreen,
            icon: const Icon(Icons.fullscreen),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Text(
              l10n.oknoRozmiar(rozmiar.width.round(), rozmiar.height.round()),
            ),
            Text(
              geometria == null
                  ? l10n.oknoBrakGeometrii
                  : l10n.oknoGeometria(
                      geometria.left.round(),
                      geometria.top.round(),
                      geometria.width.round(),
                      geometria.height.round(),
                    ),
            ),
            Expanded(
              child: TextField(
                expands: true,
                maxLines: null,
                textAlignVertical: TextAlignVertical.top,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  hintText: l10n.oknoPodpowiedz,
                ),
                onChanged: (_) =>
                    ref.read(niezapisaneProvider.notifier).ustaw(true),
              ),
            ),
            Row(
              spacing: 12,
              children: [
                FilledButton(
                  onPressed: niezapisane
                      ? () =>
                            ref.read(niezapisaneProvider.notifier).ustaw(false)
                      : null,
                  child: Text(l10n.oknoZapisz),
                ),
                Text(niezapisane ? l10n.oknoNiezapisane : l10n.oknoZapisane),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
```

</details>

Uruchom przykład i spróbuj wszystkiego po kolei: zmień rozmiar okna (nie zejdzie poniżej 480 × 360), przesuń je, zamknij i otwórz ponownie, napisz coś i zamknij przyciskiem okna albo Cmd+Q:

```console
$ flutter run -d macos -t lib/m1_1/okno.dart
```

## Ćwiczenia

### Ćwiczenie 1: Przycisk „Zamknij” w aplikacji (Zadanie)

Dodaj widget `PrzyciskZamknij` (`lib/m1_1/cwiczenie_zamknij.dart`): `IconButton` z podpowiedzią `oknoZamknij`, który zamyka aplikację tak samo jak przycisk okna, czyli z pytaniem o niezapisane zmiany. Nie używaj `exit(0)` z `dart:io`. Wskazówka: `ServicesBinding.instance` ma metodę, która prosi embedder o zakończenie aplikacji z typem z `dart:ui`. Napisz też test, który klika przycisk.

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: lib/m1_1/cwiczenie_zamknij.dart
import 'dart:ui' show AppExitType;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

/// Zamyka aplikację tak samo jak przycisk okna: przez onExitRequested,
/// które może wyjście anulować.
class PrzyciskZamknij extends StatelessWidget {
  const PrzyciskZamknij({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: context.l10n.oknoZamknij,
      onPressed: () =>
          ServicesBinding.instance.exitApplication(AppExitType.cancelable),
      icon: const Icon(Icons.close),
    );
  }
}
```

`exitApplication(AppExitType.cancelable)` wysyła do embeddera `System.exitApplication`. Embedder nie kończy aplikacji od razu, tylko zawraca prośbę do Darta jako `System.requestAppExit` (na Linuksie `system_exit_application` w `fl_platform_handler.cc`, na macOS `handleRequestAppExitMethodCall:` w `FlutterEngine.mm`), więc `onExitRequested` zadziała jak przy przycisku okna. `exit(0)` zakończyłby proces natychmiast, bez pytania i bez sprzątania po silniku. Typ `AppExitType.required` też pomija pytanie.

W teście widgetów `TestWidgetsFlutterBinding` nadpisuje `exitApplication`: dla `cancelable` zawsze zwraca `cancel` i nic nie wysyła (`flutter_test/lib/src/binding.dart`), żeby test nie zamknął procesu testów. Dlatego test sprawdza tylko, że kliknięcie jest bezpieczne, a samą drogę przez embedder trzeba sprawdzić w uruchomionej aplikacji:

```dart
// plik: test/m1_1/cwiczenia_test.dart
import 'dart:ui' show AppExitResponse, AppExitType;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_1/cwiczenie_zamknij.dart';
import 'package:pulpit/wspolne/aplikacja.dart';

void main() {
  testWidgets('PrzyciskZamknij: podpowiedź i bezpieczne kliknięcie', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: AplikacjaPrzykladu(ekran: Scaffold(body: PrzyciskZamknij())),
      ),
    );
    await tester.tap(find.byTooltip('Close the app'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  test('w testach prośba o wyjście z pytaniem zawsze jest anulowana', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(
      await ServicesBinding.instance.exitApplication(AppExitType.cancelable),
      AppExitResponse.cancel,
    );
  });
}
```

</details>

### Ćwiczenie 2: Zmaksymalizowane okno (Pytanie)

Użytkownik maksymalizuje okno notatnika (zielony przycisk z Option na macOS, przycisk maksymalizacji na ramce na Linuksie) i zamyka aplikację. Co zapisze `przygotujOkno` i jak okno otworzy się następnym razem? Jak to poprawić?

<details>
<summary>Odpowiedź</summary>

Maksymalizacja zmienia położenie i rozmiar, więc przyjdą zdarzenia przesunięcia i zmiany rozmiaru, a warunek w `Timer` pomija tylko pełny ekran i minimalizację. Zapisze się więc geometria zmaksymalizowanego okna i przy następnym starcie okno otworzy się jako zwykłe okno wielkości ekranu, bez stanu „zmaksymalizowane”; jego przycisk maksymalizacji nie przywróci poprzedniego rozmiaru, bo go nie zna. Na Linuksie na ekranie 1280 × 800 zapisał się obszar 1280 × 781, a po ponownym uruchomieniu okno miało ten rozmiar, ale menedżer okien nie oznaczył go jako zmaksymalizowanego. Poprawka: w `Timer` pomijać także `okno.isMaximized` (zostanie ostatnia geometria sprzed maksymalizacji), a stan maksymalizacji zapisywać osobno, np. jako drugi klucz w preferencjach, i przy starcie po przywróceniu geometrii wywołać `okno.maximize()`.

</details>

### Ćwiczenie 3: Gdzie jest okno? (Pytanie)

Na Linuksie zapisane położenie okna nie wróciło. Kolega proponuje „naprawić” to, ustawiając położenie ponownie sekundę po starcie. Czy to dobry pomysł? Co z użytkownikami, którzy mają dwa monitory i jeden z nich odłączyli?

<details>
<summary>Odpowiedź</summary>

Niedobry. Na Linuksie o położeniu decyduje menedżer okien albo kompozytor, a aplikacja może tylko prosić; ponowna prośba po sekundzie da w najlepszym razie widoczny skok okna, a w najgorszym zostanie zignorowana tak samo jak pierwsza. Lepiej przyjąć zasadę z tego modułu: rozmiar przywracać zawsze, położenie traktować jako wskazówkę. Odłączony monitor to dodatkowy powód do ostrożności także na macOS: zapisane położenie może leżeć poza wszystkimi ekranami. Przed przywróceniem położenia warto sprawdzić, czy prostokąt przecina obszar któregoś z ekranów (`nativeapi` ma do tego `DisplayManager` z obszarem roboczym każdego ekranu), a jeśli nie, przywrócić tylko rozmiar i wyśrodkować okno.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Kiedy / uwagi |
|---|---|---|
| `MediaQuery.sizeOf(context)` | rozmiar obszaru Fluttera w punktach | tylko odczyt, bez ramki |
| `setContentSize`, `contentMinSize`, `center()` | rozmiar startowy, najmniejszy, środek (macOS) | `MainFlutterWindow.awakeFromNib` |
| `gtk_window_set_default_size`, `gtk_widget_set_size_request` | rozmiar startowy okna i najmniejszy widoku (Linux) | `my_application_activate` |
| `WindowManager.instance.getCurrent()` | okno aplikacji (`window_manager` 0.7) | przez provider, żeby testy mogły podstawić `null` |
| `okno.title` | tytuł okna | w `didChangeDependencies`, tekst z ARB |
| `okno.contentBounds` | położenie i rozmiar obszaru treści | do zapamiętania; `bounds` zawiera ramkę |
| `okno.isFullScreen`, `okno.center()` | pełny ekran, środek | prośba do systemu albo menedżera okien |
| `okno.addListener` | zdarzenia okna (`WindowMovedEvent`, `WindowResizedEvent`, …) | zapis po chwili spokoju |
| `AppLifecycleListener(onExitRequested:)` | pytanie przy zamykaniu | `exit` albo `cancel`; `dispose` w `State.dispose` |
| `import 'dart:ui' show AppExitResponse` | typ odpowiedzi | framework go nie eksportuje |
| `windowShouldClose` → `NSApp.terminate` | przycisk okna macOS przez to samo pytanie | aplikacja z jednym oknem |
| `ServicesBinding.instance.exitApplication(AppExitType.cancelable)` | zamknięcie z pytaniem z kodu Darta | nie `exit(0)` |
| `tester.binding.handleRequestAppExit()` | prośba o zamknięcie w teście | wynik po odpowiedzi słuchacza |

## Podsumowanie

1. Dart we Flutterze 3.50 tylko odczytuje rozmiar obszaru Fluttera i odpowiada na prośbę o zamknięcie. Rozmiar, położenie, tytuł i pełny ekran wymagają kodu natywnego: w runnerze albo w pakiecie.
2. Rozmiar startowy i najmniejszy ustawia runner (`setContentSize` i `contentMinSize` w Swifcie, `gtk_window_set_default_size` i `gtk_widget_set_size_request` w C++), bo musi obowiązywać, zanim wystartuje Dart, i we wszystkich przykładach.
3. `window_manager` 0.7 daje jedno API dla obu platform bez zmian w runnerze, ale jest świeżo przepisany na rdzeń C++, kompiluje go przy budowaniu i na macOS podmienia metody AppKit. Projekt sięga po okno przez jeden provider.
4. Geometria okna to provider Riverpoda zapisywany w preferencjach po chwili spokoju. Zapisuj `contentBounds`, nie `bounds`, i pomijaj pełny ekran. Na Linuksie położenie jest tylko prośbą do menedżera okien.
5. `AppLifecycleListener.onExitRequested` pyta o niezapisane zmiany przy każdym zamknięciu, które przechodzi przez embedder: przycisk okna na Linuksie (`delete-event`), Cmd+Q na macOS (`applicationShouldTerminate:`). Przycisk okna na macOS trzeba do tej drogi skierować w `windowShouldClose`, inaczej okno zniknie przed pytaniem.

<!-- nawigacja -->

---

**Poprzedni moduł:** [0.2 Projekt pulpit](../00-start/02-projekt.md) · **Następny moduł:** [1.2 Menu](02-menu.md) · [Spis treści](../../README.md#część-4-flutter-na-desktopie-macos-i-linux)
