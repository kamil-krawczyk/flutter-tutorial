---
id: "3.2"
title: "FFI i biblioteka C"
difficulty: "advanced"
section: "03-natywne"
prerequisites:
  - "Kanały platformowe"
---

# 3.2 FFI i biblioteka C

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** [Kanały platformowe](01-kanaly.md) (wątki embeddera, porównanie z kanałem); podstawy `dart:ffi` i haków budowania z [części o FFI w tutorialu Darta](../../../dart-tutorial/README.md#część-7-ffi-i-integracja-natywna), zwłaszcza moduły [1.1](../../../dart-tutorial/07-ffi-i-integracja/01-ffi/01-typy-struktury-abi.md), [1.4](../../../dart-tutorial/07-ffi-i-integracja/01-ffi/04-watki-i-isolatey.md) i [1.6](../../../dart-tutorial/07-ffi-i-integracja/01-ffi/06-haki-budowania.md)
- **Cele nauki:**
  1. Odróżniać FFI od kanału platformowego i wybierać między nimi (i czystym Dartem) na podstawie wątku, typów danych i rodzaju API
  2. Zbudować własną bibliotekę C hakiem `hook/build.dart` w projekcie aplikacji Fluttera i wywołać ją przez `@Native`
  3. Wołać długie funkcje C z `Isolate.run`, tak żeby interfejs się nie zacinał, i zmierzyć różnicę
  4. Wiedzieć, gdzie biblioteka ląduje w `.app` na macOS i w paczce na Linuksie, jak jest podpisana i ładowana oraz czego wymaga od programisty

---

W module 3.1 kod natywny rozmawiał z Dartem wiadomościami: Dart wysyłał bajty kanałem, a Swift albo C++ odpowiadał w wątku głównym. Jest druga droga, bez wiadomości: **FFI** (*foreign function interface*). Dart woła funkcję C bezpośrednio, tak jak wołałby własną, w tym samym wątku i z typami C w sygnaturze. [Część o FFI w tutorialu Darta](../../../dart-tutorial/README.md#część-7-ffi-i-integracja-natywna) uczy FFI od podstaw: typów, pamięci, wątków i haków budowania. Ten moduł pokazuje tylko to, co jest inne w aplikacji Fluttera na desktopie: hak budowania w projekcie aplikacji, wywołanie z wątku interfejsu i pakowanie biblioteki do `.app` i paczki linuksowej.

Notatnik dostanie pasek stanu z liczbą słów i linii bieżącej notatki, jaki ma większość edytorów. Liczy ją mała biblioteka C. Zmierzysz, ile to trwa dla 16 MB tekstu, co dzieje się z interfejsem, gdy liczenie idzie w wątku UI, i czy C jest tu szybsze od Darta.

Pomiary są tu potrzebne, bo przeniesienie obliczeń do C samo niczego nie gwarantuje. Wywołanie z wątku interfejsu wstrzymuje klatki niezależnie od języka, w którym napisano funkcję, a zamiana `String` na UTF-8 przed wywołaniem też kosztuje. Kto zakłada, że C jest szybsze, może po całej pracy dostać okno, które zacina się tak jak przedtem.

## 1. FFI a kanał platformowy

Oba mechanizmy prowadzą do kodu natywnego, ale działają inaczej:

| | Kanał (moduł 3.1) | FFI (ten moduł) |
|---|---|---|
| wywołanie | wiadomość przez silnik, wynik jako `Future` | zwykłe wywołanie funkcji C, wynik od razu |
| wątek | obsługa w wątku głównym platformy | wątek isolate'u, który woła (UI albo inny) |
| język po drugiej stronie | Swift, Objective-C, C++ z GObject | C (ABI C), czyli też C++ z `extern "C"`, Rust, Zig |
| typy | kodek standardowy: `int`, `String`, listy, mapy, bajty | typy C: liczby, wskaźniki, struktury, tablice |
| dostęp do obiektów platformy | pełny: `NSWindow`, widok GTK, rejestrator wtyczek | brak, chyba że przez wiązania Objective-C (pakiet `objective_c`) |
| koszt jednego wywołania | kodowanie i dekodowanie wiadomości | praktycznie jak wywołanie funkcji |
| budowanie | Xcode i CMake projektu (`macos/`, `linux/`) | hak budowania kompiluje bibliotekę z `src/` |

Najważniejsza różnica dla aplikacji z interfejsem to wątek. Moduł 3.1 pokazał, że na obu systemach Dart działa w wątku głównym, razem z pętlą zdarzeń okna. Kanał przenosi wywołanie do wątku platformy, czyli do tego samego wątku. FFI nic nie przenosi: funkcja C działa tam, gdzie ją wywołano. Wywołana z isolate'u interfejsu zatrzymuje go na cały czas swojej pracy, a wywołana z innego isolate'u działa obok.

Twój projekt korzysta z FFI od modułu 1.1, choć dotąd nie było tego widać. `window_manager` i `tray_manager` stoją na pakiecie `cnativeapi`, który ma własny hak budowania i kompiluje kod C++ do biblioteki `cnativeapi`. Pakiet `path_provider_foundation` (implementacja `path_provider` dla macOS, w projekcie 2.6.1) od wersji 2.6.0 woła Foundation bezpośrednio przez FFI zamiast przez kanał (CHANGELOG: „replaces Flutter-plugin-based implementation with direct FFI calls to Foundation”). Stąd w `pulpit.app/Contents/Frameworks` są już `cnativeapi.framework` i `objective_c.framework`. Za chwilę dołączy do nich własna biblioteka.

## 2. Biblioteka C i hak budowania

### Pliki

Biblioteka należy tylko do tej aplikacji, więc jej kod i hak leżą w samym projekcie `pulpit`, obok `lib/`:

```
pulpit/
  hook/build.dart        # hak budowania
  src/statystyki.h       # interfejs biblioteki C
  src/statystyki.c       # implementacja
  lib/m3_2/…             # wiązania i kod Darta
```

Część o FFI radzi pisać kod z hakiem jako osobny pakiet Darta ([moduł 1.6, sekcja 7](../../../dart-tutorial/07-ffi-i-integracja/01-ffi/06-haki-budowania.md)), bo wtedy da się go użyć poza Flutterem i testować `dart test`. To dobry wybór dla biblioteki współdzielonej przez kilka programów. Hak w pakiecie aplikacji działa tak samo: narzędzie `flutter` uruchamia haki wszystkich pakietów w grafie zależności, także głównego.

Hak potrzebuje trzech pakietów, a wywołania z Darta czwartego (`ffi`, z `malloc`). Wszystkie trafiają do `dependencies`, bo hak jest uruchamiany przy każdym budowaniu aplikacji:

```console
$ flutter pub add hooks code_assets native_toolchain_c ffi
…
  code_assets 2.2.0 (from transitive dependency to direct dependency)
  ffi 2.2.0 (from transitive dependency to direct dependency)
  hooks 2.2.0 (from transitive dependency to direct dependency)
  native_toolchain_c 0.19.7 (from transitive dependency to direct dependency)
Changed 4 dependencies!
```

Wszystkie cztery były już w projekcie jako zależności przechodnie (przez `cnativeapi`), więc `pub add` tylko zmienił je na bezpośrednie. Wersje są najnowsze z pub.dev (`flutter pub outdated` ich nie wymienia).

### Biblioteka C

Biblioteka ma jedną funkcję. Dostaje tekst w UTF-8 i jego długość w bajtach, a zwraca strukturę z liczbą słów i linii. Słowo to ciąg znaków bez białych znaków, a białe znaki są te same co `\s` w wyrażeniach regularnych Darta, więc wynik zgadza się z wersją z modułu 1.4 (`split(RegExp(r'\s+'))`). Pola mają typ `int64_t`, bo `int` w Darcie ma 64 bity.

```c
// plik: src/statystyki.h
#ifndef PULPIT_STATYSTYKI_H_
#define PULPIT_STATYSTYKI_H_

#include <stddef.h>
#include <stdint.h>

// Wynik liczenia (moduł 3.2). Pola int64_t, bo Dart ma 64-bitowy int.
typedef struct {
  int64_t slowa;  // ciągi znaków bez białych znaków
  int64_t linie;  // liczba '\n' plus jeden
} Statystyki;

// Liczy słowa i linie tekstu w UTF-8 o długości `dlugosc` bajtów.
// Białe znaki jak w RegExp(r'\s+') w Darcie. Nie zapamiętuje wskaźnika.
Statystyki statystyki_policz(const uint8_t* tekst, size_t dlugosc);

#endif  // PULPIT_STATYSTYKI_H_
```

Implementacja idzie po bajtach. Bajty ASCII porównuje od razu, a znaki wielobajtowe dekoduje z UTF-8 do numeru znaku i porównuje z listą białych znaków spoza ASCII (twarda spacja `U+00A0`, spacje typograficzne `U+2000`–`U+200A`, separator linii `U+2028` i kilka innych). Słowo zaczyna się tam, gdzie po białym znaku (albo na początku) stoi znak inny niż biały.

```c
// plik: src/statystyki.c
#include "statystyki.h"

#include <stdbool.h>

// Biały znak spoza ASCII, jak \s w wyrażeniach regularnych Darta.
static bool bialy_unicode(uint32_t znak) {
  return znak == 0xA0 || znak == 0x1680 || (znak >= 0x2000 && znak <= 0x200A) ||
         znak == 0x2028 || znak == 0x2029 || znak == 0x202F ||
         znak == 0x205F || znak == 0x3000 || znak == 0xFEFF;
}

Statystyki statystyki_policz(const uint8_t* tekst, size_t dlugosc) {
  Statystyki wynik = {0, 1};
  bool w_slowie = false;
  size_t i = 0;
  while (i < dlugosc) {
    uint8_t b = tekst[i];
    bool bialy;
    if (b < 0x80) {
      // ASCII: spacja, \t, \n, \v, \f, \r.
      bialy = b == ' ' || (b >= '\t' && b <= '\r');
      if (b == '\n') wynik.linie++;
      i++;
    } else {
      // Znak wielobajtowy: długość z pierwszego bajtu, potem kod znaku.
      int n = b >= 0xF0 ? 4 : b >= 0xE0 ? 3 : b >= 0xC0 ? 2 : 1;
      uint32_t znak = n == 2 ? b & 0x1F : n == 3 ? b & 0x0F : b & 0x07;
      for (int k = 1; k < n && i + k < dlugosc; k++) {
        znak = znak << 6 | (tekst[i + k] & 0x3F);
      }
      bialy = n > 1 && bialy_unicode(znak);
      i += n;
    }
    if (!bialy && !w_slowie) wynik.slowa++;
    w_slowie = !bialy;
  }
  return wynik;
}
```

Czy lista białych znaków jest kompletna? Da się to sprawdzić testem: wstawiaj między dwie litery kolejno każdy znak z podstawowej płaszczyzny Unicode (`U+0000`–`U+FFFF`) i porównuj wynik C z `RegExp(r'\s')` w Darcie. Dla tej listy różnic nie ma.

### Hak budowania

Hak to program w Darcie, który narzędzie `flutter` uruchamia przed kompilacją aplikacji. `CBuilder` z `native_toolchain_c` kompiluje źródła i zgłasza bibliotekę jako **zasób kodu** (*code asset*) o identyfikatorze `package:pulpit/statystyki`: nazwa pakietu plus `assetName`. Szczegóły (`input`, `output`, flagi kompilatora, pamięć podręczna haków) opisuje [moduł 1.6 części o FFI](../../../dart-tutorial/07-ffi-i-integracja/01-ffi/06-haki-budowania.md). Jedna zmiana względem domyślnych ustawień: `frameworks: []`, bo `CBuilder` na macOS domyślnie linkuje bibliotekę z Foundation, której czysty C nie potrzebuje.

```dart
// plik: hook/build.dart
import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

/// Hak budowania (moduł 3.2): kompiluje src/statystyki.c do biblioteki
/// dynamicznej i zgłasza ją jako zasób kodu package:pulpit/statystyki.
void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    await CBuilder.library(
      name: 'statystyki',
      assetName: 'statystyki',
      sources: ['src/statystyki.c'],
      includes: ['src'],
      flags: ['-Wall', '-Wextra'],
      frameworks: [], // czysty C: bez Foundation na macOS
    ).run(input: input, output: output);
  });
}
```

Natywne zasoby (*native assets*) we Flutterze 3.50.2 są włączone domyślnie na wszystkich kanałach, także na stable (`flutter_tools/lib/src/features.dart`):

```dart zrodlo
const nativeAssets = Feature(
  name: 'native assets compilation and bundling',
  configSetting: 'enable-native-assets',
  environmentOverride: 'FLUTTER_NATIVE_ASSETS',
  master: FeatureChannelSetting(available: true, enabledByDefault: true),
  beta: FeatureChannelSetting(available: true, enabledByDefault: true),
  stable: FeatureChannelSetting(available: true, enabledByDefault: true),
);
```

Nie trzeba więc żadnych flag ani `flutter config`. Hak uruchamia się przy `flutter run`, `flutter build` i `flutter test`, a gdy plik C się nie zmienił, narzędzie bierze bibliotekę z pamięci podręcznej w `.dart_tool/hooks_runner/`.

### Jaki kompilator

Hak kompiluje C na twoim komputerze, więc potrzebuje kompilatora. Narzędzie `flutter` mówi hakowi, którego użyć:

- **macOS:** `clang` znaleziony przez `xcrun`, czyli z Xcode albo Command Line Tools (`isolated/native_assets/macos/native_assets_host.dart`):

  ```dart zrodlo
    final Uri? compiler = await _findXcrunBinary('clang', throwIfNotFound);
  ```

  Xcode i tak jest potrzebny do `flutter build macos`, więc nic nie dochodzi.
- **Linux, budowanie aplikacji:** ten sam kompilator co reszta aplikacji. Narzędzie czyta `CMAKE_CXX_COMPILER` z `CMakeCache.txt` i bierze `clang` leżący obok `clang++` (`isolated/native_assets/linux/native_assets.dart`):

  ```dart zrodlo
      // Find clang next to the clang++ we use in CMake
  ```

- **Linux, `flutter test`:** nie ma budowania CMake, więc `CBuilder` szuka kompilatora sam. Gdy system docelowy i architektura są takie jak komputera, szuka tylko clanga (`native_toolchain_c`, `compiler_resolver.dart`); `gcc` nie wystarczy:

  ```dart zrodlo
        case (.linux, .linux, _) when hostArchitecture == targetArch:
          yield clang;
  ```

Kompilator jest potrzebny tylko programiście, który buduje aplikację. Użytkownik dostaje gotową, skompilowaną bibliotekę w paczce (sekcja 6).

> **Pułapka:** w Debianie bez clanga (bez `/usr/bin/clang`) `flutter test` kończy się tak:
>
> ```console
> Unhandled exception:
> System not configured correctly: No compiler configured on host 'linux_arm64' with target 'linux_arm64'.
>
>   Building assets for package:cnativeapi failed.
>   build.dart returned with exit code: 255.
> …
>   stdout:
>   No compiler set in BuildInput.cCompiler.cc.
> Looking for Clang on PATH.
> Running `which clang`.
> Did not find  Clang on PATH.
> …
> Building native assets failed. See the logs for more details.
> ```
>
> Pierwszy zawodzi hak `cnativeapi`, nie twój: projekt wymaga clanga od modułu 1.1. Na Linuksie zainstaluj `clang` (pakiet z wymaganiami Fluttera z modułu 0.2), na macOS Xcode albo `xcode-select --install`.

## 3. Wiązania w Darcie

### `@Native` i struktura

Wiązania to deklaracje Darta, które opisują funkcję C. Przy jednej funkcji wystarczy napisać je ręcznie; większe API generuje `ffigen` ([moduł 1.5 części o FFI](../../../dart-tutorial/07-ffi-i-integracja/01-ffi/05-ffigen.md)). Trzy elementy:

- `@DefaultAsset('package:pulpit/statystyki')` na dyrektywie `library` mówi, w którym zasobie kodu szukać symboli. Napis musi być równy identyfikatorowi z haka, znak w znak.
- `StatystykiC extends Struct` odpowiada strukturze `Statystyki` z C: te same pola w tej samej kolejności, z typami C w adnotacjach (`@Int64()`). Funkcja zwraca strukturę przez wartość, więc Dart dostaje jej kopię i niczego nie zwalnia.
- `@Native<…>(symbol: 'statystyki_policz')` łączy funkcję `external` z symbolem C. `symbol` pozwala nazwać funkcję po dartowemu (`statystykiPolicz`), bo nazwa z podkreśleniem złamałaby regułę `non_constant_identifier_names` z `flutter_lints`. `Size` to `size_t`: 64 bity na obu systemach z tej części, a w Darcie zwykły `int`.

```dart
// plik: lib/m3_2/statystyki_c.dart
/// Wiązania do src/statystyki.h, pisane ręcznie (struktura i funkcja).
/// Biblioteka to zasób kodu z hook/build.dart: package:pulpit/statystyki.
@DefaultAsset('package:pulpit/statystyki')
library;

import 'dart:ffi';

/// Struktura Statystyki z C: te same pola, w tej samej kolejności.
final class StatystykiC extends Struct {
  @Int64()
  external int slowa;

  @Int64()
  external int linie;
}

/// Statystyki statystyki_policz(const uint8_t* tekst, size_t dlugosc);
@Native<StatystykiC Function(Pointer<Uint8>, Size)>(symbol: 'statystyki_policz')
external StatystykiC statystykiPolicz(Pointer<Uint8> tekst, int dlugosc);
```

Nie ma tu `DynamicLibrary.open` ani ścieżek. Skąd Dart wie, gdzie jest biblioteka, zobaczysz w sekcji 6.

### API dla reszty aplikacji

Funkcja C chce wskaźnika na bajty UTF-8, a notatnik ma `String`. `policzWC` zamienia tekst na UTF-8 (`utf8.encode`), a `policzBajty` kopiuje bajty do pamięci natywnej (`malloc` z pakietu `ffi`), woła C i zwalnia pamięć w `finally`. Kopia jest potrzebna, bo zwykłego wywołania FFI nie da się bezpiecznie wykonać na pamięci sterty Darta: odśmiecacz może ją w tym czasie przenieść. Wyjątkiem są funkcje `isLeaf` z `Uint8List.address` ([moduł 1.2 części o FFI, sekcja 6](../../../dart-tutorial/07-ffi-i-integracja/01-ffi/02-pamiec-i-wlasnosc.md)), ale długie wywołanie `isLeaf` wstrzymuje odśmiecanie wszystkich isolate'ów z tej samej grupy, także isolate'u interfejsu (isolate z `Isolate.run` należy do tej grupy), więc tu się nie nadaje ([moduł 1.4, sekcja 6](../../../dart-tutorial/07-ffi-i-integracja/01-ffi/04-watki-i-isolatey.md)).

```dart nocheck
Statystyki policzBajty(Uint8List bajty) {
  // Kopia tekstu w pamięci natywnej; malloc(0) mógłby zwrócić NULL.
  final wskaznik = malloc<Uint8>(max(bajty.length, 1));
  try {
    wskaznik.asTypedList(bajty.length).setAll(0, bajty);
    final wynik = statystykiPolicz(wskaznik, bajty.length);
    return Statystyki(slowa: wynik.slowa, linie: wynik.linie);
  } finally {
    malloc.free(wskaznik);
  }
}
```

Plik ma jeszcze dwie wersje w czystym Darcie, potrzebne do porównania w sekcji 4: `policzRegExp` to liczenie z modułu 1.4, a `policzWDarcie` to ten sam algorytm co w C, ale na jednostkach kodu UTF-16, z których składa się `String`. Wszystkie trzy wersje dają ten sam wynik, także dla polskich znaków, emoji, twardej spacji i separatora linii. `policzWTle` to `policzWC` w osobnym isolate'cie; o niej w następnej sekcji.

<details><summary>Pełny plik: <code>lib/m3_2/statystyki.dart</code> (83 linie)</summary>

```dart
// plik: lib/m3_2/statystyki.dart
import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';
import 'dart:math';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';

import 'statystyki_c.dart';

/// Liczba słów i linii tekstu.
@immutable
class Statystyki {
  const Statystyki({required this.slowa, required this.linie});

  final int slowa;
  final int linie;

  @override
  bool operator ==(Object other) =>
      other is Statystyki && other.slowa == slowa && other.linie == linie;

  @override
  int get hashCode => Object.hash(slowa, linie);

  @override
  String toString() => 'Statystyki(slowa: $slowa, linie: $linie)';
}

/// Liczy w C. Wywołanie FFI jest synchroniczne: blokuje bieżący isolate,
/// dopóki C nie skończy.
Statystyki policzWC(String tekst) => policzBajty(utf8.encode(tekst));

/// Liczy w C tekst zapisany w UTF-8, np. bajty prosto z pliku.
Statystyki policzBajty(Uint8List bajty) {
  // Kopia tekstu w pamięci natywnej; malloc(0) mógłby zwrócić NULL.
  final wskaznik = malloc<Uint8>(max(bajty.length, 1));
  try {
    wskaznik.asTypedList(bajty.length).setAll(0, bajty);
    final wynik = statystykiPolicz(wskaznik, bajty.length);
    return Statystyki(slowa: wynik.slowa, linie: wynik.linie);
  } finally {
    malloc.free(wskaznik);
  }
}

/// To samo w osobnym isolate'cie: wątek UI w tym czasie rysuje klatki.
Future<Statystyki> policzWTle(String tekst) =>
    Isolate.run(() => policzWC(tekst));

/// Ten sam algorytm w Darcie, na jednostkach kodu UTF-16.
Statystyki policzWDarcie(String tekst) {
  var slowa = 0, linie = 1;
  var wSlowie = false;
  for (var i = 0; i < tekst.length; i++) {
    final znak = tekst.codeUnitAt(i);
    if (znak == 0x0A) linie++;
    final bialy =
        znak == 0x20 ||
        (znak >= 0x09 && znak <= 0x0D) ||
        (znak >= 0x80 && _bialyUnicode(znak));
    if (!bialy && !wSlowie) slowa++;
    wSlowie = !bialy;
  }
  return Statystyki(slowa: slowa, linie: linie);
}

bool _bialyUnicode(int znak) =>
    znak == 0xA0 ||
    znak == 0x1680 ||
    (znak >= 0x2000 && znak <= 0x200A) ||
    znak == 0x2028 ||
    znak == 0x2029 ||
    znak == 0x202F ||
    znak == 0x205F ||
    znak == 0x3000 ||
    znak == 0xFEFF;

/// Wersja z modułu 1.4: krótka, ale tworzy osobny String dla każdego słowa.
Statystyki policzRegExp(String tekst) => Statystyki(
  slowa: tekst.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).length,
  linie: '\n'.allMatches(tekst).length + 1,
);
```

</details>

### W testach

`flutter test` też uruchamia haki, więc testy wołają prawdziwą bibliotekę C bez żadnej konfiguracji, na macOS i na Linuksie. To różnica względem modułu 3.1: kanał w teście trzeba było zastąpić atrapą, bo kodu natywnego nie ma. Biblioteka FFI w teście jest, bo hak ją zbudował dla systemu, na którym działa test.

```console
$ flutter test -j 2 test/m3_2
…
00:01 +8: All tests passed!
```

## 4. Wątek UI, isolate i pomiar

### Wywołanie FFI blokuje wątek

Wywołanie FFI jest synchroniczne: isolate wchodzi do C i wraca, gdy C skończy. `async` w funkcji Darta tego nie zmienia ([moduł 1.4 części o FFI, sekcja 2](../../../dart-tutorial/07-ffi-i-integracja/01-ffi/04-watki-i-isolatey.md)). W aplikacji Fluttera skutek jest widoczny od razu. Isolate interfejsu buduje klatki, więc gdy stoi, okno przestaje się odświeżać. Na desktopie to ten sam wątek, który obsługuje zdarzenia okna (moduł 3.1, „Wątki”), więc w tym czasie aplikacja nie reaguje też na mysz, klawiaturę i menu.

Ile czasu ma kod w wątku UI? Na ekranie 60 Hz klatka trwa 16,7 ms, na 120 Hz 8,3 ms. Wszystko, co trwa dłużej, gubi klatki.

### Przykład pomiaru

Przykład `lib/m3_2/pomiar.dart` liczy statystyki tekstu testowego (akapit 137 znaków z polskimi literami powtórzony 100 000 razy, 16 MB w UTF-8) czterema sposobami i dla każdego podaje dwie liczby: czas pracy i najdłuższą przerwę między kolejnymi klatkami. Przerwy mierzy `Ticker`: dopóki działa, prosi o każdą klatkę i dostaje jej znacznik czasu. Gdy wątek UI jest zajęty, klatek nie ma, a różnica między znacznikami rośnie. Pomiar trwa od 200 ms przed pracą do 200 ms po niej:

```dart nocheck
Future<WynikPomiaru> zmierz(Future<Object?> Function() praca) async {
  final klatki = <Duration>[];
  // Ticker prosi o każdą klatkę i dostaje jej znacznik czasu.
  final ticker = Ticker(klatki.add)..start();
  await Future<void>.delayed(const Duration(milliseconds: 200));
  final stoper = Stopwatch()..start();
  await praca();
  final czas = stoper.elapsed;
  await Future<void>.delayed(const Duration(milliseconds: 200));
  ticker.dispose();
```

Cztery warianty to `policzRegExp`, `policzWDarcie` i `policzWC` wywołane w isolate'cie interfejsu oraz `policzWTle`. Ekran pokazuje jeszcze kręcące się kółko (`CircularProgressIndicator`): przy wariantach w wątku UI widać, jak staje.

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "ffiPomiarTytul": "Pomiar: statystyki {megabajty} MB tekstu",
  "@ffiPomiarTytul": {
    "description": "Tytuł ekranu pomiaru; megabajty to rozmiar tekstu testowego w UTF-8",
    "placeholders": {"megabajty": {"type": "int"}}
  },
  "ffiPomiarRegExp": "Dart, split(RegExp) z modułu 1.4",
  "@ffiPomiarRegExp": {"description": "Wariant pomiaru: liczenie z modułu 1.4"},
  "ffiPomiarDart": "Dart, jedna pętla",
  "@ffiPomiarDart": {"description": "Wariant pomiaru: ten sam algorytm co w C, napisany w Darcie"},
  "ffiPomiarC": "C przez FFI, w wątku UI",
  "@ffiPomiarC": {"description": "Wariant pomiaru: wywołanie C w głównym isolate'cie"},
  "ffiPomiarCWTle": "C przez FFI, w Isolate.run",
  "@ffiPomiarCWTle": {"description": "Wariant pomiaru: wywołanie C w osobnym isolate'cie"},
  "ffiPomiarWynik": "{czas} ms, najdłuższa przerwa między klatkami {klatka} ms",
  "@ffiPomiarWynik": {
    "description": "Wynik pomiaru: czas pracy i najdłuższa przerwa między klatkami interfejsu",
    "placeholders": {"czas": {"type": "int"}, "klatka": {"type": "int"}}
  },
  "ffiPomiarPonow": "Zmierz ponownie",
  "@ffiPomiarPonow": {"description": "Przycisk: powtórz pomiar"}
```

i do `lib/l10n/app_en.arb`:

```json
  "ffiPomiarTytul": "Measurement: statistics of {megabajty} MB of text",
  "ffiPomiarRegExp": "Dart, split(RegExp) from module 1.4",
  "ffiPomiarDart": "Dart, a single loop",
  "ffiPomiarC": "C through FFI, on the UI thread",
  "ffiPomiarCWTle": "C through FFI, in Isolate.run",
  "ffiPomiarWynik": "{czas} ms, longest frame gap {klatka} ms",
  "ffiPomiarPonow": "Measure again"
```

<details><summary>Pełny plik: <code>lib/m3_2/pomiar.dart</code> (122 linie)</summary>

```dart
// plik: lib/m3_2/pomiar.dart
import 'dart:convert';

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';
import 'statystyki.dart';

/// Pomiar (moduł 3.2): ile trwa liczenie statystyk dużego tekstu i jak
/// długo interfejs w tym czasie nie rysuje klatek.
void main() => runApp(
  const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranPomiaru())),
);

/// Duży tekst testowy: ten sam akapit (137 znaków) powtórzony [razy] razy.
String duzyTekst(int razy) =>
    ('Zażółć gęślą jaźń, a potem\tjeszcze raz.\n' * 3 + 'Koniec akapitu.\n\n') *
    razy;

typedef WynikPomiaru = ({Duration czas, Duration najdluzszaKlatka});

/// Mierzy czas [praca] i najdłuższą przerwę między klatkami w tym czasie.
Future<WynikPomiaru> zmierz(Future<Object?> Function() praca) async {
  final klatki = <Duration>[];
  // Ticker prosi o każdą klatkę i dostaje jej znacznik czasu.
  final ticker = Ticker(klatki.add)..start();
  await Future<void>.delayed(const Duration(milliseconds: 200));
  final stoper = Stopwatch()..start();
  await praca();
  final czas = stoper.elapsed;
  await Future<void>.delayed(const Duration(milliseconds: 200));
  ticker.dispose();
  var najdluzsza = Duration.zero;
  for (var i = 1; i < klatki.length; i++) {
    final przerwa = klatki[i] - klatki[i - 1];
    if (przerwa > najdluzsza) najdluzsza = przerwa;
  }
  return (czas: czas, najdluzszaKlatka: najdluzsza);
}

/// Warianty pomiaru: opis i praca do zmierzenia.
List<(String, Future<Object?> Function())> warianty(
  AppLocalizations l10n,
  String tekst,
) => [
  (l10n.ffiPomiarRegExp, () async => policzRegExp(tekst)),
  (l10n.ffiPomiarDart, () async => policzWDarcie(tekst)),
  (l10n.ffiPomiarC, () async => policzWC(tekst)),
  (l10n.ffiPomiarCWTle, () => policzWTle(tekst)),
];

class EkranPomiaru extends StatefulWidget {
  const EkranPomiaru({super.key});

  @override
  State<EkranPomiaru> createState() => _EkranPomiaruState();
}

class _EkranPomiaruState extends State<EkranPomiaru> {
  final _tekst = duzyTekst(100000);
  late final _megabajty = utf8.encode(_tekst).length ~/ 1000000;
  final _wyniki = <int, WynikPomiaru>{};
  var _trwa = false;

  @override
  void initState() {
    super.initState();
    // Pierwszy pomiar zaraz po pierwszej klatce.
    WidgetsBinding.instance.addPostFrameCallback((_) => _zmierzWszystko());
  }

  Future<void> _zmierzWszystko() async {
    setState(() {
      _trwa = true;
      _wyniki.clear();
    });
    final lista = warianty(context.l10n, _tekst);
    for (var i = 0; i < lista.length; i++) {
      final wynik = await zmierz(lista[i].$2);
      if (!mounted) return;
      setState(() => _wyniki[i] = wynik);
    }
    setState(() => _trwa = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final lista = warianty(l10n, _tekst);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.ffiPomiarTytul(_megabajty))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Animacja, która staje, gdy wątek UI jest zajęty.
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 16),
          for (var i = 0; i < lista.length; i++)
            ListTile(
              title: Text(lista[i].$1),
              subtitle: Text(switch (_wyniki[i]) {
                final wynik? => l10n.ffiPomiarWynik(
                  wynik.czas.inMilliseconds,
                  wynik.najdluzszaKlatka.inMilliseconds,
                ),
                null => '',
              }),
            ),
          const SizedBox(height: 16),
          Center(
            child: FilledButton(
              onPressed: _trwa ? null : _zmierzWszystko,
              child: Text(l10n.ffiPomiarPonow),
            ),
          ),
        ],
      ),
    );
  }
}
```

</details>

Pomiar ma sens tylko w buildzie release, bo w trybie debug Dart działa z kompilatorem JIT i sprawdzeniami, a jego czasy są inne:

```console
$ flutter build macos -t lib/m3_2/pomiar.dart
$ build/macos/Build/Products/Release/pulpit.app/Contents/MacOS/pulpit
```

![Ekran pomiaru na macOS: Dart split(RegExp) 1037 ms z przerwą między klatkami 1033 ms, Dart jedna pętla 42 ms i 50 ms, C w wątku UI 76 ms i 66 ms, C w Isolate.run 65 ms i 16 ms](img/m3_2_pomiar_macos.png)

### Wyniki

Tabela podaje zakresy z pięciu uruchomień na Macu z Apple Silicon i ekranem 60 Hz. Liczby wahają się między uruchomieniami, a na twoim komputerze będą inne:

| Wariant | Czas pracy | Najdłuższa przerwa między klatkami |
|---|---|---|
| Dart, `split(RegExp)` z modułu 1.4 | 0,9–1,04 s | 0,9–1,05 s |
| Dart, jedna pętla | 32–49 ms | 33–50 ms |
| C przez FFI, w wątku UI | 46–76 ms | 50–66 ms |
| C przez FFI, w `Isolate.run` | 54–78 ms | 16 ms |

Osobny pomiar części wywołania C, na tym samym komputerze, daje takie liczby: sama zamiana na UTF-8 (`utf8.encode`) trwa 44–51 ms, a sama funkcja C (bez zamiany i kopii) 15–16 ms. `Isolate.run` z krótkim tekstem trwa 0,5–0,6 ms, a z pustą funkcją 0,8–1,4 ms.

Co z tego wynika:

1. **Bez isolate'u interfejs się zacina.** Każdy wariant w wątku UI zatrzymał klatki na czas swojej pracy: od 33 ms (dwie zgubione klatki) do ponad sekundy. Z `Isolate.run` najdłuższa przerwa to 16 ms, czyli zwykły odstęp klatek przy 60 Hz: interfejs nie zgubił żadnej.
2. **Największy zysk dał algorytm, nie język.** Jedna pętla zamiast `split`, który tworzy osobny `String` dla każdego z 2,3 miliona słów, skróciła czas z sekundy do kilkudziesięciu milisekund, i to w Darcie.
3. **C nie było tu szybsze od Darta.** Sama pętla w C (15 ms) jest 2–3 razy szybsza od pętli w Darcie, ale zamiana `String` na UTF-8 kosztuje trzy razy więcej niż samo liczenie. Dart AOT kompiluje prostą pętlę do kodu maszynowego, a C traci na tym, że dane trzeba mu przygotować. C wygrałoby, gdyby dane już były bajtami (ćwiczenie 3: plik z dysku) albo gdyby praca była cięższa w stosunku do kopii.
4. **`Isolate.run` jest tani.** Milisekunda na uruchomienie isolate'u to niewiele przy pracy, która trwa dziesiątki milisekund. Przekazanie 16 MB tekstu do isolate'u nie wydłużyło żadnej klatki.

Po co więc C w notatniku? W prawdziwej aplikacji FFI służy zwykle do użycia **gotowej** biblioteki C: SQLite, zlib, libgit2, silnika sprawdzania pisowni, kodeka. Nikt nie przepisze ich na Darta, a koszt przekazania danych jest niewielki przy pracy, którą wykonują. Mała biblioteka `statystyki` stoi tu w ich miejscu, żeby cały mechanizm (hak, wiązania, isolate, pakowanie) był widoczny w kilkudziesięciu liniach. Gdyby celem była tylko szybkość tej jednej pętli, wystarczyłby Dart w `Isolate.run`.

### `Isolate.run` z funkcją C

Funkcja `@Native` działa w każdym isolate'cie bez przygotowań: biblioteka jest ładowana raz na cały proces, a nie osobno dla każdego isolate'u ([moduł 1.4 części o FFI, sekcja 2](../../../dart-tutorial/07-ffi-i-integracja/01-ffi/04-watki-i-isolatey.md)). `Isolate.run` uruchamia domknięcie w nowym isolate'cie, oddaje wynik jako `Future` i kończy isolate:

```dart nocheck
Future<Statystyki> policzWTle(String tekst) =>
    Isolate.run(() => policzWC(tekst));
```

Do nowego isolate'u trafia wszystko, co domknięcie przechwyciło, tu tylko `tekst`. Wynik `Statystyki` wraca tą samą drogą. To ważne, bo nie każdy obiekt da się przesłać między isolate'ami; ćwiczenie 2 pokazuje typowy błąd.

## 5. Pasek stanu w notatniku

### Provider z opóźnieniem

Pasek pokazuje statystyki bieżącej notatki i odświeża je w trakcie pisania. Liczenie przy każdym naciśnięciu klawisza byłoby marnotrawstwem, a przy dużym tekście uruchamiałoby wiele isolate'ów naraz. Provider `statystykiNotatki` czeka więc 300 ms od ostatniej zmiany:

- `ref.watch(notatnikProvider.select(…))` przebudowuje provider tylko wtedy, gdy zmieni się tekst bieżącej notatki, a nie np. lista notatek.
- Po `Future.delayed` provider sprawdza `ref.mounted`. Jeśli w tym czasie przyszedł nowszy tekst, Riverpod zbudował provider od nowa, stary `ref` nie jest już zamontowany i stare obliczenie kończy się bez uruchamiania C. Wynik takiego porzuconego obliczenia Riverpod i tak by zignorował; chodzi o to, żeby nie liczyć niepotrzebnie.
- Właściwe liczenie idzie przez `policzWTle`, czyli w osobnym isolate'cie.

```dart nocheck
@riverpod
Future<Statystyki?> statystykiNotatki(Ref ref) async {
  final tekst = ref.watch(notatnikProvider.select((s) => s.biezaca?.tekst));
  if (tekst == null) return null;
  // Przy pisaniu tekst zmienia się co chwilę: liczymy dopiero po przerwie.
  await Future<void>.delayed(const Duration(milliseconds: 300));
  if (!ref.mounted) return null; // w międzyczasie przyszedł nowszy tekst
  return policzWTle(tekst);
}
```

Widget `PasekStanu` czyta `.value`. Podczas ponownego liczenia `AsyncValue` w Riverpodzie 3 zachowuje poprzednią wartość, więc pasek pokazuje stare liczby, aż przyjdą nowe, i nie miga. `ZPaskiemStanu` stawia pasek pod dowolnym ekranem. Kolory i styl tekstu pochodzą z motywu (`surfaceContainer`, `bodySmall`).

<details><summary>Pełny plik: <code>lib/m3_2/pasek_stanu.dart</code> (63 linie)</summary>

```dart
// plik: lib/m3_2/pasek_stanu.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_2/notatnik.dart';
import '../wspolne/aplikacja.dart';
import 'statystyki.dart';

part 'pasek_stanu.g.dart';

/// Statystyki bieżącej notatki, liczone w C w osobnym isolate'cie.
/// Null, gdy nic nie jest otwarte.
@riverpod
Future<Statystyki?> statystykiNotatki(Ref ref) async {
  final tekst = ref.watch(notatnikProvider.select((s) => s.biezaca?.tekst));
  if (tekst == null) return null;
  // Przy pisaniu tekst zmienia się co chwilę: liczymy dopiero po przerwie.
  await Future<void>.delayed(const Duration(milliseconds: 300));
  if (!ref.mounted) return null; // w międzyczasie przyszedł nowszy tekst
  return policzWTle(tekst);
}

/// Pasek pod notatnikiem z liczbą słów i linii bieżącej notatki.
class PasekStanu extends ConsumerWidget {
  const PasekStanu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motyw = Theme.of(context);
    // Podczas liczenia value to poprzedni wynik, więc pasek nie miga.
    final statystyki = ref.watch(statystykiNotatkiProvider).value;
    return Material(
      color: motyw.colorScheme.surfaceContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Text(
          statystyki == null
              ? ''
              : context.l10n.ffiPasek(statystyki.slowa, statystyki.linie),
          style: motyw.textTheme.bodySmall,
        ),
      ),
    );
  }
}

/// Ekran z paskiem stanu na dole.
class ZPaskiemStanu extends StatelessWidget {
  const ZPaskiemStanu({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: child),
        const PasekStanu(),
      ],
    );
  }
}
```

</details>

Liczby w tekście paska formatuje `NumberFormat` z języka aplikacji (`"format": "decimalPattern"`), więc po polsku 4500 to „4 500” ze spacją nierozdzielającą. Dopisz do `lib/l10n/app_pl.arb`:

```json
  "ffiPasek": "Słowa: {slowa} · Linie: {linie}",
  "@ffiPasek": {
    "description": "Pasek stanu pod notatnikiem: liczba słów i linii bieżącej notatki",
    "placeholders": {"slowa": {"type": "int", "format": "decimalPattern"}, "linie": {"type": "int", "format": "decimalPattern"}}
  },
```

i do `lib/l10n/app_en.arb`:

```json
  "ffiPasek": "Words: {slowa} · Lines: {linie}",
```

### Przykład modułu

`lib/m3_2/notatnik_z_ffi.dart` to `main` z modułu 3.1 z paskiem stanu pod ekranem plików:

```diff
 import '../m3_1/akcent.dart';
 import '../m3_1/zakladki.dart';
+import 'pasek_stanu.dart';
 …
         ekran: Zasobnik(
           child: UpuszczaniePlikow(
-            child: ZDrugimWidokiem(child: EkranPlikow()),
+            child: ZDrugimWidokiem(child: ZPaskiemStanu(child: EkranPlikow())),
           ),
         ),
```

Importy z `akcent.dart` i `zakladki.dart` mają teraz ścieżkę `../m3_1/`, bo plik leży w innym katalogu.

<details><summary>Pełny plik: <code>lib/m3_2/notatnik_z_ffi.dart</code> (58 linii)</summary>

```dart
// plik: lib/m3_2/notatnik_z_ffi.dart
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
import '../m3_1/akcent.dart';
import '../m3_1/zakladki.dart';
import 'pasek_stanu.dart';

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
            child: ZDrugimWidokiem(child: ZPaskiemStanu(child: EkranPlikow())),
          ),
        ),
      ),
    ),
  );
}
```

</details>

```console
$ flutter run -d macos -t lib/m3_2/notatnik_z_ffi.dart
```

Tak wygląda pasek na Linuksie, z notatką z przywróconej sesji:

![Notatnik na Linuksie z paskiem stanu na dole okna: Słowa: 21 · Linie: 8 dla listy zakupów w edytorze](img/m3_2_pasek_linux.png)

Kodu C nie przeładowuje ani hot reload, ani hot restart: hak uruchamia się przy budowaniu, a przeładowanie dotyczy tylko kodu Darta. Po zmianie pliku w `src/` zatrzymaj aplikację i uruchom `flutter run` od nowa, jak po zmianie Swifta w module 3.1.

### Test paska

Test widgetu z paskiem stanu napotyka dwie rzeczy, które nie działają w zegarze testu: opóźnienie 300 ms i wynik z innego isolate'u. Rozwiązanie to zbudować provider w `tester.runAsync`, zanim pojawi się widget, i dopiero potem narysować pasek z gotową wartością:

```dart nocheck
    // Provider liczy z opóźnieniem i w Isolate.run, czyli w prawdziwym
    // czasie: budujemy go w runAsync, zanim zegar testu przejmie sterowanie.
    await tester.runAsync(() {
      kontener.listen(statystykiNotatkiProvider, (_, _) {});
      return kontener.read(statystykiNotatkiProvider.future);
    });
```

> **Pułapka:** test, który najpierw rysuje pasek (`pumpWidget`), a potem czeka na wynik w `runAsync`, wisi, aż przerwie go limit czasu. Provider powstaje wtedy podczas `pumpWidget`, więc jego `Future.delayed` i `Future` z `Isolate.run` należą do udawanego zegara testu (`FakeAsync`), którego `runAsync` nie przesuwa. To ta sama zasada co z prawdziwym wejściem i wyjściem w module 2.1: asynchroniczna praca poza Flutterem musi zacząć się w `runAsync`.

## 6. Pakowanie: gdzie ląduje biblioteka

### macOS: framework w `Contents/Frameworks`

Na macOS biblioteka z haka nie leży w paczce jako luźny plik `.dylib`. `flutter build macos` zamienia ją we framework o nazwie z `name:` w `CBuilder`:

```console
$ flutter build macos -t lib/m3_2/notatnik_z_ffi.dart
$ cd build/macos/Build/Products/Release
$ find pulpit.app/Contents/Frameworks -maxdepth 1
pulpit.app/Contents/Frameworks
pulpit.app/Contents/Frameworks/objective_c.framework
pulpit.app/Contents/Frameworks/FlutterMacOS.framework
pulpit.app/Contents/Frameworks/statystyki.framework
pulpit.app/Contents/Frameworks/App.framework
pulpit.app/Contents/Frameworks/cnativeapi.framework
$ otool -L pulpit.app/Contents/Frameworks/statystyki.framework/statystyki
pulpit.app/Contents/Frameworks/statystyki.framework/statystyki (architecture x86_64):
	@rpath/statystyki.framework/statystyki (compatibility version 0.0.0, current version 0.0.0)
	/usr/lib/libSystem.B.dylib (compatibility version 1.0.0, current version 1359.40.3)
pulpit.app/Contents/Frameworks/statystyki.framework/statystyki (architecture arm64):
	@rpath/statystyki.framework/statystyki (compatibility version 0.0.0, current version 0.0.0)
	/usr/lib/libSystem.B.dylib (compatibility version 1.0.0, current version 1359.40.3)
$ codesign -dv pulpit.app/Contents/Frameworks/statystyki.framework
Executable=…/pulpit.app/Contents/Frameworks/statystyki.framework/Versions/Current/statystyki
Identifier=io.flutter.flutter.native-assets.statystyki
Format=bundle with Mach-O universal (x86_64 arm64)
CodeDirectory v=20400 size=324 flags=0x2(adhoc) hashes=3+3 location=embedded
Signature=adhoc
…
```

Co tu widać:

- **Framework, nie `.dylib`.** Aplikacje macOS trzymają kod dynamiczny w `Contents/Frameworks`, gdzie Xcode i `codesign` go oczekują. `flutter_tools` tworzy pełną strukturę frameworka (`Versions/A`, `Versions/Current`, `Resources/Info.plist`) i ustawia nazwę instalacji `@rpath/statystyki.framework/statystyki` (`isolated/native_assets/macos/native_assets.dart`).
- **Dwie architektury.** Build zawiera kod dla `x86_64` i `arm64`, bo projekt nie ma włączonej opcji `macos-arm64-only` (przypomina o niej komunikat przy każdym buildzie). Hak uruchomił się dla każdej architektury, a `lipo` złączył wyniki w jeden plik.
- **Jedyną zależnością jest `libSystem`.** To skutek `frameworks: []` w haku.
- **Podpis.** Framework jest podpisany tym samym identyfikatorem co aplikacja; bez ustawionego zespołu i certyfikatu to podpis ad hoc (`-`), jak w `pulpit.app`. Podpis Developer ID, hardened runtime i notaryzacja to temat modułu 4.1.
- **Symbole do debugowania** trafiają obok paczki, do `build/macos/Build/Products/Release/statystyki.framework.dSYM`, a sama biblioteka w paczce jest z nich oczyszczona (`strip`).

Skąd Dart wie, gdzie szukać? Narzędzie zapisuje w paczce plik `NativeAssetsManifest.json` z mapą „identyfikator zasobu → ścieżka”:

```console
$ find pulpit.app -name NativeAssetsManifest.json -exec cat {} \;
{"format-version":[1,0,0],"native-assets":{"macos_arm64":{…,"package:pulpit/statystyki":["absolute","@rpath/statystyki.framework/statystyki"]},…}}
```

Plik wykonywalny aplikacji ma `@rpath` równe `@executable_path/../Frameworks` (`otool -l`, polecenie `LC_RPATH`), czyli `Contents/Frameworks`, więc system znajduje framework tak samo jak `FlutterMacOS.framework`.

**Piaskownica.** Notatnik z tego modułu działa w piaskownicy macOS (build release, uprawnienie `com.apple.security.app-sandbox` z modułu 2.1) i pasek stanu liczy: ładowanie frameworka z własnej paczki nie wymaga żadnego dodatkowego uprawnienia. Sama funkcja C podlega tym samym zasadom co reszta aplikacji, więc np. `fopen` w C nie otworzy pliku, do którego aplikacja nie dostała dostępu.

### Linux: `lib/` w paczce

Na Linuksie biblioteka trafia do `bundle/lib` obok bibliotek silnika i wtyczek. Kopiuje ją reguła z `linux/CMakeLists.txt` wygenerowanego przez `flutter create`:

```cmake nocheck
# Copy the native assets provided by the hook/build.dart from all packages.
set(NATIVE_ASSETS_DIR "${PROJECT_BUILD_DIR}native_assets/linux/")
install(DIRECTORY "${NATIVE_ASSETS_DIR}"
   DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
   COMPONENT Runtime)
```

W Debianie (arm64):

```console
$ flutter build linux -t lib/m3_2/notatnik_z_ffi.dart
$ B=build/linux/arm64/release/bundle
$ find $B -maxdepth 2 -not -path '*/flutter_assets/*'
build/linux/arm64/release/bundle
build/linux/arm64/release/bundle/pulpit
build/linux/arm64/release/bundle/lib
build/linux/arm64/release/bundle/lib/libcnativeapi.so
build/linux/arm64/release/bundle/lib/libapp.so
build/linux/arm64/release/bundle/lib/libfile_selector_linux_plugin.so
build/linux/arm64/release/bundle/lib/libdesktop_drop_plugin.so
build/linux/arm64/release/bundle/lib/libstatystyki.so
build/linux/arm64/release/bundle/lib/libflutter_linux_gtk.so
build/linux/arm64/release/bundle/data
build/linux/arm64/release/bundle/data/icudtl.dat
build/linux/arm64/release/bundle/data/flutter_assets
$ ldd $B/lib/libstatystyki.so
	linux-vdso.so.1 (0x0000ffffa304d000)
	libc.so.6 => /lib/aarch64-linux-gnu/libc.so.6 (0x0000ffffa2e20000)
	/lib/ld-linux-aarch64.so.1 (0x0000ffffa3000000)
$ readelf -d $B/pulpit | grep RUNPATH
 0x000000000000001d (RUNPATH)            Library runpath: [$ORIGIN/lib]
$ grep -o '"package:pulpit/statystyki":\[[^]]*\]' $B/data/flutter_assets/NativeAssetsManifest.json
"package:pulpit/statystyki":["absolute","libstatystyki.so"]
```

Manifest podaje samą nazwę pliku. Dart otwiera bibliotekę przez `dlopen("libstatystyki.so")`, a program ładujący szuka jej w katalogach z `RUNPATH` pliku wykonywalnego, czyli w `$ORIGIN/lib`: w katalogu `lib` obok programu `pulpit`. Widać to po uruchomieniu z `LD_DEBUG=libs`:

```console
$ LD_DEBUG=libs $B/pulpit 2>&1 | grep statystyki
       851:	find library=libstatystyki.so [0]; searching
       851:	 search path=/app/build/linux/arm64/release/bundle/lib		(RUNPATH from file build/linux/arm64/release/bundle/pulpit)
       851:	  trying file=/app/build/linux/arm64/release/bundle/lib/libstatystyki.so
       851:	calling init: /app/build/linux/arm64/release/bundle/lib/libstatystyki.so
```

Dlatego paczkę linuksową przenosi się w całości: katalog `bundle` działa w dowolnym miejscu, ale `pulpit` wyjęty z niego nie znajdzie bibliotek. Paczka zawiera kod tylko dla jednej architektury, tej, na której budowano (moduł 4.2). Biblioteka zależy wyłącznie od `libc`, więc nie dokłada żadnych pakietów systemowych do wymagań aplikacji.

## 7. Kiedy FFI, a kiedy kanał

Po dwóch modułach z kodem natywnym możesz porównać trzy potrzeby notatnika:

| Potrzeba | Wybór | Dlaczego |
|---|---|---|
| akcent systemu (3.1) | kanał | potrzebne obiekty platformy (`NSColor`, styl widoku GTK) i powiadomienia, w wątku głównym |
| zakładki z zakresem bezpieczeństwa (3.1) | kanał z Pigeonem | API Foundation w Swifcie; typy danych generuje Pigeon |
| liczba słów i linii (3.2) | FFI albo czysty Dart w `Isolate.run` | czysta funkcja na danych, bez platformy; pomiar: Dart równie szybki |

Ogólnie:

- **Kanał**, gdy kod natywny musi dotknąć okna, widoku, systemu powiadomień albo innego API, które żyje w wątku głównym i ma API w Swifcie albo Objective-C/GObject. Kanał daje też gotowe miejsce na rejestrację w runnerze i naturalny podział: Dart pyta, platforma odpowiada.
- **FFI**, gdy masz bibliotekę C (albo z interfejsem C) i chcesz ją wołać często, szybko i z dowolnego isolate'u: bazy danych, kompresja, kryptografia, kodeki, parsery. Także gdy ten sam kod ma działać na macOS, Linuksie i poza Flutterem. FFI potrafi też wołać API Objective-C (tak robi `path_provider_foundation`), ale to temat pakietów `objective_c` i `ffigen`, nie tego modułu.
- **Czysty Dart**, gdy chodzi tylko o szybkość prostego algorytmu. Dart AOT jest szybki, a przekazywanie danych do C kosztuje. Zmierz, zanim przepiszesz kod na C.
- Niezależnie od wyboru: praca dłuższa niż ułamek klatki nie może iść w wątku UI. W kanale przenosisz ją do wątku w Swifcie/C++ (moduł 3.1), w FFI i w Darcie do innego isolate'u.

Szersze kryteria (osobny proces, pamięć współdzielona, zmierzone koszty) opisuje [moduł 0.1 części o FFI](../../../dart-tutorial/07-ffi-i-integracja/00-start/01-w-pigulce-i-decyzja.md).

## Ćwiczenia

### Ćwiczenie 1: Szybkie pisanie (Przewidź wynik)

W notatniku z paskiem stanu wpisujesz dziesięć znaków, po jednym co 100 ms. Ile razy zostanie wywołana funkcja C `statystyki_policz` i kiedy pasek pokaże nowe liczby?

<details>
<summary>Odpowiedź</summary>

Raz. Każdy znak zmienia tekst, więc Riverpod buduje `statystykiNotatki` od nowa, a poprzednie obliczenie po 300 ms opóźnienia widzi `ref.mounted == false` i kończy się bez wołania C. Tylko ostatnie obliczenie, uruchomione po dziesiątym znaku, doczeka końca opóźnienia z zamontowanym `ref` i wywoła `policzWTle`. Pasek pokaże nowe liczby po około 300 ms od ostatniego znaku plus czas liczenia; do tego czasu pokazuje poprzednie.

</details>

### Ćwiczenie 2: Licznik w ekranie (Znajdź błąd)

Ktoś dodał do ekranu z polem tekstowym liczenie w tle:

```dart nocheck
class EkranZBledemState extends State<EkranZBledem> {
  final _kontroler = TextEditingController(text: 'ala ma kota');

  Future<Statystyki> policzZle() =>
      Isolate.run(() => policzWC(_kontroler.text));
```

Kod się kompiluje, ale wywołanie kończy się wyjątkiem. Dlaczego i jak to naprawić?

<details>
<summary>Odpowiedź</summary>

`_kontroler` to pole obiektu stanu, więc domknięcie przechwytuje nie tekst, tylko `this`, czyli cały `EkranZBledemState`. `Isolate.run` próbuje wysłać go do nowego isolate'u razem ze wszystkim, do czego prowadzą jego pola: kontrolerem, jego słuchaczami, elementami drzewa widgetów, węzłami fokusu. Gdzieś w tym grafie są obiekty, których nie da się przesłać. Komunikat z testu wygląda tak (łańcuch odwołań skrócony):

```console
Invalid argument(s): Illegal argument in isolate message: object is unsendable - Library:'dart:async' Class: _AsyncCompleter@5048458 (see restrictions listed at `SendPort.send()` documentation for more information)
 …
 <- _kontroler in Instance of 'EkranZBledemState' (from file:///…/test/m3_2/fakty_test.dart)
 <- field this in EkranZBledemState.policzZle.<anonymous closure> (from file:///…/test/m3_2/fakty_test.dart)
 <- computation in Instance of '_RemoteRunner<Statystyki>' (from dart:isolate)
```

Ostatnie linie łańcucha pokazują przyczynę: `field this`. Naprawa to odczytać tekst do zmiennej lokalnej przed `Isolate.run`, tak żeby domknięcie przechwyciło tylko `String`:

```dart nocheck
  Future<Statystyki> policzDobrze() {
    final tekst = _kontroler.text; // tylko String trafia do domknięcia
    return Isolate.run(() => policzWC(tekst));
  }
```

Dlatego `statystykiNotatki` woła `policzWTle(tekst)`, gdzie domknięcie widzi tylko parametr funkcji.

</details>

### Ćwiczenie 3: Statystyki pliku (Zadanie)

Pomiar pokazał, że największym kosztem wywołania C jest zamiana `String` na UTF-8. Plik na dysku już jest w UTF-8. Napisz w `lib/m3_2/cwiczenie_plik.dart` funkcję `Future<Statystyki> policzPlik(String sciezka)`, która liczy statystyki pliku w C bez tworzenia `String`, w osobnym isolate'cie, i test w `test/m3_2/cwiczenia_test.dart`.

<details>
<summary>Rozwiązanie referencyjne</summary>

`policzBajty` z `statystyki.dart` przyjmuje bajty UTF-8, więc wystarczy odczytać plik bajtami w isolate'cie. Odczyt synchroniczny jest tu w porządku, bo nie blokuje wątku UI.

```dart
// plik: lib/m3_2/cwiczenie_plik.dart
import 'dart:io';
import 'dart:isolate';

import 'statystyki.dart';

/// Ćwiczenie 3 (moduł 3.2): statystyki pliku bez zamiany na String.
/// Odczyt i liczenie w osobnym isolate'cie; do C trafiają bajty z dysku.
Future<Statystyki> policzPlik(String sciezka) =>
    Isolate.run(() => policzBajty(File(sciezka).readAsBytesSync()));
```

Test porównuje wynik z `policzWC` na tekście tego samego pliku:

```dart
// plik: test/m3_2/cwiczenia_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulpit/m3_2/cwiczenie_plik.dart';
import 'package:pulpit/m3_2/statystyki.dart';

void main() {
  // Ćwiczenie 3: statystyki pliku prosto z bajtów.
  test('policzPlik liczy tak samo jak policzWC na tekście pliku', () async {
    final katalog = await Directory.systemTemp.createTemp('statystyki');
    addTearDown(() => katalog.delete(recursive: true));
    final plik = File('${katalog.path}/notatka.txt');
    await plik.writeAsString('Zażółć gęślą jaźń\npo raz drugi\n');

    expect(await policzPlik(plik.path), policzWC(await plik.readAsString()));
    expect(await policzPlik(plik.path), const Statystyki(slowa: 6, linie: 3));
  });
}
```

Na macOS w piaskownicy odczyt zadziała tylko dla pliku, do którego aplikacja ma dostęp (panel, zakładka z modułu 3.1). Zakres praw dostępu jest wspólny dla całego procesu, więc isolate i kod C mają te same uprawnienia co reszta aplikacji.

</details>

### Ćwiczenie 4: Trzy funkcje (Pytanie)

Notatnik ma dostać: (a) sprawdzanie pisowni słownikiem systemu macOS (`NSSpellChecker`), (b) eksport notatek do pliku ZIP biblioteką C `minizip`, (c) wyróżnianie słów kluczowych Markdowna w edytorze. Co wybierzesz dla każdej: kanał, FFI czy czysty Dart?

<details>
<summary>Odpowiedź</summary>

(a) Kanał: `NSSpellChecker` to klasa AppKit, którą woła się z wątku głównego, a na Linuksie odpowiednikiem byłaby inna biblioteka z innym API, więc i tak potrzebna jest osobna implementacja na każdy system, jak akcent w module 3.1. Technicznie da się ją wołać przez FFI z wiązaniami Objective-C, ale kanał jest prostszy. (b) FFI: gotowa biblioteka C, ten sam kod na obu systemach, praca na bajtach, wywołanie z `Isolate.run`. Hak skompiluje źródła tak jak `statystyki.c`. (c) Czysty Dart: to analiza tekstu, który już jest `String`em, a wyniki trafiają do widgetów. Przekazywanie tekstu do C kosztowałoby więcej niż samo wyszukiwanie, co pokazał pomiar z sekcji 4.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Kiedy / uwagi |
|---|---|---|
| `hook/build.dart` + `CBuilder.library` | kompiluje C przy budowaniu i zgłasza zasób kodu | `hooks`, `code_assets`, `native_toolchain_c` w `dependencies` |
| `package:pulpit/statystyki` | identyfikator zasobu: pakiet + `assetName` | ten sam napis w `@DefaultAsset` |
| `frameworks: []` | bez linkowania z Foundation na macOS | dla czystego C |
| `@Native<…>(symbol: '…')` + `external` | wiązanie funkcji C | `symbol` pozwala nazwać funkcję po dartowemu |
| `final class … extends Struct` | struktura C w Darcie | te same pola i kolejność; zwrot przez wartość to kopia |
| `malloc` / `malloc.free` (pakiet `ffi`) | pamięć natywna na dane dla C | zwalniaj w `finally` |
| `Isolate.run(() => …)` | wywołanie C poza wątkiem UI | domknięcie przechwytuje tylko proste dane, nie `this` |
| `Ticker` | znaczniki czasu klatek | najdłuższa przerwa = zacięcie interfejsu |
| `ref.mounted` po `Future.delayed` | opóźnienie w providerze | porzuca obliczenia dla starego tekstu |
| `tester.runAsync` przed `pumpWidget` | provider z prawdziwym czasem i isolate'em w teście | inaczej test wisi |
| `Contents/Frameworks/<name>.framework` | biblioteka w `.app` | `@rpath`, podpis jak aplikacja, `.dSYM` obok |
| `bundle/lib/lib<name>.so` | biblioteka w paczce linuksowej | `RUNPATH $ORIGIN/lib`, przenoś cały `bundle` |
| `NativeAssetsManifest.json` | mapa zasób → ścieżka w paczce | `@rpath/…` na macOS, sama nazwa pliku na Linuksie |
| clang | kompilator dla haka | macOS: `xcrun clang`; Linux: obok `clang++` z CMake, w testach tylko clang |

## Podsumowanie

1. FFI woła funkcję C bezpośrednio, w wątku isolate'u, który ją wywołał. Kanał wysyła wiadomość do wątku platformy. Kanał wybierasz dla API platformy i obiektów okna, FFI dla bibliotek C, a czysty Dart, gdy chodzi tylko o szybkość prostego kodu.
2. Hak `hook/build.dart` w projekcie aplikacji kompiluje bibliotekę C przy `flutter run`, `build` i `test`, bez flag: natywne zasoby są we Flutterze 3.50.2 włączone na stable. Kompilator (clang z Xcode albo systemowy na Linuksie) potrzebny jest programiście, nie użytkownikowi.
3. Wiązania `@Native` z `@DefaultAsset` łączą funkcje Darta z zasobem kodu po identyfikatorze, bez ścieżek i `DynamicLibrary.open`. Dane dla C kopiuje się do pamięci natywnej i zwalnia po wywołaniu.
4. Długie wywołanie FFI w wątku UI zatrzymuje klatki i obsługę okna. Z `Isolate.run` interfejs nie zgubił żadnej klatki. Pomiar pokazał też, że C nie zawsze jest szybsze: zamiana `String` na UTF-8 kosztowała trzy razy więcej niż samo liczenie, a pętla w Darcie AOT była równie szybka.
5. Na macOS biblioteka trafia jako podpisany framework do `Contents/Frameworks` i działa w piaskownicy bez dodatkowych uprawnień. Na Linuksie trafia do `bundle/lib` i jest znajdowana przez `RUNPATH $ORIGIN/lib`.

<!-- nawigacja -->

---

**Poprzedni moduł:** [3.1 Kanały platformowe](01-kanaly.md) · **Następny moduł:** [4.1 Dystrybucja na macOS](../04-dystrybucja/01-macos.md) · [Spis treści](../../README.md#część-4-flutter-na-desktopie-macos-i-linux)
