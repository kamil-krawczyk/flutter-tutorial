---
id: "2.2"
title: "Dane lokalne"
difficulty: "intermediate"
section: "02-dane"
prerequisites:
  - "Pliki"
---

# 2.2 Dane lokalne

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Pliki](01-pliki.md); [Okno](../01-okno/01-okno.md) (preferencje, `AppLifecycleListener`)
- **Cele nauki:**
  1. Wiedzieć, gdzie aplikacja trzyma dane na macOS (w piaskownicy) i na Linuksie (XDG), i wybierać katalog z `path_provider` do rodzaju danych
  2. Wiedzieć, gdzie i w jakim formacie `shared_preferences` zapisuje preferencje i kiedy wybrać plik albo bazę danych
  3. Zapisywać stan aplikacji w pliku z numerem wersji formatu i migrować starsze wersje
  4. Rozumieć, kiedy działają dwie instancje aplikacji, i ograniczyć ją do jednej na Linuksie
  5. Wiedzieć, że odinstalowanie nie usuwa danych aplikacji

---

Notatnik po module 2.1 zapisuje notatki do plików, ale zamknięcie okna dalej kasuje wszystko, czego nie zapisano. Edytory takie jak Sublime Text czy VS Code tego nie robią: po ponownym uruchomieniu pokazują te same notatki z tym samym tekstem. W tym module notatnik dostaje taką **sesję**: plik z otwartymi notatkami, zapisywany sekundę po każdej zmianie i przy wyjściu.

Najprostsza sesja to lista notatek zrzucona do JSON-a. Działa do pierwszej zmiany kształtu danych: nowe wydanie trafia wtedy na stary plik, którego nie umie odczytać, a jeśli potraktuje go jak pusty i zapisze po swojemu, notatki znikają bez śladu. Dlatego plik od początku ma numer wersji.

Taki plik należy do aplikacji, a nie do dokumentów użytkownika. Moduł zaczyna od tego, gdzie aplikacja desktopowa trzyma swoje dane, potem pokazuje, gdzie fizycznie leżą preferencje z modułu 1.1, a dalej buduje sesję z numerem wersji i migracją. Na koniec dwie sprawy, o których łatwo zapomnieć: co się dzieje, gdy działają dwie instancje aplikacji naraz, i co zostaje na dysku po odinstalowaniu.

## 1. Gdzie aplikacja trzyma dane: `path_provider`

Każdy system ma umowę, gdzie aplikacje kładą swoje pliki. macOS ma katalogi w `~/Library` (`Application Support`, `Caches`), a aplikacji w piaskownicy daje własny kontener. Linux ma specyfikację [XDG Base Directory](https://specifications.freedesktop.org/basedir-spec/latest/): dane w `$XDG_DATA_HOME` (domyślnie `~/.local/share`), pamięć podręczna w `$XDG_CACHE_HOME` (domyślnie `~/.cache`). Pakiet `path_provider` zespołu Fluttera (2.1.7, 17.12.2026, BSD-3-Clause) zamienia te umowy na kilka funkcji Darta. Dodaj go:

```console
$ flutter pub add path_provider
Resolving dependencies...
Downloading packages...
+ jni_flutter 1.1.1
  material_color_utilities 0.13.0 (0.13.1 available)
+ path_provider 2.1.7
+ path_provider_android 2.3.2
+ path_provider_foundation 2.6.1
  test_api 0.7.14 (0.7.16 available)
  vector_math 2.4.3 (2.4.4 available)
Changed 4 dependencies!
3 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

`path_provider_linux` nie pojawił się na liście, bo projekt już go miał: zależy od niego `shared_preferences_linux`. `jni_flutter` jest potrzebny tylko implementacji na Androida. Na macOS `path_provider_foundation` woła Foundation (`NSSearchPathForDirectoriesInDomains`) przez FFI, bez kanału platformowego, a na Linuksie `path_provider_linux` to czysty Dart, który czyta zmienne środowiskowe XDG.

### Przykład: katalogi aplikacji

Przykład pokazuje wszystkie katalogi, które da się wziąć z `path_provider`, oraz zmienną `HOME` procesu. Provider zbiera je w mapie. Dwie funkcje mogą nie znać odpowiedzi: `getDownloadsDirectory` zwraca wtedy `null`, a `getApplicationDocumentsDirectory` rzuca `MissingPlatformDirectoryException` (tak jest na Linuksie bez programu `xdg-user-dir`, patrz niżej). Ekran pokazuje błąd providera tekstem wyjątku, bo to narzędzie dla programisty.

```dart
// plik: lib/m2_2/katalogi.dart
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';

part 'katalogi.g.dart';

void main() => runApp(
  const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranKatalogow())),
);

enum Katalog { wsparcie, dokumenty, pamiec, tymczasowe, pobrane, domowy }

/// Katalogi z path_provider i zmienna HOME; null, gdy system ich nie zna.
@riverpod
Future<Map<Katalog, String?>> katalogi(Ref ref) async => {
  Katalog.wsparcie: (await getApplicationSupportDirectory()).path,
  Katalog.dokumenty: await _sciezka(getApplicationDocumentsDirectory),
  Katalog.pamiec: (await getApplicationCacheDirectory()).path,
  Katalog.tymczasowe: (await getTemporaryDirectory()).path,
  Katalog.pobrane: (await getDownloadsDirectory())?.path,
  Katalog.domowy: Platform.environment['HOME'],
};

/// Na Linuksie bez programu xdg-user-dir katalog dokumentów jest nieznany.
Future<String?> _sciezka(Future<Directory> Function() katalog) async {
  try {
    return (await katalog()).path;
  } on MissingPlatformDirectoryException {
    return null;
  }
}

String nazwaKatalogu(AppLocalizations l10n, Katalog katalog) =>
    switch (katalog) {
      Katalog.wsparcie => l10n.daneWsparcie,
      Katalog.dokumenty => l10n.daneDokumenty,
      Katalog.pamiec => l10n.danePamiec,
      Katalog.tymczasowe => l10n.daneTymczasowe,
      Katalog.pobrane => l10n.danePobrane,
      Katalog.domowy => l10n.daneDomowy,
    };

class EkranKatalogow extends ConsumerWidget {
  const EkranKatalogow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.daneKatalogi)),
      body: SelectionArea(
        child: switch (ref.watch(katalogiProvider)) {
          AsyncValue(:final error?) => Text('$error'),
          AsyncValue(value: final katalogi?) => ListView(
            children: [
              for (final MapEntry(key: katalog, value: sciezka)
                  in katalogi.entries)
                ListTile(
                  title: Text(nazwaKatalogu(l10n, katalog)),
                  subtitle: Text(sciezka ?? l10n.daneBrak),
                ),
            ],
          ),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }
}
```

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "daneKatalogi": "Katalogi aplikacji",
  "@daneKatalogi": {"description": "Tytuł ekranu z katalogami z path_provider"},
  "daneWsparcie": "Dane aplikacji",
  "@daneWsparcie": {"description": "getApplicationSupportDirectory"},
  "daneDokumenty": "Dokumenty",
  "@daneDokumenty": {"description": "getApplicationDocumentsDirectory"},
  "danePamiec": "Pamięć podręczna",
  "@danePamiec": {"description": "getApplicationCacheDirectory"},
  "daneTymczasowe": "Pliki tymczasowe",
  "@daneTymczasowe": {"description": "getTemporaryDirectory"},
  "danePobrane": "Pobrane",
  "@danePobrane": {"description": "getDownloadsDirectory"},
  "daneDomowy": "Katalog domowy (HOME)",
  "@daneDomowy": {"description": "Zmienna środowiskowa HOME procesu"},
  "daneBrak": "(nieznany)",
  "@daneBrak": {"description": "Katalog, którego system nie podał"},
  "daneNowszaSesja": "Sesję zapisała nowsza wersja aplikacji (format {wersja}). Ta wersja jej nie zmieni.",
  "@daneNowszaSesja": {"description": "Ćwiczenie 2.2: plik sesji w nowszym formacie", "placeholders": {"wersja": {"type": "int"}}}
```

I angielskie (`lib/l10n/app_en.arb`):

```json
  "daneKatalogi": "App Directories",
  "daneWsparcie": "Application support",
  "daneDokumenty": "Documents",
  "danePamiec": "Cache",
  "daneTymczasowe": "Temporary files",
  "danePobrane": "Downloads",
  "daneDomowy": "Home directory (HOME)",
  "daneBrak": "(unknown)",
  "daneNowszaSesja": "The session was saved by a newer version of the app (format {wersja}). This version will not change it."
```

Ostatni klucz, `daneNowszaSesja`, przyda się w ćwiczeniu 1. Uruchom generatory i przykład:

```console
$ flutter gen-l10n
$ dart run build_runner build
$ flutter run -d macos -t lib/m2_2/katalogi.dart
```

### macOS: wszystko w kontenerze

Na macOS w piaskownicy przykład pokazuje (katalog domowy skrócony do `~`):

```console
Katalog.wsparcie: ~/Library/Containers/pl.tutorial.pulpit/Data/Library/Application Support/pl.tutorial.pulpit
Katalog.dokumenty: ~/Library/Containers/pl.tutorial.pulpit/Data/Documents
Katalog.pamiec: ~/Library/Containers/pl.tutorial.pulpit/Data/Library/Caches/pl.tutorial.pulpit
Katalog.tymczasowe: ~/Library/Containers/pl.tutorial.pulpit/Data/Library/Caches/pl.tutorial.pulpit
Katalog.pobrane: ~/Library/Containers/pl.tutorial.pulpit/Data/Downloads
Katalog.domowy: ~/Library/Containers/pl.tutorial.pulpit/Data
```

Trzy rzeczy są tu ważne:

- **Piaskownica zmienia katalog domowy.** `HOME` procesu to `~/Library/Containers/pl.tutorial.pulpit/Data`, a funkcje Foundation zwracają katalogi wewnątrz tego kontenera. Bez piaskownicy te same funkcje zwróciłyby katalogi użytkownika, np. `~/Library/Application Support`. Dlatego `path_provider_foundation` dopisuje do katalogów wsparcia i pamięci podręcznej identyfikator pakietu (`pl.tutorial.pulpit`): w kontenerze to zbędne, ale nieszkodliwe, a bez piaskownicy chroni przed mieszaniem plików różnych aplikacji (komentarz i kod w `path_provider_foundation_real.dart`, linie 103–122).
- **„Dokumenty” to nie dokumenty użytkownika.** `getApplicationDocumentsDirectory` zwraca `Documents` w kontenerze. `Downloads`, `Desktop`, `Movies`, `Music` i `Pictures` w kontenerze to dowiązania symboliczne (`Downloads -> ../../../../Downloads`), ale piaskownica i tak wpuszcza aplikację do plików użytkownika tylko przez panel z modułu 2.1 albo przez osobne uprawnienia (np. `com.apple.security.files.downloads.read-write` dla Pobranych, według dokumentacji Apple). Domyślnego katalogu do Zapisz jako nie bierz więc z `path_provider`.
- **Pliki tymczasowe to pamięć podręczna.** `getTemporaryDirectory` na macOS zwraca ten sam katalog co `getApplicationCacheDirectory`:

```dart zrodlo
  Future<String?> getTemporaryPath() async {
    return _getDirectoryPath(NSSearchPathDirectory.NSCachesDirectory);
```

Pliki „tymczasowe” zostają więc między uruchomieniami, dopóki ich nie usuniesz albo system nie wyczyści pamięci podręcznej. Sprzątaj je sam.

### Linux: zmienne XDG

W kontenerze Debiana (użytkownik `root`) ten sam przykład wygląda tak:

![Katalogi aplikacji na Linuksie: dane w /root/.local/share/pl.tutorial.pulpit, pamięć podręczna w /root/.cache/pl.tutorial.pulpit, pliki tymczasowe w /tmp, dokumenty i pobrane nieznane, HOME /root](img/m2_2_katalogi_linux.png)

Katalogi danych i pamięci podręcznej to `$XDG_DATA_HOME` i `$XDG_CACHE_HOME` z dopisanym **identyfikatorem aplikacji**. `path_provider_linux` bierze go z działającej `GApplication` (`g_application_get_application_id` przez FFI), czyli z `APPLICATION_ID` w `linux/CMakeLists.txt`. Gdy go nie ma, używa nazwy pliku wykonywalnego, i tę nazwę sprawdza też jako stary katalog dla zgodności ze starszymi wersjami pakietu. Oba katalogi pakiet tworzy przy pierwszym wywołaniu.

Pliki tymczasowe to `$TMPDIR` albo `/tmp`, bez identyfikatora aplikacji: katalog wspólny dla wszystkich programów, więc nazwy plików muszą być unikalne (pomaga `Directory.systemTemp.createTemp`). Dokumenty i Pobrane pochodzą z katalogów użytkownika XDG (`~/.config/user-dirs.dirs`), które pakiet czyta przez program `xdg-user-dir`. W minimalnym systemie bez pakietu `xdg-user-dirs` obu nie ma. Po jego doinstalowaniu i uruchomieniu ze zmienionymi zmiennymi XDG ekran wygląda tak:

```console
$ XDG_DATA_HOME=/root/dane XDG_CACHE_HOME=/root/podreczna TMPDIR=/root/tmp build/linux/arm64/release/bundle/pulpit
```

![Ten sam ekran po angielsku: dane w /root/dane/pl.tutorial.pulpit, pamięć podręczna w /root/podreczna/pl.tutorial.pulpit, pliki tymczasowe w /root/tmp, dokumenty /root/Documents, pobrane /root/Downloads](img/m2_2_katalogi_xdg_en.png)

### Który katalog na co

| Dane | Katalog | Dlaczego |
|---|---|---|
| sesja, baza danych, wszystko, czego nie da się odtworzyć | `getApplicationSupportDirectory()` | prywatny katalog aplikacji, użytkownik do niego nie zagląda |
| pobrane miniatury, indeks wyszukiwania | `getApplicationCacheDirectory()` | wolno go usunąć; aplikacja odtworzy zawartość |
| plik na kilka chwil | `getTemporaryDirectory()` | na Linuksie wspólny `/tmp`, na macOS to samo co pamięć podręczna |
| dokumenty użytkownika | panel z modułu 2.1 | użytkownik sam wybiera miejsce; piaskownica i tak nie wpuści aplikacji gdzie indziej |

Bazę danych opisuje [moduł 2.5 części 2](../../02-riverpod/02-aplikacja/05-offline.md) (drift). Zwróć tam uwagę na `databaseDirectory`: `driftDatabase` domyślnie kładzie bazę w katalogu dokumentów, co na Linuksie oznacza `~/Documents` użytkownika, więc tamten moduł wskazuje `getApplicationSupportDirectory()`.

## 2. Gdzie naprawdę leżą preferencje

Od modułu 1.1 notatnik zapisuje geometrię okna, a od 2.1 listę ostatnich plików w `SharedPreferencesWithCache`. Te dane też są plikiem na dysku, różnym na każdym systemie.

**macOS.** `shared_preferences_foundation` zapisuje w `NSUserDefaults`, czyli w binarnej liście właściwości (plist) `Library/Preferences/pl.tutorial.pulpit.plist`. W piaskownicy to plik w kontenerze: `~/Library/Containers/pl.tutorial.pulpit/Data/Library/Preferences/pl.tutorial.pulpit.plist`. Plik pokazuje `plutil -p`, ale uwaga: zapisuje go proces systemowy `cfprefsd` z opóźnieniem. Jeśli aplikacja zapisze klucz (w przykładzie niżej testowy `dane.proba`) i od razu się zakończy, `plutil -p` potrafi jeszcze przez kilkanaście sekund pokazywać starą zawartość. Aktualny stan daje `defaults read`, który pyta `cfprefsd`, a nie czyta pliku:

```console
$ defaults read ~/Library/Containers/pl.tutorial.pulpit/Data/Library/Preferences/pl.tutorial.pulpit.plist
{
    NSNavPanelExpandedSizeForOpenMode = "{880, 448}";
    "dane.proba" =     (
        a,
        b
    );
}
```

`NSNavPanelExpandedSizeForOpenMode` zapisał AppKit: to rozmiar panelu otwierania z modułu 2.1. Aplikacje i system dzielą ten sam plik, a ręczna edycja pliku przy działającym `cfprefsd` może zostać nadpisana. Do zmian z zewnątrz służy `defaults write`.

**Linux.** `shared_preferences_linux` zapisuje plik JSON w katalogu danych aplikacji z `path_provider_linux`, czyli `~/.local/share/pl.tutorial.pulpit/shared_preferences.json`:

```dart zrodlo
  final String fileLocation = path.join(directory, '$fileName.json');
```

Każda zmiana zapisuje cały plik od nowa (`localDataFile.writeAsStringSync(stringMap)`), bez pliku tymczasowego jak w zapisie atomowym z modułu 2.1. Po przykładzie z modułu 2.1 plik zawiera jeden obiekt: `{"pliki.ostatnie":[…]}`.

Klucze mają w obu systemach te nazwy, które podajesz. Stare API `SharedPreferences.getInstance()` dopisuje do każdego klucza przedrostek `flutter.` (`_prefix = 'flutter.'` w `shared_preferences_legacy.dart`), więc dane zapisane starym API nie są widoczne pod tymi samymi nazwami w nowym. Przy przejściu ze starego API na nowe trzeba je przenieść: to też migracja (sekcja 4).

Preferencje nadają się do małych ustawień: rozmiar okna, język, ostatnie pliki. Wszystko, co rośnie z użyciem aplikacji (treść notatek, historia), lepiej trzymać w pliku albo bazie w katalogu danych aplikacji. Na Linuksie każdy zapis preferencji przepisuje cały plik.

## 3. Sesja: notatki, które przeżyją zamknięcie

### Format pliku

Sesja to JSON w `sesja.json` w katalogu danych aplikacji. Pierwsze pole to numer wersji formatu: bez niego nowa wersja aplikacji nie odróżni starego pliku od uszkodzonego (sekcja 4). `sesjaDoJson` zapisuje wszystkie pola `Notatka`, także `zapisany`, czyli tekst z ostatniego zapisu: po przywróceniu notatka z niezapisanymi zmianami dalej ma kropkę na liście, a Zapisz jest włączone.

```dart nocheck
String sesjaDoJson(StanNotatnika stan) => jsonEncode({
  'wersja': wersjaSesji,
  'wybrana': stan.wybrana,
  'notatki': [
    for (final notatka in stan.notatki)
      {
        'numer': notatka.numer,
        'tekst': notatka.tekst,
        'zapisany': notatka.zapisany,
        'sciezka': notatka.sciezka,
        'koniecLinii': notatka.koniecLinii,
      },
  ],
});
```

Odczyt daje jeden z trzech wyników, opisanych klasą zapieczętowaną (`sealed`), żeby `switch` po wyniku musiał obsłużyć wszystkie: `BrakSesji` (brak pliku albo plik uszkodzony), `Przywrocona` ze stanem notatnika i `NowszaWersja`. Pola notatki sprawdza wzorzec mapy w `switch`, który naraz wymaga obecności kluczy i właściwych typów wartości. `'sciezka': final String? sciezka` przyjmuje `null`, ale sam klucz musi być w mapie, dlatego `sesjaDoJson` zapisuje go zawsze. Jedna zła notatka albo indeks `wybrana` spoza listy unieważnia całą sesję: lepiej zacząć od pustej notatki, niż pokazać połowę stanu. Ma to swój koszt: po `BrakSesji` autozapis działa, więc pierwsza zmiana nadpisze uszkodzony plik. W aplikacji produkcyjnej zmień wcześniej jego nazwę, np. na `sesja.json.uszkodzona`, żeby dało się odzyskać z niego tekst.

```dart nocheck
Notatka? _notatka(Object? json) => switch (json) {
  {
    'numer': final int numer,
    'tekst': final String tekst,
    'zapisany': final String zapisany,
    'sciezka': final String? sciezka,
    'koniecLinii': final String koniecLinii,
  } =>
```

Pełny plik z migracją omawia sekcja 4.

### Przywracanie stanu notatnika

`Notatnik` z modułu 1.2 potrzebuje jednej metody, która zastąpi cały stan sesją:

```diff
     );
   }
 
+  /// Zastępuje cały stan, np. sesją z poprzedniego uruchomienia (moduł 2.2).
+  void przywroc(StanNotatnika stan) => state = stan;
+
   /// Przenosi notatkę z pozycji [z] na pozycję [na]. Wybrana zostaje wybrana.
   void przenies(int z, int na) {
     final biezaca = state.biezaca;
```

### Autozapis

`Autozapis` to provider bez wartości (`void build()`), który tylko obserwuje notatnik. `ref.listen` woła funkcję po każdej zmianie stanu, a ta przesuwa licznik: sesja trafia na dysk sekundę po ostatniej zmianie, a nie po każdym naciśnięciu klawisza. Zapis używa `zapiszAtomowo` z modułu 2.1, więc przerwany zapis nie zniszczy poprzedniej sesji.

Ostatnia sekunda pisania zginęłaby przy wyjściu, dlatego `Autozapis` rejestruje też `AppLifecycleListener` z `onExitRequested` (moduł 1.1): przed zamknięciem aplikacji zapisuje od razu i dopiero wtedy zgadza się na wyjście (`AppExitResponse.exit`). Oba sprząta `ref.onDispose`.

`przywrocSesje` czyta plik i włącza autozapis. Provider `Autozapis` jest zwykłym providerem (bez `keepAlive`), bo słucha notatnika, który też nim jest, a `riverpod_lint` nie pozwala providerowi `keepAlive` używać zwykłych (`only_use_keep_alive_inside_keep_alive`). Przy życiu trzyma go `kontener.listen` do końca programu. Gdy plik zapisała nowsza wersja aplikacji, funkcja nie włącza autozapisu wcale, żeby go nie nadpisać. Plik nieczytelny, w tym taki, który nie jest UTF-8, `readAsString` zgłasza jako `FileSystemException`.

```dart
// plik: lib/m2_2/autozapis.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_2/notatnik.dart';
import '../m2_1/zapis.dart';
import 'sesja.dart';

part 'autozapis.g.dart';

/// Plik sesji. Podstawia go main() (w katalogu danych aplikacji) albo test.
@Riverpod(keepAlive: true)
File plikSesji(Ref ref) =>
    throw UnimplementedError('Podstaw plik sesji w overrides');

/// Zapisuje sesję sekundę po ostatniej zmianie notatnika i przed wyjściem.
/// Działa, dopóki ktoś go słucha (przywrocSesje słucha do końca programu).
@riverpod
class Autozapis extends _$Autozapis {
  static const opoznienie = Duration(seconds: 1);
  Timer? _odlozony;

  @override
  void build() {
    ref.listen(notatnikProvider, (_, _) {
      _odlozony?.cancel();
      _odlozony = Timer(opoznienie, zapisz);
    });
    final cyklZycia = AppLifecycleListener(
      onExitRequested: () async {
        await zapisz();
        return AppExitResponse.exit;
      },
    );
    ref.onDispose(() {
      _odlozony?.cancel();
      cyklZycia.dispose();
    });
  }

  Future<void> zapisz() async {
    _odlozony?.cancel();
    final json = sesjaDoJson(ref.read(notatnikProvider));
    await zapiszAtomowo(ref.read(plikSesjiProvider).path, utf8.encode(json));
  }
}

/// Wczytuje sesję do notatnika i włącza autozapis. Sesji z nowszej wersji
/// aplikacji nie wczytuje i autozapisu nie włącza, żeby jej nie nadpisać.
Future<OdczytSesji> przywrocSesje(ProviderContainer kontener) async {
  final plik = kontener.read(plikSesjiProvider);
  OdczytSesji odczyt;
  try {
    odczyt = odczytajSesje(await plik.readAsString());
  } on FileSystemException {
    odczyt = const BrakSesji(); // pierwszy start albo plik nieczytelny
  }
  if (odczyt is NowszaWersja) return odczyt;
  kontener.listen(autozapisProvider, (_, _) {});
  if (odczyt case Przywrocona(:final stan)) {
    kontener.read(notatnikProvider.notifier).przywroc(stan);
  }
  return odczyt;
}
```

### Notatnik z sesją

Nowy przykład nie kopiuje ekranu: używa `EkranPlikow` z modułu 2.1 i dodaje tylko własne `main`. Sesję trzeba wczytać przed pierwszą klatką, więc `main` tworzy `ProviderContainer` ręcznie i podaje go do `UncontrolledProviderScope`, jak w module 1.1. Plik sesji leży w katalogu z `getApplicationSupportDirectory()`.

```dart
// plik: lib/m2_2/notatnik_z_sesja.dart
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m1_1/preferencje.dart';
import '../m1_2/notatnik_z_menu.dart';
import '../m1_5/upuszczanie.dart';
import '../m2_1/notatnik_z_plikami.dart';
import '../m2_1/ostatnie.dart';
import 'autozapis.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {OstatnioOtwierane.klucz},
    ),
  );
  final dane = await getApplicationSupportDirectory();
  final kontener = ProviderContainer(
    overrides: [
      preferencjeProvider.overrideWithValue(preferencje),
      plikSesjiProvider.overrideWithValue(File('${dane.path}/sesja.json')),
    ],
  );
  await przywrocSesje(kontener);
  runApp(
    UncontrolledProviderScope(
      container: kontener,
      child: const AplikacjaNotatnika(
        ekran: UpuszczaniePlikow(child: EkranPlikow()),
      ),
    ),
  );
}
```

```console
$ flutter run -d macos -t lib/m2_2/notatnik_z_sesja.dart
```

Wpisz coś w notatkę, zamknij okno i uruchom przykład jeszcze raz: tekst wraca, a notatka dalej jest oznaczona jako niezapisana. Na Linuksie (`-d linux`) tekst nie ginie także wtedy, gdy zamkniesz okno ułamek sekundy po wpisaniu, przed upływem sekundy autozapisu: zapisze go `onExitRequested`. Plik `~/.local/share/pl.tutorial.pulpit/sesja.json` ma wtedy na przykład taką treść:

```console
{"wersja":2,"wybrana":0,"notatki":[{"numer":1,"tekst":"sesja z Linuksa","zapisany":"","sciezka":null,"koniecLinii":"\n"}]}
```

Na macOS plik sesji powstaje w `~/Library/Containers/pl.tutorial.pulpit/Data/Library/Application Support/pl.tutorial.pulpit/`. Jeśli zamkniesz aplikację poleceniem `osascript -e 'tell application id "pl.tutorial.pulpit" to quit'`, `osascript` zgłosi „User cancelled. (-128)”, choć aplikacja się zamknie. To skutek mechanizmu z modułu 1.1: `applicationShouldTerminate` odpowiada systemowi `NSTerminateCancel`, pyta Darta i dopiero po jego zgodzie kończy aplikację sam.

## 4. Migracja danych

Format sesji kiedyś się zmieni. Nowa wersja aplikacji musi wtedy przeczytać plik zapisany przez starą, a stara (użytkownik może wrócić do poprzedniej wersji) nie powinna zniszczyć pliku nowej. Numer wersji w pliku rozwiązuje oba problemy.

Załóżmy, że pierwsza wersja notatnika zapisywała same teksty notatek: `{"wersja": 1, "notatki": ["zakupy", ""]}`. Obecny format to wersja 2. **Migracja** to funkcja, która zamienia JSON jednej wersji na JSON następnej. Mapa `_migracje` trzyma je pod numerem wersji źródłowej, a odczyt stosuje je po kolei: plik w wersji 1 przy formacie 4 przeszedłby przez 1→2, 2→3 i 3→4. Każda nowa wersja formatu to jedna nowa funkcja, a starych nie trzeba zmieniać.

```dart nocheck
const wersjaSesji = 2;

typedef Json = Map<String, Object?>;

/// Migracje: wersja → funkcja, która zamienia JSON tej wersji na następną.
const _migracje = <int, Json Function(Json)>{1: _z1Na2};
```

Notatki z wersji 1 nie miały numerów ani plików. Migracja numeruje je od 1, a `zapisany` ustawia na pusty tekst: notatka bez pliku nigdzie nie była zapisana, więc niepusta jest „niezapisana”.

```dart nocheck
Json _z1Na2(Json json) {
  final teksty = json['notatki'] as List;
  return {
    'wersja': 2,
    'wybrana': teksty.isEmpty ? null : 0,
```

`odczytajSesje` najpierw sprawdza numer wersji. Wersja wyższa niż znana to plik z przyszłości: wynik `NowszaWersja`, a `przywrocSesje` nie włącza autozapisu. Wersja niższa przechodzi przez migracje. Migracje używają rzutowań (`as List`), więc plik w nieoczekiwanym kształcie kończy się `TypeError`, który odczyt zamienia na `BrakSesji`. Brak migracji dla jakiejś wersji to też `BrakSesji`.

```dart nocheck
  var wersja = json['wersja'] as int;
  if (wersja > wersjaSesji) return NowszaWersja(wersja);
  while (wersja < wersjaSesji) {
    final migracja = _migracje[wersja];
    if (migracja == null) return const BrakSesji();
    try {
      json = migracja(json as Json);
    } on TypeError {
      return const BrakSesji();
    }
    wersja++;
  }
```

<details><summary>Pełny plik: <code>lib/m2_2/sesja.dart</code> (127 linii)</summary>

```dart
// plik: lib/m2_2/sesja.dart
import 'dart:convert';

import '../m1_2/notatnik.dart';

/// Wersja formatu pliku sesji. Przy każdej zmianie formatu zwiększ ją
/// i dopisz do [_migracje] funkcję z poprzedniej wersji.
const wersjaSesji = 2;

typedef Json = Map<String, Object?>;

/// Migracje: wersja → funkcja, która zamienia JSON tej wersji na następną.
const _migracje = <int, Json Function(Json)>{1: _z1Na2};

/// Wersja 1 zapisywała same teksty notatek. Wersja 2 dodała numer, plik,
/// koniec linii, tekst z ostatniego zapisu i wybraną notatkę.
Json _z1Na2(Json json) {
  final teksty = json['notatki'] as List;
  return {
    'wersja': 2,
    'wybrana': teksty.isEmpty ? null : 0,
    'notatki': [
      for (final (i, tekst) in teksty.indexed)
        {
          'numer': i + 1,
          'tekst': tekst,
          'zapisany': '',
          'sciezka': null,
          'koniecLinii': '\n',
        },
    ],
  };
}

/// Wynik odczytu pliku sesji.
sealed class OdczytSesji {
  const OdczytSesji();
}

/// Brak pliku albo plik uszkodzony: notatnik startuje od pustej notatki.
class BrakSesji extends OdczytSesji {
  const BrakSesji();
}

class Przywrocona extends OdczytSesji {
  const Przywrocona(this.stan);
  final StanNotatnika stan;
}

/// Plik zapisała nowsza wersja aplikacji. Tej wersji nie wolno go nadpisać.
class NowszaWersja extends OdczytSesji {
  const NowszaWersja(this.wersja);
  final int wersja;
}

String sesjaDoJson(StanNotatnika stan) => jsonEncode({
  'wersja': wersjaSesji,
  'wybrana': stan.wybrana,
  'notatki': [
    for (final notatka in stan.notatki)
      {
        'numer': notatka.numer,
        'tekst': notatka.tekst,
        'zapisany': notatka.zapisany,
        'sciezka': notatka.sciezka,
        'koniecLinii': notatka.koniecLinii,
      },
  ],
});

OdczytSesji odczytajSesje(String tekst) {
  Object? json;
  try {
    json = jsonDecode(tekst);
  } on FormatException {
    return const BrakSesji();
  }
  if (json is! Json || json['wersja'] is! int) return const BrakSesji();
  var wersja = json['wersja'] as int;
  if (wersja > wersjaSesji) return NowszaWersja(wersja);
  while (wersja < wersjaSesji) {
    final migracja = _migracje[wersja];
    if (migracja == null) return const BrakSesji();
    try {
      json = migracja(json as Json);
    } on TypeError {
      return const BrakSesji();
    }
    wersja++;
  }
  return switch (_stan(json)) {
    final stan? => Przywrocona(stan),
    null => const BrakSesji(),
  };
}

StanNotatnika? _stan(Object? json) {
  if (json case {
    'wybrana': final int? wybrana,
    'notatki': final List<Object?> lista,
  }) {
    final notatki = [for (final element in lista) ?_notatka(element)];
    final poprawna =
        wybrana == null || (wybrana >= 0 && wybrana < notatki.length);
    if (notatki.length == lista.length && poprawna) {
      return StanNotatnika(notatki: notatki, wybrana: wybrana);
    }
  }
  return null;
}

Notatka? _notatka(Object? json) => switch (json) {
  {
    'numer': final int numer,
    'tekst': final String tekst,
    'zapisany': final String zapisany,
    'sciezka': final String? sciezka,
    'koniecLinii': final String koniecLinii,
  } =>
    Notatka(
      numer: numer,
      tekst: tekst,
      zapisany: zapisany,
      sciezka: sciezka,
      koniecLinii: koniecLinii,
    ),
  _ => null,
};
```

</details>

Przetestuj zapis i odczyt wersji 2, migrację z wersji 1, uszkodzone pliki, autozapis po sekundzie, zapis przy prośbie o wyjście i to, że plik w wersji 3 zostaje nietknięty. Zachowaj w testach po jednym prawdziwym pliku z każdej starej wersji: migracji nie sprawdzisz na danych, które tworzy obecny kod. Prośbę o wyjście wyślij tak, jak robi to embedder: wiadomością `System.requestAppExit` na kanale `SystemChannels.platform`.

> **Na desktopie:** te same zasady dotyczą preferencji. Gdy zmieniasz znaczenie albo format klucza (np. geometria okna w innych jednostkach), zapisz nową wartość pod nowym kluczem albo dodaj klucz z numerem wersji preferencji i migruj przy starcie. Stara wersja aplikacji nie zrozumie nowego formatu pod starym kluczem.

## 5. Jedna instancja aplikacji

Sesja ma słaby punkt: dwie działające instancje notatnika. Każda ma własny stan i każda zapisuje go do tego samego `sesja.json`, więc po zamknięciu obu zostaje sesja tej zamkniętej później, a notatki drugiej przepadają. Podobnie z preferencjami na Linuksie: każda instancja trzyma własną kopię w pamięci i przepisuje cały plik.

### macOS: robi to system

Na macOS aplikacje uruchamia LaunchServices (Finder, Dock, Spotlight, polecenie `open`). Gdy aplikacja już działa, LaunchServices ją aktywuje zamiast uruchamiać drugą. Widać to na zbudowanym `pulpit.app`:

```console
$ open build/macos/Build/Products/Release/pulpit.app
$ open build/macos/Build/Products/Release/pulpit.app
$ pgrep -x pulpit | wc -l
       1
$ build/macos/Build/Products/Release/pulpit.app/Contents/MacOS/pulpit &
$ pgrep -x pulpit | wc -l
       2
$ open -n build/macos/Build/Products/Release/pulpit.app
$ pgrep -x pulpit | wc -l
       3
```

Drugą instancję daje tylko bezpośrednie uruchomienie pliku wykonywalnego albo `open -n` („nowa instancja”). Użytkownik zwykle tego nie robi, więc notatnik na macOS nie potrzebuje kodu.

### Linux: `GApplication` i D-Bus

Na Linuksie każde uruchomienie programu to nowy proces. Unikalność daje `GApplication`: pierwsza instancja rejestruje swój identyfikator (`pl.tutorial.pulpit`) na sesyjnej szynie D-Bus, a kolejne go tam znajdują, wysyłają do pierwszej żądanie `activate` i kończą się. Szablon Fluttera wyłącza to flagą `G_APPLICATION_NON_UNIQUE` w `my_application_new`.

Sama zmiana flagi nie wystarczy. Drugie uruchomienie kończy się (kod wyjścia 0), ale pierwsza instancja dostaje `activate`, a `my_application_activate` z szablonu za każdym razem tworzy nowe okno i nowy `FlView`, czyli drugi silnik Fluttera w tym samym procesie. W dzienniku pojawia się „Failed to setup compositor shaders, unable to make OpenGL context current”, a nowe okno (z tytułem „pulpit” z kodu natywnego) zostaje puste:

![Dwa okna jednej instancji na Linuksie: notatnik i przed nim puste okno „pulpit” z drugim silnikiem Fluttera](img/m2_2_druga_instancja_linux.png)

Dlatego `activate` musi najpierw sprawdzić, czy okno już jest. `gtk_application_get_windows` zwraca listę okien aplikacji; jeśli nie jest pusta, `gtk_window_present` wyciąga pierwsze okno na wierzch i funkcja kończy działanie. `G_APPLICATION_DEFAULT_FLAGS` to „bez flag”, czyli zwykła unikalna aplikacja. Ta nazwa istnieje od GLib 2.74; starsza `G_APPLICATION_FLAGS_NONE` jest od tej wersji przestarzała (`gio/gioenums.h`).

```diff
 static void my_application_activate(GApplication* application) {
   MyApplication* self = MY_APPLICATION(application);
 
+  // Jedna instancja (moduł 2.2): kolejne uruchomienie programu wywołuje
+  // activate w działającej instancji. Okno już jest, więc tylko je pokaż.
+  GList* okna = gtk_application_get_windows(GTK_APPLICATION(application));
+  if (okna != nullptr) {
+    gtk_window_present(GTK_WINDOW(okna->data));
+    return;
+  }
+
   GtkWindow* window =
       GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
   // Rozmiar startowy okna, jak setContentSize na macOS.
 …
 
   return MY_APPLICATION(g_object_new(my_application_get_type(),
                                      "application-id", APPLICATION_ID, "flags",
-                                     G_APPLICATION_NON_UNIQUE, nullptr));
+                                     G_APPLICATION_DEFAULT_FLAGS, nullptr));
 }
```

<details><summary>Pełny plik po zmianach: <code>linux/runner/my_application.cc</code> (140 linii)</summary>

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

Po tej zmianie (np. w Debianie 12 z GLib 2.74) w sesji z szyną D-Bus drugie uruchomienie kończy się kodem 0, działa jeden proces z jednym oknem, a tekst wpisany w pierwszej instancji zostaje. Bez dostępnej szyny (`DBUS_SESSION_BUS_ADDRESS=unix:path=/nie/ma`) `GApplication` nie ma gdzie się zarejestrować i obie instancje działają osobno, jak przed zmianą. Argumenty drugiego uruchomienia przepadają; aplikacja, która ma otwierać pliki podane w wierszu poleceń w działającej instancji, potrzebuje flagi `G_APPLICATION_HANDLES_OPEN` i obsługi sygnału `open`.

Zmiana dotyczy całego projektu: wszystkie przykłady mają ten sam identyfikator, więc na Linuksie naraz działa jeden z nich.

## 6. Odinstalowanie: czego nie ma

Ani macOS, ani Linux nie dają aplikacji zdarzenia „odinstalowano”: aplikacja nie dostaje szansy, żeby po sobie posprzątać. Na macOS aplikację usuwa się, usuwając pakiet `.app`, a kontener `~/Library/Containers/pl.tutorial.pulpit` (sesja, preferencje, pamięć podręczna) zostaje na dysku. Na Linuksie menedżer pakietów (`apt remove`, a nawet `apt purge`) usuwa tylko pliki, które sam zainstalował, i nie zagląda do katalogów domowych użytkowników, więc `~/.local/share/pl.tutorial.pulpit` i `~/.cache/pl.tutorial.pulpit` zostają. Paczki dla obu systemów opisują moduły 4.1 i 4.2.

Co z tym zrobić:

- trzymaj wszystkie dane w katalogach z `path_provider` (z identyfikatorem aplikacji), żeby dało się je znaleźć i usunąć jednym poleceniem;
- napisz w dokumentacji, gdzie leżą dane na każdym systemie (tabela z sekcji 1);
- daj w aplikacji polecenie „Usuń dane aplikacji” (ćwiczenie 3).

## Ćwiczenia

### Ćwiczenie 1: Powiedz użytkownikowi (Zadanie)

Gdy `przywrocSesje` zwróci `NowszaWersja`, notatnik startuje pusty i niczego nie zapisuje, a użytkownik nie wie dlaczego. Napisz w `lib/m2_2/cwiczenie_nowsza.dart` widget `OstrzezenieSesji({required OdczytSesji odczyt, required Widget child})`, który w takim przypadku po pierwszej klatce pokaże `SnackBar` z kluczem `daneNowszaSesja` (z numerem wersji), a w pozostałych tylko `child`. W `main` owiń nim ekran: `OstrzezenieSesji(odczyt: await przywrocSesje(kontener), child: …)`.

<details>
<summary>Rozwiązanie referencyjne</summary>

`ScaffoldMessenger` istnieje dopiero po zbudowaniu drzewa, a `SnackBar` potrzebuje `Scaffold` pod nim, więc komunikat idzie w `addPostFrameCallback`. `mounted` chroni przed widgetem usuniętym przed tą klatką.

```dart
// plik: lib/m2_2/cwiczenie_nowsza.dart
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'sesja.dart';

/// Po pierwszej klatce mówi użytkownikowi, że sesji z nowszej wersji
/// aplikacji ta wersja nie wczyta ani nie nadpisze.
class OstrzezenieSesji extends StatefulWidget {
  const OstrzezenieSesji({
    super.key,
    required this.odczyt,
    required this.child,
  });

  final OdczytSesji odczyt;
  final Widget child;

  @override
  State<OstrzezenieSesji> createState() => _OstrzezenieSesjiState();
}

class _OstrzezenieSesjiState extends State<OstrzezenieSesji> {
  @override
  void initState() {
    super.initState();
    if (widget.odczyt case NowszaWersja(:final wersja)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.daneNowszaSesja(wersja))),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
```

W testach sprawdź komunikat dla `NowszaWersja(3)` i jego brak dla `BrakSesji`.

</details>

### Ćwiczenie 2: Pliki tymczasowe na macOS (Przewidź wynik)

Notatnik zapisuje podgląd wydruku do `getTemporaryDirectory()` i nigdy go nie usuwa. Co znajdziesz w tym katalogu po tygodniu używania na macOS, a co na Linuksie po ponownym uruchomieniu komputera?

<details>
<summary>Odpowiedź</summary>

Na macOS `getTemporaryDirectory()` to `Library/Caches/pl.tutorial.pulpit` w kontenerze, ten sam katalog co `getApplicationCacheDirectory()` (sekcja 1). Pliki zostają między uruchomieniami, więc po tygodniu będą tam wszystkie podglądy z tygodnia. Na Linuksie to `$TMPDIR` albo `/tmp`, katalog wspólny dla systemu; czy przetrwa ponowne uruchomienie, zależy od dystrybucji (np. `/tmp` w pamięci RAM jest czyszczony). Na żadnym systemie nie licz, że ktoś posprząta za ciebie: usuwaj pliki tymczasowe, gdy przestają być potrzebne.

</details>

### Ćwiczenie 3: Usuń dane aplikacji (Zadanie)

Napisz w `lib/m2_2/cwiczenie_usun.dart` funkcję `usunDaneAplikacji(List<Directory> katalogi, SharedPreferencesWithCache preferencje)`, która usuwa zawartość podanych katalogów i wszystkie preferencje. Katalogi przychodzą w argumencie, żeby test mógł podać katalog tymczasowy; aplikacja poda wynik `getApplicationSupportDirectory()` i `getApplicationCacheDirectory()`.

<details>
<summary>Rozwiązanie referencyjne</summary>

Funkcja usuwa zawartość, a nie same katalogi: `path_provider` i tak tworzy je przy następnym wywołaniu, a działająca aplikacja może mieć w nich otwarte pliki. Nieistniejący katalog pomija.

```dart
// plik: lib/m2_2/cwiczenie_usun.dart
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

/// Usuwa wszystko, co aplikacja zostawiła na dysku: zawartość podanych
/// katalogów (np. danych i pamięci podręcznej) i preferencje.
Future<void> usunDaneAplikacji(
  List<Directory> katalogi,
  SharedPreferencesWithCache preferencje,
) async {
  for (final katalog in katalogi) {
    if (!await katalog.exists()) continue;
    await for (final element in katalog.list()) {
      await element.delete(recursive: true);
    }
  }
  await preferencje.clear();
}
```

`SharedPreferencesWithCache.clear()` usuwa tylko klucze z `allowList` tej instancji. Jeśli preferencje tworzysz w kilku miejscach z różnymi listami, wyczyść każdą albo użyj `SharedPreferencesAsync().clear()`. Po usunięciu sesji wyłącz autozapis (`kontener.dispose()` albo zakończenie aplikacji), bo inaczej zapisze ją z powrotem po następnej zmianie.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Kiedy / uwagi |
|---|---|---|
| `getApplicationSupportDirectory()` | katalog danych aplikacji | macOS: `Library/Application Support/<id>` w kontenerze; Linux: `$XDG_DATA_HOME/<id>` |
| `getApplicationCacheDirectory()` | pamięć podręczna | macOS: `Library/Caches/<id>`; Linux: `$XDG_CACHE_HOME/<id>` |
| `getTemporaryDirectory()` | pliki tymczasowe | macOS: to samo co pamięć podręczna; Linux: `$TMPDIR` albo `/tmp`, wspólny |
| `getApplicationDocumentsDirectory()` | „dokumenty” | macOS w piaskownicy: `Documents` w kontenerze; Linux: `xdg-user-dir`, bez niego wyjątek |
| `getDownloadsDirectory()` | Pobrane | `null`, gdy system nie zna |
| `NSUserDefaults` / plist | preferencje na macOS | `Library/Preferences/<id>.plist`; zapisuje `cfprefsd` z opóźnieniem, czytaj `defaults read` |
| `shared_preferences.json` | preferencje na Linuksie | w katalogu danych aplikacji; każdy zapis przepisuje cały plik |
| `'wersja'` w pliku + `_migracje` | migracja formatu | migracje po kolei; nowszej wersji nie nadpisuj |
| `ref.listen` + `Timer` | autozapis po ostatniej zmianie | plus `onExitRequested` dla ostatniej chwili |
| `G_APPLICATION_DEFAULT_FLAGS` | jedna instancja na Linuksie | wymaga D-Bus; w `activate` sprawdź `gtk_application_get_windows` |
| LaunchServices | jedna instancja na macOS | `open -n` i bezpośrednie uruchomienie pliku wykonywalnego dają drugą |

## Podsumowanie

1. `path_provider` zamienia umowy systemów na funkcje Darta. Na macOS w piaskownicy wszystko leży w kontenerze `~/Library/Containers/<id>`, także „dokumenty”; na Linuksie katalogi wynikają ze zmiennych XDG i identyfikatora aplikacji.
2. Dane aplikacji trzymaj w katalogu wsparcia, odtwarzalne w pamięci podręcznej, dokumenty użytkownika tylko tam, gdzie wskaże w panelu. Pliki tymczasowe na macOS nie znikają same.
3. `shared_preferences` to plist w `Library/Preferences` (macOS) albo `shared_preferences.json` w katalogu danych (Linux). Nadaje się do małych ustawień; większe dane idą do pliku albo bazy.
4. Plik z danymi aplikacji ma numer wersji formatu. Nowa wersja migruje stare pliki krok po kroku, stara nie nadpisuje plików z przyszłości, a uszkodzony plik daje czysty start.
5. Dwie instancje nadpisują sobie dane. macOS uruchamia jedną sam; na Linuksie trzeba zdjąć `G_APPLICATION_NON_UNIQUE` i w `activate` tylko pokazać istniejące okno.
6. Odinstalowanie nie usuwa danych na żadnym z systemów. Trzymaj je w znanych katalogach i daj użytkownikowi polecenie, które je usuwa.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.1 Pliki](01-pliki.md) · **Następny moduł:** [2.3 Zasobnik i okna](03-zasobnik-okna.md) · [Spis treści](../../README.md#część-4-flutter-na-desktopie-macos-i-linux)
