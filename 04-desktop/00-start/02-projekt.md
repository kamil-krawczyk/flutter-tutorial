---
id: "0.2"
title: "Projekt pulpit"
difficulty: "beginner"
section: "00-start"
prerequisites:
  - "Aplikacja desktopowa Fluttera w pigułce"
---

# 0.2 Projekt `pulpit`

## Informacje o module

- **Poziom trudności:** beginner
- **Wymagania wstępne:** [Aplikacja desktopowa Fluttera w pigułce](01-w-pigulce.md); z części 1 [Narzędzia i pierwszy projekt](../../01-podstawy/00-start/02-narzedzia-i-projekt.md); z części 2 [Projekt stan krok po kroku](../../02-riverpod/00-start/02-projekt.md); z części 3 [Projekt jezyki_i_motywy](../../03-jezyki-i-motywy/00-start/02-projekt.md)
- **Cele nauki:**
  1. Utworzyć projekt `pulpit` tylko dla macOS i Linuksa, z pakietami tej części i włączonym `riverpod_lint`
  2. Odtworzyć ramę przykładów z poprzednich części i wiedzieć, skąd pochodzi każdy jej plik
  3. Uruchomić aplikację na macOS i zbudować ją na Linuksie, znając wymagane pakiety systemowe
  4. Sprawdzić projekt analizą i pierwszym testem w dwóch językach

---

W tym module przygotujesz projekt `pulpit`, w którym powstaną wszystkie przykłady działów 1–3. Układ jest taki sam jak w poprzednich częściach: każdy moduł dokłada katalog `lib/mX_Y/` z przykładami, które mają własne `main`, i katalog `test/mX_Y/` z testami. Nowością jest to, że moduły będą zmieniać także kod natywny w `macos/Runner/` i `linux/runner/`. Ten kod jest wspólny dla wszystkich przykładów, więc każda jego zmiana pojawi się w tekście jako diff z objaśnieniem i nie może zepsuć wcześniejszych przykładów.

Większość kroków znasz, dlatego moduł jest krótki. W całości pokazuje tylko pliki, które różnią się od projektów z poprzednich części, a do pozostałych prowadzi link. Nowa jest część o Linuksie: czego potrzebuje `flutter build linux` i gdzie można go uruchomić.

## 1. Tworzymy projekt

Ta część zakłada Fluttera 3.50 albo nowszego. Instalację i `flutter doctor` opisuje [część 1](../../01-podstawy/00-start/02-narzedzia-i-projekt.md). Tym razem `--platforms` nie zawiera webu, bo ta część dotyczy aplikacji desktopowych:

```console
$ flutter create --empty --platforms macos,linux --org pl.tutorial pulpit
Creating project pulpit...
Got dependencies in `pulpit`.
Wrote 45 files.

All done!
You can find general documentation for Flutter at: https://docs.flutter.dev/
Detailed API documentation is available at: https://api.flutter.dev/
If you prefer video documentation, consider: https://www.youtube.com/c/flutterdev

In order to run your empty application, type:

  $ cd pulpit
  $ flutter run

Your empty application code is in pulpit/lib/main.dart.
```

Identyfikator aplikacji to `pl.tutorial.pulpit` na obu platformach (`PRODUCT_BUNDLE_IDENTIFIER` w `macos/Runner/Configs/AppInfo.xcconfig`, `APPLICATION_ID` w `linux/CMakeLists.txt`). Od niego zależy między innymi, gdzie system trzyma dane i ustawienia aplikacji ([moduł 2.2](../02-dane/02-dane-lokalne.md)), więc wybierz go raz i nie zmieniaj.

Pliki runnera opisał [moduł 0.1](01-w-pigulce.md). W tej części będziesz zaglądać do tych katalogów platform:

```
macos/
├── Runner/
│   ├── AppDelegate.swift            punkt wejścia (@main)
│   ├── MainFlutterWindow.swift      okno i FlutterViewController
│   ├── Base.lproj/MainMenu.xib      menu aplikacji i okno
│   ├── Info.plist                   nazwa, wersja, ustawienia embeddera
│   ├── Configs/AppInfo.xcconfig     nazwa produktu i identyfikator
│   ├── DebugProfile.entitlements    uprawnienia sandboxa (debug)
│   └── Release.entitlements         uprawnienia sandboxa (release)
├── Runner.xcodeproj/                projekt Xcode
└── Flutter/                         pliki generowane przez flutter (nie edytuj)
linux/
├── CMakeLists.txt                   nazwa pliku wykonywalnego, identyfikator
├── runner/
│   ├── main.cc                      punkt wejścia
│   └── my_application.cc            okno GTK i FlView
└── flutter/                         pliki generowane przez flutter (nie edytuj)
```

Pliki w `macos/Flutter/` i `linux/flutter/` (np. rejestracja pluginów) generuje `flutter pub get` i każde budowanie, więc zmiany w nich znikają. Wszystko inne to twój kod.

## 2. Pakiety

Wejdź do katalogu projektu i dodaj te same pakiety co w części 3:

```console
$ cd pulpit
$ flutter pub add flutter_riverpod riverpod_annotation intl shared_preferences
Resolving dependencies...
Downloading packages...
…
+ flutter_riverpod 3.5.0
…
  intl 0.20.3 (from transitive dependency to direct dependency)
…
+ riverpod 3.5.0
+ riverpod_annotation 4.0.8
+ shared_preferences 2.5.6
…
Changed 37 dependencies!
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

Wyniki są skrócone (`…`). Rolę każdego pakietu opisuje tabela w [module 0.2 części 3](../../03-jezyki-i-motywy/00-start/02-projekt.md#2-pakiety). Tutaj `shared_preferences` posłuży najpierw do zapamiętania położenia okna, a `riverpod_generator` do providerów każdego modułu. Pakiety typowo desktopowe (okno, pliki, zasobnik) dodadzą moduły, które ich potrzebują, razem z oceną, dlaczego ten pakiet, a nie inny.

Dopisz w sekcji `flutter:` pliku `pubspec.yaml` linię `generate: true`, żeby `flutter pub get`, `flutter run` i `flutter build` generowały klasy tłumaczeń:

```diff
 flutter:
+  generate: true
   uses-material-design: true
```

Wtyczkę `riverpod_lint` włączasz w `analysis_options.yaml`, nie w `pubspec.yaml` ([Riverpod 1.5](../../02-riverpod/01-podstawy/05-generator.md#7-riverpod_lint)). Dopisz na końcu pliku:

```diff
     - linux/**
+
+plugins:
+  riverpod_lint: ^3.2.0
```

<details><summary>Pełne pliki po zmianach: <code>pubspec.yaml</code> i <code>analysis_options.yaml</code></summary>

```yaml
name: pulpit
description: "A new Flutter project."
publish_to: 'none'
version: 0.1.0+1

environment:
  sdk: ^3.14.2

dependencies:
  flutter:
    sdk: flutter
  flutter_riverpod: ^3.5.0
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

flutter:
  generate: true
  uses-material-design: true
```

```yaml
include: package:flutter_lints/flutter.yaml

analyzer:
  exclude:
    - build/**
    - macos/**
    - linux/**

plugins:
  riverpod_lint: ^3.2.0
```

</details>

## 3. Tłumaczenia

Utwórz w katalogu głównym projektu `l10n.yaml`. Pierwsze cztery opcje znasz z każdej poprzedniej części. Dwie ostatnie pochodzą z części 3: `preferred-supported-locales: [en]` robi z angielskiego język zapasowy dla użytkowników, których języka aplikacja nie zna ([i18n 1.1](../../03-jezyki-i-motywy/01-jezyki/01-wybor-jezyka.md#3-język-zapasowy)), a `required-resource-attributes: true` każe generatorowi odrzucić klucz bez opisu dla tłumacza ([i18n 1.7](../../03-jezyki-i-motywy/01-jezyki/07-proces.md#wymagane-metadane-required-resource-attributes)).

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
  "tytulAplikacji": "Notatnik",
  "@tytulAplikacji": {"description": "Nazwa aplikacji: tytuł paska aplikacji i okna"},
  "startPowitanie": "Projekt gotowy. Działa na macOS i na Linuksie!",
  "@startPowitanie": {"description": "Tekst pierwszego ekranu (moduł 0.2)"}
}
```

i `lib/l10n/app_en.arb`:

```json
{
  "@@locale": "en",
  "tytulAplikacji": "Notepad",
  "startPowitanie": "The project is ready. It runs on macOS and Linux!"
}
```

`tytulAplikacji` to nazwa aplikacji widoczna dla użytkownika: na pasku aplikacji, a od modułu 1.1 także w tytule okna. Klucze kolejnych modułów mają przedrostek modułu (`okno…` w 1.1, `menu…` w 1.2 i tak dalej), teksty wspólne dla wielu modułów są bez przedrostka. Wygeneruj klasy:

```console
$ flutter gen-l10n
Because l10n.yaml exists, the options defined there will be used instead.
To use the command line arguments, delete the l10n.yaml file in the Flutter project.
```

Przypomnienie: `flutter analyze` i `flutter test` nie uruchamiają generatora, więc po każdej zmianie ARB wykonaj `flutter gen-l10n` (albo `flutter pub get`).

## 4. Rama przykładów

Trzy pliki ramy są bajt w bajt takie same jak w poprzednich częściach. Przepisz je razem z komentarzami, bez linii `// plik: …` (to etykieta w tekście, nie część pliku):

- `lib/wspolne/motyw.dart`: kolor źródłowy i `motyw(Brightness)` z `ColorScheme.fromSeed`, z [Riverpod 0.2, „Motyw”](../../02-riverpod/00-start/02-projekt.md#motyw),
- `lib/wspolne/wybor_jezyka.dart`: `wybierzJezyk`, czyli pierwszy znany język użytkownika razem z regionem, z [i18n 1.1, sekcja 4](../../03-jezyki-i-motywy/01-jezyki/01-wybor-jezyka.md#4-własny-algorytm-wyboru),
- `lib/wspolne/aplikacja.dart`: `AplikacjaPrzykladu(ekran: …)` z `localeListResolutionCallback: wybierzJezyk`, publiczne `jezykUruchomienia()` i `trybMotywuUruchomienia()` oraz skrót `context.l10n`, w wersji po zmianach z tej samej sekcji i18n 1.1 (pełny plik pod diffem).

Bez pseudolokalizacji, skórek i tokenów z części 3: tu nie są potrzebne, a rama zostaje mała. Zastąp wygenerowany `lib/main.dart` ekranem startowym:

```dart
// plik: lib/main.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'wspolne/aplikacja.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
  );
}

class EkranStartowy extends StatelessWidget {
  const EkranStartowy({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.tytulAplikacji)),
      body: Center(child: Text(context.l10n.startPowitanie)),
    );
  }
}
```

## 5. Uruchamianie na macOS

Na macOS potrzebujesz Xcode (budowanie runnera w Swifcie), co sprawdza `flutter doctor`. Uruchom ekran startowy, a przykłady kolejnych modułów wskazuj opcją `-t`:

```console
$ flutter run -d macos
$ flutter run -d macos -t lib/m1_1/okno.dart
```

Bez `--dart-define` język i motyw wybiera system. Żeby je wymusić, podaj `--dart-define=JEZYK=en` albo `--dart-define=MOTYW=ciemny`, jak w poprzednich częściach. Tak wygląda ekran startowy na macOS z angielskim systemem w trybie ciemnym:

![Okno macOS z tytułem „pulpit” na pasku tytułu; w oknie pasek aplikacji „Notepad” i tekst „The project is ready. It runs on macOS and Linux!” w ciemnym motywie](img/m0_2_start_macos.png)

Zwróć uwagę na dwa tytuły. Pasek aplikacji mówi „Notepad”, bo to tekst z ARB. Pasek tytułu okna mówi „pulpit” w każdym języku, bo tytuł ustawia embedder z nazwy produktu w `Info.plist` ([moduł 0.1](01-w-pigulce.md#macos)). Zmienimy to w [module 1.1](../01-okno/01-okno.md).

Uruchomienie przez `flutter run` buduje wersję debug z hot reload. Wersję, jaką dostanie użytkownik, buduje `flutter build macos`, a wynik trafia do `build/macos/Build/Products/Release/pulpit.app`. Plik wykonywalny z tego pakietu możesz uruchomić z terminala i oglądać jego log (np. który renderer wybrał Impeller):

```console
$ flutter build macos
…
✓ Built build/macos/Build/Products/Release/pulpit.app (39.8MB)
$ build/macos/Build/Products/Release/pulpit.app/Contents/MacOS/pulpit
[IMPORTANT:flutter/shell/platform/embedder/embedder_surface_metal_impeller.mm(53)] Using the Impeller rendering backend (MetalSDF).
```

## 6. Budowanie na Linuksie

Aplikację linuksową buduje się na Linuksie. Flutter nie ma kompilacji skrośnej z macOS:

```console
$ flutter build linux
"build linux" only supported on Linux hosts.
```

Na Linuksie (np. Debian albo Ubuntu) oprócz samego Fluttera potrzebujesz kompilatora C++, narzędzi budowania i plików nagłówkowych GTK 3. `flutter doctor` sprawdza obecność `clang++`, `cmake`, `ninja` i `pkg-config` oraz bibliotek `gtk+-3.0`, `glib-2.0` i `gio-2.0` (`packages/flutter_tools/lib/src/linux/linux_doctor.dart`). W Debianie 12 instaluje je jedno polecenie:

```console
$ sudo apt-get install clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev libstdc++-12-dev
```

Potem budowanie i uruchomienie wyglądają jak na macOS:

```console
$ flutter build linux
Building Linux application...
✓ Built build/linux/arm64/release/bundle/pulpit
$ build/linux/arm64/release/bundle/pulpit
```

Katalog `arm64` dotyczy komputera z procesorem ARM, na procesorze Intel albo AMD będzie `x64`. Ten sam projekt zbudowany i uruchomiony w Debianie 12 z polskim językiem systemu (`LANG=pl_PL.UTF-8`) i prostym menedżerem okien:

![Okno Linuksa z tytułem „pulpit” na ramce; w oknie pasek aplikacji „Notatnik” i tekst „Projekt gotowy. Działa na macOS i na Linuksie!” w jasnym motywie](img/m0_2_start_linux.png)

Okno ma 1280 × 720 punktów, bo tyle ustawia `my_application.cc`, a tytuł „pulpit” pochodzi z `gtk_window_set_title` w tym samym pliku. Język aplikacja wzięła ze zmiennej `LANG`: embedder Linuksa czyta listę języków przez `g_get_language_names()` raz, przy starcie ([i18n 1.1](../../03-jezyki-i-motywy/01-jezyki/01-wybor-jezyka.md#1-skąd-aplikacja-zna-języki-użytkownika)).

> **Na desktopie:** jeśli pracujesz na macOS, a aplikacja ma działać także na Linuksie, potrzebujesz Linuksa do budowania: drugiego komputera, maszyny wirtualnej albo kontenera. Budowanie w kontenerze (Podman albo Docker) z własnym plikiem `Containerfile` pokaże [moduł 4.2](../04-dystrybucja/02-linux.md), a [moduł 4.3](../04-dystrybucja/03-ci.md) zrobi to w CI na każdej zmianie.

## 7. Pierwszy test

Szablon `--empty` nie tworzy katalogu `test/`. Utwórz go i w nim `test/m0_2/start_test.dart`. Test buduje to samo drzewo widgetów co `main` i sprawdza oba teksty w obu językach. Polski test ustawia listę języków platformy, bo testy widgetów domyślnie mówią po angielsku, i przywraca ją w `addTearDown`:

```dart
// plik: test/m0_2/start_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/main.dart';
import 'package:pulpit/wspolne/aplikacja.dart';

void main() {
  testWidgets('ekran startowy po polsku', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl', 'PL')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    expect(find.text('Notatnik'), findsOneWidget);
    expect(
      find.text('Projekt gotowy. Działa na macOS i na Linuksie!'),
      findsOneWidget,
    );
  });

  testWidgets('ekran startowy po angielsku', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    expect(find.text('Notepad'), findsOneWidget);
    expect(
      find.text('The project is ready. It runs on macOS and Linux!'),
      findsOneWidget,
    );
  });
}
```

Sprawdź analizę i uruchom testy. Opcja `-j 2` ogranicza liczbę plików testowych uruchamianych równolegle do dwóch; możesz ją pominąć:

```console
$ flutter analyze
Analyzing pulpit...
No issues found! (ran in 18.1s)
$ flutter test -j 2
00:00 +0: loading /…/pulpit/test/m0_2/start_test.dart
00:00 +0: ekran startowy po polsku
00:00 +1: ekran startowy po angielsku
00:00 +2: All tests passed!
```

Testy widgetów działają w maszynie wirtualnej Darta na twoim komputerze, bez okna i bez embeddera. Dlatego sprawdzają wszystko, co robi Dart, ale nie to, co robi runner. Zachowanie okna sprawdzisz, uruchamiając aplikację; w [module 1.1](../01-okno/01-okno.md) zobaczysz, jak w teście udawać prośby, które normalnie przychodzą od embeddera.

Projekt ma teraz taki układ (bez katalogów platform):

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
    └── start_test.dart
analysis_options.yaml
l10n.yaml
pubspec.yaml
```

Generator providerów jeszcze nie ma czego generować. Uruchomisz go (`dart run build_runner build`, opis w [Riverpod 0.2](../../02-riverpod/00-start/02-projekt.md#5-build_runner)) w module 1.1, przy pierwszym providerze.

Gdy twój kod zacznie zachowywać się inaczej niż w tekście, porównaj go z [aplikacją wzorcową](../../aplikacje-wzorcowe/README.md): to stan po całej części, z kompletem testów.

## Ćwiczenia

### Ćwiczenie 1: Tytuł po angielsku? (Przewidź wynik)

Uruchamiasz `flutter run -d macos --dart-define=JEZYK=en`. Co będzie na pasku aplikacji, a co na pasku tytułu okna? Czy na Linuksie byłoby inaczej?

<details>
<summary>Odpowiedź</summary>

Pasek aplikacji: „Notepad”, bo `JEZYK=en` wymusza angielski w `MaterialApp`. Pasek tytułu okna: „pulpit” na obu platformach. Na macOS tytuł ustawia `FlutterAppDelegate` z `CFBundleName` (`PRODUCT_NAME` z `AppInfo.xcconfig`), na Linuksie `gtk_window_set_title(window, "pulpit")` w `my_application.cc`. `onGenerateTitle` wysyła wiadomość, której żaden z tych embedderów nie obsługuje.

</details>

### Ćwiczenie 2: Gdzie zbudować paczkę dla Linuksa? (Pytanie)

Pracujesz na MacBooku z procesorem Apple, a aplikację mają dostać użytkownicy Linuksa na zwykłych pecetach z procesorem Intel. Czego potrzebujesz, żeby zbudować dla nich `bundle/`? Czy wystarczy kontener z Linuksem uruchomiony na Macu?

<details>
<summary>Odpowiedź</summary>

Linuksa, bo `flutter build linux` działa tylko na Linuksie, i to dla architektury x86_64, bo bundle zawiera kod maszynowy (runner, `libapp.so`, `libflutter_linux_gtk.so`). Kontener z obrazem dla arm64 na Macu z procesorem Apple zbuduje bundle `arm64`, który na pececie z procesorem Intel nie ruszy. Potrzebny jest obraz x86_64 (Podman i Docker uruchomią go na Macu w emulacji, wolno) albo komputer lub maszyna CI z Linuksem x86_64. Oba warianty pokażą moduły [4.2](../04-dystrybucja/02-linux.md) i [4.3](../04-dystrybucja/03-ci.md).

</details>

### Ćwiczenie 3: Ekran Retina (Zadanie)

Na ekranie Retina jeden punkt logiczny to dwa piksele w każdą stronę. Napisz test `test/m0_2/cwiczenia_test.dart`, który ustawia widok testowy na 1600 × 1200 pikseli fizycznych przy współczynniku 2 i sprawdza, że `EkranStartowy` widzi obszar 800 × 600 punktów. Wskazówka: `tester.view.physicalSize`, `tester.view.devicePixelRatio`, `tester.view.reset` i `MediaQuery.sizeOf`.

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: test/m0_2/cwiczenia_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/main.dart';
import 'package:pulpit/wspolne/aplikacja.dart';

void main() {
  testWidgets('ekran Retina: 1600 × 1200 pikseli to 800 × 600 punktów', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    final kontekst = tester.element(find.byType(EkranStartowy));
    expect(MediaQuery.sizeOf(kontekst), const Size(800, 600));
    expect(MediaQuery.devicePixelRatioOf(kontekst), 2);
  });
}
```

Flutter liczy układ w punktach logicznych, a piksele fizyczne to sprawa silnika. Dlatego ten sam kod wygląda tak samo na ekranie Retina i na zwykłym monitorze, tylko ostrzej. Rozmiary okna w kodzie natywnym (Swift, GTK) też podaje się w punktach, o czym przekonasz się w module 1.1. `addTearDown(tester.view.reset)` przywraca widok testowy po teście, jak `clearLocalesTestValue` dla języków.

</details>

## Ściągawka

| Zadanie | Polecenie / plik |
|---|---|
| nowy projekt | `flutter create --empty --platforms macos,linux --org pl.tutorial pulpit` |
| pakiety | `flutter pub add flutter_riverpod riverpod_annotation intl shared_preferences`, potem `flutter pub add dev:build_runner dev:riverpod_generator` |
| tłumaczenia | `generate: true`, `l10n.yaml`, `lib/l10n/app_pl.arb` (szablon) i `app_en.arb`; po zmianie ARB `flutter gen-l10n` |
| rama przykładów | `lib/wspolne/{motyw,wybor_jezyka,aplikacja}.dart` jak w poprzednich częściach |
| uruchomienie | `flutter run -d macos [-t lib/mX_Y/plik.dart]`, na Linuksie `-d linux` |
| wersja release | `flutter build macos` → `build/macos/Build/Products/Release/pulpit.app` |
| Linux | `flutter build linux` tylko na Linuksie → `build/linux/<arch>/release/bundle/` |
| pakiety systemowe Linuksa | `clang cmake ninja-build pkg-config libgtk-3-dev` (+ `liblzma-dev libstdc++-12-dev`) |
| kod natywny | `macos/Runner/`, `linux/runner/` – twój; `macos/Flutter/`, `linux/flutter/` – generowany |
| kontrola | `flutter analyze` → `No issues found!`, `flutter test -j 2` |

## Podsumowanie

1. Projekt `pulpit` powstaje z szablonu `--empty` tylko dla macOS i Linuksa, z identyfikatorem `pl.tutorial.pulpit`, z tymi samymi pakietami co projekt z części 3.
2. Rama przykładów (`motyw.dart`, `wybor_jezyka.dart`, `aplikacja.dart`) jest identyczna jak w poprzednich częściach. Nowe w tej części będą zmiany w runnerach, zawsze jako diff z pełnym plikiem pod nim.
3. Na macOS uruchamiasz przez `flutter run -d macos`, a wersję dla użytkownika daje `flutter build macos`. Tytuł okna pochodzi z projektu natywnego, nie z ARB.
4. Aplikację linuksową buduje się tylko na Linuksie, z `clang`, `cmake`, `ninja`, `pkg-config` i nagłówkami GTK 3. Wynik to katalog `bundle/` dla jednej architektury.
5. Testy widgetów sprawdzają kod Darta bez okna i bez embeddera. Testy polskich tekstów ustawiają język przez `localesTestValue`.

<!-- nawigacja -->

---

**Poprzedni moduł:** [0.1 Aplikacja desktopowa Fluttera w pigułce](01-w-pigulce.md) · **Następny moduł:** [1.1 Okno](../01-okno/01-okno.md) · [Spis treści](../../README.md#część-4-flutter-na-desktopie-macos-i-linux)
