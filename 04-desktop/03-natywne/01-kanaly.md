---
id: "3.1"
title: "Kanały platformowe"
difficulty: "advanced"
section: "03-natywne"
prerequisites:
  - "Zasobnik i okna"
---

# 3.1 Kanały platformowe

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** [Zasobnik i okna](../02-dane/03-zasobnik-okna.md); [Pliki](../02-dane/01-pliki.md) (piaskownica macOS, lista ostatnich plików)
- **Cele nauki:**
  1. Rozumieć, jak Dart rozmawia z kodem natywnym: kanał, kodek, komunikator silnika, wątki
  2. Napisać `MethodChannel` i `EventChannel` w Swifcie na macOS i w C++ z GObject na Linuksie oraz zarejestrować je w projekcie
  3. Obsługiwać błędy (`PlatformException`, `MissingPluginException`) i znać typy kodeka standardowego
  4. Wygenerować typowane API narzędziem Pigeon dla Darta, Swifta i GObject i wiedzieć, czego Pigeon nie umie
  5. Testować kod kanałów w Darcie bez kodu natywnego

---

Do tej pory kod natywny pisali za ciebie autorzy pakietów: `file_selector` pokazywał okna plików, `tray_manager` ikonę w zasobniku. W tym module piszesz go sam, bo notatnikowi brakuje dwóch rzeczy, których żaden użyty pakiet nie daje. Pierwsza to kolor akcentu systemu: Flutter go nie przekazuje, a notatnik ma używać koloru, który użytkownik wybrał w ustawieniach. Druga to problem z modułu 2.1: w piaskownicy macOS „Otwórz ostatnie” po ponownym uruchomieniu kończy się `PathAccessException`, bo do przywrócenia dostępu potrzebne są zakładki z zakresem bezpieczeństwa, a te tworzy tylko kod natywny.

Kanał wygląda prosto, bo wywołanie to jedna linia w Darcie. Nazwa kanału, nazwy metod i typy argumentów są jednak zapisane osobno po obu stronach, a kompilator ich ze sobą nie porównuje. Literówka wychodzi dopiero w działającej aplikacji, zwykle jako `MissingPluginException`, który sugeruje brak wtyczki, a nie pomyłkę w nazwie.

Akcent zrobisz ręcznie, kanałem metod i kanałem zdarzeń, w Swifcie i w C++. Zakładki zrobisz narzędziem Pigeon, które generuje kod kanału z opisu w Darcie. Porównanie obu dróg pokaże, ile pracy Pigeon oszczędza i czego nie potrafi.

## 1. Jak działa kanał platformowy

Dart i kod natywny działają w tym samym procesie, ale nie dzielą obiektów. Rozmawiają wiadomościami: Dart wysyła bajty pod nazwą kanału (np. `pulpit/akcent`), silnik Fluttera przekazuje je do funkcji, którą kod natywny zarejestrował pod tą nazwą, a odpowiedź wraca tą samą drogą do `Future` w Darcie. Pośrednikiem jest **komunikator** (`BinaryMessenger`), a zamianą wartości na bajty i z powrotem zajmuje się **kodek**.

Flutter daje trzy rodzaje kanałów:

| Kanał | Dart | macOS (Swift) | Linux (C++/GObject) | Do czego |
|---|---|---|---|---|
| metod | `MethodChannel` | `FlutterMethodChannel` | `FlMethodChannel` | wywołanie z argumentami i jednym wynikiem |
| zdarzeń | `EventChannel` | `FlutterEventChannel` | `FlEventChannel` | strumień wartości z kodu natywnego |
| wiadomości | `BasicMessageChannel` | `FlutterBasicMessageChannel` | `FlBasicMessageChannel` | dowolne wiadomości; z niego korzysta Pigeon |

Kolejność zdarzeń dla akcentu z tego modułu: najpierw jedno wywołanie metody „pobierz”, potem subskrypcja strumienia, który wysyła nowy kolor przy każdej zmianie, aż Dart ją anuluje.

```mermaid
sequenceDiagram
    participant D as Dart
    participant S as Silnik Fluttera
    participant N as Swift albo C++
    D->>S: invokeMethod('pobierz'): kodek zamienia wywołanie na bajty
    S->>N: wiadomość na kanale pulpit/akcent
    N-->>S: wynik(0xFF007AFF)
    S-->>D: Future kończy się liczbą
    D->>S: receiveBroadcastStream().listen
    S->>N: onListen (pulpit/akcent/zmiany)
    N-->>D: zdarzenie przy każdej zmianie akcentu
    D->>S: anulowanie subskrypcji
    S->>N: onCancel
```

### Kodek standardowy: jakie typy przejdą

`MethodChannel` używa domyślnie `StandardMethodCodec`. Przenosi tylko wartości, które zna:

| Dart | Swift (macOS) | GObject (`FlValue`) |
|---|---|---|
| `null` | `nil` | `FL_VALUE_TYPE_NULL` |
| `bool` | `Bool` (`NSNumber`) | `FL_VALUE_TYPE_BOOL` |
| `int` | `Int` (`NSNumber`) | `FL_VALUE_TYPE_INT` (`int64_t`) |
| `double` | `Double` | `FL_VALUE_TYPE_FLOAT` |
| `String` | `String` | `FL_VALUE_TYPE_STRING` |
| `Uint8List` | `FlutterStandardTypedData` | `FL_VALUE_TYPE_UINT8_LIST` |
| `List` | `[Any?]` | `FL_VALUE_TYPE_LIST` |
| `Map` | `[AnyHashable: Any?]` | `FL_VALUE_TYPE_MAP` |

Obiekty Darta (np. `Color`) nie przejdą: trzeba je zamienić na typy z tabeli. Akcent podróżuje więc jako liczba `0xAARRGGBB`, czyli to, co zwraca `Color.toARGB32()`.

> **Pułapka:** mapy i listy wracają z kanału bez typów elementów, jako `Map<Object?, Object?>` i `List<Object?>`. `invokeMethod<Map<String, int>>('daj')` kończy się więc wyjątkiem „type '_Map<Object?, Object?>' is not a subtype of type 'Map<String, int>?' in type cast”. Do map służy `invokeMapMethod<String, int>`, a do list `invokeListMethod`, które robią `cast`.

## 2. Pierwszy kanał: kolor akcentu

### Strona Darta

Kanały w Darcie to stałe z nazwą. Nazwa jest umową: po drugiej stronie musi być ta sama, znak w znak. Przyjęło się poprzedzać ją nazwą aplikacji albo pakietu, żeby nie zderzyła się z kanałem wtyczki.

Provider `akcentSystemu` najpierw woła metodę `pobierz`, a potem przekazuje dalej strumień zmian. `receiveBroadcastStream()` zwraca zwykły `Stream`: pierwsza subskrypcja wywołuje po stronie natywnej `onListen`, anulowanie ostatniej `onCancel`. `MissingPluginException` znaczy, że nikt po drugiej stronie nie obsługuje kanału (web, Windows, test bez atrapy). Wtedy provider daje `null` i notatnik zostaje przy swoim kolorze.

`NotatnikZAkcentem` przekazuje kolor do ramy przykładów jako kolor źródłowy motywu, z którego `ColorScheme.fromSeed` wylicza całą paletę (i18n 2.1).

```dart
// plik: lib/m3_1/akcent.dart
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_2/notatnik_z_menu.dart';
import '../wspolne/motyw.dart';

part 'akcent.g.dart';

/// Kanał z kodem natywnym: macos/Runner/KanalAkcentu.swift
/// i linux/runner/kanal_akcentu.cc.
const kanalAkcentu = MethodChannel('pulpit/akcent');
const zmianyAkcentu = EventChannel('pulpit/akcent/zmiany');

Color? _kolor(Object? argb) => argb is int ? Color(argb) : null;

/// Kolor akcentu systemu albo null, gdy system go nie podaje (albo
/// platforma nie ma kanału, np. web). Zmienia się na żywo.
@Riverpod(keepAlive: true)
Stream<Color?> akcentSystemu(Ref ref) async* {
  final int? teraz;
  try {
    teraz = await kanalAkcentu.invokeMethod<int>('pobierz');
  } on MissingPluginException {
    yield null; // nikt nie obsługuje kanału: zostaje kolor z motywu
    return;
  }
  yield _kolor(teraz);
  yield* zmianyAkcentu.receiveBroadcastStream().map(_kolor);
}

/// Notatnik w kolorze akcentu systemu, a bez niego w kolorach aplikacji.
class NotatnikZAkcentem extends ConsumerWidget {
  const NotatnikZAkcentem({super.key, required this.ekran});

  final Widget ekran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final akcent = ref.watch(akcentSystemuProvider).value;
    return AplikacjaNotatnika(zrodlo: akcent ?? kolorZrodlowy, ekran: ekran);
  }
}
```

### macOS: Swift

Po stronie macOS kanał to klasa `KanalAkcentu`. Implementuje protokół `FlutterPlugin`, czyli rejestruje się tak samo jak wtyczki z pub.dev w wygenerowanym `GeneratedPluginRegistrant.swift`. W `register(with:)` dostaje od silnika `registrar.messenger` i tworzy oba kanały.

`setMethodCallHandler` dostaje wywołanie (`wywolanie.method`, `wywolanie.arguments`) i funkcję `wynik`, którą trzeba wywołać **dokładnie raz**: z wartością, z `FlutterError` (w Darcie `PlatformException`) albo z `FlutterMethodNotImplemented` (w Darcie `MissingPluginException`). `NSColor.controlAccentColor` to akcent z Ustawień systemowych; przed odczytem składowych trzeba go zamienić na przestrzeń sRGB, bo Flutter liczy w sRGB.

Kanał zdarzeń potrzebuje obiektu `FlutterStreamHandler`. `onListen` dostaje `zdarzenie` (`FlutterEventSink`), które wolno wołać dowolnie wiele razy. Tu zdarzenie wysyła obserwator powiadomienia `NSColor.systemColorsDidChangeNotification`, które według dokumentacji Apple AppKit wysyła po zmianie kolorów systemu w ustawieniach. `onCancel` usuwa obserwatora.

```swift
// plik: macos/Runner/KanalAkcentu.swift
import Cocoa
import FlutterMacOS

/// Kolor akcentu systemu dla Darta (moduł 3.1): metoda „pobierz” w kanale
/// pulpit/akcent i zmiany w strumieniu pulpit/akcent/zmiany. Rejestruje się
/// tak jak wtyczki z pub.dev w GeneratedPluginRegistrant.swift.
class KanalAkcentu: NSObject, FlutterPlugin, FlutterStreamHandler {
  private var obserwator: NSObjectProtocol?

  static func register(with registrar: FlutterPluginRegistrar) {
    let kanal = FlutterMethodChannel(
      name: "pulpit/akcent", binaryMessenger: registrar.messenger)
    kanal.setMethodCallHandler { wywolanie, wynik in
      switch wywolanie.method {
      case "pobierz":
        wynik(akcent())
      default:
        wynik(FlutterMethodNotImplemented)  // w Darcie MissingPluginException
      }
    }
    let zmiany = FlutterEventChannel(
      name: "pulpit/akcent/zmiany", binaryMessenger: registrar.messenger)
    zmiany.setStreamHandler(KanalAkcentu())
  }

  /// Akcent w sRGB jako liczba 0xAARRGGBB, jak Color.toARGB32() w Darcie.
  static func akcent() -> Int? {
    guard let kolor = NSColor.controlAccentColor.usingColorSpace(.sRGB) else {
      return nil
    }
    let skladowe = [
      kolor.alphaComponent, kolor.redComponent, kolor.greenComponent, kolor.blueComponent,
    ]
    return skladowe.reduce(0) { $0 << 8 | Int(($1 * 255).rounded()) }
  }

  // Dart zaczął słuchać strumienia: od teraz każda zmiana kolorów systemu
  // wysyła nowy akcent. Obserwator działa w wątku głównym (queue: .main),
  // tak jak cały kod tego kanału.
  func onListen(
    withArguments arguments: Any?, eventSink zdarzenie: @escaping FlutterEventSink
  ) -> FlutterError? {
    obserwator = NotificationCenter.default.addObserver(
      forName: NSColor.systemColorsDidChangeNotification, object: nil, queue: .main
    ) { _ in
      zdarzenie(KanalAkcentu.akcent())
    }
    return nil
  }

  // Dart przestał słuchać (anulował subskrypcję).
  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    if let obserwator {
      NotificationCenter.default.removeObserver(obserwator)
    }
    obserwator = nil
    return nil
  }
}
```

Rejestracja to jedna linia w `MainFlutterWindow.swift`, po wtyczkach z pub.dev:

```diff
     RegisterGeneratedPlugins(registry: flutterViewController)
 
+    // Kanały aplikacji (moduł 3.1): pisany ręcznie i wygenerowany przez Pigeon.
+    KanalAkcentu.register(with: flutterViewController.registrar(forPlugin: "KanalAkcentu"))
+
     super.awakeFromNib()
```

Nowy plik Swift musi jeszcze trafić do projektu Xcode, inaczej kompilator go nie zobaczy, a build skończy się błędem „cannot find 'KanalAkcentu' in scope”. Najprościej otworzyć `macos/Runner.xcworkspace` w Xcode, kliknąć grupę Runner prawym przyciskiem, wybrać „Add Files to "Runner"…” i zaznaczyć cel Runner. Xcode dopisze plik w czterech miejscach `macos/Runner.xcodeproj/project.pbxproj`. To samo możesz zrobić w edytorze tekstu; identyfikator to dowolne 24 znaki szesnastkowe, unikalne w pliku:

```diff
 /* Begin PBXBuildFile section */
+		3A1000000000000000000001 /* KanalAkcentu.swift in Sources */ = {isa = PBXBuildFile; fileRef = 3A1000000000000000000011 /* KanalAkcentu.swift */; };
 …
 /* Begin PBXFileReference section */
+		3A1000000000000000000011 /* KanalAkcentu.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = KanalAkcentu.swift; sourceTree = "<group>"; };
 …
 				33CC11122044BFA00003C045 /* MainFlutterWindow.swift */,
+				3A1000000000000000000011 /* KanalAkcentu.swift */,
 …
 				335BBD1B22A9A15E00E9071D /* GeneratedPluginRegistrant.swift in Sources */,
+				3A1000000000000000000001 /* KanalAkcentu.swift in Sources */,
```

### Linux: C++ i GObject

Embedder Linuksa ma API w C, w stylu GObject (moduł 0.1), a runner kompiluje się jako C++. Odpowiedniki są bezpośrednie: `fl_method_channel_new` i `fl_method_channel_set_method_call_handler` dla metod, `fl_event_channel_new` i `fl_event_channel_set_stream_handlers` dla zdarzeń, a wartości to `FlValue`. Na wywołanie odpowiada się funkcją `fl_method_call_respond_success`, `fl_method_call_respond_error` albo `fl_method_call_respond_not_implemented`.

Skąd kolor? GTK 3 nie ma osobnego ustawienia akcentu. Najbliżej jest kolor zaznaczenia z motywu GTK, `theme_selected_bg_color`, którym aplikacje GTK wyróżniają zaznaczony tekst i pozycje list. Kod czyta go ze stylu widoku Fluttera (`gtk_style_context_lookup_color`). Zmianę motywu widać po sygnale `style-updated` widoku, który GTK wysyła też z innych powodów (np. gdy okno traci fokus), więc kod wysyła zdarzenie tylko wtedy, gdy kolor się zmienił.

Zostaje jeszcze czas życia obiektów. Kanał metod trzyma komunikator (komentarz w `fl_method_channel.cc`: „the messenger … holds a reference to this object”), więc jego wskaźnik można od razu zwolnić. Kanał zdarzeń jest potrzebny do wysyłania, więc zostaje w strukturze `KanalAkcentu`, która żyje do końca programu, jak okno.

```cpp
// plik: linux/runner/kanal_akcentu.h
#ifndef RUNNER_KANAL_AKCENTU_H_
#define RUNNER_KANAL_AKCENTU_H_

#include <flutter_linux/flutter_linux.h>

// Kolor akcentu dla Darta (moduł 3.1): metoda „pobierz” w kanale
// pulpit/akcent i zmiany w strumieniu pulpit/akcent/zmiany.
void kanal_akcentu_register_with_registrar(FlPluginRegistrar* registrar);

#endif  // RUNNER_KANAL_AKCENTU_H_
```

<details><summary>Pełny plik: <code>linux/runner/kanal_akcentu.cc</code> (103 linie)</summary>

```cpp
// plik: linux/runner/kanal_akcentu.cc
#include "kanal_akcentu.h"

#include <cmath>
#include <cstring>

// GTK 3 nie ma osobnego koloru akcentu. Najbliżej jest kolor zaznaczenia
// z motywu, którym aplikacje GTK wyróżniają zaznaczony tekst i pozycje.
static constexpr char kKolor[] = "theme_selected_bg_color";

// Stan kanału; żyje do końca działania programu, jak okno.
struct KanalAkcentu {
  GtkWidget* widok;        // widok Fluttera: z jego stylu czytamy kolor
  FlEventChannel* zmiany;  // strumień pulpit/akcent/zmiany
  gulong sygnal;           // podłączenie "style-updated" albo 0
  int64_t ostatni;         // ostatnio wysłany akcent
};

// Akcent jako liczba 0xAARRGGBB albo -1, gdy motyw go nie podaje.
static int64_t akcent(GtkWidget* widok) {
  GdkRGBA kolor;
  GtkStyleContext* styl = gtk_widget_get_style_context(widok);
  if (!gtk_style_context_lookup_color(styl, kKolor, &kolor)) {
    return -1;
  }
  int64_t argb = 0;
  const double skladowe[] = {kolor.alpha, kolor.red, kolor.green, kolor.blue};
  for (double skladowa : skladowe) {
    argb = argb << 8 | std::lround(skladowa * 255);
  }
  return argb;
}

// Wartość dla Darta: int albo null.
static FlValue* wartosc(int64_t argb) {
  return argb < 0 ? fl_value_new_null() : fl_value_new_int(argb);
}

// Wywołanie metody z Darta (kanał pulpit/akcent).
static void wywolanie_cb(FlMethodChannel* kanal,
                         FlMethodCall* wywolanie,
                         gpointer dane) {
  auto* self = static_cast<KanalAkcentu*>(dane);
  g_autoptr(GError) blad = nullptr;
  if (strcmp(fl_method_call_get_name(wywolanie), "pobierz") == 0) {
    g_autoptr(FlValue) wynik = wartosc(akcent(self->widok));
    fl_method_call_respond_success(wywolanie, wynik, &blad);
  } else {
    // W Darcie MissingPluginException.
    fl_method_call_respond_not_implemented(wywolanie, &blad);
  }
  if (blad != nullptr) {
    g_warning("pulpit/akcent: %s", blad->message);
  }
}

// Zmienił się styl widoku (np. motyw GTK): wyślij akcent, jeśli jest inny.
static void styl_cb(GtkWidget* widok, gpointer dane) {
  auto* self = static_cast<KanalAkcentu*>(dane);
  int64_t teraz = akcent(widok);
  if (teraz == self->ostatni) {
    return;
  }
  self->ostatni = teraz;
  g_autoptr(FlValue) zdarzenie = wartosc(teraz);
  fl_event_channel_send(self->zmiany, zdarzenie, nullptr, nullptr);
}

// Dart zaczął słuchać strumienia.
static FlMethodErrorResponse* sluchaj_cb(FlEventChannel* kanal,
                                         FlValue* argumenty,
                                         gpointer dane) {
  auto* self = static_cast<KanalAkcentu*>(dane);
  self->ostatni = akcent(self->widok);
  self->sygnal = g_signal_connect(self->widok, "style-updated",
                                  G_CALLBACK(styl_cb), self);
  return nullptr;
}

// Dart przestał słuchać.
static FlMethodErrorResponse* anuluj_cb(FlEventChannel* kanal,
                                        FlValue* argumenty,
                                        gpointer dane) {
  auto* self = static_cast<KanalAkcentu*>(dane);
  g_clear_signal_handler(&self->sygnal, self->widok);
  return nullptr;
}

void kanal_akcentu_register_with_registrar(FlPluginRegistrar* registrar) {
  FlBinaryMessenger* messenger = fl_plugin_registrar_get_messenger(registrar);
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  auto* self = new KanalAkcentu{
      GTK_WIDGET(fl_plugin_registrar_get_view(registrar)), nullptr, 0, -1};

  // Kanał trzyma komunikator (messenger), więc nie musimy go zapamiętywać.
  g_autoptr(FlMethodChannel) kanal =
      fl_method_channel_new(messenger, "pulpit/akcent", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(kanal, wywolanie_cb, self, nullptr);

  self->zmiany = fl_event_channel_new(messenger, "pulpit/akcent/zmiany",
                                      FL_METHOD_CODEC(codec));
  fl_event_channel_set_stream_handlers(self->zmiany, sluchaj_cb, anuluj_cb,
                                       self, nullptr);
}
```

</details>

Plik trzeba dopisać do listy źródeł w `linux/runner/CMakeLists.txt` (od razu z plikiem z Pigeona z sekcji 4), a kanał zarejestrować w `my_application.cc` po wtyczkach, tak jak robi to `generated_plugin_registrant.cc`:

```diff
 add_executable(${BINARY_NAME}
   "main.cc"
   "my_application.cc"
+  "kanal_akcentu.cc"
+  "zakladki_api.g.cc"
   "${FLUTTER_MANAGED_DIR}/generated_plugin_registrant.cc"
 )
```

```diff
 #include "flutter/generated_plugin_registrant.h"
+#include "kanal_akcentu.h"
 …
   fl_register_plugins(FL_PLUGIN_REGISTRY(view));
 
+  // Kanały aplikacji (moduł 3.1): pisany ręcznie i wygenerowany przez Pigeon.
+  g_autoptr(FlPluginRegistrar) rejestrator =
+      fl_plugin_registry_get_registrar_for_plugin(FL_PLUGIN_REGISTRY(view),
+                                                  "KanalAkcentu");
+  kanal_akcentu_register_with_registrar(rejestrator);
+
   gtk_widget_grab_focus(GTK_WIDGET(view));
```

> **Pułapka:** pętla `for (double skladowa : {kolor.alpha, …})` kończy build linuksowy błędem „cannot deduce type of initializer list because std::initializer_list was not found; include <initializer_list>”. Lista w nawiasach klamrowych to w C++ `std::initializer_list`, a żaden dołączony nagłówek go nie deklaruje. Wystarczyłby `#include <initializer_list>`; kod używa zwykłej tablicy.

### Motyw z akcentu

Kolor trafia do motywu przez `motyw()` ze wspólnych plików (moduł 0.2), który dostaje opcjonalny kolor źródłowy:

```diff
-/// Motyw jasny i ciemny z tego samego koloru źródłowego.
-ThemeData motyw(Brightness jasnosc) => ThemeData(
-  colorScheme: ColorScheme.fromSeed(
-    seedColor: kolorZrodlowy,
-    brightness: jasnosc,
-  ),
-);
+/// Motyw jasny i ciemny z tego samego koloru źródłowego. Inne [zrodlo]
+/// to np. kolor akcentu systemu (moduł 3.1).
+ThemeData motyw(Brightness jasnosc, {Color zrodlo = kolorZrodlowy}) =>
+    ThemeData(
+      colorScheme: ColorScheme.fromSeed(seedColor: zrodlo, brightness: jasnosc),
+    );
```

i przez `AplikacjaNotatnika` z modułu 1.2, która przekazuje go dalej. Bez parametru wszystko wygląda jak dotąd, więc wcześniejsze przykłady się nie zmieniają:

```diff
 class AplikacjaNotatnika extends ConsumerWidget {
-  const AplikacjaNotatnika({super.key, required this.ekran});
+  const AplikacjaNotatnika({
+    super.key,
+    required this.ekran,
+    this.zrodlo = kolorZrodlowy,
+  });
 
   final Widget ekran;
 
+  /// Kolor źródłowy motywu, np. akcent systemu (moduł 3.1).
+  final Color zrodlo;
+
   @override
   Widget build(BuildContext context, WidgetRef ref) {
     return MaterialApp(
       onGenerateTitle: (context) => context.l10n.tytulAplikacji,
-      theme: motyw(Brightness.light),
-      darkTheme: motyw(Brightness.dark),
+      theme: motyw(Brightness.light, zrodlo: zrodlo),
+      darkTheme: motyw(Brightness.dark, zrodlo: zrodlo),
```

> **Pułapka:** owinięcie ekranu w `Theme(data: motyw(…, zrodlo: akcent))` bez zmiany `MaterialApp` nie wystarcza. Lista i ramka edytora dostają akcent, ale kursor w polu tekstowym zostaje niebieski. `MaterialApp` ustawia `DefaultSelectionStyle` (kolor kursora i zaznaczenia) z **własnego** motywu, a zagnieżdżony `Theme` nadpisuje go tylko wtedy, gdy jego `textSelectionTheme` ma kolor:
>
> ```dart zrodlo
>     final Color effectiveCursorColor =
>         theme.textSelectionTheme.cursorColor ?? theme.colorScheme.primary;
> ```
>
> Kolor źródłowy aplikacji ustawiaj więc w `MaterialApp`.

Przykład modułu to `main` z modułu 2.3 z trzema zmianami: klucz zakładek w preferencjach i `PlikiZZakladkami` z sekcji 4, odczyt akcentu przed pierwszą klatką (bez tego okno mignęłoby kolorem aplikacji) i `NotatnikZAkcentem` zamiast `AplikacjaNotatnika`.

```dart
// plik: lib/m3_1/notatnik_z_kanalami.dart
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m1_1/okno.dart' show oknoProvider;
import '../m1_1/preferencje.dart';
import '../m1_5/upuszczanie.dart';
import '../m2_1/notatnik_z_plikami.dart';
import '../m2_1/ostatnie.dart';
import '../m2_1/pliki_notatnika.dart';
import '../m2_2/autozapis.dart';
import '../m2_3/drugi_widok.dart';
import '../m2_3/ikona_zasobnika.dart';
import '../m2_3/zasobnik.dart';
import 'akcent.dart';
import 'zakladki.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {OstatnioOtwierane.klucz, ZakladkiPlikow.klucz},
    ),
  );
  final dane = await getApplicationSupportDirectory();
  final kontener = ProviderContainer(
    overrides: [
      preferencjeProvider.overrideWithValue(preferencje),
      plikSesjiProvider.overrideWithValue(File('${dane.path}/sesja.json')),
      plikiNotatnikaProvider.overrideWith(PlikiZZakladkami.new),
    ],
  );
  await przywrocSesje(kontener);
  // Akcent przed pierwszą klatką: okno od razu w kolorach systemu.
  // Bez słuchacza Riverpod wstrzymałby strumień i future by nie wróciło.
  kontener.listen(akcentSystemuProvider, (_, _) {});
  await kontener.read(akcentSystemuProvider.future);
  final okno = kontener.read(oknoProvider);
  if (okno != null && kontener.read(ikonaZasobnikaProvider) != null) {
    chowajPrzyZamknieciu(okno);
  }
  runApp(
    UncontrolledProviderScope(
      container: kontener,
      child: const NotatnikZAkcentem(
        ekran: Zasobnik(
          child: UpuszczaniePlikow(
            child: ZDrugimWidokiem(child: EkranPlikow()),
          ),
        ),
      ),
    ),
  );
}
```

> **Pułapka:** bez linii `kontener.listen(…)` aplikacja zatrzymuje się na czarnym oknie: `await kontener.read(akcentSystemuProvider.future)` nigdy się nie kończy. Riverpod 3 wstrzymuje subskrypcję strumienia providera, który nie ma słuchaczy (`ref.read` słuchaczem nie jest), w metodzie `onCancel` elementu:
>
> ```dart zrodlo
>     _cancelSubscription?.pause?.call();
> ```
>
> Wstrzymany generator `async*` nie dochodzi do pierwszego `yield`, więc `future` czeka bez końca. Wzorzec „`await read(p.future)` przed `runApp`” z Riverpod 2.7 działa dla providerów z `Future`, a dla strumienia potrzebny jest słuchacz.

### Jak to sprawdzić bez zmiany ustawień systemu

Zmiana akcentu w Ustawieniach systemowych zmieniłaby kolory wszystkich aplikacji. Do sprawdzenia wystarczy sama aplikacja: AppKit czyta akcent z preferencji `AppleAccentColor`, a argument `-klucz wartość` w wierszu poleceń nadpisuje preferencje tylko dla tego procesu (`NSArgumentDomain`):

```console
$ flutter build macos -t lib/m3_1/notatnik_z_kanalami.dart
$ build/macos/Build/Products/Release/pulpit.app/Contents/MacOS/pulpit -AppleAccentColor 3
```

Bez argumentu kanał zwraca `0xFF007AFF` (domyślny niebieski), z wartością `3` zielony `0xFF62BA46`, a notatnik dostaje zieloną paletę:

![Notatnik na macOS z zielonym akcentem systemu: zielona ramka edytora, zielona nazwa wybranej notatki lista.txt na liście i zielony kursor](img/m3_1_akcent_macos.png)

Drogę zdarzenia (obserwator → `zdarzenie` → strumień → nowy motyw) sprawdzisz, wysyłając w uruchomionej aplikacji `NSColor.systemColorsDidChangeNotification`, gdy kanał zwraca już inny kolor: motyw zmienia się bez ponownego uruchomienia. Reakcję na prawdziwą zmianę w Ustawieniach systemowych sprawdź ręcznie.

Na Linuksie kolor zależy od motywu GTK. Z motywem Adwaita kanał zwraca `0xFF3584E4`, a z `GTK_THEME=Adwaita:dark` `0xFF15539E`. Zmiana motywu w trakcie działania (np. przez XSETTINGS, program `xsettingsd`, z Adwaita na HighContrast) wysyła zdarzenie `0xFF1B6ACB`. Motyw o nazwie „Adwaita-dark” nie zmienia koloru: GTK 3 nie ma takiego motywu wbudowanego i zostaje Adwaita. Nowsze środowiska (GNOME 47, KDE) udostępniają akcent przez portal XDG (`org.freedesktop.appearance`, klucz `accent-color`); GTK 3 go nie czyta i ten kanał też nie.

## 3. Błędy, brak obsługi i wątki

### Trzy rodzaje porażki

| Co się stało | Po stronie natywnej | W Darcie |
|---|---|---|
| nikt nie zarejestrował kanału | — | `MissingPluginException` |
| kanał jest, metoda nieznana | `FlutterMethodNotImplemented` / `fl_method_call_respond_not_implemented` | `MissingPluginException` |
| metoda zawiodła | `FlutterError(code:message:details:)` / `fl_method_call_respond_error` | `PlatformException` z tymi samymi `code`, `message`, `details` |

Komunikat z pierwszego wiersza wygląda tak: „MissingPluginException(No implementation found for method pobierz on channel nikt)”. Zobaczysz go na webie, w teście bez atrapy i wtedy, gdy zapomnisz zarejestrować kanał w runnerze. Częsty powód na desktopie: przykład uruchomiony przez `flutter run` po zmianie Swifta bez przebudowy. Hot reload i hot restart przeładowują tylko Darta; kod natywny wymaga zatrzymania i ponownego `flutter run`.

`PlatformException.code` to część umowy kanału, tak jak nazwa metody. Dart rozróżnia błędy po kodzie (np. `'dostep'` w sekcji 4), a `message` jest dla programisty, nie dla użytkownika: kod natywny nie zawiera tekstów dla użytkownika, bo te przychodzą z ARB.

### Wątki

Na obu systemach Dart działa w tym samym wątku co interfejs systemu. Na macOS silnik domyślnie łączy wątek platformy z wątkiem interfejsu Darta (`FlutterEngine.mm`):

```objc zrodlo
  BOOL mergedPlatformUIThread = YES;
```

a na Linuksie embedder przy domyślnej polityce podaje silnikowi ten sam task runner dla obu (`fl_engine.cc`):

```cpp zrodlo
    case FL_UI_THREAD_POLICY_DEFAULT:
    case FL_UI_THREAD_POLICY_RUN_ON_PLATFORM_THREAD:
      custom_task_runners.ui_task_runner = &platform_task_runner;
```

Obsługa kanału działa w wątku głównym. Skutki:

- Wolna obsługa (sieć, duży plik, długie obliczenie) zamraża nie tylko okno systemu, ale i Darta, czyli całą aplikację. Taką pracę przenieś do innego wątku (`DispatchQueue.global().async` w Swifcie, `GTask` w GLib), a wynik odeślij, gdy będzie gotowy.
- Wynik wolno odesłać z innego wątku. Nagłówek `FlutterChannels.h` mówi to o `FlutterResult`:

  ```objc zrodlo
   *     successful results.  This can be invoked from any thread.
  ```

  a `fl_binary_messenger.h` o `fl_binary_messenger_send_response`, przez którą na Linuksie idą wszystkie odpowiedzi: „This function is thread-safe.” Kod, który dotyka AppKit albo GTK (jak odczyt koloru), musi jednak działać w wątku głównym.
- `makeBackgroundTaskQueue` (kanał obsługiwany w wątku tła) jest w `FlutterBinaryMessenger.h` metodą opcjonalną z komentarzem „Remove optional when macos supports Background Platform Channels”: embedder macOS jej nie ma. Kod z Pigeona z adnotacją `@TaskQueue` woła ją opcjonalnie (`makeBackgroundTaskQueue?()`), więc na macOS obsługa i tak zostaje w wątku głównym.

## 4. Pigeon: zakładki z zakresem bezpieczeństwa

### Problem z modułu 2.1

W piaskownicy macOS dostęp do pliku wybranego w panelu trwa do końca działania aplikacji. Lista ostatnich plików z modułu 2.1 przechowuje ścieżki, więc po ponownym uruchomieniu odczyt kończy się `PathAccessException`, a notatnik otwiera panel w katalogu pliku. Pełne rozwiązanie to **zakładka z zakresem bezpieczeństwa**: póki aplikacja ma dostęp, `URL.bookmarkData(options: .withSecurityScope, …)` tworzy kilkaset bajtów, które można zapisać w preferencjach. Po ponownym uruchomieniu `URL(resolvingBookmarkData:…)` odtwarza z nich adres pliku (także po przeniesieniu pliku), a `startAccessingSecurityScopedResource()` przywraca dostęp.

API dla Darta potrzebuje dwóch metod: „utwórz zakładkę dla ścieżki” i „otwórz zakładkę”, która zwraca obecną ścieżkę i informację, czy zakładka jest nieaktualna (system radzi wtedy utworzyć ją od nowa). Ręcznie byłby to kolejny kanał z nazwami metod jako tekstem, rzutowaniem argumentów i własnym formatem wyniku w trzech językach. Pigeon generuje ten kod z jednego opisu w Darcie.

### Opis API

Pigeon (31.1.0, 18.12.2026, BSD-3-Clause, zespół Fluttera) to generator uruchamiany przy pisaniu kodu, nie biblioteka aplikacji, więc trafia do `dev_dependencies`:

```console
$ flutter pub add --dev pigeon
…
+ pigeon 31.1.0
Changed 2 dependencies!
```

Opis API to zwykły plik Darta poza `lib/`, zwyczajowo w katalogu `pigeons/`. `@ConfigurePigeon` mówi, gdzie zapisać wygenerowane pliki; Swift dla macOS i GObject dla Linuksa (`gobjectHeaderOut`, `gobjectSourceOut`) są wśród obsługiwanych języków. Klasa z polami to typ danych, który przejdzie przez kanał, a klasa abstrakcyjna z `@HostApi()` to API realizowane przez platformę i wołane z Darta. `dartPackageName` daje nazwom kanałów i typom GObject przedrostek (`Pulpit…`).

```dart
// plik: pigeons/zakladki.dart
import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/m3_1/zakladki_api.g.dart',
    swiftOut: 'macos/Runner/ZakladkiApi.g.swift',
    gobjectHeaderOut: 'linux/runner/zakladki_api.g.h',
    gobjectSourceOut: 'linux/runner/zakladki_api.g.cc',
    dartPackageName: 'pulpit',
  ),
)
/// Plik otwarty z zakładki: gdzie jest teraz i czy zakładkę trzeba
/// utworzyć od nowa (plik przeniesiony albo zmieniony).
class OtwartaZakladka {
  OtwartaZakladka({required this.sciezka, required this.nieaktualna});

  String sciezka;
  bool nieaktualna;
}

/// Zakładki z zakresem bezpieczeństwa (piaskownica macOS).
@HostApi()
abstract class ZakladkiApi {
  /// Zakładka pliku, do którego aplikacja ma teraz dostęp, albo null,
  /// gdy system zakładek nie potrzebuje (Linux).
  Uint8List? utworz(String sciezka);

  /// Przywraca dostęp do pliku z zakładki.
  OtwartaZakladka otworz(Uint8List zakladka);
}
```

```console
$ dart run pigeon --input pigeons/zakladki.dart
```

Polecenie tworzy cztery pliki:

| Plik | Linie | Zawartość |
|---|---|---|
| `lib/m3_1/zakladki_api.g.dart` | 235 | klasa `ZakladkiApi` z metodami zwracającymi `Future`, klasa `OtwartaZakladka`, kodek |
| `macos/Runner/ZakladkiApi.g.swift` | 317 | protokół `ZakladkiApi`, `ZakladkiApiSetup.setUp`, `PigeonError` |
| `linux/runner/zakladki_api.g.h` | 176 | typy GObject, struktura `PulpitZakladkiApiVTable` |
| `linux/runner/zakladki_api.g.cc` | 621 | kodek i obsługa kanałów w GObject |

Wygenerowanych plików nie edytuj: po zmianie opisu uruchamiasz Pigeona ponownie. Pigeon nie formatuje wyjścia Darta, więc `dart format lib` zmieni wygenerowany plik; nie formatuj go i nie wliczaj do sprawdzania formatu. Plik Swift dodaj do projektu Xcode tak jak `KanalAkcentu.swift` (sekcja 2), a `zakladki_api.g.cc` jest już na liście w `CMakeLists.txt`.

Co Pigeon wygenerował zamiast ciebie? Każda metoda ma osobny `BasicMessageChannel` o nazwie `dev.flutter.pigeon.pulpit.ZakladkiApi.utworz`. Argumenty idą jako lista, a `OtwartaZakladka` jako lista pól z własnym znacznikiem typu (129) w kodeku. Rzutowanie po stronie Swifta wygląda tak (fragment `ZakladkiApi.g.swift`):

```swift nocheck
        let args = message as! [Any?]
        let sciezkaArg = args[0] as! String
        do {
          let result = try api.utworz(sciezka: sciezkaArg)
          reply(wrapResult(result))
        } catch {
          reply(wrapError(error))
        }
```

Ty piszesz tylko treść metod.

### macOS: implementacja protokołu

Pigeon wygenerował protokół z metodami, które rzucają wyjątki (`throws`). Klasa `Zakladki` go implementuje. Błędy zamienia na `PigeonError` z własnym kodem: inny wyjątek Swifta wygenerowany `wrapError` zamieniłby na `PlatformException`, którego `code` to cały opis błędu. Słownik `otwarte` pilnuje, żeby dostęp do pliku otworzyć raz na uruchomienie; dostęp trwa do końca działania aplikacji, jak ten z panelu. Apple zaleca kończyć go `stopAccessingSecurityScopedResource()`, gdy plik nie jest już potrzebny, bo każdy otwarty dostęp zajmuje zasoby jądra; przy liście pięciu plików notatnik tego nie robi.

```swift
// plik: macos/Runner/Zakladki.swift
import FlutterMacOS
import Foundation

/// Zakładki z zakresem bezpieczeństwa (moduł 3.1). Implementuje protokół
/// ZakladkiApi, który Pigeon wygenerował w ZakladkiApi.g.swift.
class Zakladki: ZakladkiApi {
  /// Pliki, do których przywrócono dostęp w tym uruchomieniu. Dostęp trwa
  /// do końca działania aplikacji, a każdy plik otwieramy najwyżej raz.
  private var otwarte: [String: URL] = [:]

  func utworz(sciezka: String) throws -> FlutterStandardTypedData? {
    do {
      let dane = try URL(fileURLWithPath: sciezka).bookmarkData(
        options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
      return FlutterStandardTypedData(bytes: dane)
    } catch {
      throw PigeonError(code: "zakladka", message: error.localizedDescription, details: nil)
    }
  }

  func otworz(zakladka: FlutterStandardTypedData) throws -> OtwartaZakladka {
    var nieaktualna = false
    let url: URL
    do {
      url = try URL(
        resolvingBookmarkData: zakladka.data, options: .withSecurityScope,
        relativeTo: nil, bookmarkDataIsStale: &nieaktualna)
    } catch {
      throw PigeonError(code: "zakladka", message: error.localizedDescription, details: nil)
    }
    if otwarte[url.path] == nil {
      guard url.startAccessingSecurityScopedResource() else {
        throw PigeonError(code: "dostep", message: url.path, details: nil)
      }
      otwarte[url.path] = url
    }
    return OtwartaZakladka(sciezka: url.path, nieaktualna: nieaktualna)
  }
}
```

Rejestracja w `MainFlutterWindow.swift` to wywołanie wygenerowanej funkcji `setUp` z komunikatorem silnika i instancją implementacji:

```diff
     KanalAkcentu.register(with: flutterViewController.registrar(forPlugin: "KanalAkcentu"))
+    ZakladkiApiSetup.setUp(
+      binaryMessenger: flutterViewController.engine.binaryMessenger, api: Zakladki())
 
     super.awakeFromNib()
```

<details><summary>Pełny plik po zmianach: <code>macos/Runner/MainFlutterWindow.swift</code> (33 linie)</summary>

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

    // Kanały aplikacji (moduł 3.1): pisany ręcznie i wygenerowany przez Pigeon.
    KanalAkcentu.register(with: flutterViewController.registrar(forPlugin: "KanalAkcentu"))
    ZakladkiApiSetup.setUp(
      binaryMessenger: flutterViewController.engine.binaryMessenger, api: Zakladki())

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

Czy do zakładek potrzebne jest uprawnienie? Starsze opisy wymieniają `com.apple.security.files.bookmarks.app-scope`. W `pulpit` wystarczają uprawnienia z modułu 2.1: zakładka powstaje i działa po ponownym uruchomieniu, więc nie dopisujemy niczego do plików `.entitlements`.

### Linux: tablica funkcji (vtable)

Na Linuksie nie ma piaskownicy (poza Flatpakiem, moduł 4.2), więc ścieżka wystarcza i zakładki nie są potrzebne. API musi jednak odpowiadać, bo Dart nie wie, na jakiej platformie działa kanał. `utworz` zwraca więc `null` („nie dotyczy”), a `otworz` błąd. GObject nie ma protokołów, więc Pigeon generuje strukturę wskaźników do funkcji `PulpitZakladkiApiVTable`, a `pulpit_zakladki_api_set_method_handlers` podłącza ją do komunikatora. Odpowiedź to obiekt `…Response` utworzony przez `…_response_new` (wynik) albo `…_response_new_error` (błąd).

```diff
 #include "kanal_akcentu.h"
+#include "zakladki_api.g.h"
 …
 G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)
 
+// Zakładki z zakresem bezpieczeństwa (moduł 3.1) są tylko w piaskownicy
+// macOS. Na Linuksie ścieżka wystarcza, więc „utworz” odpowiada null.
+static PulpitZakladkiApiUtworzResponse* utworz_zakladke(const gchar* sciezka,
+                                                        gpointer dane) {
+  return pulpit_zakladki_api_utworz_response_new(nullptr, 0);
+}
+
+static PulpitZakladkiApiOtworzResponse* otworz_zakladke(
+    const uint8_t* zakladka,
+    size_t dlugosc,
+    gpointer dane) {
+  return pulpit_zakladki_api_otworz_response_new_error(
+      "nie-dotyczy", "Linux nie ma zakładek z zakresem bezpieczeństwa", nullptr);
+}
+
+static PulpitZakladkiApiVTable zakladki_vtable = {utworz_zakladke,
+                                                  otworz_zakladke};
+
 …
   kanal_akcentu_register_with_registrar(rejestrator);
+  pulpit_zakladki_api_set_method_handlers(
+      fl_plugin_registrar_get_messenger(rejestrator), nullptr, &zakladki_vtable,
+      nullptr, nullptr);
 
   gtk_widget_grab_focus(GTK_WIDGET(view));
```

Wypełnij **wszystkie** pola tablicy. Wygenerowana obsługa przy pustym polu (`self->vtable->otworz == nullptr`) wraca bez odpowiedzi, a embedder zgłasza wtedy w dzienniku „FlBinaryMessengerResponseHandle was not responded to” (`fl_binary_messenger.cc`).

<details><summary>Pełny plik po zmianach: <code>linux/runner/my_application.cc</code> (169 linii)</summary>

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

### Dart: zakładki dla listy ostatnich

Wygenerowana klasa `ZakladkiApi` ma metody zwracające `Future`; błąd po stronie platformy przychodzi jako `PlatformException`. Reszta to zwykły kod notatnika:

- `zakladkiApiProvider` daje instancję API, żeby testy mogły podstawić atrapę.
- `ZakladkiPlikow` trzyma mapę „ścieżka → zakładka” w preferencjach pod kluczem `pliki.zakladki`, jako JSON z zakładkami w base64, bo preferencje nie przechowują bajtów. `zapamietaj` tworzy brakującą zakładkę i przy okazji usuwa zakładki plików, których nie ma już na liście ostatnich. `przywroc` otwiera zakładkę i zwraca obecną ścieżkę; nieudaną albo nieaktualną zakładkę usuwa.
- `PlikiZZakladkami` dziedziczy po `PlikiNotatnika` z modułu 2.1 i nadpisuje trzy metody, więc `EkranPlikow` i menu działają bez zmian. Zakładkę trzeba utworzyć, **póki dostęp trwa**: zaraz po wczytaniu pliku (`wczytaj`, wołane też przez Otwórz…) i po Zapisz jako…. `otworzOstatni` najpierw przywraca dostęp z zakładki, a gdy plik został przeniesiony, zamienia ścieżkę na liście ostatnich.

```dart nocheck
  @override
  Future<void> otworzOstatni(AppLocalizations l10n, String sciezka) async {
    final teraz = await _zakladki.przywroc(sciezka);
    if (teraz != null && teraz != sciezka) {
      // Plik przeniesiony: na liście zostaje nowa ścieżka.
      await _ref.read(ostatnioOtwieraneProvider.notifier).usun(sciezka);
    }
    return super.otworzOstatni(l10n, teraz ?? sciezka);
  }
```

Gdy zakładki nie ma albo nie działa, `super.otworzOstatni` zachowuje się jak w module 2.1: przy braku dostępu otwiera panel, przy braku pliku usuwa go z listy. W `main` (sekcja 2) `plikiNotatnikaProvider.overrideWith(PlikiZZakladkami.new)` podmienia polecenia, a `allowList` preferencji dostaje klucz zakładek.

<details><summary>Pełny plik: <code>lib/m3_1/zakladki.dart</code> (106 linii)</summary>

```dart
// plik: lib/m3_1/zakladki.dart
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/app_localizations.dart';
import '../m1_1/preferencje.dart';
import '../m2_1/ostatnie.dart';
import '../m2_1/pliki_notatnika.dart';
import 'zakladki_api.g.dart';

part 'zakladki.g.dart';

/// API wygenerowane przez Pigeon; testy podstawiają atrapę.
@Riverpod(keepAlive: true)
ZakladkiApi zakladkiApi(Ref ref) => ZakladkiApi();

/// Zakładki plików z listy ostatnich: ścieżka → zakładka (base64).
@Riverpod(keepAlive: true)
class ZakladkiPlikow extends _$ZakladkiPlikow {
  static const klucz = 'pliki.zakladki';

  @override
  Map<String, String> build() {
    final json = ref.watch(preferencjeProvider).getString(klucz);
    if (json == null) return const {};
    return Map<String, String>.from(jsonDecode(json) as Map);
  }

  /// Tworzy zakładkę pliku, póki aplikacja ma do niego dostęp, i usuwa
  /// zakładki plików, których nie ma już na liście ostatnich.
  Future<void> zapamietaj(String sciezka) async {
    final zakladki = {
      for (final s in ref.read(ostatnioOtwieraneProvider))
        s: ?state[s], // bez wpisu, gdy pliku nie ma w state
    };
    if (!zakladki.containsKey(sciezka)) {
      try {
        final dane = await ref.read(zakladkiApiProvider).utworz(sciezka);
        if (dane != null) zakladki[sciezka] = base64Encode(dane);
      } on PlatformException {
        // Brak dostępu do pliku: zostaje sama ścieżka, jak w module 2.1.
      }
    }
    await _ustaw(zakladki);
  }

  /// Przywraca dostęp do pliku z zakładki i zwraca jego obecną ścieżkę
  /// (plik mógł zostać przeniesiony). Null: zakładki nie ma albo nie działa.
  Future<String?> przywroc(String sciezka) async {
    final zakladka = state[sciezka];
    if (zakladka == null) return null;
    try {
      final plik = await ref
          .read(zakladkiApiProvider)
          .otworz(base64Decode(zakladka));
      // Nieaktualną zakładkę zapamietaj utworzy od nowa po wczytaniu pliku.
      if (plik.nieaktualna) await _ustaw({...state}..remove(sciezka));
      return plik.sciezka;
    } on PlatformException {
      await _ustaw({...state}..remove(sciezka));
      return null;
    }
  }

  Future<void> _ustaw(Map<String, String> zakladki) async {
    state = zakladki;
    await ref.read(preferencjeProvider).setString(klucz, jsonEncode(zakladki));
  }
}

/// Polecenia menu Plik z modułu 2.1, które zapamiętują zakładki plików
/// i przywracają z nich dostęp przy „Otwórz ostatnie”.
class PlikiZZakladkami extends PlikiNotatnika {
  PlikiZZakladkami(super.ref) : _ref = ref;

  final Ref _ref;

  ZakladkiPlikow get _zakladki => _ref.read(zakladkiPlikowProvider.notifier);

  @override
  Future<void> wczytaj(String sciezka) async {
    await super.wczytaj(sciezka); // tu aplikacja ma dostęp do pliku
    await _zakladki.zapamietaj(sciezka);
  }

  @override
  Future<void> zapiszJako(
    AppLocalizations l10n,
    CzyNadpisac czyNadpisac,
  ) async {
    await super.zapiszJako(l10n, czyNadpisac);
    final ostatnie = _ref.read(ostatnioOtwieraneProvider);
    if (ostatnie.isNotEmpty) await _zakladki.zapamietaj(ostatnie.first);
  }

  @override
  Future<void> otworzOstatni(AppLocalizations l10n, String sciezka) async {
    final teraz = await _zakladki.przywroc(sciezka);
    if (teraz != null && teraz != sciezka) {
      // Plik przeniesiony: na liście zostaje nowa ścieżka.
      await _ref.read(ostatnioOtwieraneProvider.notifier).usun(sciezka);
    }
    return super.otworzOstatni(l10n, teraz ?? sciezka);
  }
}
```

</details>

### Zachowanie w piaskownicy

Tak zachowuje się zbudowana wersja release z piaskownicą:

1. Po wczytaniu pliku, do którego aplikacja ma dostęp, w preferencjach pojawia się wpis `pliki.zakladki` z zakładką (kilkaset bajtów).
2. Po ponownym uruchomieniu „Otwórz ostatnie” otwiera plik z zakładki bez panelu, a polecenie Zapisz zapisuje do niego zmieniony tekst.
3. Po usunięciu wpisu `pliki.zakladki` to samo polecenie otwiera panel, jak w module 2.1: to zakładka daje dostęp.
4. Plik przeniesiony (`mv lista.txt przeniesiona.txt`) między uruchomieniami otwiera się pod nową ścieżką, która zastępuje starą na liście ostatnich i w zakładkach.
5. Zakładka usuniętego pliku kończy się `PlatformException`, a plik znika z listy z komunikatem o błędzie.

Panel daje dostęp tym samym mechanizmem rozszerzeń piaskownicy co otwarcie pliku z Findera (dokumentacja Apple z modułu 2.1), więc dla plików z panelu zakładki powstają tak samo; sprawdź to ręcznie w swojej aplikacji. Na Linuksie Pigeon zwraca `null`, `pliki.zakladki` zostaje puste (`{}`), a plik z listy otwiera się po ponownym uruchomieniu po samej ścieżce.

### Ręcznie czy Pigeon?

| | akcent (ręcznie) | zakładki (Pigeon) |
|---|---|---|
| napisane ręcznie | Dart ok. 20 linii kanału, Swift 59, C++ 113 | opis 30, Swift 39, C++ 18 |
| wygenerowane | — | 1349 linii w czterech plikach |
| nazwy metod i kanałów | tekst w trzech językach, łatwo o literówkę | z opisu, sprawdza kompilator |
| argumenty i wynik | `Any?`/`FlValue`, rzutowanie ręcznie | typy w sygnaturach, własne klasy |
| strumień (`Stream<T>`) | `EventChannel` na obu systemach | Swift tak, GObject nie |

Dlaczego akcent nie jest w Pigeonie? Pigeon 31 obsługuje metody `@HostApi` zwracające `Stream<T>` tylko w generatorach Darta, Kotlina i Swifta (README pakietu, „Streaming Data”). Dla GObject strumienia nie ma, więc zdarzenia na Linuksie i tak trzeba by napisać ręcznie. Pigeon opłaca się najbardziej przy API z wieloma metodami i własnymi typami danych. Ceną jest dodatkowy krok generowania i kilkaset linii cudzego kodu w repozytorium. Pamiętaj też, że obie strony muszą pochodzić z tej samej wersji Pigeona (README, „Inter-version compatibility”), więc po aktualizacji pakietu wygeneruj wszystko od nowa. Pigeon zmienia się szybko: 31.0.0 z 15.12.2026 usunęło `@EventChannelApi` na rzecz `Stream<T>` w `@HostApi`, więc starsze przykłady z internetu mogą się nie kompilować.

## 5. Testy po stronie Darta

W teście nie ma kodu natywnego, ale jest komunikator testowy: `TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger`. `setMockMethodCallHandler` odpowiada na wywołania metod danego kanału, a `setMockStreamHandler` z `MockStreamHandler.inline` udaje stronę natywną kanału zdarzeń. Atrapy ustawione w `testWidgets` znikają po teście same; w zwykłym `test` zdejmij je w `tearDown` (`setMockMethodCallHandler(kanalAkcentu, null)`), inaczej przejdą do następnego testu.

W tym fragmencie atrapa odpowiada na `pobierz` kolorem zielonym, a strumień wysyła fioletowy; provider musi dać po kolei `null` (ładowanie), zielony i fioletowy:

```dart nocheck
      komunikator.setMockMethodCallHandler(
        kanalAkcentu,
        (wywolanie) async => wywolanie.method == 'pobierz' ? 0xFF62BA46 : null,
      );
      komunikator.setMockStreamHandler(
        zmianyAkcentu,
        MockStreamHandler.inline(
          onListen: (argumenty, zdarzenia) => zdarzenia.success(0xFFA550A7),
        ),
      );
```

Sprawdź też, że bez atrapy (czyli z `MissingPluginException`) provider daje `null` i że `NotatnikZAkcentem` buduje motyw z akcentu. Ten ostatni test potrzebuje `pumpAndSettle`, bo `MaterialApp` przechodzi do nowego motywu animacją (`AnimatedTheme`).

API z Pigeona testuje się prościej: wygenerowana `ZakladkiApi` to zwykła klasa, więc atrapa `AtrapaZakladek extends ZakladkiApi` nadpisuje jej metody. Udaje zakładkę bajtami ścieżki, a z `linux: true` zwraca `null` jak Linux.

Zakładki testuj na prawdziwych plikach w katalogu tymczasowym. Przypadki do sprawdzenia: zapis zakładki w preferencjach po wczytaniu, brak zakładek na „Linuksie”, otwarcie z zakładki w drugim kontenerze na tych samych preferencjach (jak po ponownym uruchomieniu) oraz usunięcie zakładki i wpisu z listy, gdy pliku już nie ma.

```console
$ flutter test -j 2 test/m3_1
…
00:00 +15: All tests passed!
```

## Ćwiczenia

### Ćwiczenie 1: Zapomniana rejestracja (Przewidź wynik)

Ktoś usunął z `MainFlutterWindow.swift` obie linie rejestracji z tego modułu i uruchomił `lib/m3_1/notatnik_z_kanalami.dart` na macOS. Jaki kolor będzie miał notatnik? Co się stanie po wybraniu pliku w panelu i po ponownym uruchomieniu przy „Otwórz ostatnie”?

<details>
<summary>Odpowiedź</summary>

`invokeMethod('pobierz')` skończy się `MissingPluginException`, provider da `null`, a notatnik będzie miał kolor aplikacji (`kolorZrodlowy`). Aplikacja się uruchomi, bo `future` providera kończy się wartością `null`. Wygenerowane `ZakladkiApi.utworz` bez obsługi rzuci `PlatformException` z kodem `channel-error` (komunikat „Unable to establish connection on channel…”), `zapamietaj` go połknie, więc zakładki nie powstaną. Po ponownym uruchomieniu „Otwórz ostatnie” zachowa się jak w module 2.1: `PathAccessException` i panel w katalogu pliku.

</details>

### Ćwiczenie 2: Przeniesiony plik w teście (Zadanie)

Napisz w `test/m3_1/cwiczenia_test.dart` test, który sprawdza przypadek 4 z sekcji 4 bez macOS: plik wczytany w pierwszym kontenerze, przeniesiony, a potem otwarty przez `otworzOstatni` w drugim kontenerze. Użyj `AtrapaZakladek(przeniesiony: …)`, która udaje nieaktualną zakładkę wskazującą nowe miejsce.

<details>
<summary>Rozwiązanie referencyjne</summary>

Najpierw pomocniki, w osobnym pliku, bo przydadzą się też w pozostałych testach zakładek. `AtrapaZakladek` działa tak, jak opisuje sekcja 5: zakładką są bajty ścieżki. Z `przeniesiony` odpowiada nową ścieżką i oznacza zakładkę jako nieaktualną. `kontenerZakladek` tworzy `ProviderContainer` z atrapą i z `PlikiZZakladkami`. Każde wywołanie czyta preferencje z tego samego magazynu w pamięci (`test/flutter_test_config.dart` z modułu 1.1), więc drugi kontener zachowuje się jak ponowne uruchomienie aplikacji:

```dart
// plik: test/m3_1/atrapa_zakladek.dart
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulpit/l10n/app_localizations.dart';
import 'package:pulpit/m1_1/preferencje.dart';
import 'package:pulpit/m2_1/ostatnie.dart';
import 'package:pulpit/m2_1/pliki_notatnika.dart';
import 'package:pulpit/m3_1/zakladki.dart';
import 'package:pulpit/m3_1/zakladki_api.g.dart';
import 'package:shared_preferences/shared_preferences.dart';

final l10n = lookupAppLocalizations(const Locale('en'));

/// Strona natywna zakładek w teście: zakładką są bajty ścieżki.
class AtrapaZakladek extends ZakladkiApi {
  AtrapaZakladek({this.linux = false, this.przeniesiony});

  /// Jak Linux: zakładek nie ma.
  final bool linux;

  /// Nowa ścieżka pliku, jeśli został przeniesiony.
  final String? przeniesiony;

  /// Pliki, dla których utworzono zakładkę.
  final utworzone = <String>[];

  @override
  Future<Uint8List?> utworz(String sciezka) async {
    if (linux) return null;
    utworzone.add(sciezka);
    return utf8.encode(sciezka);
  }

  @override
  Future<OtwartaZakladka> otworz(Uint8List zakladka) async => OtwartaZakladka(
    sciezka: przeniesiony ?? utf8.decode(zakladka),
    nieaktualna: przeniesiony != null,
  );
}

/// Jedno „uruchomienie” notatnika z zakładkami.
Future<ProviderContainer> kontenerZakladek(ZakladkiApi api) async {
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {OstatnioOtwierane.klucz, ZakladkiPlikow.klucz},
    ),
  );
  return ProviderContainer.test(
    overrides: [
      preferencjeProvider.overrideWithValue(preferencje),
      zakladkiApiProvider.overrideWithValue(api),
      plikiNotatnikaProvider.overrideWith(PlikiZZakladkami.new),
    ],
  );
}
```

Test sprawdza nową ścieżkę w notatce, na liście ostatnich i w zakładkach, a także to, że nieaktualna zakładka została utworzona od nowa dla nowej ścieżki:

```dart
// plik: test/m3_1/cwiczenia_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulpit/m1_2/notatnik.dart';
import 'package:pulpit/m2_1/ostatnie.dart';
import 'package:pulpit/m2_1/pliki_notatnika.dart';
import 'package:pulpit/m3_1/zakladki.dart';

import 'atrapa_zakladek.dart';

void main() {
  // Ćwiczenie 2: plik przeniesiony między uruchomieniami.
  test('przeniesiony plik: nowa ścieżka na liście i w zakładkach', () async {
    final katalog = await Directory.systemTemp.createTemp('przeniesiony');
    addTearDown(() => katalog.delete(recursive: true));
    final stara = '${katalog.path}/lista.txt';
    final nowa = '${katalog.path}/zakupy.txt';
    await File(stara).writeAsString('mleko\n');

    final pierwszy = await kontenerZakladek(AtrapaZakladek());
    await pierwszy.read(plikiNotatnikaProvider).wczytaj(stara);
    await File(stara).rename(nowa);

    final api = AtrapaZakladek(przeniesiony: nowa);
    final drugi = await kontenerZakladek(api);
    await drugi.read(plikiNotatnikaProvider).otworzOstatni(l10n, stara);

    expect(drugi.read(notatnikProvider).biezaca?.sciezka, nowa);
    expect(drugi.read(ostatnioOtwieraneProvider), [nowa]);
    expect(drugi.read(zakladkiPlikowProvider).keys, [nowa]);
    expect(api.utworzone, [nowa]); // nieaktualna: zakładka od nowa
  });
}
```

</details>

### Ćwiczenie 3: Akcent przez Pigeona (Pytanie)

Ktoś z zespołu proponuje przenieść akcent do opisu Pigeona jako `Stream<int?> zmianyAkcentu()` w `@HostApi`, „żeby cały kod natywny był generowany”. Co by się stało przy generowaniu i co zostałoby do napisania ręcznie?

<details>
<summary>Odpowiedź</summary>

Pigeon 31 generuje metody zwracające `Stream<T>` tylko dla Darta, Kotlina i Swifta. Dla GObject takiej metody nie wygeneruje, więc na Linuksie kanał zdarzeń i tak trzeba napisać ręcznie, z nazwą kanału zgodną z tym, czego oczekuje wygenerowany Dart. Zysk byłby tylko na macOS, gdzie Swift dostałby `AsyncThrowingStream`. Przy API z jedną metodą i jednym strumieniem ręczny kanał jest prostszy; Pigeon opłaca się przy większym API z własnymi typami, jak zakładki.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Kiedy / uwagi |
|---|---|---|
| `MethodChannel('nazwa').invokeMethod<T>('metoda', argumenty)` | wywołanie kodu natywnego | `Future`; nazwy kanału i metody to umowa |
| `invokeMapMethod` / `invokeListMethod` | wynik z typami elementów | `invokeMethod<Map<String, int>>` rzuca błąd typu |
| `EventChannel('nazwa').receiveBroadcastStream()` | strumień z kodu natywnego | pierwsza subskrypcja: `onListen`, ostatnie anulowanie: `onCancel` |
| `FlutterMethodChannel`, `setMethodCallHandler` | obsługa w Swifcie | `wynik` dokładnie raz; z dowolnego wątku |
| `FlutterStreamHandler` | zdarzenia w Swifcie | `onListen` dostaje `FlutterEventSink` |
| `FlutterPlugin.register(with:)` | rejestracja w projekcie | `registrar(forPlugin:)` w `MainFlutterWindow` |
| `fl_method_channel_new`, `fl_method_call_respond_*` | obsługa w C++/GObject | rejestracja w `my_application.cc` po `fl_register_plugins` |
| `fl_event_channel_set_stream_handlers`, `fl_event_channel_send` | zdarzenia na Linuksie | trzymaj wskaźnik kanału zdarzeń |
| `MissingPluginException` | nikt nie obsługuje kanału albo metody | web, test bez atrapy, brak rejestracji, brak przebudowy |
| `PlatformException(code, message, details)` | błąd z kodu natywnego | rozróżniaj po `code` |
| `@HostApi()` + `dart run pigeon --input …` | typowane API z opisu w Darcie | Swift i GObject; `Stream<T>` bez GObject |
| `PigeonError` / `…_response_new_error` | błąd w kodzie z Pigeona | inny wyjątek Swifta daje nieczytelny `code` |
| `bookmarkData(.withSecurityScope)` + `startAccessingSecurityScopedResource` | dostęp do pliku po restarcie | twórz, póki dostęp trwa |
| `setMockMethodCallHandler`, `setMockStreamHandler` | atrapa kanału w teście | w `test` zdejmij w `tearDown` |
| `ref.listen` przed `await read(p.future)` | pierwsza wartość strumienia | Riverpod 3 wstrzymuje strumień bez słuchaczy |

## Podsumowanie

1. Kanał to nazwa, kodek i komunikator silnika. Dart wysyła bajty, kod natywny zarejestrowany pod tą samą nazwą odpowiada. Kodek standardowy przenosi tylko proste typy, listy, mapy i bajty; mapy wracają bez typów elementów.
2. `MethodChannel` w Swifcie i `FlMethodChannel` w C++ obsługują wywołania, `EventChannel` i `FlEventChannel` strumienie. Kanały aplikacji rejestrujesz w `MainFlutterWindow.swift` i `my_application.cc`, a nowe pliki dopisujesz do projektu Xcode i `CMakeLists.txt`.
3. Brak obsługi to `MissingPluginException`, błąd z kodu natywnego to `PlatformException` z kodem. Obsługa kanału działa w wątku głównym, w którym działa też Dart, więc wolną pracę przenoś do innego wątku.
4. Pigeon generuje z opisu w Darcie kod dla Darta, Swifta i GObject razem z typami danych i obsługą błędów. Nie generuje strumieni dla GObject, a obie strony muszą pochodzić z tej samej wersji.
5. Zakładki z zakresem bezpieczeństwa domykają „Otwórz ostatnie” z modułu 2.1: tworzone, póki dostęp trwa, przywracają go po ponownym uruchomieniu i podążają za przeniesionym plikiem. Na Linuksie ten sam kanał odpowiada „nie dotyczy”.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.3 Zasobnik i okna](../02-dane/03-zasobnik-okna.md) · **Następny moduł:** [3.2 FFI i biblioteka C](02-ffi.md) · [Spis treści](../../README.md#część-4-flutter-na-desktopie-macos-i-linux)
