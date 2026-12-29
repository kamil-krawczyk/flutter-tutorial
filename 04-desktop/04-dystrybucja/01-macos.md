---
id: "4.1"
title: "Dystrybucja na macOS"
difficulty: "advanced"
section: "04-dystrybucja"
prerequisites:
  - "Pliki"
  - "FFI i biblioteka C"
---

# 4.1 Dystrybucja na macOS

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** [Pliki](../02-dane/01-pliki.md) (piaskownica i pliki `.entitlements`), [Zasobnik i okna](../02-dane/03-zasobnik-okna.md) (`AppDelegate`), [FFI i biblioteka C](../03-natywne/02-ffi.md) (framework z haka w `Contents/Frameworks`)
- **Cele nauki:**
  1. Zbudować wersję release, wiedzieć, co jest w `pulpit.app` i co decyduje o jego rozmiarze, oraz wybrać między paczką uniwersalną a tylko dla Apple Silicon
  2. Ustawić nazwę, identyfikator, wersję, kategorię i ikonę aplikacji oraz prześledzić, skąd każda z nich trafia do `Info.plist`
  3. Czytać podpis kodu (`codesign`), rozumieć podpis ad hoc, uprawnienia w buildzie release i skutki hardened runtime
  4. Spakować aplikację do `.dmg`, sprawdzić ją narzędziami Gatekeepera i wiedzieć, jak wygląda podpis Developer ID z notaryzacją

---

Notatnik działa, ale na razie tylko na komputerze, na którym go zbudowano. Gdy wyślesz `pulpit.app` komuś innemu, zadziałają zabezpieczenia macOS: aplikacja pobrana z internetu przechodzi przez Gatekeepera, a ten wpuszcza bez pytań tylko kod podpisany certyfikatem Developer ID i sprawdzony przez Apple (notaryzacja). Do tego dochodzą sprawy, które przy `flutter run` nie miały znaczenia: numer wersji, ikona, nazwa w Finderze i rozmiar paczki.

Uruchomienie paczki na własnym komputerze to słaby sprawdzian. Plik zbudowany lokalnie nie ma atrybutu kwarantanny, więc Gatekeeper go nie ocenia i wszystko wygląda dobrze. Ten sam plik pobrany przez odbiorcę z internetu ten atrybut dostaje i bez podpisu Developer ID oraz notaryzacji zostaje zatrzymany.

W tym module przygotujesz notatnik do wydania: zbudujesz wersję release, nadasz jej wersję i ikonę, obejrzysz podpis, spakujesz ją do obrazu dysku `.dmg` i sprawdzisz, co o niej powie Gatekeeper. Podpis Developer ID i notaryzacja wymagają płatnego członkostwa w Apple Developer Program. W tej części z niego nie korzystamy, więc te kroki są opisane według dokumentacji Apple i wyraźnie tak oznaczone. Pozostałe kroki uruchomisz u siebie bez konta.

## 1. Build release i zawartość paczki

Wersję do wydania buduje `flutter build macos`. Tryb release jest domyślny, więc `--release` można pominąć. Bez `-t` narzędzie zbudowałoby `lib/main.dart`, czyli ekran startowy z modułu 0.2. Pełny notatnik to przykład z modułu 3.2:

```console
$ flutter build macos -t lib/m3_2/notatnik_z_ffi.dart
Building macOS application...
Xcode 27 no longer requires macOS binaries to support the x86_64 architecture. To build ARM-only macOS apps now, run: "flutter config --enable-macos-arm64-only". This will become the default behavior in a future Flutter release.
✓ Built build/macos/Build/Products/Release/pulpit.app (49.6MB)
```

Prawie 50 MB za notatnik to sporo. Co zajmuje miejsce, pokazuje `du`:

```console
$ cd build/macos/Build/Products/Release
$ du -sh pulpit.app/Contents/MacOS pulpit.app/Contents/Resources pulpit.app/Contents/Frameworks/*
1.1M	pulpit.app/Contents/MacOS
216K	pulpit.app/Contents/Resources
 14M	pulpit.app/Contents/Frameworks/App.framework
 30M	pulpit.app/Contents/Frameworks/FlutterMacOS.framework
2.2M	pulpit.app/Contents/Frameworks/cnativeapi.framework
368K	pulpit.app/Contents/Frameworks/objective_c.framework
108K	pulpit.app/Contents/Frameworks/statystyki.framework
```

- **`FlutterMacOS.framework` (30 MB)** to silnik Fluttera z embedderem macOS. Jest taki sam w każdej aplikacji Fluttera, więc to stały koszt.
- **`App.framework` (14 MB)** to twój kod Darta skompilowany AOT do kodu maszynowego (plik `App`) i zasoby z `flutter_assets`. Zasoby są tu drobne: czcionka ikon Material ma 4 KB, bo `flutter build` wycina z niej nieużywane znaki (`TREE_SHAKE_ICONS=true` w wygenerowanej konfiguracji), a `NOTICES.Z` ze spakowanymi licencjami wszystkich pakietów ma 112 KB.
- **`cnativeapi`, `objective_c`, `statystyki`** to biblioteki natywne z haków budowania: `window_manager` i `tray_manager` (moduły 1.1 i 2.3), `path_provider` (moduł 2.2) i twoja biblioteka C (moduł 3.2).
- **`MacOS/pulpit` (1,1 MB)** to runner w Swifcie razem z wtyczkami Swift (`file_selector`, `desktop_drop`, `shared_preferences`): są wkompilowane w ten plik, a w `Resources` zostają po nich tylko małe paczki zasobów z deklaracjami prywatności (`PrivacyInfo.xcprivacy`).

Dlaczego tyle? Każdy plik wykonywalny w paczce zawiera kod dla dwóch procesorów:

```console
$ lipo -detailed_info pulpit.app/Contents/Frameworks/App.framework/App | grep -E "^architecture|size"
architecture x86_64
    size 7307024
architecture arm64
    size 7059344
```

To **paczka uniwersalna**: ta sama aplikacja działa na Macach z procesorem Intel (`x86_64`) i Apple Silicon (`arm64`). Ostrzeżenie przy budowaniu przypomina, że od Xcode 27 nie jest to już wymagane. Flutter 3.50 decyduje o tym w `build_macos.dart`: build debug ma architekturę komputera, a release jest uniwersalny, chyba że włączysz funkcję `macos-arm64-only`:

```dart zrodlo
    // Release builds default to universal binary unless isMacOSArm64OnlyEnabled is set.
    destination = XcodeSdk.MacOSX.genericPlatform;
    archs = featureFlags.isMacOSArm64OnlyEnabled ? 'arm64' : null;
```

Z tą funkcją `xcodebuild` dostaje `ARCHS=arm64` i paczka chudnie mniej więcej o połowę (ćwiczenie 2). Ceną jest utrata użytkowników Maców z procesorem Intel: projekt ma `MACOSX_DEPLOYMENT_TARGET = 12.0`, a macOS 12 działa też na takich komputerach. Notatnik zostaje uniwersalny.

## 2. Nazwa, identyfikator i wersja

### Skąd bierze się `Info.plist`

`Info.plist` gotowej aplikacji opisuje ją systemowi: nazwę, identyfikator, wersję, minimalny macOS. Plik w projekcie, `macos/Runner/Info.plist`, prawie nie ma w sobie wartości, tylko zmienne Xcode w postaci `$(NAZWA)`:

```xml nocheck
	<key>CFBundleIdentifier</key>
	<string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>$(PRODUCT_NAME)</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>$(FLUTTER_BUILD_NAME)</string>
	<key>CFBundleVersion</key>
	<string>$(FLUTTER_BUILD_NUMBER)</string>
```

Xcode podstawia je przy budowaniu z dwóch miejsc. Nazwa, identyfikator i prawa autorskie pochodzą z `macos/Runner/Configs/AppInfo.xcconfig`, pliku, który `flutter create` przygotował do tego celu:

```text
// The application's name. By default this is also the title of the Flutter window.
PRODUCT_NAME = pulpit

// The application's bundle identifier
PRODUCT_BUNDLE_IDENTIFIER = pl.tutorial.pulpit

// The copyright displayed in application information
PRODUCT_COPYRIGHT = Copyright © 2026 pl.tutorial. All rights reserved.
```

Wersję podaje Flutter. Przy każdym `flutter build` i `flutter run` narzędzie zapisuje plik `macos/Flutter/ephemeral/Flutter-Generated.xcconfig` (nie edytuj go i nie dodawaj do repozytorium), a w nim m.in. `FLUTTER_BUILD_NAME` i `FLUTTER_BUILD_NUMBER`. Cały łańcuch wygląda tak:

| Klucz w gotowym `Info.plist` | Zmienna | Skąd |
|---|---|---|
| `CFBundleName` | `PRODUCT_NAME` | `AppInfo.xcconfig` |
| `CFBundleIdentifier` | `PRODUCT_BUNDLE_IDENTIFIER` | `AppInfo.xcconfig` |
| `NSHumanReadableCopyright` | `PRODUCT_COPYRIGHT` | `AppInfo.xcconfig` |
| `CFBundleShortVersionString` | `FLUTTER_BUILD_NAME` | `version` z `pubspec.yaml` przed `+` albo `--build-name` |
| `CFBundleVersion` | `FLUTTER_BUILD_NUMBER` | `version` po `+` albo `--build-number` |
| `LSMinimumSystemVersion` | `MACOSX_DEPLOYMENT_TARGET` | `project.pbxproj` (12.0) |

Każda z tych wartości ma swoje konsekwencje:

- **Identyfikator** `pl.tutorial.pulpit` to tożsamość aplikacji dla systemu. Od niego zależy katalog piaskownicy `~/Library/Containers/pl.tutorial.pulpit`, w którym leżą preferencje, sesja i zakładki z modułów 2.2 i 3.1. Zmiana identyfikatora po wydaniu oznacza dla użytkownika nową aplikację bez danych. Ustal go raz, w odwrotnej notacji domenowej, z domeną, którą kontrolujesz.
- **Nazwa** `PRODUCT_NAME` to nazwa paczki `pulpit.app`, pliku wykonywalnego i, jak pokazał moduł [0.1](../00-start/01-w-pigulce.md#macos), menu aplikacji i tytułu okna, zanim Dart ustawi własny. W tutorialu zostaje `pulpit`, bo do tej nazwy odwołują się polecenia w kolejnych modułach. We własnej aplikacji wpisz tu nazwę, którą ma widzieć użytkownik.
- **Prawa autorskie** to według komentarza w szablonie tekst pokazywany w informacjach o aplikacji. Szablon składa go z `--org` z `flutter create`; popraw go na prawdziwego autora.

### Wersja: `pubspec.yaml`, `--build-name`, `--build-number`

macOS rozróżnia dwa numery. `CFBundleShortVersionString` to wersja dla ludzi, np. `1.0.0`. `CFBundleVersion` to numer kompilacji, który ma rosnąć z każdym wydaniem; po nim system i narzędzia aktualizacji porównują kolejne wersje. Flutter bierze oba z pola `version` w `pubspec.yaml`: część przed `+` to nazwa wersji, część po `+` to numer. Pierwsze wydanie notatnika dostaje wersję 1.0.0:

```diff
 name: pulpit
 description: "A new Flutter project."
 publish_to: 'none'
-version: 0.1.0+1
+version: 1.0.0+1
 
 environment:
   sdk: ^3.14.2
```

Po buildzie gotowy plik wygląda tak (`plutil -p` wypisuje plist w czytelnej postaci; `…` zastępuje klucze, które dopisuje Xcode):

```console
$ plutil -p build/macos/Build/Products/Release/pulpit.app/Contents/Info.plist
{
  …
  "CFBundleIconFile" => "AppIcon"
  "CFBundleIconName" => "AppIcon"
  "CFBundleIdentifier" => "pl.tutorial.pulpit"
  …
  "CFBundleName" => "pulpit"
  "CFBundlePackageType" => "APPL"
  "CFBundleShortVersionString" => "1.0.0"
  …
  "CFBundleVersion" => "1"
  …
  "LSApplicationCategoryType" => "public.app-category.productivity"
  "LSMinimumSystemVersion" => "12.0"
  "NSHumanReadableCopyright" => "Copyright © 2026 pl.tutorial. All rights reserved."
  …
}
```

W skrypcie wydania wygodniej nadpisać wersję z wiersza poleceń niż edytować `pubspec.yaml`:

```console
$ flutter build macos -t lib/m3_2/notatnik_z_ffi.dart --build-name 1.0.1 --build-number 2
$ plutil -p build/macos/Build/Products/Release/pulpit.app/Contents/Info.plist | grep -E "Short|CFBundleVersion\""
  "CFBundleShortVersionString" => "1.0.1"
  "CFBundleVersion" => "2"
$ grep -E "^FLUTTER_BUILD_(NAME|NUMBER)" macos/Flutter/ephemeral/Flutter-Generated.xcconfig
FLUTTER_BUILD_NAME=1.0.1
FLUTTER_BUILD_NUMBER=2
```

Apple dopuszcza w obu kluczach tylko cyfry i kropki. Flutter pilnuje tego sam (`validatedBuildNameForPlatform` w `build_info.dart`): usuwa inne znaki i dopełnia nazwę wersji do trzech części. Co z tego wynika dla wersji typu `2.0.0-beta.1`, sprawdzisz w ćwiczeniu 1.

### Wersja w Darcie

Numer wersji przydaje się też w samej aplikacji: w oknie „O programie”, w raporcie błędu, w nagłówku żądania do serwera. Flutter 3.50 wkompilowuje go w kod Darta. Te same wartości narzędzie przekazuje jako `--dart-define`, a biblioteka `services` udostępnia je jako stałe (`services/app_version.dart`):

```dart zrodlo
const String? appBuildName = bool.hasEnvironment('FLUTTER_BUILD_NAME')
    ? String.fromEnvironment('FLUTTER_BUILD_NAME')
    : null;
```

Obok jest `appBuildNumber` dla `FLUTTER_BUILD_NUMBER`. Obie stałe są `null`, gdy `pubspec.yaml` nie ma wersji i nie podano jej w poleceniu. Nie potrzeba do tego pakietu w rodzaju `package_info_plus` ani kanału do Swifta: wartość jest w skompilowanym kodzie, więc zawsze opisuje kod, który właśnie działa.

Menu notatnika z modułu 1.2 ma pozycję „O programie” z `showAboutDialog`, ale bez wersji. Dopisz w `lib/m1_2/menu.dart` funkcję, która składa wersję tak jak systemowe okna macOS, „1.0.0 (7)”, i przekaż jej wynik do okna:

```diff
 bool menuNatywne() =>
     defaultTargetPlatform == TargetPlatform.macOS &&
     !const bool.fromEnvironment('MENU_W_OKNIE');
+
+/// Wersja do okna „O programie”, np. „1.0.0 (7)”: nazwa i numer wersji
+/// z pubspec.yaml albo z --build-name i --build-number (moduł 4.1).
+String? wersjaAplikacji() => switch ((appBuildName, appBuildNumber)) {
+  (final String nazwa, final String numer) => '$nazwa ($numer)',
+  (final String nazwa, null) => nazwa,
+  _ => null,
+};
 
 /// Polecenia plików (moduł 2.1): Otwórz…, Otwórz ostatnie, Zapisz jako…
 /// i „Zapisz” do pliku zamiast zapisu w pamięci.
 …
                 onSelected: () => showAboutDialog(
                   context: context,
                   applicationName: l10n.tytulAplikacji,
+                  applicationVersion: wersjaAplikacji(),
                 ),
               ),
               const PlatformMenuItemGroup(
```

Wzorzec `switch` na rekordzie `(appBuildName, appBuildNumber)` obsługuje trzy przypadki: są oba numery, jest tylko nazwa, nie ma nic (wtedy okno nie pokazuje wersji). Zmiana dotyczy wszystkich przykładów z menu natywnym. Tekstów do tłumaczenia tu nie ma: liczby i nawiasy wyglądają tak samo w każdym języku.

Tak wygląda okno z notatnika zbudowanego z `--build-name 1.0.1 --build-number 2`. Przycisk „Wyświetl licencje” otwiera `LicensePage` z licencjami wszystkich pakietów, czyli treścią `NOTICES.Z` z paczki. Gdy rozprowadzasz aplikację, masz obowiązek udostępnić te licencje, i Flutter robi to za ciebie.

![Okno „O programie” notatnika: nazwa „Notatnik”, wersja „1.0.1 (2)” oraz przyciski „Wyświetl licencje” i „Zamknij”](img/m4_1_o_programie.png)

Wersję możesz też sprawdzić testem. Porównuje on stałe z `services` z polem `version` w `pubspec.yaml`; `flutter test` przekazuje je tak samo jak `flutter build`:

```dart nocheck
  test('wersja wkompilowana w aplikację to version z pubspec.yaml', () {
    final linia = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version: '));

    expect('$appBuildName+$appBuildNumber', linia.substring(9));
    expect(wersjaAplikacji(), '$appBuildName ($appBuildNumber)');
  });
```

Pełny plik testu jest w następnym podrozdziale.

### Kategoria

Ostatni klucz, którego szablon nie ma, to kategoria. `LSApplicationCategoryType` to według dokumentacji Apple „kategoria, która najlepiej opisuje aplikację w App Store”, wybierana z listy identyfikatorów `public.app-category.*`. Wymaga jej Mac App Store; poza sklepem nie zmienia działania aplikacji, ale opisuje ją systemowi. Notatnik to narzędzie do pracy, czyli `productivity`. Dopisz ją do `macos/Runner/Info.plist`:

```diff
 	<string>$(FLUTTER_BUILD_NAME)</string>
 	<key>CFBundleVersion</key>
 	<string>$(FLUTTER_BUILD_NUMBER)</string>
+	<key>LSApplicationCategoryType</key>
+	<string>public.app-category.productivity</string>
 	<key>LSMinimumSystemVersion</key>
 	<string>$(MACOSX_DEPLOYMENT_TARGET)</string>
 	<key>NSHumanReadableCopyright</key>
```

## 3. Ikona aplikacji

### `AppIcon.appiconset`

Ikona to część projektu Xcode, nie zasób Fluttera z `pubspec.yaml`. Leży w katalogu zasobów `macos/Runner/Assets.xcassets/AppIcon.appiconset`: siedem plików PNG i opis `Contents.json`, który przypisuje je do rozmiarów. Rozmiar podany jest w punktach, a skala mówi, ile pikseli przypada na punkt; ekran Retina używa skali 2x. Ten sam plik może więc obsłużyć dwa miejsca, np. `app_icon_32.png` to 16×16 punktów przy 2x i 32×32 przy 1x:

| Plik | Piksele | Użyty jako |
|---|---|---|
| `app_icon_16.png` | 16×16 | 16 pt @1x |
| `app_icon_32.png` | 32×32 | 16 pt @2x, 32 pt @1x |
| `app_icon_64.png` | 64×64 | 32 pt @2x |
| `app_icon_128.png` | 128×128 | 128 pt @1x |
| `app_icon_256.png` | 256×256 | 128 pt @2x, 256 pt @1x |
| `app_icon_512.png` | 512×512 | 256 pt @2x, 512 pt @1x |
| `app_icon_1024.png` | 1024×1024 | 512 pt @2x |

Zmianę ikony najłatwiej zrobić, zostawiając nazwy plików: wtedy `Contents.json` się nie zmienia. Przygotuj jeden obraz 1024×1024 z przezroczystym tłem, a mniejsze wersje zrób z niego narzędziem `sips`, które jest w każdym macOS. Notatnik dostaje prostą ikonę: białą kartkę z liniami na niebieskim kwadracie z zaokrąglonymi rogami w kolorze z motywu. Obraz źródłowy możesz pobrać: [m4_1_ikona_1024.png](img/m4_1_ikona_1024.png). Kwadrat ma 824×824 pikseli, a wokół niego jest przezroczysty margines, w którym mieści się cień, podobnie jak w ikonie Fluttera z szablonu.

![Ikona notatnika: biała kartka z czterema liniami na niebieskim kwadracie z zaokrąglonymi rogami](img/m4_1_ikona.png)

```console
$ cd macos/Runner/Assets.xcassets/AppIcon.appiconset
$ for n in 16 32 64 128 256 512 1024; do sips -z $n $n ~/Downloads/m4_1_ikona_1024.png --out app_icon_$n.png; done
…
$ cd -
```

`sips -z wysokość szerokość` skaluje obraz i zapisuje wynik pod nową nazwą. Mniejsze rozmiary zrobione automatycznie wystarczą dla prostej ikony. Gdy ikona ma drobne szczegóły, w 16×16 i 32×32 zlewają się w plamę; wtedy rysuje się te rozmiary osobno, uproszczone.

### Co robi z tym Xcode

Przy buildzie Xcode (narzędzie `actool`) kompiluje katalog zasobów do dwóch plików w `Contents/Resources` i dopisuje do `Info.plist` klucze `CFBundleIconFile` i `CFBundleIconName` (oba `AppIcon`, widać je w wyniku `plutil` wyżej). `Assets.car` (104 KB) zawiera wszystkie rozmiary, a `AppIcon.icns` (20 KB) tylko małe. Plik `.icns` rozpakuje ci `iconutil`, to samo narzędzie, którym można z katalogu `.iconset` zrobić `.icns` dla starszych projektów:

```console
$ iconutil -c iconset build/macos/Build/Products/Release/pulpit.app/Contents/Resources/AppIcon.icns -o /tmp/AppIcon.iconset
$ find /tmp/AppIcon.iconset -type f | sort
/tmp/AppIcon.iconset/icon_128x128.png
/tmp/AppIcon.iconset/icon_128x128@2x.png
/tmp/AppIcon.iconset/icon_16x16.png
/tmp/AppIcon.iconset/icon_16x16@2x.png
$ xcrun assetutil --info build/macos/Build/Products/Release/pulpit.app/Contents/Resources/Assets.car | grep -c '"Icon Image"'
10
```

Dziesięć obrazów w `Assets.car` to dziesięć pozycji z `Contents.json`. Plik o złym rozmiarze, np. po pomyłce w pętli `sips`, łatwo przeoczyć, dlatego drugi test czyta wymiary każdego PNG z jego nagłówka (bajty 16–23 to szerokość i wysokość w nagłówku `IHDR`) i porównuje je z `Contents.json`:

```dart
// plik: test/m4_1/wydanie_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulpit/m1_2/menu.dart';

const katalogIkony = 'macos/Runner/Assets.xcassets/AppIcon.appiconset';

/// Szerokość i wysokość obrazu PNG, zapisane w nagłówku IHDR
/// (bajty 16–23 pliku, liczby big-endian).
(int, int) rozmiarPng(File plik) {
  final dane = ByteData.sublistView(plik.readAsBytesSync());
  return (dane.getUint32(16), dane.getUint32(20));
}

void main() {
  test('wersja wkompilowana w aplikację to version z pubspec.yaml', () {
    final linia = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version: '));

    expect('$appBuildName+$appBuildNumber', linia.substring(9));
    expect(wersjaAplikacji(), '$appBuildName ($appBuildNumber)');
  });

  test('każdy obraz ikony ma rozmiar size × scale z Contents.json', () {
    final opis = jsonDecode(
      File('$katalogIkony/Contents.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final obrazy = (opis['images']! as List).cast<Map<String, Object?>>();

    expect(obrazy, hasLength(10));
    for (final obraz in obrazy) {
      final punkty = int.parse((obraz['size']! as String).split('x').first);
      final skala = int.parse((obraz['scale']! as String).replaceAll('x', ''));
      final plik = File('$katalogIkony/${obraz['filename']}');
      final bok = punkty * skala;

      expect(rozmiarPng(plik), (bok, bok), reason: '$obraz');
    }
  });
}
```

```console
$ flutter test -j 2 test/m4_1
00:00 +2: All tests passed!
```

## 4. Podpis kodu

### Ad hoc: podpis bez tożsamości

Każdy kod wykonywalny na Macu z Apple Silicon musi być podpisany, inaczej jądro go zabije. Łatwo to sprawdzić na kopii paczki z usuniętym podpisem:

```console
$ ditto build/macos/Build/Products/Release/pulpit.app /tmp/bez_podpisu.app
$ codesign --remove-signature /tmp/bez_podpisu.app/Contents/MacOS/pulpit
$ codesign -dv /tmp/bez_podpisu.app
/tmp/bez_podpisu.app: code object is not signed at all
$ /tmp/bez_podpisu.app/Contents/MacOS/pulpit; echo "kod wyjścia: $?"
kod wyjścia: 137
```

Kod 137 to 128 + 9, czyli zabicie sygnałem `SIGKILL` (9); `bash` zgłasza to jako `Killed: 9`. Mimo to `flutter build` nie potrzebował od ciebie żadnego certyfikatu. Projekt z `flutter create` ma w `macos/Runner.xcodeproj/project.pbxproj` ustawienie `CODE_SIGN_IDENTITY = "-"`, które Xcode nazywa „Sign to Run Locally”. Myślnik oznacza **podpis ad hoc**: `codesign` liczy skróty wszystkich stron kodu i plików paczki i zapisuje je w podpisie, ale nie dołącza certyfikatu. Taki podpis mówi „ten kod się nie zmienił”, ale nie mówi, kto go zrobił.

`codesign -dv` pokazuje szczegóły; `--verbose=4` dorzuca wszystko, co narzędzie wie:

```console
$ codesign -dv --verbose=4 build/macos/Build/Products/Release/pulpit.app
Executable=…/pulpit.app/Contents/MacOS/pulpit
Identifier=pl.tutorial.pulpit
Format=app bundle with Mach-O universal (x86_64 arm64)
CodeDirectory v=20400 size=1419 flags=0x2(adhoc) hashes=34+7 location=embedded
VersionPlatform=1
VersionMin=786432
VersionSDK=1770240
Hash type=sha256 size=32
…
CDHash=8169c9eff0455a7035c2426370bee90dbd991c73
Signature=adhoc
Info.plist entries=26
TeamIdentifier=not set
Sealed Resources version=2 rules=13 files=14
Internal requirements count=0 size=12
…
```

Co tu jest ważne:

- **`Identifier`** to identyfikator z `Info.plist`.
- **`flags=0x2(adhoc)`** i **`Signature=adhoc`**: podpis bez certyfikatu. Przy podpisie Developer ID zobaczysz tu łańcuch `Authority=…` i datę `Timestamp=…`.
- **`TeamIdentifier=not set`**: brak zespołu Apple Developer. Ma to skutki przy hardened runtime, o którym niżej.
- **`VersionMin=786432`** to `0x0C0000`, czyli minimalny macOS 12.0, a **`VersionSDK=1770240`** (`0x1B0300`) to SDK 27.3, z którym zbudowano aplikację.
- **`CDHash`** to skrót całego katalogu kodu. Zmiana choćby jednego bajtu w pliku wykonywalnym albo w zasobie z `Sealed Resources` daje inny skrót i nieważny podpis.
- **`Sealed Resources … files=14`**: podpis obejmuje też pliki spoza kodu, np. `Info.plist`, `Assets.car`, `MainMenu.nib`. Dlatego nie wolno niczego dopisywać do paczki po podpisaniu.

Frameworki w `Contents/Frameworks` mają własne podpisy (moduł 3.2 pokazał podpis `statystyki.framework`). Podpis aplikacji przechowuje ich skróty, więc całość sprawdza się jednym poleceniem:

```console
$ codesign --verify --deep --strict --verbose=2 build/macos/Build/Products/Release/pulpit.app
--prepared:…/pulpit.app/Contents/Frameworks/objective_c.framework/Versions/Current/.
--validated:…/pulpit.app/Contents/Frameworks/objective_c.framework/Versions/Current/.
…
--validated:…/pulpit.app/Contents/Frameworks/App.framework/Versions/Current/.
…/pulpit.app: valid on disk
…/pulpit.app: satisfies its Designated Requirement
```

`--strict` zaostrza sprawdzanie do poziomu, którego wymaga notaryzacja. Przy kopiowaniu paczki używaj `ditto` albo `cp -R`: frameworki zawierają dowiązania symboliczne (`Versions/Current`), a narzędzie, które zamieni je na kopie plików, unieważni podpis.

### Uprawnienia w buildzie release

Moduł 2.1 pokazał, że Release podpisuje się plikiem `Release.entitlements`. W pełnym wyniku jest jednak jeden klucz więcej, niż w nim zapisano:

```console
$ codesign -d --entitlements - build/macos/Build/Products/Release/pulpit.app
…
[Dict]
	[Key] com.apple.security.app-sandbox
	[Value]
		[Bool] true
	[Key] com.apple.security.files.user-selected.read-write
	[Value]
		[Bool] true
	[Key] com.apple.security.get-task-allow
	[Value]
		[Bool] true
```

`com.apple.security.get-task-allow` pozwala debugerowi podłączyć się do procesu. Dodaje go sam Xcode: dokumentacja Apple („Resolving common notarization issues”) wyjaśnia, że nowe projekty mają `CODE_SIGN_INJECT_BASE_ENTITLEMENTS = YES` i że Xcode usuwa ten klucz dopiero przy eksporcie archiwum do dystrybucji. Na twoim Macu to nie przeszkadza. W wydaniu jest to luka (inny proces mógłby wstrzyknąć kod), a notaryzacja odrzuca taką aplikację komunikatem „The executable requests the com.apple.security.get-task-allow entitlement.”. Paczka z `flutter build macos` nadaje się więc do testów, ale nie do wydania. Do wydania podpisuje się ją jeszcze raz, z jawnie podanym plikiem uprawnień (sekcja 7).

### Hardened runtime

Notaryzacja wymaga też **hardened runtime**: opcji podpisu `--options runtime`, która włącza w procesie dodatkowe ograniczenia. Strona podręcznika `codesign` wymienia je tak: wymuszanie podpisu kodu w czasie działania, sprawdzanie bibliotek (*library validation*), ograniczenia debugowania i wstrzykiwania kodu. Wyjątki włącza się uprawnieniami `com.apple.security.cs.*`, np. `allow-jit`, które `DebugProfile.entitlements` ma dla kompilatora JIT Darta w trybie debug. Wersja release wykonuje kod AOT, więc JIT nie potrzebuje.

Czy notatnik zadziała z tymi ograniczeniami? Podpisz kopię jeszcze raz, ad hoc, z hardened runtime. Podpisuje się od środka: najpierw każdy framework, potem aplikację, z plikiem uprawnień Release:

```console
$ ditto build/macos/Build/Products/Release/pulpit.app /tmp/runtime.app
$ for f in /tmp/runtime.app/Contents/Frameworks/*.framework; do codesign --force --options runtime --sign - "$f"; done
/tmp/runtime.app/Contents/Frameworks/App.framework: replacing existing signature
/tmp/runtime.app/Contents/Frameworks/FlutterMacOS.framework: replacing existing signature
/tmp/runtime.app/Contents/Frameworks/cnativeapi.framework: replacing existing signature
/tmp/runtime.app/Contents/Frameworks/objective_c.framework: replacing existing signature
/tmp/runtime.app/Contents/Frameworks/statystyki.framework: replacing existing signature
$ codesign --force --options runtime --sign - --entitlements macos/Runner/Release.entitlements /tmp/runtime.app
/tmp/runtime.app: replacing existing signature
$ codesign -dv /tmp/runtime.app 2>&1 | grep flags
CodeDirectory v=20500 size=1427 flags=0x10002(adhoc,runtime) hashes=34+7 location=embedded
$ /tmp/runtime.app/Contents/MacOS/pulpit
dyld[41268]: Library not loaded: @rpath/FlutterMacOS.framework/Versions/A/FlutterMacOS
  Referenced from: <8A17C95F-…> /tmp/runtime.app/Contents/MacOS/pulpit
  Reason: tried: … (code signature in <…> '/tmp/runtime.app/Contents/Frameworks/FlutterMacOS.framework/Versions/A/FlutterMacOS' not valid for use in process: mapping process and mapped file (non-platform) have different Team IDs), …
```

Flaga `runtime` jest w podpisie, a `get-task-allow` zniknął, bo tym razem uprawnienia pochodzą tylko z podanego pliku. Ale aplikacja nie startuje. To *library validation*: proces z hardened runtime ładuje tylko biblioteki podpisane przez Apple albo przez ten sam zespół (Team ID) co on sam. Podpis ad hoc nie ma zespołu, więc żaden framework, nawet `FlutterMacOS`, nie przechodzi sprawdzenia. Przy podpisie Developer ID wszystkie frameworki dostają ten sam zespół co aplikacja i problem znika.

> **Pułapka:** hardened runtime kusi, żeby włączyć go w projekcie, dopisując `ENABLE_HARDENED_RUNTIME = YES` do konfiguracji Release w `project.pbxproj`. `flutter build macos` przejdzie wtedy bez błędów, aplikacja dostanie `flags=0x10002(adhoc,runtime)`, ale uruchomiona zakończy się od razu tym samym komunikatem „mapping process and mapped file (non-platform) have different Team IDs”. Przy podpisie „Sign to Run Locally” to ustawienie psuje każdą aplikację Fluttera, dlatego projekt notatnika go nie ma. Hardened runtime dodaje się w kroku podpisu do wydania.

Żeby sprawdzić resztę ograniczeń bez certyfikatu, na potrzeby testu wyłącz samo sprawdzanie bibliotek. Uprawnienie `com.apple.security.cs.disable-library-validation` dopisz do kopii pliku uprawnień, nigdy do projektu:

```console
$ cp macos/Runner/Release.entitlements /tmp/lokalne.entitlements
$ /usr/libexec/PlistBuddy -c "Add :com.apple.security.cs.disable-library-validation bool true" /tmp/lokalne.entitlements
$ codesign --force --options runtime --sign - --entitlements /tmp/lokalne.entitlements /tmp/runtime.app
/tmp/runtime.app: replacing existing signature
$ /tmp/runtime.app/Contents/MacOS/pulpit &
```

Teraz notatnik startuje w piaskownicy i działa, łącznie z paskiem stanu, w którym liczbę słów liczy biblioteka C. Hardened runtime nie przeszkadza ani AOT Darta, ani FFI, ani wtyczkom. Jedną z różnic widać w zmiennych środowiska `dyld`. `DYLD_PRINT_LIBRARIES=1` każe programowi ładującemu wypisywać każdą wczytaną bibliotekę; proces z hardened runtime ignoruje takie zmienne, bo przez `DYLD_INSERT_LIBRARIES` dałoby się wstrzyknąć mu cudzy kod:

```console
$ DYLD_PRINT_LIBRARIES=1 build/macos/Build/Products/Release/pulpit.app/Contents/MacOS/pulpit 2> /tmp/zwykly.txt
$ DYLD_PRINT_LIBRARIES=1 /tmp/runtime.app/Contents/MacOS/pulpit 2> /tmp/runtime.txt
$ grep -c "dyld\[" /tmp/zwykly.txt /tmp/runtime.txt
/tmp/zwykly.txt:1471
/tmp/runtime.txt:0
```

Każde uruchomienie zamknij Cmd+Q, zanim wpiszesz następne polecenie. Kopie z `/tmp` usuń po eksperymencie.

## 5. Obraz dysku `.dmg`

Aplikację na macOS rozprowadza się najczęściej jako obraz dysku: użytkownik otwiera plik `.dmg`, widzi aplikację i skrót do katalogu Aplikacje i przeciąga jedno na drugie. Taki obraz robi wbudowane narzędzie `hdiutil`. Ponieważ te same kroki powtórzysz przy każdym wydaniu, a w module 4.3 przydadzą się w CI, zapisz je jako skrypt `tool/paczka_macos.sh`:

```bash
#!/bin/bash
# plik: tool/paczka_macos.sh
# Pakuje zbudowaną aplikację do obrazu dysku build/macos/pulpit-WERSJA.dmg.
# Uruchamiaj z katalogu projektu po `flutter build macos`.
set -euo pipefail

APP=build/macos/Build/Products/Release/pulpit.app
PLIST="$APP/Contents/Info.plist"
WERSJA=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")
DMG=build/macos/pulpit-$WERSJA.dmg

# Uszkodzonego podpisu nie ma sensu pakować.
codesign --verify --deep --strict "$APP"

# Zawartość obrazu: aplikacja i skrót do /Applications.
SKLAD=$(mktemp -d)
trap 'rm -rf "$SKLAD"' EXIT
ditto "$APP" "$SKLAD/pulpit.app"
ln -s /Applications "$SKLAD/Applications"

# UDZO: obraz tylko do odczytu, skompresowany.
hdiutil create -volname "pulpit $WERSJA" -srcfolder "$SKLAD" \
  -format UDZO -ov "$DMG"
```

Skrypt robi cztery rzeczy:

1. Odczytuje wersję z `Info.plist` zbudowanej paczki narzędziem `PlistBuddy`, więc nazwa pliku `.dmg` zawsze zgadza się z tym, co jest w środku, także po `--build-name`.
2. Sprawdza podpis, tak jak w sekcji 4. Uszkodzona paczka nie powinna trafić do użytkownika.
3. Składa zawartość obrazu w katalogu tymczasowym: kopię aplikacji (`ditto` zachowuje dowiązania i atrybuty) i dowiązanie symboliczne `Applications` → `/Applications`. Finder pokaże je jako zwykły katalog Aplikacje, na który można upuścić program. `trap … EXIT` usuwa katalog także wtedy, gdy któryś krok się nie uda.
4. `hdiutil create -srcfolder` tworzy obraz z zawartości katalogu. `-format UDZO` oznacza obraz tylko do odczytu, skompresowany zlib, czytelny dla każdej wersji macOS; `-ov` nadpisuje stary plik, a `-volname` to nazwa dysku po zamontowaniu.

```console
$ chmod +x tool/paczka_macos.sh
$ tool/paczka_macos.sh
created: …/build/macos/pulpit-1.0.0.dmg
hdiutil: WARNING: 'hdiutil create -volname -format ...' is deprecated. Please use 'diskutil image create from/blank --volumeName --format ...' instead.
$ du -h build/macos/pulpit-1.0.0.dmg
 22M	build/macos/pulpit-1.0.0.dmg
```

> **Pułapka:** na najnowszym macOS `hdiutil create` działa, ale ostrzega, że jest przestarzałe, i odsyła do `diskutil image create from` (tak samo ostrzegają `hdiutil attach` i `detach` niżej). Nowym poleceniem ten sam obraz zrobisz tak: `diskutil image create from --format UDZO --volumeName "pulpit 1.0.0" KATALOG pulpit-1.0.0.dmg`. Skrypt zostaje przy `hdiutil`, bo działa także na starszych systemach, na których `diskutil image` nie ma; ostrzeżenie nie zmienia wyniku.

Obraz ma 22 MB przy 49,6 MB aplikacji, bo kod maszynowy dobrze się kompresuje. Sprawdź go tak, jak zobaczy go użytkownik. `hdiutil attach` z `-nobrowse` montuje obraz bez ikony na biurku i bez okna Findera, a `-mountpoint` wskazuje katalog:

```console
$ mkdir -p /tmp/punkt
$ hdiutil attach -nobrowse -readonly -mountpoint /tmp/punkt build/macos/pulpit-1.0.0.dmg
hdiutil: WARNING: 'hdiutil attach -nobrowse -readonly -mountpoint ...' is deprecated. Please use 'diskutil image attach --mountOptions nobrowse --readOnly --mountPoint ...' instead.
…
$ find /tmp/punkt -maxdepth 1 -exec stat -f "%N %HT %Y" {} \;
/tmp/punkt Directory
/tmp/punkt/pulpit.app Directory
/tmp/punkt/Applications Symbolic Link /Applications
$ codesign --verify --deep --strict /tmp/punkt/pulpit.app && echo podpis OK
podpis OK
$ hdiutil detach /tmp/punkt
hdiutil: WARNING: 'hdiutil detach ...' is deprecated. Please use 'diskutil eject ...' instead.
"disk4" ejected.
$ hdiutil verify build/macos/pulpit-1.0.0.dmg
…
hdiutil: verify: checksum of "build/macos/pulpit-1.0.0.dmg" is VALID
```

`hdiutil verify` sprawdza sumę kontrolną obrazu; dokumentacja notaryzacji zaleca to przed wysłaniem obrazu do Apple. Nie zapominaj o `detach`: zamontowany obraz zostaje w systemie do wylogowania.

## 6. Gatekeeper i kwarantanna

### Atrybut kwarantanny

Gatekeeper nie sprawdza każdego programu przy każdym uruchomieniu. Sprawdza pliki, które przyszły z zewnątrz. Przeglądarka, program pocztowy czy AirDrop zapisują w pobranym pliku rozszerzony atrybut `com.apple.quarantine` z informacją m.in. o czasie i programie, który go pobrał. Przy pierwszym otwarciu takiego pliku system ocenia podpis i notaryzację. Aplikacja zbudowana na twoim Macu tego atrybutu nie ma, dlatego u ciebie działa, choć u odbiorcy może się nie otworzyć.

Odbiorcę możesz zasymulować na kopii, ustawiając atrybut ręcznie: `xattr -w` zapisuje wartość w formacie, jakiego używa przeglądarka (flagi, czas szesnastkowo, nazwa programu):

```console
$ ditto build/macos/Build/Products/Release/pulpit.app /tmp/pobrany.app
$ xattr -w com.apple.quarantine "0083;$(printf %x $(date +%s));Safari;" /tmp/pobrany.app
$ xattr -p com.apple.quarantine /tmp/pobrany.app
0083;6b291490;Safari;
```

Nie otwieraj tej kopii z Findera ani przez `open`: system pokaże swoje okno ostrzeżenia. Ocenę Gatekeepera da się odczytać bez uruchamiania aplikacji.

### `spctl` i `syspolicy_check`

`spctl --assess` pyta o ocenę ten sam podsystem, z którego korzysta macOS przy otwieraniu aplikacji. `--type execute` ocenia uruchomienie aplikacji, `--type open` otwarcie dokumentu, np. obrazu dysku:

```console
$ spctl --assess -vv --type execute /tmp/pobrany.app
/tmp/pobrany.app: rejected
$ spctl --assess -vv --type open --context context:primary-signature build/macos/pulpit-1.0.0.dmg
build/macos/pulpit-1.0.0.dmg: rejected
source=no usable signature
```

Obie oceny są odmowne i tak samo wychodzi dla kopii bez atrybutu kwarantanny: `spctl` ocenia sam podpis, a kwarantanna decyduje tylko o tym, czy system w ogóle zapyta. Obraz dysku nie ma żadnego podpisu (`no usable signature`), a podpis ad hoc aplikacji nie wskazuje autora, któremu system mógłby zaufać.

Konkretniejszą diagnozę daje `syspolicy_check`, narzędzie z nowszych wersji macOS, które sprawdza, czy aplikacja nadaje się do dystrybucji:

```console
$ syspolicy_check distribution /tmp/pobrany.app
…
App has failed one or more pre-distribution checks.
---------------------------------------------------------------
Adhoc Signed App
    Severity: Warning 
    Full Error: This app is adhoc signed. While it may run locally, adhoc 
        signed apps are not suitable for distribution. 
    …
Notary Ticket Missing
    File: pobrany.app 
    Severity: Fatal 
    Full Error: A Notarization ticket is not stapled to this application. 
    …
```

Drugie podpolecenie, `syspolicy_check notary-submission`, sprawdza gotowość do wysłania na notaryzację. Dla notatnika zgłasza tylko podpis ad hoc, także dla kopii bez hardened runtime i z `get-task-allow`, więc przy podpisie ad hoc nie zastąpi ono dziennika notaryzacji.

### Co zobaczy użytkownik

Według strony pomocy Apple „Safely open apps on your Mac” aplikacja bez notaryzacji otwarta pierwszy raz kończy się ostrzeżeniem, że Apple nie może sprawdzić, czy aplikacja nie zawiera złośliwego oprogramowania, z przyciskami „Przenieś do Kosza” i „Gotowe”. Od macOS 15 (Sequoia) nie da się już tego obejść kliknięciem z klawiszem Control (komunikat Apple dla programistów z 2024 roku). Użytkownik musi otworzyć Ustawienia systemowe > Prywatność i ochrona, kliknąć „Otwórz mimo to” i potwierdzić jeszcze raz; potem system zapamiętuje wyjątek.

Dla testerów, którym wysyłasz wersję bez notaryzacji, prostsze jest zdjęcie atrybutu po skopiowaniu aplikacji:

```console
$ xattr -dr com.apple.quarantine /Applications/pulpit.app
```

`-d` usuwa atrybut, `-r` robi to w całej paczce. To decyzja odbiorcy o zaufaniu do pliku, nie sposób dystrybucji dla zwykłych użytkowników.

## 7. Developer ID i notaryzacja (według dokumentacji Apple)

> **Tylko według dokumentacji.** Kroki z tej sekcji wymagają płatnego członkostwa w Apple Developer Program i certyfikatu „Developer ID Application” w pęku kluczy. Nie były uruchamiane z prawdziwym certyfikatem. Opis i komunikaty pochodzą z dokumentacji Apple: „Notarizing macOS software before distribution”, „Customizing the notarization workflow” i „Resolving common notarization issues”. Bez konta możesz obejrzeć opcje poleceń (`xcrun notarytool submit --help`, `xcrun stapler`).

### Wymagania notaryzacji

Notaryzacja to automatyczne sprawdzenie przez Apple, nie recenzja jak w App Store. Usługa skanuje paczkę w poszukiwaniu złośliwego kodu i błędów podpisu, a gdy wszystko jest w porządku, wystawia **bilet** (*ticket*), który publikuje w sieci i który możesz dołączyć do paczki. Dokumentacja wymienia warunki:

- każdy plik wykonywalny podpisany ważnym podpisem, certyfikatem **Developer ID Application** (nie ad hoc, nie certyfikatem deweloperskim ani dystrybucyjnym App Store);
- **hardened runtime** włączony dla aplikacji;
- **bezpieczny znacznik czasu** w podpisie (`--timestamp`, wymaga połączenia z `timestamp.apple.com`);
- **brak** `com.apple.security.get-task-allow` z wartością `true`;
- SDK macOS 10.9 lub nowsze i uprawnienia jako poprawny plist XML.

Notatnik spełnia dwa ostatnie warunki już teraz. Pierwsze trzy dodaje podpis do wydania, a sekcja 4 pokazała, że hardened runtime i własny plik uprawnień działają z notatnikiem bez zmian w kodzie.

### Droga przez Xcode

Najprostsza droga według dokumentacji to archiwum Xcode: otwórz `macos/Runner.xcworkspace`, w ustawieniach celu Runner na karcie Signing & Capabilities wybierz swój zespół, potem Product > Archive, a w oknie Organizer: Distribute App > Developer ID > Upload. Xcode sam podpisze wszystkie frameworki twoim certyfikatem, doda hardened runtime i znacznik czasu, usunie `get-task-allow`, wyśle archiwum do Apple, a po notaryzacji dołączy bilet. Xcode bierze plik startowy i wersję z `Flutter-Generated.xcconfig` (`FLUTTER_TARGET`, `FLUTTER_BUILD_NAME`), więc przed archiwizacją uruchom `flutter build macos --config-only -t lib/m3_2/notatnik_z_ffi.dart`: opcja `--config-only` według pomocy polecenia aktualizuje konfigurację bez budowania, właśnie na potrzeby archiwizacji.

### Droga z wiersza poleceń

Do skryptu i CI (moduł 4.3) lepiej nadaje się wiersz poleceń. Według dokumentacji podpis wygląda jak eksperyment z sekcji 4, ale z tożsamością zamiast `-` i ze znacznikiem czasu. `TOZSAMOSC` to nazwa certyfikatu w postaci `Developer ID Application: Imię Nazwisko (IDZESPOLU)`:

```console
$ APP=build/macos/Build/Products/Release/pulpit.app
$ for f in $APP/Contents/Frameworks/*.framework; do codesign --force --options runtime --timestamp --sign "$TOZSAMOSC" "$f"; done
$ codesign --force --options runtime --timestamp --sign "$TOZSAMOSC" --entitlements macos/Runner/Release.entitlements $APP
$ tool/paczka_macos.sh
$ codesign --timestamp --sign "$TOZSAMOSC" build/macos/pulpit-1.0.0.dmg
```

Podpis od środka, a nie jednym `codesign --deep`, ma powód: strona podręcznika `codesign` oznacza `--deep` przy podpisywaniu jako przestarzałe od macOS 13 i ostrzega, że stosuje ono te same opcje do całej zawartości, co „prawie nigdy nie jest tym, czego chcesz” (ćwiczenie 3). Obraz dysku podpisuje się osobno, już po utworzeniu.

Wysyłka do notaryzacji idzie przez `notarytool`. Dane logowania (Apple ID z hasłem dla aplikacji albo klucz API App Store Connect) zapisuje się raz w pęku kluczy pod nazwą profilu, żeby nie trzymać hasła w skrypcie:

```console
$ xcrun notarytool store-credentials "pulpit-notaryzacja" --apple-id "$APPLE_ID" --team-id "$ID_ZESPOLU"
$ xcrun notarytool submit build/macos/pulpit-1.0.0.dmg --keychain-profile "pulpit-notaryzacja" --wait
```

Usługa przyjmuje obrazy dysku (UDIF), podpisane pakiety instalatora i archiwa ZIP; samego `.app` nie. Obraz jest wygodny, bo bilet dostanie i obraz, i aplikacja w środku. Według dokumentacji `--wait` czeka na wynik, a większość zgłoszeń kończy się w 5 minut (98% w 15 minut). Wynik ma postać:

```text
id: 2efe2717-52ef-43a5-96dc-0797e4ca1041
name: pulpit-1.0.0.dmg
status: Accepted
```

Przy `status: Invalid` szczegóły podaje dziennik: `xcrun notarytool log IDENTYFIKATOR --keychain-profile "pulpit-notaryzacja"` wypisuje JSON z listą problemów, np. `"The executable does not have the hardened runtime enabled."` albo `"The signature does not include a secure timestamp."`. Dokumentacja zaleca czytać go także po sukcesie, bo bywają w nim ostrzeżenia.

### Zszywanie biletu i sprawdzenie

Po notaryzacji Gatekeeper znajdzie bilet w sieci przy pierwszym uruchomieniu. Żeby działało to także bez internetu, bilet dołącza się do pliku poleceniem `stapler`:

```console
$ xcrun stapler staple build/macos/pulpit-1.0.0.dmg
$ xcrun stapler validate build/macos/pulpit-1.0.0.dmg
```

Na obrazie bez notaryzacji `validate` odpowiada tak (to sprawdzisz bez konta):

```console
$ xcrun stapler validate build/macos/pulpit-1.0.0.dmg
Processing: …/build/macos/pulpit-1.0.0.dmg
pulpit-1.0.0.dmg does not have a ticket stapled to it.
```

Po zszyciu `spctl --assess -vv --type open --context context:primary-signature` dla obrazu i `spctl --assess -vv --type execute` dla aplikacji powinny dać `accepted` ze źródłem `source=Notarized Developer ID` i linią `origin=Developer ID Application: …` z nazwą twojego certyfikatu. Według dokumentacji przy pierwszym otwarciu takiej aplikacji Gatekeeper znajduje bilet i pokazuje okno z opisem, na którego podstawie użytkownik świadomie decyduje o uruchomieniu, zamiast ostrzeżenia z sekcji 6.

### A Mac App Store?

Mac App Store to osobna droga, z innym certyfikatem i przeglądem w App Store Connect. Według dokumentacji notaryzacja nie jest tam potrzebna, bo proces zgłoszenia do sklepu zawiera równoważne sprawdzenie. Ta część tej drogi nie opisuje.

## Ćwiczenia

### Ćwiczenie 1: Wersja beta (Przewidź wynik)

Budujesz wersję testową poleceniem `flutter build macos -t lib/m3_2/notatnik_z_ffi.dart --build-name 2.0.0-beta.1 --build-number 7`. Co pokaże `CFBundleShortVersionString` w `Info.plist`, a co okno „O programie” notatnika?

<details>
<summary>Odpowiedź</summary>

`Info.plist` dostanie `2.0.0.1`, a okno „O programie” pokaże `2.0.0-beta.1 (7)`. Flutter poprawia wersję tylko dla Xcode: `validatedBuildNameForPlatform` usuwa wszystko oprócz cyfr i kropek (`2.0.0.1`), a puste części odrzuca. Do Darta trafia wartość z polecenia bez zmian. Można to sprawdzić bez pełnego budowania: `--config-only` tylko zapisuje konfigurację:

```console
$ flutter build macos --config-only --build-name 2.0.0-beta.1 --build-number 7
$ grep -E "^FLUTTER_BUILD_(NAME|NUMBER)" macos/Flutter/ephemeral/Flutter-Generated.xcconfig
FLUTTER_BUILD_NAME=2.0.0.1
FLUTTER_BUILD_NUMBER=7
$ for d in $(grep DART_DEFINES macos/Flutter/ephemeral/Flutter-Generated.xcconfig | cut -d= -f2- | tr ',' ' '); do echo $d | base64 -D; echo; done | grep BUILD
FLUTTER_BUILD_NAME=2.0.0-beta.1
FLUTTER_BUILD_NUMBER=7
```

`DART_DEFINES` to lista wartości `--dart-define` zakodowanych base64. Wniosek: dla macOS trzymaj wersje w postaci samych liczb, a oznaczenie „beta” pokazuj w aplikacji inną drogą, np. własnym `--dart-define`.

</details>

### Ćwiczenie 2: Tylko Apple Silicon (Zadanie)

Zbuduj notatnik tylko dla procesorów `arm64` tak, żeby ustawienie było częścią projektu, a nie twojego komputera, i porównaj rozmiar aplikacji i obrazu `.dmg` z wersją uniwersalną. Wskazówka: funkcje narzędzia Fluttera (`flutter config --list`) można włączać w `pubspec.yaml`.

<details>
<summary>Rozwiązanie referencyjne</summary>

`flutter config --enable-macos-arm64-only` zmienia globalną konfigurację na twoim komputerze, więc inna osoba z zespołu albo CI zbudują coś innego. Flutter szuka ustawienia kolejno w `pubspec.yaml` projektu, w konfiguracji globalnej i w zmiennej środowiska `FLUTTER_MACOS_ARM64_ONLY` (`flutter_features_config.dart`). Wersja projektowa to sekcja `config` pod `flutter:`:

```yaml
flutter:
  generate: true
  config:
    enable-macos-arm64-only: true
  uses-material-design: true
```

```console
$ flutter build macos -t lib/m3_2/notatnik_z_ffi.dart
✓ Built build/macos/Build/Products/Release/pulpit.app (24.9MB)
$ lipo -archs build/macos/Build/Products/Release/pulpit.app/Contents/MacOS/pulpit
arm64
$ tool/paczka_macos.sh
…
$ du -h build/macos/pulpit-1.0.0.dmg
 10M	build/macos/pulpit-1.0.0.dmg
```

Ostrzeżenie o Xcode 27 przy budowaniu znika. Aplikacja ma 24,9 MB zamiast 49,6 MB, a obraz 10 MB zamiast 22 MB; `FlutterMacOS.framework` zmalał z 30 do 15 MB, `App.framework` z 14 do 6,9 MB. Notatnik w tutorialu zostaje uniwersalny, więc po ćwiczeniu usuń sekcję `config`.

</details>

### Ćwiczenie 3: Szybkie przepodpisanie (Znajdź błąd)

Ktoś z zespołu chce sprawdzić hardened runtime i podpisuje paczkę jednym poleceniem:

```console
$ codesign --force --deep --options runtime --sign - pulpit.app
pulpit.app: replacing existing signature
```

Co jest nie tak? Wymień dwa problemy, poza tym, że to podpis ad hoc.

<details>
<summary>Odpowiedź</summary>

1. **Zniknęły uprawnienia.** `--force` zastępuje podpis, a nowy podpis ma tylko te uprawnienia, które podano w `--entitlements`. Tu nie podano żadnych: `codesign -d --entitlements - pulpit.app` nie wypisuje ani jednego klucza, więc aplikacja straciła piaskownicę z modułu 2.1 i uprawnienie do plików z panelu.
2. **`--deep` przy podpisywaniu** jest przestarzałe i stosuje te same opcje do wszystkich frameworków. Zgodnie z dokumentacją podpisuje się od środka, każdą część osobno, a aplikację na końcu z jej plikiem uprawnień.

Uruchomienie pokaże jeszcze trzeci, znany już problem: „different Team IDs” przy ładowaniu `FlutterMacOS.framework`, bo podpis ad hoc nie ma zespołu.

</details>

### Ćwiczenie 4: Wersja dla testerki (Pytanie)

Wysyłasz testerce `pulpit-1.0.0.dmg` bez notaryzacji przez komunikator. Testerka ma macOS 15. Co się stanie po przeciągnięciu aplikacji do Aplikacji i dwukrotnym kliknięciu? Jakie ma wyjścia i które z nich możesz jej polecić?

<details>
<summary>Odpowiedź</summary>

Jeśli komunikator oznaczy pobrany plik atrybutem kwarantanny, jak robią to przeglądarki, aplikacja z tego obrazu zostanie potraktowana jak pobrana z internetu. Przy pierwszym otwarciu Gatekeeper oceni podpis: ad hoc nie wskazuje autora i nie ma biletu notaryzacji, więc system pokaże ostrzeżenie i nie otworzy aplikacji (`spctl` dla takiej paczki daje `rejected`). Od macOS 15 nie zadziała Control+klik. Wyjścia: Ustawienia systemowe > Prywatność i ochrona > „Otwórz mimo to”, albo `xattr -dr com.apple.quarantine /Applications/pulpit.app` w Terminalu. Oba oznaczają, że testerka świadomie ufa tobie, a nie Apple. Dla testerki, którą znasz, to w porządku; użytkownikom, których nie znasz, dawaj wersję z podpisem Developer ID i notaryzacją.

</details>

## Ściągawka

| Pojęcie / polecenie | Co robi | Kiedy / uwagi |
|---|---|---|
| `flutter build macos -t …` | build release `pulpit.app` | release domyślnie; bez `-t` buduje `lib/main.dart` |
| `macos/Runner/Configs/AppInfo.xcconfig` | `PRODUCT_NAME`, `PRODUCT_BUNDLE_IDENTIFIER`, `PRODUCT_COPYRIGHT` | identyfikator = katalog danych; nie zmieniaj po wydaniu |
| `version: 1.0.0+1` | `CFBundleShortVersionString` + `CFBundleVersion` | `--build-name`/`--build-number` nadpisują; tylko cyfry i kropki |
| `appBuildName`, `appBuildNumber` | wersja w Darcie (`services`) | stałe z kompilacji, `null` bez wersji |
| `LSApplicationCategoryType` | kategoria aplikacji | wymagana w Mac App Store |
| `AppIcon.appiconset` + `sips -z` | ikona w 7 plikach PNG, 10 pozycjach | kompiluje się do `Assets.car` i `AppIcon.icns` |
| `iconutil -c iconset/icns` | rozpakowanie lub zbudowanie `.icns` | sprawdzenie ikony w paczce |
| `enable-macos-arm64-only` | tylko `arm64` w release | `flutter: config:` w `pubspec.yaml`; o połowę mniejsza paczka |
| `CODE_SIGN_IDENTITY = "-"` | podpis ad hoc | wystarcza na twoim Macu; bez podpisu `Killed: 9` |
| `codesign -dv --verbose=4` | szczegóły podpisu | `flags`, `TeamIdentifier`, `CDHash`, `Timestamp` |
| `codesign -d --entitlements -` | uprawnienia w podpisie | build release ma `get-task-allow`, który blokuje notaryzację |
| `codesign --verify --deep --strict` | sprawdzenie całej paczki | przed pakowaniem i notaryzacją |
| `--options runtime` | hardened runtime | z ad hoc: „different Team IDs”; podpisuj od środka |
| `tool/paczka_macos.sh` (`hdiutil create -format UDZO`) | obraz `.dmg` ze skrótem do `/Applications` | `hdiutil attach -nobrowse`, `detach`, `verify` |
| `com.apple.quarantine` | znacznik pliku z zewnątrz | tylko takie pliki ocenia Gatekeeper przy otwarciu |
| `spctl --assess -vv`, `syspolicy_check distribution` | ocena Gatekeepera bez uruchamiania | ad hoc: `rejected` |
| `notarytool submit --wait`, `stapler staple` | notaryzacja i dołączenie biletu | wymaga konta Apple Developer |

## Podsumowanie

1. `flutter build macos` daje paczkę uniwersalną (`x86_64` i `arm64`) o rozmiarze ok. 50 MB, z czego 30 MB to silnik Fluttera. Funkcja `enable-macos-arm64-only`, włączona w `pubspec.yaml`, zmniejsza ją o połowę kosztem Maców z procesorem Intel.
2. `Info.plist` w projekcie zawiera zmienne. Nazwa, identyfikator i prawa autorskie pochodzą z `AppInfo.xcconfig`, wersja z `version` w `pubspec.yaml` albo z `--build-name`/`--build-number`, a te same numery Dart widzi jako `appBuildName` i `appBuildNumber`. Kategorię i ikonę dopisuje się w projekcie Xcode.
3. Każdy kod na Macu z Apple Silicon musi być podpisany. `flutter build` podpisuje ad hoc i dokłada `get-task-allow`: wystarcza to do pracy na własnym komputerze, ale nie do wydania.
4. Hardened runtime działa z notatnikiem (AOT, FFI, piaskownica, wtyczki), ale wymaga, żeby wszystkie frameworki miały ten sam zespół co aplikacja. Z podpisem ad hoc aplikacja nie startuje, dlatego dodaje się go w kroku podpisu do wydania, podpisując od środka z plikiem uprawnień.
5. Obraz `.dmg` robi `hdiutil create` z katalogu z aplikacją i skrótem do `/Applications`. Gatekeeper ocenia pliki z atrybutem kwarantanny. Bez Developer ID i notaryzacji (`notarytool`, `stapler`) użytkownik musi świadomie obejść ostrzeżenie w Ustawieniach systemowych.

<!-- nawigacja -->

---

**Poprzedni moduł:** [3.2 FFI i biblioteka C](../03-natywne/02-ffi.md) · **Następny moduł:** [4.2 Dystrybucja na Linuksie](02-linux.md) · [Spis treści](../../README.md#część-4-flutter-na-desktopie-macos-i-linux)
