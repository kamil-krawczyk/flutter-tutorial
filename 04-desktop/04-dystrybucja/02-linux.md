---
id: "4.2"
title: "Dystrybucja na Linuksie"
difficulty: "advanced"
section: "04-dystrybucja"
prerequisites:
  - "Dystrybucja na macOS"
  - "FFI i biblioteka C"
---

# 4.2 Dystrybucja na Linuksie

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** [Dystrybucja na macOS](01-macos.md) (wersja i ikona), [Projekt](../00-start/02-projekt.md#6-budowanie-na-linuksie) (budowanie na Linuksie), [Dane lokalne](../02-dane/02-dane-lokalne.md) (identyfikator i jedna instancja), [FFI i biblioteka C](../03-natywne/02-ffi.md#linux-lib-w-paczce) (`RUNPATH` i `bundle/lib`)
- **Cele nauki:**
  1. Wiedzieć, co jest w bundlu z `flutter build linux`, jak program znajduje swoje pliki i jakich pakietów potrzebuje system docelowy
  2. Prześledzić nazwę, identyfikator i wersję aplikacji na Linuksie oraz połączyć okno z plikiem `.desktop` i ikoną
  3. Zbudować paczkę `.deb` skryptem, z zależnościami wyliczonymi z plików ELF, i zainstalować ją w czystym systemie
  4. Budować w kontenerze z własnego `Containerfile`, rozumieć, czemu każda architektura wymaga osobnego buildu, i znać Flatpak oraz AppImage

---

Na macOS jest jeden format aplikacji i jeden mechanizm, który ocenia ją przed uruchomieniem: Gatekeeper. Na Linuksie nikt nie sprawdza podpisu programu, za to dystrybucji są dziesiątki, każda z własnym menedżerem pakietów i własnymi wersjami bibliotek. Katalog `bundle` z `flutter build linux` działa na komputerze, na którym powstał. Na innym może się nie uruchomić, bo brakuje mu bibliotek systemowych, nie pojawi się w menu aplikacji, a jego okno nie będzie miało ikony.

Lista z `ldd` też nie daje pewności, bo część bibliotek program wczytuje dopiero w trakcie działania. Paczkę sprawdza się więc przez uruchomienie w systemie, w którym nie ma nic ponad to, czego sama zażądała.

W tym module przygotujesz notatnik do wydania na Linuksa. Sprawdzisz, czego bundle potrzebuje w czystym Debianie, połączysz okno z plikiem `.desktop` i ikoną, napiszesz skrypt `tool/paczka_deb.sh`, który robi paczkę `.deb`, i zbudujesz wszystko w kontenerze z własnego pliku `tool/linux.Containerfile`. Na końcu poznasz dwa formaty niezależne od dystrybucji: Flatpak i AppImage. Polecenia z tego modułu uruchamiasz w Linuksie: w kontenerze z sekcji 6, na komputerze z Debianem lub Ubuntu albo w CI z modułu 4.3.

## 1. Build release i zawartość bundla

Wersję do wydania buduje to samo polecenie co w module 0.2, z plikiem startowym pełnego notatnika:

```console
$ flutter build linux -t lib/m3_2/notatnik_z_ffi.dart
Building Linux application...
✓ Built build/linux/arm64/release/bundle/pulpit
$ cd build/linux/arm64/release/bundle
$ du -sh . pulpit lib/* data/icudtl.dat data/flutter_assets
 25M	.
 84K	pulpit
6.7M	lib/libapp.so
1.4M	lib/libcnativeapi.so
 76K	lib/libdesktop_drop_plugin.so
 84K	lib/libfile_selector_linux_plugin.so
 16M	lib/libflutter_linux_gtk.so
 68K	lib/libstatystyki.so
848K	data/icudtl.dat
204K	data/flutter_assets
```

To odpowiedniki części `pulpit.app` z modułu 4.1:

- **`lib/libflutter_linux_gtk.so` (16 MB)** to silnik Fluttera z embedderem GTK, taki sam w każdej aplikacji (na macOS `FlutterMacOS.framework`).
- **`lib/libapp.so` (6,7 MB)** to kod Darta skompilowany AOT (na macOS plik `App` w `App.framework`).
- **`pulpit` (84 KB)** to runner z `linux/runner/`: `main.cc`, `my_application.cc` i kanały z modułu 3.1.
- **Wtyczki** `file_selector` i `desktop_drop` są osobnymi bibliotekami `lib*_plugin.so`, a nie częścią programu jak na macOS. `libcnativeapi.so` (z `window_manager` i `tray_manager`) i `libstatystyki.so` pochodzą z haków budowania.
- **`data/icudtl.dat`** to dane ICU dla silnika (podział tekstu na słowa i wiersze), a **`data/flutter_assets`** to zasoby, licencje (`NOTICES.Z`) i dwa pliki opisu: `NativeAssetsManifest.json` z modułu 3.2 i `version.json`, do którego wrócisz w sekcji 3.

Całość ma 25 MB, połowę paczki z macOS, bo zawiera kod tylko dla jednego procesora. Nazwa katalogu `arm64` to architektura komputera, na którym budowano; na pececie z procesorem Intel lub AMD będzie `x64` (sekcja 7).

### Jak program znajduje swoje pliki

Bundle nie zapisuje nigdzie swojej ścieżki. Embedder ustala ją przy każdym starcie z dowiązania `/proc/self/exe`, które jądro tworzy dla każdego procesu i które wskazuje rzeczywisty plik programu (`fl_dart_project.cc`):

```cpp zrodlo
static gchar* get_executable_dir() {
  g_autoptr(GError) error = nullptr;
  g_autofree gchar* exe_path = g_file_read_link("/proc/self/exe", &error);
```

Od katalogu programu liczy `lib/libapp.so`, `data/flutter_assets` i `data/icudtl.dat`. Biblioteki z `lib/` znajduje program ładujący dzięki `RUNPATH` równemu `$ORIGIN/lib`, które ustawia `linux/CMakeLists.txt` (moduł [3.2](../03-natywne/02-ffi.md#linux-lib-w-paczce) pokazał to przez `LD_DEBUG`):

```cmake nocheck
set(CMAKE_INSTALL_RPATH "$ORIGIN/lib")
```

Wynikają z tego dwie zasady pakowania. Katalog `bundle` instaluje się w całości, w dowolnym miejscu, ale nie rozdziela się go na części, np. programu do `/usr/bin`, a bibliotek do `/usr/lib`. Za to dowiązanie symboliczne do programu działa: `/proc/self/exe` wskazuje plik docelowy, a nie dowiązanie. Paczka `.deb` z sekcji 5 korzysta z obu zasad.

## 2. Czego potrzebuje system docelowy

### `readelf` i `ldd`

Program i biblioteki zapisują w nagłówku ELF listę bibliotek, których potrzebują (`NEEDED`). Odczytuje ją `readelf -d` (skrót):

```console
$ readelf -d pulpit | grep -E "NEEDED|RUNPATH"
 0x0000000000000001 (NEEDED)             Shared library: [libdesktop_drop_plugin.so]
 0x0000000000000001 (NEEDED)             Shared library: [libfile_selector_linux_plugin.so]
 0x0000000000000001 (NEEDED)             Shared library: [libflutter_linux_gtk.so]
 0x0000000000000001 (NEEDED)             Shared library: [libgtk-3.so.0]
 0x0000000000000001 (NEEDED)             Shared library: [libgdk-3.so.0]
 …
 0x0000000000000001 (NEEDED)             Shared library: [libc.so.6]
 0x000000000000001d (RUNPATH)            Library runpath: [$ORIGIN/lib]
```

`ldd` idzie dalej: szuka każdej biblioteki tak jak program ładujący, razem z bibliotekami bibliotek. Najwięcej mówi w systemie, w którym nic nie doinstalowano. Taki system łatwo mieć w kontenerze z obrazu `debian:bookworm-slim`, do którego zamontujesz sam bundle, tylko do odczytu (polecenie z katalogu projektu; Podman na macOS widzi tylko katalogi pod `$HOME`, patrz sekcja 6):

```console
$ podman run --rm -it -v $PWD/build/linux/arm64/release/bundle:/opt/pulpit:ro debian:bookworm-slim
# ldd /opt/pulpit/pulpit | grep "not found" | sort -u
	libatk-1.0.so.0 => not found
	libcairo-gobject.so.2 => not found
	libcairo.so.2 => not found
	libepoxy.so.0 => not found
	libfontconfig.so.1 => not found
	libgdk-3.so.0 => not found
	libgdk_pixbuf-2.0.so.0 => not found
	libgio-2.0.so.0 => not found
	libglib-2.0.so.0 => not found
	libgobject-2.0.so.0 => not found
	libgtk-3.so.0 => not found
	libharfbuzz.so.0 => not found
	libpango-1.0.so.0 => not found
	libpangocairo-1.0.so.0 => not found
	libwayland-client.so.0 => not found
	libwayland-egl.so.1 => not found
```

Brakuje GTK 3 i wszystkiego, na czym GTK stoi. Wszystkie te biblioteki należą do zależności pakietu `libgtk-3-0`:

```console
# apt-get update && apt-get install -y --no-install-recommends libgtk-3-0
…
# for f in /opt/pulpit/pulpit /opt/pulpit/lib/*.so; do ldd $f | grep "not found"; done | sort -u
	libflutter_linux_gtk.so => not found
```

Ostatni brak jest pozorny. Zgłaszają go biblioteki wtyczek, które mają w `RUNPATH` ścieżkę z komputera, na którym je zbudowano (`/app/linux/flutter/ephemeral`, bo w kontenerze projekt był w `/app`), a nie `$ORIGIN`. Przy uruchomieniu nie ma to znaczenia: `libflutter_linux_gtk.so` jest już wczytana przez `pulpit`, zanim program ładujący dojdzie do wtyczek.

### Biblioteki, których `ldd` nie widzi

Po instalacji GTK `ldd` nie zgłasza już prawdziwych braków, ale program nie startuje. Do uruchomienia okna w kontenerze potrzebny jest jeszcze wirtualny ekran `Xvfb` (pakiet `xvfb`, tylko do tego testu, normalny system ma ekran):

```console
# apt-get install -y --no-install-recommends xvfb
# Xvfb :9 & export DISPLAY=:9
# /opt/pulpit/pulpit
Couldn't open libEGL.so.1: libEGL.so.1: cannot open shared object file: No such file or directory
Aborted
```

> **Pułapka:** brak `libEGL.so.1` nie wychodzi w `ldd`, bo nikt nie ma go w `NEEDED`. Silnik rysuje przez OpenGL ES (Impeller), a funkcje OpenGL dostaje od biblioteki `libepoxy`, która wczytuje `libEGL.so.1` i `libGLESv2.so.2` dopiero w trakcie działania (`dlopen`). Po doinstalowaniu `libegl1` program pada tak samo na `Couldn't open libGLESv2.so.2`, a po dodaniu `libgles2`, ale bez sterowników Mesa, nie tworzy kontekstu: `libGL error: MESA-LOADER: failed to open swrast` i `Failed to create platform view rendering surface`.

Dopiero z czterema pakietami notatnik wstaje i rysuje okno:

```console
# apt-get install -y --no-install-recommends libgtk-3-0 libegl1 libgles2 libgl1-mesa-dri
# /opt/pulpit/pulpit
[IMPORTANT:flutter/shell/platform/embedder/embedder_surface_gl_impeller.cc(127)] Using the Impeller rendering backend (OpenGLESSDF).
…
```

To minimalna lista dla Debiana 12: `libgtk-3-0`, `libegl1`, `libgles2` i `libgl1-mesa-dri` (sterowniki Mesa, tu programowy `swrast`, bo kontener nie ma karty graficznej). Na zwykłym pulpicie z Debianem lub Ubuntu wszystkie są już zainstalowane, bo potrzebują ich inne programy. W minimalnej instalacji, w kontenerze i w CI trzeba je zainstalować samodzielnie. W logu zostają jeszcze dwa komunikaty `CRITICAL`, które nie przerywają działania: `Atk-CRITICAL … atk_socket_embed` od biblioteki dostępności ATK oraz `fl_gnome_settings_set_interface_settings … G_IS_SETTINGS(settings)` od embeddera, który nie znalazł schematu ustawień `org.gnome.desktop.interface` (stąd czyta m.in. jasny lub ciemny motyw, gdy nie ma portalu XDG). Drugi znika po instalacji `gsettings-desktop-schemas`, który przychodzi z zalecanymi pakietami GTK; pierwszy w kontenerze zostaje także po instalacji paczki z sekcji 5.

## 3. Nazwa, identyfikator i wersja

Na macOS te dane zbierał `Info.plist`. Na Linuksie nie ma jednego pliku opisu, a wartości są rozsiane po projekcie:

| Wartość | Gdzie w projekcie | Do czego służy |
|---|---|---|
| `BINARY_NAME` = `pulpit` | `linux/CMakeLists.txt` | nazwa pliku programu w bundlu |
| `APPLICATION_ID` = `pl.tutorial.pulpit` | `linux/CMakeLists.txt` | identyfikator `GApplication`, nazwa na szynie D-Bus (jedna instancja, moduł 2.2), katalog danych w `~/.local/share`, klasa okna |
| `version: 1.0.0+1` | `pubspec.yaml` lub `--build-name`/`--build-number` | `version.json` w zasobach i stałe `appBuildName`/`appBuildNumber` w Darcie |

Identyfikator trafia do runnera jako makro `APPLICATION_ID` (`add_definitions` w `linux/runner/CMakeLists.txt`). `my_application_new()` przekazuje go do `GApplication` i ustawia nim nazwę programu przez `g_set_prgname`. Zasada jest ta sama co na macOS: identyfikator wybiera się raz, bo od niego zależy katalog z danymi użytkownika.

### Wersja

W pliku programu na Linuksie nie ma miejsca na wersję. Narzędzie Fluttera przekazuje ją w dwa miejsca. Pierwsze to wygenerowany plik konfiguracji CMake (`cmake.dart`), który `linux/flutter/CMakeLists.txt` wczytuje przy każdym buildzie:

```console
$ grep FLUTTER_VERSION linux/flutter/ephemeral/generated_config.cmake
set(FLUTTER_VERSION "1.0.0+1" PARENT_SCOPE)
set(FLUTTER_VERSION_MAJOR 1 PARENT_SCOPE)
set(FLUTTER_VERSION_MINOR 0 PARENT_SCOPE)
set(FLUTTER_VERSION_PATCH 0 PARENT_SCOPE)
set(FLUTTER_VERSION_BUILD 1 PARENT_SCOPE)
```

Szablon projektu linuksowego nie korzysta z tych zmiennych; to samo narzędzie zapisuje je też dla Windows, gdzie szablon wkompilowuje je w program. Drugie miejsce to plik `version.json` w zasobach, który krok budowania zasobów Linuksa (`build_system/targets/linux.dart`) dokłada obok `NativeAssetsManifest.json`:

```console
$ cat build/linux/arm64/release/bundle/data/flutter_assets/version.json
{"app_name":"pulpit","version":"1.0.0","build_number":"1","package_name":"pulpit"}
$ flutter build linux -t lib/m3_2/notatnik_z_ffi.dart --build-name 1.0.1 --build-number 2
$ cat build/linux/arm64/release/bundle/data/flutter_assets/version.json
{"app_name":"pulpit","version":"1.0.1","build_number":"2","package_name":"pulpit"}
```

`version.json` opisuje zbudowaną aplikację, tak jak `Info.plist` w module 4.1, więc stąd skrypt paczki z sekcji 5 weźmie numer wersji. W samej aplikacji nic nie trzeba zmieniać: `appBuildName` i `appBuildNumber` pochodzą z `--dart-define`, które narzędzie dodaje przy każdym buildzie, więc funkcja `wersjaAplikacji()` z modułu 4.1 działa na Linuksie tak samo.

## 4. Plik `.desktop` i ikona

### Plik `.desktop`

Środowisko graficzne nie przegląda katalogów w poszukiwaniu programów. Menu aplikacji, wyszukiwarka i pasek zadań biorą listę z plików `.desktop` w katalogach `applications` (np. `/usr/share/applications` dla pakietów, `~/.local/share/applications` dla jednego użytkownika). Format opisuje specyfikacja Desktop Entry (freedesktop.org, wersja 1.5). Plik notatnika leży w projekcie obok innych plików do paczek, w nowym katalogu `linux/paczka/`:

```ini
# plik: linux/paczka/pl.tutorial.pulpit.desktop
[Desktop Entry]
Type=Application
Name=Notepad
Name[pl]=Notatnik
Comment=Edit text and Markdown notes
Comment[pl]=Edycja notatek tekstowych i Markdown
Exec=pulpit
Icon=pl.tutorial.pulpit
Terminal=false
Categories=Utility;TextEditor;
StartupWMClass=pl.tutorial.pulpit
```

- **Nazwa pliku** to identyfikator aplikacji z `.desktop`. Według specyfikacji nazwa powinna zaczynać się od odwróconej domeny autora, a dla aplikacji musi być poprawną nazwą D-Bus. `pl.tutorial.pulpit` spełnia oba warunki i jest równa `APPLICATION_ID`.
- **`Name` i `Comment`** to nazwa i opis w menu. Wartość bez nawiasów jest domyślna, a `Name[pl]` to tłumaczenie dla polskiego języka systemu. Tych tekstów nie da się wziąć z plików ARB, bo menu czyta je bez uruchamiania aplikacji; nazwa musi więc zgadzać się z kluczem `tytulAplikacji` ręcznie, i pilnuje tego test niżej.
- **`Exec`** to polecenie uruchomienia, tu `pulpit` z `/usr/bin` (sekcja 5). Bez argumentów `%f`/`%F`, bo notatnik nie otwiera plików podanych w wierszu poleceń (ćwiczenie 2).
- **`Icon`** to nazwa ikony w motywie ikon, bez rozszerzenia. Według specyfikacji można też podać ścieżkę bezwzględną, ale nazwa pozwala motywowi dobrać rozmiar.
- **`Categories`** decyduje o miejscu w menu: `TextEditor` to kategoria dodatkowa, którą specyfikacja menu łączy z główną `Utility`.
- **`StartupWMClass`** według specyfikacji to klasa okna, które aplikacja na pewno pokaże. Środowisko graficzne może po niej połączyć działające okno z tym plikiem, czyli z nazwą i ikoną na pasku zadań. Środowiska różnią się w szczegółach, więc zgodność wszystkich trzech wartości (nazwy pliku, `StartupWMClass` i klasy okna) to bezpieczny wybór.

Poprawność pliku sprawdza `desktop-file-validate` z pakietu `desktop-file-utils`. Gdy plik jest poprawny, polecenie nic nie wypisuje.

### Klasa okna

Czy `StartupWMClass` się zgadza, sprawdzisz na działającym oknie. Na X11 klasę okna pokazuje `xprop` (pakiet `x11-utils`):

```console
$ xprop -id $(xdotool search --onlyvisible --class pl.tutorial.pulpit | head -1) WM_CLASS _GTK_APPLICATION_ID
WM_CLASS(STRING) = "pl.tutorial.pulpit", "Pl.tutorial.pulpit"
_GTK_APPLICATION_ID(UTF8_STRING) = "pl.tutorial.pulpit"
```

`WM_CLASS` ma dwie części: nazwę (*instance*) i klasę. GTK bierze obie z nazwy programu, którą runner ustawił na identyfikator przez `g_set_prgname`; klasa różni się tylko wielką pierwszą literą. Dlatego w szablonie Fluttera jest komentarz, że `g_set_prgname(APPLICATION_ID)` pomaga środowisku powiązać okno z plikiem `.desktop`. `_GTK_APPLICATION_ID` to dodatkowa podpowiedź od `GtkApplication`. Pod Waylandem `xprop` nie działa, a okno przedstawia się kompozytorowi identyfikatorem aplikacji.

### Ikona okna

Plik `.desktop` daje ikonę w menu. Samo okno, np. w ramce menedżera okien, pokazuje ikonę z właściwości `_NET_WM_ICON`, a tej okno notatnika nie ma:

```console
$ xprop -id $(xdotool search --onlyvisible --class pl.tutorial.pulpit | head -1) _NET_WM_ICON
_NET_WM_ICON:  not found.
```

Runner z szablonu nie ustawia ikony. Wystarczy jedna linia w `linux/runner/my_application.cc`: `gtk_window_set_icon_name` każe GTK wziąć ikonę o podanej nazwie z motywu ikon, czyli tę, którą zainstaluje paczka:

```diff
   gtk_window_set_title(window, "pulpit");
+  // Ikona okna z motywu ikon (moduł 4.2). Paczka instaluje ją pod nazwą
+  // równą identyfikatorowi; bez instalacji okno nie ma ikony.
+  gtk_window_set_icon_name(window, APPLICATION_ID);
 
   g_autoptr(FlDartProject) project = fl_dart_project_new();
   fl_dart_project_set_dart_entrypoint_arguments(
```

Zmiana dotyczy wszystkich przykładów. Przy `flutter run` ikony nie ma w motywie, więc okno zostaje bez ikony, tak jak dotąd, bez ostrzeżeń.

<details>
<summary>Pełny plik po zmianach: <code>linux/runner/my_application.cc</code> (172 linie)</summary>

```cpp
// plik: linux/runner/my_application.cc
#include "my_application.h"

#include <flutter_linux/flutter_linux.h>

#include "flutter/generated_plugin_registrant.h"
#include "kanal_akcentu.h"
#include "zakladki_api.g.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// Zakładki z zakresem bezpieczeństwa (moduł 3.1) są tylko w piaskownicy
// macOS. Na Linuksie ścieżka wystarcza, więc „utworz” odpowiada null.
static PulpitZakladkiApiUtworzResponse* utworz_zakladke(const gchar* sciezka,
                                                        gpointer dane) {
  return pulpit_zakladki_api_utworz_response_new(nullptr, 0);
}

static PulpitZakladkiApiOtworzResponse* otworz_zakladke(
    const uint8_t* zakladka,
    size_t dlugosc,
    gpointer dane) {
  return pulpit_zakladki_api_otworz_response_new_error(
      "nie-dotyczy", "Linux nie ma zakładek z zakresem bezpieczeństwa", nullptr);
}

static PulpitZakladkiApiVTable zakladki_vtable = {utworz_zakladke,
                                                  otworz_zakladke};

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);

  // Jedna instancja (moduł 2.2): kolejne uruchomienie programu wywołuje
  // activate w działającej instancji. Okno już jest, więc tylko je pokaż.
  GList* okna = gtk_application_get_windows(GTK_APPLICATION(application));
  if (okna != nullptr) {
    gtk_window_present(GTK_WINDOW(okna->data));
    return;
  }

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
  // Ikona okna z motywu ikon (moduł 4.2). Paczka instaluje ją pod nazwą
  // równą identyfikatorowi; bez instalacji okno nie ma ikony.
  gtk_window_set_icon_name(window, APPLICATION_ID);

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

  // Kanały aplikacji (moduł 3.1): pisany ręcznie i wygenerowany przez Pigeon.
  g_autoptr(FlPluginRegistrar) rejestrator =
      fl_plugin_registry_get_registrar_for_plugin(FL_PLUGIN_REGISTRY(view),
                                                  "KanalAkcentu");
  kanal_akcentu_register_with_registrar(rejestrator);
  pulpit_zakladki_api_set_method_handlers(
      fl_plugin_registrar_get_messenger(rejestrator), nullptr, &zakladki_vtable,
      nullptr, nullptr);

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
                                     G_APPLICATION_DEFAULT_FLAGS, nullptr));
}
```

</details>

Ikona w motywie to plik PNG w katalogu `/usr/share/icons/hicolor/<rozmiar>/apps/`, nazwany tak jak wartość `Icon`. Motyw `hicolor` to motyw zapasowy, który według specyfikacji motywów ikon przeszukuje każde środowisko. Nie musisz rysować nowej ikony: paczka weźmie `app_icon_256.png` z katalogu ikon macOS z modułu 4.1, czyli `macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_256.png`. Po instalacji okno ma ikonę 256×256, a `openbox` rysuje ją w lewym rogu paska tytułu (zrzut w sekcji 5):

```console
$ xprop -id $(xdotool search --onlyvisible --class pl.tutorial.pulpit | head -1) -f _NET_WM_ICON 32c _NET_WM_ICON | cut -c1-40
_NET_WM_ICON(CARDINAL) = 256, 256, 0, 0,
```

Pierwsze dwie liczby to szerokość i wysokość, dalej idą piksele.

### Test spójności

Identyfikator występuje teraz w czterech miejscach: `linux/CMakeLists.txt`, nazwie pliku `.desktop`, `Icon` i `StartupWMClass`, a nazwa aplikacji w ARB i w `.desktop`. Literówka w jednym z nich nie zepsuje buildu, tylko połączenie okna z menu. Pilnuje tego test. Trzeci przypadek sprawdza manifest Flatpaka z sekcji 8, więc w całości test przejdzie dopiero po jego dodaniu:

```dart
// plik: test/m4_2/paczka_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Wartość klucza z pliku .desktop (linia „klucz=wartość”).
String wpis(List<String> linie, String klucz) => linie
    .firstWhere((l) => l.startsWith('$klucz='))
    .substring(klucz.length + 1);

void main() {
  final cmake = File('linux/CMakeLists.txt').readAsStringSync();
  final id = RegExp(r'set\(APPLICATION_ID "([^"]+)"\)').firstMatch(cmake)![1]!;
  final binarka = RegExp(r'set\(BINARY_NAME "([^"]+)"\)')
      .firstMatch(cmake)![1]!;
  final desktop = File('linux/paczka/$id.desktop').readAsLinesSync();

  test('plik .desktop pasuje do APPLICATION_ID i BINARY_NAME', () {
    expect(wpis(desktop, 'StartupWMClass'), id);
    expect(wpis(desktop, 'Icon'), id);
    expect(wpis(desktop, 'Exec'), binarka);
  });

  test('nazwa w menu to tytuł aplikacji z ARB', () {
    String tytul(String jezyk) {
      final arb = jsonDecode(
        File('lib/l10n/app_$jezyk.arb').readAsStringSync(),
      ) as Map<String, Object?>;
      return arb['tytulAplikacji']! as String;
    }

    expect(wpis(desktop, 'Name'), tytul('en'));
    expect(wpis(desktop, 'Name[pl]'), tytul('pl'));
  });

  test('manifest Flatpaka ma ten sam identyfikator', () {
    final manifest = File('linux/paczka/$id.yml').readAsLinesSync();
    expect(manifest.first, 'app-id: $id');
  });
}
```

```console
$ flutter test -j 2 test/m4_2
00:00 +3: All tests passed!
```

## 5. Paczka `.deb`

### Co jest w paczce

Paczka `.deb` to archiwum z plikami do rozpakowania w systemie i katalogiem `DEBIAN` z opisem `control`. Instaluje ją `dpkg`, a `apt` dodatkowo doinstalowuje zależności. Notatnik rozłoży się tak:

| Ścieżka w systemie | Skąd | Po co |
|---|---|---|
| `/opt/pulpit/` | cały `bundle` | program z bibliotekami i zasobami, w jednym katalogu |
| `/usr/bin/pulpit` → `/opt/pulpit/pulpit` | dowiązanie | polecenie `pulpit` w terminalu i w `Exec` |
| `/usr/share/applications/pl.tutorial.pulpit.desktop` | `linux/paczka/` | menu aplikacji |
| `/usr/share/icons/hicolor/256x256/apps/pl.tutorial.pulpit.png` | ikona z macOS | menu i okno |

Katalog `/opt` jest według standardu hierarchii systemu plików przeznaczony na dodatkowe pakiety oprogramowania, które trzymają swoje pliki razem, a tak zbudowany jest bundle Fluttera. Dowiązanie w `/usr/bin` działa dzięki `/proc/self/exe` z sekcji 1.

### Zależności z `dpkg-shlibdeps`

Pole `Depends` mogłoby zawierać listę z sekcji 2 wpisaną ręcznie, ale ta lista zestarzeje się przy pierwszej nowej wtyczce. Debian ma do tego narzędzie: `dpkg-shlibdeps` (pakiet `dpkg-dev`) czyta `NEEDED` z każdego pliku ELF, znajduje pakiet z daną biblioteką i najniższą wersję tego pakietu, która ma użyte symbole. Biblioteki, które leżą w samej paczce (silnik, wtyczki, `libapp.so`), pomija. Narzędzie zakłada układ katalogów z budowania pakietów Debiana: plik `debian/control` i pliki paczki w `debian/<nazwa>/`, dlatego skrypt przygotowuje taki układ w katalogu tymczasowym.

`dpkg-shlibdeps` nie zna bibliotek wczytywanych przez `dlopen`, więc `libegl1` i `libgles2` z pułapki w sekcji 2 skrypt dopisuje sam. Sterowniki Mesa trafiają do `Recommends`: `apt` instaluje zalecane pakiety domyślnie, ale ich brak nie blokuje instalacji, np. gdy system ma sterownik EGL innego producenta.

### Skrypt `tool/paczka_deb.sh`

Skrypt jest odpowiednikiem `tool/paczka_macos.sh` z modułu 4.1 i tak samo uruchamia się go z katalogu projektu po `flutter build linux`:

```bash
#!/bin/bash
# plik: tool/paczka_deb.sh
# Pakuje zbudowaną aplikację do paczki build/linux/pulpit_WERSJA_ARCH.deb.
# Uruchamiaj na Debianie lub Ubuntu z katalogu projektu po
# `flutter build linux`. Potrzebuje dpkg-dev i desktop-file-utils.
set -euo pipefail

ID=pl.tutorial.pulpit
ARCH=$(dpkg --print-architecture)
case $ARCH in
  amd64) BUNDLE=build/linux/x64/release/bundle ;;
  arm64) BUNDLE=build/linux/arm64/release/bundle ;;
  *) echo "Nieobsługiwana architektura: $ARCH" >&2; exit 1 ;;
esac

# Wersja z version.json zbudowanej aplikacji: 1.0.0 i numer 1 → 1.0.0-1.
JSON=$BUNDLE/data/flutter_assets/version.json
WERSJA=$(sed -n 's/.*"version":"\([^"]*\)".*/\1/p' "$JSON")
NUMER=$(sed -n 's/.*"build_number":"\([^"]*\)".*/\1/p' "$JSON")
DEB=build/linux/pulpit_$WERSJA-${NUMER}_$ARCH.deb

desktop-file-validate linux/paczka/$ID.desktop

# Drzewo plików paczki, tak jak trafią do systemu.
SKLAD=$(mktemp -d)
trap 'rm -rf "$SKLAD"' EXIT
KORZEN=$SKLAD/debian/pulpit
mkdir -p "$KORZEN/DEBIAN" "$KORZEN/opt" "$KORZEN/usr/bin"
cp -a "$BUNDLE" "$KORZEN/opt/pulpit"
ln -s /opt/pulpit/pulpit "$KORZEN/usr/bin/pulpit"
install -Dm644 linux/paczka/$ID.desktop \
  "$KORZEN/usr/share/applications/$ID.desktop"
install -Dm644 macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_256.png \
  "$KORZEN/usr/share/icons/hicolor/256x256/apps/$ID.png"

# Biblioteki systemowe, których potrzebują pliki ELF, zamienione na paczki.
printf 'Source: pulpit\n\nPackage: pulpit\nArchitecture: any\n' \
  > "$SKLAD/debian/control"
ZALEZNOSCI=$(cd "$SKLAD" && dpkg-shlibdeps -O --warnings=1 \
  debian/pulpit/opt/pulpit/pulpit debian/pulpit/opt/pulpit/lib/*.so)
ZALEZNOSCI=${ZALEZNOSCI#shlibs:Depends=}

cat > "$KORZEN/DEBIAN/control" <<EOF
Package: pulpit
Version: $WERSJA-$NUMER
Architecture: $ARCH
Maintainer: Autor Notatnika <notatnik@example.com>
Installed-Size: $(du -sk "$KORZEN" | cut -f1)
Depends: $ZALEZNOSCI, libegl1, libgles2
Recommends: libgl1-mesa-dri
Section: editors
Priority: optional
Description: notatnik z tutorialu Fluttera na desktop
 Edycja notatek tekstowych i Markdown: menu, skróty, przeciąganie
 plików, ikona w zasobniku.
EOF

dpkg-deb --build --root-owner-group "$KORZEN" "$DEB"
```

Po kolei:

1. **Architektura** pochodzi z `dpkg --print-architecture` (`amd64` albo `arm64`) i wskazuje katalog bundla. Nazwy się różnią: Debian mówi `amd64`, Flutter `x64`.
2. **Wersja** pochodzi z `version.json` zbudowanej aplikacji. W wersji Debiana część po ostatnim myślniku to numer wydania paczki, więc `1.0.0+1` z `pubspec.yaml` daje `1.0.0-1`: kolejny build tej samej wersji dostaje wyższy numer. `sed` wystarcza do wyjęcia dwóch pól z jednej linii JSON-a; w Debianie nie ma domyślnie `jq`.
3. **`desktop-file-validate`** zatrzyma skrypt przy błędzie w pliku `.desktop` (dzięki `set -e`).
4. **Drzewo plików** powstaje w katalogu z `mktemp`, który `trap` usuwa na końcu. `cp -a` zachowuje prawa wykonania i dowiązania, `install -Dm644` tworzy brakujące katalogi i ustawia prawa `rw-r--r--`.
5. **`dpkg-shlibdeps -O`** wypisuje wynik jako `shlibs:Depends=…`; `${ZALEZNOSCI#shlibs:Depends=}` odcina przedrostek. `--warnings=1` wyłącza ostrzeżenia o zbędnym linkowaniu, które dotyczą silnika i wtyczek, a nie twojego kodu.
6. **`control`** dostaje wersję, architekturę, rozmiar po instalacji w kilobajtach (`du -sk`) i zależności. Pole `Maintainer` jest wymagane; wpisz w nim siebie. Opis ma dwie części: pierwsza linia to krótki opis, następne, wcięte spacją, to opis długi.
7. **`dpkg-deb --build --root-owner-group`** pakuje drzewo. Bez `--root-owner-group` pliki w paczce należałyby do użytkownika, który ją zbudował, i tak trafiłyby do systemu.

```console
$ tool/paczka_deb.sh
dpkg-shlibdeps: warning: cannot determine CC system type, falling back to default (native compilation)
dpkg-shlibdeps: warning: can't extract name and version from library name 'libflutter_linux_gtk.so'
…
dpkg-deb: building package 'pulpit' in 'build/linux/pulpit_1.0.0-1_arm64.deb'.
$ dpkg-deb --field build/linux/pulpit_1.0.0-1_arm64.deb Version Depends
Version: 1.0.0-1
Depends: libatk1.0-0 (>= 2.7.91), libc6 (>= 2.34), libcairo-gobject2 (>= 1.10.0), libcairo2 (>= 1.10.0), libepoxy0 (>= 1.0), libfontconfig1 (>= 2.12.6), libgcc-s1 (>= 3.0), libgdk-pixbuf-2.0-0 (>= 2.22.0), libglib2.0-0 (>= 2.51.2), libgtk-3-0 (>= 3.21.5), libharfbuzz0b (>= 0.6.0), libpango-1.0-0 (>= 1.29.4), libpangocairo-1.0-0 (>= 1.14.0), libstdc++6 (>= 11), libwayland-client0 (>= 1.9.91), libwayland-egl1 (>= 1.15.0), libx11-6 (>= 2:1.2.99.901), libxi6 (>= 2:1.2.99.4), zlib1g (>= 1:1.1.4), libegl1, libgles2
$ du -h build/linux/pulpit_1.0.0-1_arm64.deb
7.1M	build/linux/pulpit_1.0.0-1_arm64.deb
```

Pozostałe ostrzeżenia są niegroźne. Pierwsze bierze się stąd, że obraz z sekcji 6 ma kompilator `clang`, a nie `gcc`, o który pyta `dpkg-shlibdeps`. Kolejne dotyczą bibliotek z paczki bez numeru wersji w nazwie (`libflutter_linux_gtk.so` zamiast np. `libflutter_linux_gtk.so.1`): narzędzie nie umie z takiej nazwy zrobić nazwy pakietu, ale tych bibliotek i tak nie szuka w systemie. Najważniejsza zależność to `libc6 (>= 2.34)`: paczka zbudowana w Debianie 12 wymaga biblioteki C co najmniej w wersji 2.34 (ćwiczenie 3).

### Instalacja w czystym systemie

Sprawdzian paczki to instalacja tam, gdzie nie ma niczego. W kontenerze z `debian:bookworm-slim` z zamontowanym katalogiem `build/linux`:

```console
# cd /deb
# apt-get update && apt-get install -y ./pulpit_1.0.0-1_arm64.deb
…
0 upgraded, 145 newly installed, 0 to remove and 0 not upgraded.
Need to get 85.4 MB/92.7 MB of archives.
After this operation, 406 MB of additional disk space will be used.
…
Setting up pulpit (1.0.0-1) ...
```

`./` na początku jest ważne: bez niego `apt` szukałby pakietu `pulpit…` w repozytoriach. Ze ścieżką bierze plik i doinstalowuje wszystkie zależności, tu 145 pakietów, w tym zalecane `libgl1-mesa-dri` i `gsettings-desktop-schemas`. W zwykłym systemie z pulpitem prawie wszystkie są już zainstalowane.

Aplikację uruchamia się z menu albo poleceniem. `gtk-launch` (z pakietu `libgtk-3-bin`) uruchamia aplikację po identyfikatorze pliku `.desktop`, czyli tak jak menu, poleceniem z `Exec`:

```console
# gtk-launch pl.tutorial.pulpit
# readlink /proc/$(pgrep -x pulpit)/exe
/opt/pulpit/pulpit
```

Tak wygląda notatnik zainstalowany z paczki w czystym Debianie z polskim `LANG` i menedżerem okien `openbox`. Tytuł okna to „Notatnik” z tłumaczeń, a w lewym rogu paska tytułu jest ikona z motywu:

![Okno notatnika z paczki .deb: na pasku tytułu mała ikona kartki i tytuł „Notatnik”, w oknie menu Plik, Edycja, Widok, pole „Szukaj w notatkach”, notatka „Bez nazwy 1” i pasek stanu „Słowa: 0 · Linie: 1”](img/m4_2_z_paczki.png)

Odinstalowanie usuwa pliki paczki, a dane użytkownika zostają (w tym kontenerze notatnik działał z `HOME=/tmp`), tak jak opisał moduł [2.2](../02-dane/02-dane-lokalne.md#6-odinstalowanie-czego-nie-ma):

```console
# apt-get remove -y pulpit
…
# find /opt/pulpit $HOME/.local/share/pl.tutorial.pulpit -maxdepth 0
find: '/opt/pulpit': No such file or directory
/tmp/.local/share/pl.tutorial.pulpit
```

## 6. Budowanie w kontenerze

Jeśli pracujesz na macOS, Linux do budowania najprościej mieć w kontenerze. Pomysł znasz z [i18n 2.7](../../03-jezyki-i-motywy/02-motywy/07-golden.md#6-różne-systemy-różne-piksele): obraz z Debianem i Flutterem w tej samej wersji co lokalnie, praca na kopii projektu bez `build/` i `.dart_tool/` (ścieżki bezwzględne w `package_config.json`) i kopia w katalogu domowym, bo Podman na macOS nie widzi `/tmp`. Tamten obraz był do testów, więc nie miał narzędzi do budowania aplikacji. Ten dokłada pakiety z modułu 0.2 i narzędzia do paczki:

```dockerfile
# plik: tool/linux.Containerfile
# Flutter 3.50.2 na Debianie 12: build linuksowy notatnika
# (flutter build linux) i paczka .deb (tool/paczka_deb.sh).
FROM docker.io/library/debian:bookworm-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       ca-certificates curl git unzip xz-utils \
       clang cmake ninja-build pkg-config \
       libgtk-3-dev liblzma-dev libstdc++-12-dev \
       dpkg-dev desktop-file-utils file \
    && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 -b 3.50.2 https://github.com/flutter/flutter.git \
       /opt/flutter \
    && git config --global --add safe.directory /opt/flutter
ENV PATH=/opt/flutter/bin:$PATH
RUN flutter config --no-analytics \
    && flutter precache --linux
```

- **Pierwsza linia pakietów** jest taka sama jak w i18n 2.7: certyfikaty, `curl` i `git` do pobrania Fluttera, `unzip` i `xz-utils` do rozpakowania jego narzędzi.
- **Druga i trzecia** to zestaw z modułu 0.2, którego wymaga `flutter build linux`: kompilator, CMake, Ninja, `pkg-config` i nagłówki GTK.
- **Czwarta** to narzędzia z tego modułu: `dpkg-dev` (`dpkg-shlibdeps`), `desktop-file-utils` (`desktop-file-validate`) i `file`, którego potrzebuje `appimagetool` (sekcja 9).
- **`flutter precache --linux`** pobiera do obrazu silnik i narzędzia dla Linuksa. Z jawną flagą platformy `precache` pobiera tylko tę platformę i narzędzia wspólne (`--universal` jest domyślnie włączone).

Obraz budujesz raz, a potem każdy build to jedno `podman run`:

```console
$ podman build -t localhost/pulpit-linux:3.50.2 -f tool/linux.Containerfile tool
$ mkdir -p ~/pulpit_kopia
$ tar --exclude=./build --exclude=./.dart_tool -cf - . | tar -xf - -C ~/pulpit_kopia
$ podman run --rm -v ~/pulpit_kopia:/app -w /app localhost/pulpit-linux:3.50.2 \
    sh -c 'flutter pub get && flutter build linux -t lib/m3_2/notatnik_z_ffi.dart && tool/paczka_deb.sh'
…
dpkg-deb: building package 'pulpit' in 'build/linux/pulpit_1.0.0-1_arm64.deb'.
$ mkdir -p build/linux && cp ~/pulpit_kopia/build/linux/pulpit_*.deb build/linux/
$ rm -rf ~/pulpit_kopia
```

Budowanie obrazu trwa kilka minut, a obraz zajmuje 2,4 GB, o 0,9 GB więcej niż obraz do testów z i18n 2.7, głównie przez kompilator i nagłówki GTK. Flutter w kontenerze wypisuje przy każdym poleceniu ostrzeżenie „Woah! You appear to be trying to run flutter as root.”; w kontenerze jednorazowego użytku można je zignorować.

## 7. arm64 i x86_64

Kontener na Macu z procesorem Apple to Linux `arm64`, więc paczka z sekcji 6 ma w nazwie `arm64` i nie uruchomi się na pececie z procesorem Intel lub AMD (`x86_64`, w Debianie `amd64`). `flutter build linux` ma opcję `--target-platform` z wartościami `linux-arm64`, `linux-x64` i `linux-riscv64`, ale kompilację skrośną dopuszcza tylko w jednym kierunku. Sprawdza to `commands/build_linux.dart`:

```dart zrodlo
    // Cross-building is only supported on x64 hosts
    if (os.hostPlatform != HostPlatform.linux_x64 && needCrossBuild) {
      throwToolExit('"cross-building" only supported on Linux x64 hosts.');
    }
    // TODO(fujino): https://github.com/flutter/flutter/issues/74929
    if (os.hostPlatform == HostPlatform.linux_x64 && targetPlatform == TargetPlatform.linux_arm64) {
      throwToolExit(
        'Cross-build from Linux x64 host to Linux arm64 target is not currently supported.',
      );
    }
```

Z `arm64` nie zbudujesz więc niczego innego, a z `x64` nie zbudujesz `arm64` (zostaje tylko eksperymentalny `riscv64`). W kontenerze `arm64`:

```console
$ flutter build linux --target-platform linux-x64 -t lib/m3_2/notatnik_z_ffi.dart
"cross-building" only supported on Linux x64 hosts.
```

Każda architektura wymaga więc osobnego buildu na Linuksie tej architektury. Masz dwie drogi:

- **Emulacja.** Podman uruchomi obraz `x86_64` na Macu z procesorem Apple, emulując procesor; obraz i kontener wybiera opcja `--platform linux/amd64` w `podman build` i `podman run`. Działa, ale wolno: w obrazie `x86_64` z tymi samymi narzędziami budowania co `tool/linux.Containerfile` `flutter build linux` notatnika potrafi trwać 12 minut, a w obrazie `arm64` niecałą minutę. Wynik to `build/linux/x64/release/bundle` (26 MB).
- **Maszyna tej architektury.** W CI (moduł 4.3) każde zadanie wybiera maszynę z Linuksem `x86_64` albo `arm64` i buduje natywnie.

Skrypt `tool/paczka_deb.sh` nie wymaga zmian: w kontenerze `x86_64` `dpkg --print-architecture` zwraca `amd64`, a skrypt bierze bundle z `build/linux/x64/release/bundle` i tworzy `pulpit_1.0.0-1_amd64.deb`.

## 8. Flatpak

> **Tylko według dokumentacji.** Manifest niżej jest poprawny składniowo (`flatpak-builder --show-manifest` go wczytuje), a środowisko GNOME 51 z Flathuba instaluje się w kontenerze. Samego budowania nie da się jednak uruchomić w zwykłym kontenerze Podmana: `flatpak-builder` uruchamia polecenia w piaskownicy `bwrap`, a ta kończy się błędem `bwrap: Can't mount proc on /proc: Permission denied`. Budowanie i działanie aplikacji we Flatpaku są więc opisane według dokumentacji Flatpaka; uruchom je na zwykłym systemie z Linuksem.

Flatpak rozwiązuje problem z sekcji 2 od drugiej strony: aplikacja nie korzysta z bibliotek systemu, tylko ze **środowiska uruchomieniowego** (*runtime*), które instaluje się obok i które jest takie samo w każdej dystrybucji. Notatnik potrzebuje GTK 3, więc dobrym wyborem jest `org.gnome.Platform`. Aplikacja działa w piaskownicy i dostaje tylko te uprawnienia, które wymienia manifest. Manifest leży obok pliku `.desktop`. Pierwszej linii z etykietą `# plik:` nie przepisuj, bo test spójności oczekuje, że plik zaczyna się od `app-id`:

```yaml
# plik: linux/paczka/pl.tutorial.pulpit.yml
app-id: pl.tutorial.pulpit
runtime: org.gnome.Platform
runtime-version: '51'
sdk: org.gnome.Sdk
command: pulpit
finish-args:
  # Okno: Wayland, a bez niego X11; grafika przez GPU.
  - --socket=wayland
  - --socket=fallback-x11
  - --share=ipc
  - --device=dri
  # Ikona w zasobniku (moduł 2.3): StatusNotifierItem przez D-Bus.
  - --talk-name=org.kde.StatusNotifierWatcher
  - --own-name=org.kde.*
modules:
  - name: pulpit
    buildsystem: simple
    build-commands:
      - cp -a bundle /app/pulpit
      - mkdir -p /app/bin
      - ln -s /app/pulpit/pulpit /app/bin/pulpit
      - install -Dm644 pl.tutorial.pulpit.desktop
        /app/share/applications/pl.tutorial.pulpit.desktop
      - install -Dm644 ikona.png
        /app/share/icons/hicolor/256x256/apps/pl.tutorial.pulpit.png
    sources:
      - type: dir
        path: ../../build/linux/arm64/release/bundle
        dest: bundle
        only-arches: [aarch64]
      - type: dir
        path: ../../build/linux/x64/release/bundle
        dest: bundle
        only-arches: [x86_64]
      - type: file
        path: pl.tutorial.pulpit.desktop
      - type: file
        path: ../../macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_256.png
        dest-filename: ikona.png
```

- **`app-id`** to ten sam identyfikator. Flatpak udostępnia systemowi tylko te pliki `.desktop` i ikony, których nazwy zaczynają się od identyfikatora aplikacji, więc pliki z sekcji 4 pasują bez zmian.
- **`runtime`, `runtime-version`, `sdk`**: środowisko GNOME 51 do działania i jego wersja z narzędziami do budowania. Bundle jest już skompilowany, więc `sdk` służy tylko do kroków `build-commands`.
- **`finish-args`** to uprawnienia. Okno potrzebuje dostępu do serwera wyświetlania (`wayland`, `fallback-x11` tylko wtedy, gdy Waylanda nie ma) i do karty graficznej (`--device=dri`). Ikona w zasobniku z modułu 2.3 rozmawia przez D-Bus z obserwatorem `org.kde.StatusNotifierWatcher` i rejestruje nazwę `org.kde.StatusNotifierItem-PID-N` (`tray_icon_linux.cpp` w `cnativeapi`), stąd dwa uprawnienia D-Bus.
- **Brak dostępu do plików** jest celowy. `file_selector` otwiera okno przez `GtkFileChooserNative`, a ten we Flatpaku korzysta z portalu XDG (moduł 2.1): okno wyboru pokazuje system, a aplikacja dostaje dostęp tylko do wybranego pliku.
- **`modules`**: jeden moduł typu `simple`, który kopiuje bundle do `/app/pulpit` (we Flatpaku `/app` to katalog aplikacji, odpowiednik `/opt/pulpit`), robi dowiązanie `/app/bin/pulpit` i instaluje plik `.desktop` i ikonę.
- **`only-arches`** wybiera bundle dla architektury, dla której budujesz. Flatpak nazywa je `aarch64` i `x86_64`.

Według dokumentacji Flatpaka budowanie, instalacja i uruchomienie wyglądają tak (na Linuksie z zainstalowanymi `flatpak` i `flatpak-builder`, po `flutter build linux`):

```console
$ flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
$ flatpak install --user flathub org.gnome.Platform//51 org.gnome.Sdk//51
$ cd linux/paczka
$ flatpak-builder --user --install --force-clean ../../build/flatpak pl.tutorial.pulpit.yml
$ flatpak run pl.tutorial.pulpit
```

Do wysłania komuś służy plik jednopakowy: `flatpak-builder --repo=repo …` zapisuje wynik w lokalnym repozytorium, a `flatpak build-bundle repo pulpit.flatpak pl.tutorial.pulpit` robi z niego plik `pulpit.flatpak`. Publikacja na Flathubie wymaga jeszcze pliku metadanych AppStream (`pl.tutorial.pulpit.metainfo.xml`) i przeglądu zgłoszenia; tego ta część nie opisuje. Po zbudowaniu sprawdź też zachowania z piaskownicy: przeciąganie plików z `desktop_drop`, ścieżki ostatnio otwieranych plików z portalu i ikonę w zasobniku.

## 9. AppImage

AppImage to jeden plik wykonywalny z obrazem systemu plików w środku. Użytkownik pobiera go, nadaje prawo wykonania i uruchamia, bez instalacji i bez uprawnień administratora. Obraz montuje się przez FUSE przy każdym uruchomieniu.

Plik buduje `appimagetool` z katalogu `AppDir` o ustalonym układzie: w korzeniu plik `.desktop`, ikona nazwana jak wartość `Icon` i program startowy `AppRun`. Notatnikowi wystarczy, że `AppRun` będzie dowiązaniem do `pulpit/pulpit`; resztę zrobi `/proc/self/exe`:

```console
$ A=$(mktemp -d)/pulpit.AppDir
$ mkdir -p $A
$ cp -a build/linux/arm64/release/bundle $A/pulpit
$ ln -s pulpit/pulpit $A/AppRun
$ cp linux/paczka/pl.tutorial.pulpit.desktop $A/
$ cp macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_256.png $A/pl.tutorial.pulpit.png
```

Samo `appimagetool` też jest plikiem AppImage, pobieranym z wydań projektu na GitHubie, i bez FUSE się nie uruchomi. W kontenerze FUSE nie ma:

```console
$ curl -sSLo /tmp/appimagetool https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-$(uname -m).AppImage
$ chmod +x /tmp/appimagetool
$ /tmp/appimagetool --version
Error: No suitable fusermount binary found on the $PATH
fuse: device not found, try 'modprobe fuse' first

Cannot mount AppImage, please check your FUSE setup.
…
```

Obejściem jest opcja `--appimage-extract-and-run`: obraz zostaje rozpakowany do katalogu tymczasowego i uruchomiony stamtąd. Działa w każdym AppImage, także w gotowym notatniku:

```console
$ /tmp/appimagetool --appimage-extract-and-run $A build/linux/pulpit-1.0.0-aarch64.AppImage
…
Downloading runtime file from https://github.com/AppImage/type2-runtime/releases/download/continuous/runtime-aarch64
…
Success
$ du -h build/linux/pulpit-1.0.0-aarch64.AppImage
9.9M	build/linux/pulpit-1.0.0-aarch64.AppImage
```

> **Pułapka:** nie twórz katalogu `AppDir` w katalogu zamontowanym z macOS (np. `build/linux`). `cp -a` w kontenerze nie zachowa tam praw dostępu, `appimagetool` zgłosi problemy w rodzaju „this file has mode 0600 (rw-------), so some users (group and/or others) cannot read it”, a z prawami `0600` aplikację mógłby uruchomić tylko jej twórca. W systemie plików kontenera (`mktemp -d`) prawa zostają poprawne; narzędzie podpowiada też `chmod -R a+rX` na katalogu `AppDir`. Bez programu `file` `appimagetool` przerywa z kolei pracę komunikatem „ERROR: file command is missing but required, please install it”, stąd `file` w `Containerfile`.

`appimagetool` dodaje jeszcze dwa ostrzeżenia: o braku `gpg` (bez niego nie podpisze pliku) i o braku metadanych AppStream. Zbudowany plik uruchomiony z `--appimage-extract-and-run` w czystym Debianie z czterema pakietami z sekcji 2 pokazuje okno notatnika. Bez tych pakietów nie ruszy: AppImage z tego przepisu zawiera tylko bundle, a nie GTK ani bibliotekę C, więc ma te same wymagania co paczka `.deb`, tylko nikt ich za użytkownika nie zainstaluje. Uruchomienie przez FUSE, czyli tak, jak zrobi to użytkownik na pulpicie, sprawdź na zwykłym systemie.

Który format wybrać? `.deb` to pełna integracja z Debianem i Ubuntu: zależności, menu, aktualizacje z repozytorium, jeśli je prowadzisz. Flatpak działa tak samo w każdej dystrybucji i daje piaskownicę, kosztem środowiska GNOME do pobrania. AppImage jest najprostszy do wysłania, ale zależy od bibliotek systemu i nie integruje się z menu sam. Wiele projektów wydaje więcej niż jeden format; skrypt z sekcji 5 i kroki z tej sekcji przydadzą się w CI w module 4.3.

## Ćwiczenia

### Ćwiczenie 1: Wersja beta w paczce (Przewidź wynik)

Budujesz wersję testową z `--build-name 2.0.0-beta.1 --build-number 7`, a potem wydanie `2.0.0+1`. Jakie wersje dostaną paczki `.deb` ze skryptu `tool/paczka_deb.sh`? Czy `apt` uzna wydanie za nowsze od wersji testowej?

<details>
<summary>Odpowiedź</summary>

Wersje to `2.0.0-beta.1-7` i `2.0.0-1`. Flutter nie zmienia wersji dla Linuksa (w `generated_config.cmake` jest `FLUTTER_VERSION "2.0.0-beta.1+7"`, w `version.json` `2.0.0-beta.1`), a skrypt dokleja numer po myślniku. `apt` uzna wydanie za **starsze**, więc nie zaktualizuje do niego wersji testowej. Porównanie robi `dpkg --compare-versions`:

```console
$ dpkg --compare-versions 2.0.0-beta.1-7 lt 2.0.0-1 && echo tak || echo nie
nie
$ dpkg --compare-versions 2.0.0~beta.1-7 lt 2.0.0-1 && echo tak || echo nie
tak
```

W Debianie część wersji po `2.0.0` (`-beta.1`) sortuje się po jej braku. Wyjątkiem jest tylda: `~` sortuje się przed wszystkim, nawet przed końcem napisu, i właśnie do wersji przedpremierowych służy. Skrypt mógłby zamieniać pierwszy myślnik w wersji na tyldę. Prościej trzymać się tej samej rady co w module 4.1: wersje do wydania z samych cyfr i kropek.

</details>

### Ćwiczenie 2: „Otwórz za pomocą” (Pytanie)

Ktoś z zespołu proponuje dopisać do pliku `.desktop` `MimeType=text/plain;text/markdown;` i zmienić `Exec` na `pulpit %F`, żeby notatnik pojawił się w menu „Otwórz za pomocą” menedżera plików. Co się stanie, gdy użytkownik wybierze z tego menu plik `notatka.txt`?

<details>
<summary>Odpowiedź</summary>

Notatnik się uruchomi, ale pliku nie otworzy. `%F` zamieni się na ścieżki plików, a runner przekaże je do Darta jako argumenty `main` (`dart_entrypoint_arguments` w `my_application_local_command_line`). Żaden przykład notatnika nie czyta argumentów `main`. Gdy notatnik już działa, jest gorzej: druga instancja tylko aktywuje pierwszą (moduł 2.2), a `g_application_activate` nie przenosi argumentów, więc ścieżki giną. Pełna obsługa wymaga flagi `G_APPLICATION_HANDLES_OPEN`, sygnału `open` w runnerze i kanału do Darta (moduł 3.1). Dopóki jej nie ma, `MimeType` i `%F` obiecują użytkownikowi coś, czego aplikacja nie robi.

</details>

### Ćwiczenie 3: Starszy system (Pytanie)

Paczkę `pulpit_1.0.0-1_arm64.deb` zbudowaną w kontenerze z sekcji 6 ktoś instaluje w Debianie 10 (`buster`). Co się stanie i jak zbudować paczkę, która tam zadziała?

<details>
<summary>Odpowiedź</summary>

Paczka się nie zainstaluje. `dpkg-shlibdeps` wpisał `libc6 (>= 2.34)`, bo program i biblioteki używają symboli z wersji 2.34 biblioteki C, a Debian 10 ma wersję 2.28. Tak wygląda to z paczką `amd64` w kontenerze `debian:buster`:

```console
# dpkg -i pulpit_1.0.0-1_amd64.deb
…
 pulpit depends on libc6 (>= 2.34); however:
  Version of libc6:amd64 on system is 2.28-10+deb10u3.
…
dpkg: error processing package pulpit (--install):
 dependency problems - leaving unconfigured
```

Zależność nie jest przesadą. Rozpakowany bundle (`dpkg -x`) uruchomiony mimo to kończy się od razu:

```console
# /tmp/p/opt/pulpit/pulpit
/tmp/p/opt/pulpit/pulpit: /lib/x86_64-linux-gnu/libc.so.6: version `GLIBC_2.34' not found (required by /tmp/p/opt/pulpit/pulpit)
```

Skąd 2.34? Najwyższą wersję symboli biblioteki C w każdym pliku pokazuje `objdump -T` (na `arm64`):

```console
$ for f in pulpit lib/*.so; do echo "$f $(objdump -T $f | grep -o "GLIBC_[0-9.]*" | sort -uV | tail -1)"; done
pulpit GLIBC_2.34
lib/libapp.so 
lib/libcnativeapi.so GLIBC_2.34
lib/libdesktop_drop_plugin.so GLIBC_2.17
lib/libfile_selector_linux_plugin.so GLIBC_2.17
lib/libflutter_linux_gtk.so GLIBC_2.18
lib/libstatystyki.so GLIBC_2.17
```

Gotowy silnik z Fluttera wymaga tylko 2.18. Wersję 2.34 wnoszą pliki skompilowane podczas twojego buildu, bo kompilator i biblioteka C Debiana 12 oznaczają nią część symboli. Biblioteka C jest zgodna tylko w przód: program zbudowany ze starszą działa z nowszą, ale nie odwrotnie. Dlatego buduje się na **najstarszym** systemie, który chcesz obsługiwać, np. w kontenerze `debian:bullseye-slim` zamiast `bookworm-slim`. Flatpak omija problem, bo biblioteka C pochodzi ze środowiska GNOME, a nie z systemu.


</details>

## Ściągawka

| Pojęcie / polecenie | Co robi | Kiedy / uwagi |
|---|---|---|
| `flutter build linux -t …` | bundle w `build/linux/<arch>/release/bundle` | tylko na Linuksie, tylko dla jego architektury |
| `bundle/` | `pulpit`, `lib/` (silnik, `libapp.so`, wtyczki, haki), `data/` | przenosi się w całości; ścieżka z `/proc/self/exe` |
| `readelf -d`, `ldd` | biblioteki z `NEEDED` i ich odnalezienie | nie widzą `dlopen` (`libEGL`, `libGLESv2`) |
| `libgtk-3-0 libegl1 libgles2 libgl1-mesa-dri` | minimalne pakiety Debiana 12 do uruchomienia | na pulpicie zwykle już są |
| `BINARY_NAME`, `APPLICATION_ID` | nazwa programu, identyfikator aplikacji | `linux/CMakeLists.txt`; identyfikatora nie zmieniaj |
| `data/flutter_assets/version.json` | wersja i numer zbudowanej aplikacji | źródło wersji dla paczki |
| plik `.desktop` | wpis w menu: `Name`, `Exec`, `Icon`, `Categories` | nazwa pliku = identyfikator; `desktop-file-validate` |
| `StartupWMClass`, `WM_CLASS` | połączenie okna z plikiem `.desktop` | `g_set_prgname(APPLICATION_ID)`; `xprop WM_CLASS` |
| `gtk_window_set_icon_name` | ikona okna z motywu (`_NET_WM_ICON`) | ikona w `hicolor/<rozmiar>/apps/<id>.png` |
| `tool/paczka_deb.sh` | paczka `.deb`: `/opt/pulpit`, `/usr/bin`, menu, ikona | `dpkg-shlibdeps` + `libegl1, libgles2` ręcznie |
| `apt-get install ./plik.deb` | instalacja z zależnościami | `./` = plik, nie repozytorium |
| `gtk-launch <id>` | uruchomienie jak z menu | z pakietu `libgtk-3-bin` |
| `dpkg --compare-versions` | porządek wersji Debiana | `~` przed wszystkim (wersje beta) |
| `tool/linux.Containerfile` | obraz do budowania i pakowania | kopia projektu w `~`, nie w `/tmp` |
| `--target-platform` | inna architektura | tylko z `x64`, i nie do `arm64`: osobny build na architekturę |
| manifest Flatpaka | runtime GNOME, uprawnienia, moduł z bundlem | `flatpak-builder` potrzebuje `bwrap` (nie w zwykłym kontenerze) |
| `appimagetool AppDir plik.AppImage` | jeden plik do uruchomienia | bez FUSE: `--appimage-extract-and-run`; wymaga bibliotek systemu |

## Podsumowanie

1. `flutter build linux` daje katalog `bundle` dla jednej architektury (25 MB): runner, silnik, `libapp.so`, biblioteki wtyczek i haków oraz `data/`. Program znajduje resztę plików przez `/proc/self/exe` i `RUNPATH`, więc bundle instaluje się w całości, a do `/usr/bin` wystarczy dowiązanie.
2. System docelowy potrzebuje GTK 3 i bibliotek OpenGL ES. `ldd` pokaże tylko pierwsze; `libegl1`, `libgles2` i sterowniki Mesa wczytywane przez `dlopen` wychodzą dopiero przy uruchomieniu w czystym systemie.
3. Identyfikator z `APPLICATION_ID` łączy wszystko: `GApplication`, katalog danych, klasę okna, nazwę pliku `.desktop`, ikonę i `StartupWMClass`. Wersja trafia do `version.json` i do stałych w Darcie, a test pilnuje spójności identyfikatora i nazwy.
4. `tool/paczka_deb.sh` składa paczkę z bundla, pliku `.desktop` i ikony, wylicza zależności przez `dpkg-shlibdeps`, dopisuje biblioteki z `dlopen` i pakuje `dpkg-deb --root-owner-group`. `apt-get install ./plik.deb` instaluje ją z zależnościami, a `apt-get remove` zostawia dane użytkownika.
5. Linux do budowania daje kontener z `tool/linux.Containerfile`. Każda architektura wymaga osobnego buildu, bo Flutter nie kompiluje skrośnie z `arm64` ani do `arm64`. Flatpak (runtime GNOME, piaskownica) i AppImage (jeden plik, biblioteki z systemu) to formaty niezależne od dystrybucji; budowania Flatpaka nie da się uruchomić w zwykłym kontenerze.

<!-- nawigacja -->

---

**Poprzedni moduł:** [4.1 Dystrybucja na macOS](01-macos.md) · **Następny moduł:** [4.3 Ciągła integracja](03-ci.md) · [Spis treści](../../README.md#część-4-flutter-na-desktopie-macos-i-linux)
