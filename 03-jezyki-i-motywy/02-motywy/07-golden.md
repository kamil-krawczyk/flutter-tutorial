---
id: "2.7"
title: "Testy golden"
difficulty: "advanced"
section: "02-motywy"
prerequisites:
  - "Dostępność wyglądu"
---

# 2.7 Testy golden

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** [Dostępność wyglądu](06-dostepnosc.md), [Skórki z pliku](05-skorki.md), [Proces tłumaczenia](../01-jezyki/07-proces.md) (pseudolokalizacja, czcionka testowa, `tool/ci.sh`)
- **Cele nauki:**
  1. Porównywać wygląd ekranu z zapisanym obrazem przez `matchesGoldenFile` i aktualizować obrazy przez `--update-goldens`
  2. Zbudować macierz zdjęć: języki pl, en i ar, jasny i ciemny motyw, wszystkie skórki, wysoki kontrast i pseudolokalizacja
  3. Ładować w testach prawdziwe kroje (Roboto, Noto Sans Arabic, ikony Material) zamiast czcionki testowej i wiedzieć, skąd wziąć pliki i licencje
  4. Rozumieć, dlaczego obrazy różnią się między systemami, i wybrać sposób: osobne obrazy dla systemu, tolerancja albo jedno środowisko
  5. Czytać raport z nieudanego porównania i włączyć testy golden do `tool/ci.sh`

---

Testy z modułów 2.1–2.6 sprawdzają kolory ról, kontrast, rozmiary i wybór motywu. Nie sprawdzają, jak ekran **wygląda**: czy przycisk nie zmienił kształtu po zmianie skórki, czy arabski pasek ma ikonę po właściwej stronie, czy po aktualizacji pakietu karta nie dostała innego cienia. Tego pilnuje test golden. Robi zdjęcie widgetu, a potem porównuje je piksel po pikselu z obrazem zapisanym w repozytorium, czyli **goldenem**.

Ręczne przejrzenie wszystkich połączeń języka, jasności i skórki po każdej zmianie nie wchodzi w grę, bo szybko robi się z tego kilkadziesiąt ekranów. Golden przejmuje tę pracę: człowiek ogląda obraz raz, przy zatwierdzaniu wzorca, a potem tylko wtedy, gdy test zgłosi różnicę.

W tym module powstanie mały ekran „Przegląd motywu” i 23 goldeny: trzy skórki w trzech językach i dwóch jasnościach, wysoki kontrast, pseudolokalizacja, tekst 200% i ten sam ekran w czcionce testowej. Testy rysują prawdziwymi krojami, więc obrazy wyglądają jak aplikacja, a nie jak rząd prostokątów.

## 1. `matchesGoldenFile` w pigułce

Test golden to zwykły test widgetu z jednym dopasowaniem:

```dart nocheck
          await expectLater(
            find.byType(EkranPrzegladu),
            matchesGoldenFile('$katalog/$nazwa.png'),
          );
```

`matchesGoldenFile` robi zdjęcie najbliższej warstwy `RepaintBoundary` nad znalezionym widgetem (`captureImage` w `flutter_test`), koduje je jako PNG i przekazuje do `goldenFileComparator`. Domyślny komparator, `LocalFileComparator`, czyta plik obok testu: ścieżka w `matchesGoldenFile` jest względna wobec katalogu pliku testów. Ustawia go bootstrap `flutter test` przed `main()` testu (`flutter_platform.dart` w `flutter_tools`), razem ze zmienną `autoUpdateGoldenFiles`.

Za pierwszym razem pliku nie ma i test kończy się błędem `Could not be compared against non-existent file`. Obrazy tworzy dopiero uruchomienie z flagą:

```console
$ flutter test -j 2 test/m2_7 --update-goldens
```

Z `--update-goldens` komparator nie porównuje, tylko zapisuje zdjęcie (i tworzy brakujące katalogi). Test przechodzi zawsze, więc nowy golden trzeba obejrzeć, zanim trafi do repozytorium. Kolejne uruchomienia bez flagi porównują.

Porównanie jest dokładne: piksel różni się, gdy różni się choć jeden kanał RGBA o jedną jednostkę (`compareLists` w `_goldens_io.dart`). Dla tego samego kodu, tej samej wersji Fluttera i tego samego systemu wynik jest powtarzalny: wszystkie testy tego modułu przechodzą przy kolejnych uruchomieniach bez żadnej tolerancji.

## 2. Ekran do zdjęć

Golden całego ekranu ustawień ze wszystkimi kontrolkami byłby wysoki i zmieniałby się przy każdej nowej opcji. Lepiej zrobić mały ekran, który zawiera to, co zmienia motyw: pasek z tytułem i ikoną, trzy rodzaje przycisków, pole tekstowe z ikoną, zdanie z liczbą z [modułu 1.2](../01-jezyki/02-arb.md) i dwie karty projektów z [modułu 2.2](02-tokeny.md). Ekran korzysta z ramy modułu 2.6, więc działa też z wysokim kontrastem.

<details><summary>Pełny plik: <code>lib/m2_7/przeglad.dart</code> (96 linii)</summary>

```dart
// plik: lib/m2_7/przeglad.dart
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m1_4/jezyk.dart';
import '../m1_4/preferencje.dart';
import '../m2_2/statusy.dart';
import '../m2_3/tryb_motywu.dart';
import '../m2_4/wybrany_akcent.dart';
import '../m2_5/wybrana_skorka.dart';
import '../m2_6/aplikacja_dostepnosci.dart';
import '../m2_6/ustawienia_dostepnosci.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/tokeny.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {
        WybranyJezyk.klucz,
        WybranyMotyw.klucz,
        ...WybranyAkcent.klucze,
        WybranaSkorka.klucz,
        SkorkaZAdresu.klucz,
        ...UstawieniaDostepnosci.klucze,
      },
    ),
  );
  final wbudowane = await wczytajWbudowane(rootBundle);
  runApp(
    ProviderScope(
      overrides: [
        preferencjeProvider.overrideWithValue(preferencje),
        wbudowaneSkorkiProvider.overrideWithValue(wbudowane),
      ],
      child: const AplikacjaDostepnosci(ekran: EkranPrzegladu()),
    ),
  );
}

/// Mały ekran z tym, co zmienia motyw: pasek, przyciski, pole,
/// karty projektów i zdanie z liczbą. Testy golden robią mu zdjęcia.
class EkranPrzegladu extends StatelessWidget {
  const EkranPrzegladu({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final wymiary = context.wymiary;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.goldenTytul),
        actions: [
          IconButton(
            onPressed: () {},
            tooltip: l10n.dostepnoscTytul,
            icon: const Icon(Icons.contrast),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.all(wymiary.odstepDuzy),
        children: [
          Wrap(
            spacing: wymiary.odstepSredni,
            runSpacing: wymiary.odstepSredni,
            children: [
              FilledButton(onPressed: () {}, child: Text(l10n.anatomiaZapisz)),
              FilledButton.tonal(
                onPressed: () {},
                child: Text(l10n.anatomiaSzkic),
              ),
              OutlinedButton(
                onPressed: () {},
                child: Text(l10n.anatomiaAnuluj),
              ),
            ],
          ),
          SizedBox(height: wymiary.odstepDuzy),
          TextField(
            decoration: InputDecoration(
              labelText: l10n.skorkiSzukaj,
              prefixIcon: const Icon(Icons.search),
            ),
          ),
          SizedBox(height: wymiary.odstepSredni),
          Text(l10n.arbDodalZadania('Ala', 'zenski', 3)),
          for (final projekt in projektyPrzykladowe.take(2))
            KartaProjektu(projekt),
        ],
      ),
    );
  }
}
```

</details>

Jeden nowy klucz. Dopisz do `lib/l10n/app_pl.arb`:

```json
  "goldenTytul": "Przegląd motywu",
  "@goldenTytul": {"description": "Tytuł małego ekranu z przyciskami, polem i kartami, którego zdjęcia porównują testy golden (moduł 2.7)", "x-ekran": "EkranPrzegladu, pasek aplikacji"}
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "goldenTytul": "Theme overview"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "goldenTytul": "نظرة عامة على المظهر"
```

Potem `flutter gen-l10n` i `dart run tool/generuj_pseudo.dart`.

## 3. Czcionki w goldenach

### Czcionka testowa

`flutter test` rysuje tekst czcionką testową `FlutterTest` (następczynią czcionki Ahem, od której wzięły się nazwy plików poniżej), w której znaki to kwadraty ([moduł 1.7](../01-jezyki/07-proces.md)). Dla testów układu to zaleta, dla goldenów wada. Oto `przeglad_ahem.png`, zrobiony z tego samego ekranu bez ładowania krojów:

![Ekran przeglądu w czcionce testowej: każdy znak to czarny prostokąt, litery ą, ę, ł i ikony jako puste kwadraty](img/m2_7_ahem.png)

Taki golden wykryje zmianę koloru albo odstępu, ale nie pokaże, że tekst jest ucięty w złym miejscu albo że arabski ma złą kolejność liter. Ikony też są kwadratami, bo czcionka ikon nie jest załadowana. Dokumentacja `matchesGoldenFile` (sekcja „Including Fonts” w `matchers.dart`) ostrzega przed tym i opisuje drugą drogę: załadować prawdziwe kroje przez `FontLoader`.

### `FontLoader` i pliki krojów

`FontLoader(rodzina)` rejestruje w silniku rodzinę z bajtów plików. Nazwa rodziny musi się zgadzać z tą, której szuka motyw. W testach `ThemeData.platform` to Android, więc `Typography` Materiala używa rodziny `Roboto`. Ikony Material szukają rodziny `MaterialIcons`.

Skąd wziąć pliki:

| Krój | Skąd | Licencja |
|---|---|---|
| Roboto (Regular, Medium, Bold) | SDK Fluttera, katalog `bin/cache/artifacts/material_fonts/` | Apache 2.0 (`Roboto_LICENSE.txt` obok) |
| Noto Sans Arabic (Regular, Medium, Bold) | repozytorium `notofonts/notofonts.github.io`, katalog `fonts/NotoSansArabic/unhinted/ttf/` | SIL Open Font License 1.1 (`OFL.txt` w repozytorium `notofonts/arabic`) |
| MaterialIcons | zasoby aplikacji z `uses-material-design: true` (ten sam plik leży w katalogu SDK co Roboto) | Creative Commons Attribution 4.0 (`MaterialIcons_LICENSE.txt` w katalogu SDK) |

Licencje Roboto i Noto pozwalają dołączyć pliki do repozytorium pod warunkiem dołączenia tekstu licencji. Skopiuj je do `test/fonty/` razem z plikami `Roboto-LICENSE.txt` i `NotoSansArabic-OFL.txt`. Do testów nie trzeba ich dopisywać w `pubspec.yaml`: testy czytają je przez `File`, a aplikacja ich nie dostaje. Ikony są już w zasobach testu, więc wystarczy `rootBundle.load('fonts/MaterialIcons-Regular.otf')`.

Katalog SDK znajdziesz tak:

```console
$ ls "$(dirname "$(readlink -f "$(which flutter)")")/cache/artifacts/material_fonts/" | grep Roboto-
Roboto-Black.ttf
Roboto-BlackItalic.ttf
Roboto-Bold.ttf
Roboto-BoldItalic.ttf
Roboto-Italic.ttf
Roboto-Light.ttf
Roboto-LightItalic.ttf
Roboto-Medium.ttf
Roboto-MediumItalic.ttf
Roboto-Regular.ttf
Roboto-Thin.ttf
Roboto-ThinItalic.ttf
```

### Arabski bez zapasowego kroju

Roboto nie ma liter arabskich. Na telefonie albo komputerze system dobiera wtedy zapasowy krój, ale w teście nie ma systemowych krojów i nikt niczego nie dobiera: arabski tekst to rząd pustych prostokątów, mimo że Noto Sans Arabic jest załadowany. Nie pomaga nawet dodanie plików Noto do rodziny `Roboto`. Pomaga dopiero lista `fontFamilyFallback` w stylach tekstu:

<details><summary>Pełny plik: <code>test/m2_7/fonty.dart</code> (37 linii)</summary>

```dart
// plik: test/m2_7/fonty.dart
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Ładuje prawdziwe kroje w miejsce czcionki testowej: Roboto (domyślna
/// rodzina motywu na Androidzie, czyli w testach), Noto Sans Arabic
/// i ikony Material. Pliki fontów leżą w test/fonty razem z licencjami.
Future<void> wczytajFonty() async {
  await _wczytaj('Roboto', ['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold']);
  await _wczytaj('Noto Sans Arabic', [
    'NotoSansArabic-Regular',
    'NotoSansArabic-Medium',
    'NotoSansArabic-Bold',
  ]);
  // Ikony Material są w zasobach każdej aplikacji z uses-material-design.
  final ikony = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await ikony.load();
}

Future<void> _wczytaj(String rodzina, List<String> pliki) async {
  final ladowanie = FontLoader(rodzina);
  for (final plik in pliki) {
    final bajty = File('test/fonty/$plik.ttf').readAsBytesSync();
    ladowanie.addFont(Future.value(ByteData.sublistView(bajty)));
  }
  await ladowanie.load();
}

/// Motyw, w którym znaki spoza Roboto (pismo arabskie) biorą się z Noto.
/// Test nie szuka zapasowych krojów sam: bez listy byłyby puste prostokąty.
ThemeData zFontamiTestu(ThemeData motyw) => motyw.copyWith(
  textTheme: motyw.textTheme.apply(
    fontFamilyFallback: const ['Noto Sans Arabic'],
  ),
);
```

</details>

`wczytajFonty` wywołuje `setUpAll`, raz dla pliku testów. Każdy plik testów działa w osobnym isolate'cie, a załadowanych krojów nie da się usunąć, dlatego golden w czcionce testowej ma osobny plik.

## 4. Macierz zdjęć

### Uruchomienie ekranu

`test/m2_7/pomocnicze.dart` uruchamia ekran przeglądu jak `uruchom` z modułu 2.6: język, skórka, tryb i wysoki kontrast przez preferencje, okno 400 × 480 przy `devicePixelRatio` 1. Ekran dostaje lokalny `Theme` z `zFontamiTestu`, opcjonalnie dodatkową zmianę motywu (sekcja 6) i pseudolokalizację przez `Localizations.override` z `PseudoDelegat` z [modułu 1.7](../01-jezyki/07-proces.md).

Na początku pliku są dwie wartości, które decydują o katalogu goldenów; wyjaśnia je sekcja 6:

```dart nocheck
/// Goldeny zależą od systemu, więc każdy ma swój katalog.
final katalog = 'goldeny/${Platform.operatingSystem}';

/// Bez katalogu dla tego systemu testy są pomijane, chyba że właśnie
/// tworzysz goldeny (--update-goldens).
final brakGoldenow =
    !autoUpdateGoldenFiles && !Directory('test/m2_7/$katalog').existsSync();
```

<details><summary>Pełny plik: <code>test/m2_7/pomocnicze.dart</code> (72 linie)</summary>

```dart
// plik: test/m2_7/pomocnicze.dart
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_4/preferencje.dart';
import 'package:jezyki_i_motywy/m2_3/tryb_motywu.dart';
import 'package:jezyki_i_motywy/m2_5/wybrana_skorka.dart';
import 'package:jezyki_i_motywy/m2_6/aplikacja_dostepnosci.dart';
import 'package:jezyki_i_motywy/m2_6/ustawienia_dostepnosci.dart';
import 'package:jezyki_i_motywy/m2_7/przeglad.dart';
import 'package:jezyki_i_motywy/wspolne/pseudo.dart';
import 'package:material_ui/material_ui.dart';

import '../m2_6/pomocnicze.dart';
import 'fonty.dart';

export '../m2_6/pomocnicze.dart' show wbudowane, wczytajSkorkiRaz;

/// Goldeny zależą od systemu, więc każdy ma swój katalog.
final katalog = 'goldeny/${Platform.operatingSystem}';

/// Bez katalogu dla tego systemu testy są pomijane, chyba że właśnie
/// tworzysz goldeny (--update-goldens).
final brakGoldenow =
    !autoUpdateGoldenFiles && !Directory('test/m2_7/$katalog').existsSync();

/// Rozmiar zdjęcia ekranu w pikselach.
const rozmiarZdjecia = Size(400, 480);

/// Uruchamia ekran przeglądu z prawdziwymi krojami.
Future<void> pokaz(
  WidgetTester tester, {
  String jezyk = 'pl',
  String skorka = 'domyslna',
  ThemeMode tryb = ThemeMode.light,
  bool wysokiKontrast = false,
  bool pseudo = false,
  ThemeData Function(ThemeData motyw)? zmiana,
}) async {
  tester.platformDispatcher.localesTestValue = [Locale(jezyk)];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  tester.view.physicalSize = rozmiarZdjecia;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final zapis = await preferencjeDostepnosci();
  await zapis.setString(WybranaSkorka.klucz, skorka);
  await zapis.setString(WybranyMotyw.klucz, tryb.name);
  await zapis.setBool(UstawieniaDostepnosci.kluczKontrastu, wysokiKontrast);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencjeProvider.overrideWithValue(zapis),
        wbudowaneSkorkiProvider.overrideWithValue(wbudowane),
      ],
      child: AplikacjaDostepnosci(
        ekran: Builder(
          builder: (context) => Theme(
            data: (zmiana ?? (m) => m)(zFontamiTestu(Theme.of(context))),
            child: pseudo
                ? Localizations.override(
                    context: context,
                    delegates: const [PseudoDelegat()],
                    child: const EkranPrzegladu(),
                  )
                : const EkranPrzegladu(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
```

</details>

> **Pułapka:** `pumpWidget` z nowym motywem w `MaterialApp` rysuje pierwszą klatkę **animacji** motywu, a nie motyw docelowy: `MaterialApp` przenika motywy przez `AnimatedTheme` ([moduł 2.3](03-animacja.md)). Test, który bez tego czekania porównuje dwa zdjęcia z różnymi motywami (ćwiczenie 2), może zgłosić, że są identyczne (`Expected: a value greater than <0>`, `Actual: <0.0>`), bo oba pokazują motyw sprzed zmiany. Przed zdjęciem zawsze `pumpAndSettle`.

### Testy

`test/m2_7/golden_test.dart` tworzy 18 testów macierzy, dwa z wysokim kontrastem i jeden z pseudolokalizacją. Każdy test ma nazwę równą nazwie pliku, więc po nieudanym teście wiadomo od razu, który obraz otworzyć. Adnotacja `@Tags(['golden'])` nad `library` oznacza wszystkie testy w pliku; sekcja 7 z niej korzysta.

```dart
// plik: test/m2_7/golden_test.dart
@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_7/przeglad.dart';
import 'package:material_ui/material_ui.dart';

import 'fonty.dart';
import 'pomocnicze.dart';

void main() {
  wczytajSkorkiRaz();
  setUpAll(wczytajFonty);

  for (final skorka in ['domyslna', 'kompaktowa', 'marka']) {
    for (final jezyk in ['pl', 'en', 'ar']) {
      for (final tryb in [ThemeMode.light, ThemeMode.dark]) {
        final nazwa = 'przeglad_${skorka}_${jezyk}_${tryb.name}';
        testWidgets(nazwa, (tester) async {
          await pokaz(tester, jezyk: jezyk, skorka: skorka, tryb: tryb);
          await expectLater(
            find.byType(EkranPrzegladu),
            matchesGoldenFile('$katalog/$nazwa.png'),
          );
        }, skip: brakGoldenow);
      }
    }
  }

  for (final tryb in [ThemeMode.light, ThemeMode.dark]) {
    final nazwa = 'przeglad_kontrast_${tryb.name}';
    testWidgets(nazwa, (tester) async {
      await pokaz(tester, tryb: tryb, wysokiKontrast: true);
      await expectLater(
        find.byType(EkranPrzegladu),
        matchesGoldenFile('$katalog/$nazwa.png'),
      );
    }, skip: brakGoldenow);
  }

  testWidgets('przeglad_pseudo', (tester) async {
    await pokaz(tester, pseudo: true);
    await expectLater(
      find.byType(EkranPrzegladu),
      matchesGoldenFile('$katalog/przeglad_pseudo.png'),
    );
  }, skip: brakGoldenow);
}
```

```console
$ flutter test -j 2 test/m2_7 --update-goldens
00:02 +26: All tests passed!
```

Plik `dart_test.yaml` w katalogu projektu deklaruje tag, żeby `flutter test` nie ostrzegał o nieznanym:

```yaml
tags:
  golden:
```

### Obrazy

Polski, jasny motyw, skórka domyślna (`przeglad_domyslna_pl_light.png`):

![Golden: przegląd motywu po polsku w jasnym motywie domyślnej skórki, prawdziwe kroje Roboto i ikony](img/m2_7_domyslna_pl_light.png)

Arabski, ciemny motyw, skórka marki (`przeglad_marka_ar_dark.png`). Cały układ jest odbity: tytuł po prawej, ikona po lewej, przycisk główny po prawej. Nazwy projektów zostają po polsku, bo to dane, a nie teksty interfejsu (moduł 2.2):

![Golden: przegląd motywu po arabsku w ciemnym motywie skórki marki, tekst Noto Sans Arabic od prawej do lewej](img/m2_7_marka_ar_dark.png)

Pseudolokalizacja (`przeglad_pseudo.png`). Teksty dłuższe o 40% pokazują, gdzie układ się zawija: przycisk „Anuluj” przeszedł do drugiego wiersza. Golden zapamiętuje ten stan, więc zmiana, po której coś przestanie się mieścić, będzie widoczna na obrazie różnicy:

![Golden: przegląd motywu z pseudolokalizacją, teksty w nawiasach z akcentami i tyldami, trzeci przycisk w drugim wierszu](img/m2_7_pseudo.png)

## 5. Gdy golden się nie zgadza

Zmiana koloru `primary` o jedną jednostkę w kanale niebieskim (niewidoczna gołym okiem) daje błąd:

```text
Golden "goldeny/macos/przeglad_domyslna_pl_light.png": Pixel test failed, 1.67%, 3215px diff
detected.
Failure feedback can be found at
/Users/…/jezyki_i_motywy/test/m2_7/failures
```

W katalogu `failures` obok testu komparator zapisuje cztery obrazy: `_masterImage` (golden), `_testImage` (zdjęcie z testu), `_maskedDiff` (golden z zaznaczonymi różnicami) i `_isolatedDiff` (same różnice). Ten ostatni jest zwykle najszybszy do przeczytania:

![Obraz różnicy: na białym tle tylko przycisk Zapisz i napis Anuluj, czyli elementy w kolorze primary](img/m2_7_roznica.png)

Od razu widać, że zmienił się kolor `primary`: wypełnienie przycisku głównego i tekst przycisku z obrysem. Dalej są dwie możliwości. Jeśli zmiana jest błędem, poprawiasz kod. Jeśli jest zamierzona (nowa skórka, nowy pakiet), uruchamiasz `--update-goldens`, oglądasz nowe obrazy w podglądzie zmian w Gicie i zatwierdzasz je razem z kodem. Katalog `failures` nie powinien trafić do repozytorium. Dopisz do `.gitignore`:

```text
# Różnice z nieudanych testów golden
**/failures/
```

## 6. Różne systemy, różne piksele

### Skąd różnice

Dokumentacja `matchesGoldenFile` ostrzega: „Custom fonts may render differently across different platforms … a golden file generated on Windows with fonts will likely differ from the one produced by another operating system. Even on the same platform, if the generated golden is tested with a different Flutter version, the test may fail”. Tekst rysowany prawdziwym krojem zależy od rasteryzacji i wygładzania krawędzi, a te są częścią silnika zbudowanego dla danego systemu. Golden zrobiony na macOS może więc nie przejść na Linuksie, choć ekran wygląda tak samo. W tym projekcie tak właśnie jest: żaden z 23 obrazów wygenerowanych na Linuksie (w kontenerze z punktu 3 niżej) nie jest identyczny z obrazem z macOS. Różnice obejmują od 0,2 do 0,6% pikseli na krawędziach znaków, także w obrazie z czcionką testową, w którym każdy znak jest prostokątem.

Są trzy wyjścia.

**1. Osobne goldeny dla każdego systemu.** Tak robi ten projekt: obrazy leżą w `goldeny/macos/`, `goldeny/linux/` itd., a `katalog` wybiera katalog według `Platform.operatingSystem`. Na systemie, dla którego nikt nie wygenerował obrazów, testy są pomijane (`brakGoldenow`), a nie oblewane. Wada: ktoś musi utrzymywać kilka kompletów i aktualizować je na każdym systemie.

**2. Tolerancja.** Własny komparator przepuszcza obraz, w którym różni się najwyżej ustalony ułamek pikseli. Dokumentacja `goldenFileComparator` (`goldens.dart`) pokazuje taki komparator; w projekcie to `PorownanieZTolerancja`:

```dart
// plik: test/m2_7/porownanie.dart
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Porównanie, które przepuszcza obraz, gdy różni się najwyżej
/// [tolerancja] pikseli (ułamek 0–1). Wzór z dokumentacji
/// goldenFileComparator w flutter_test.
class PorownanieZTolerancja extends LocalFileComparator {
  PorownanieZTolerancja(super.testFile, {required this.tolerancja})
    : assert(tolerancja >= 0 && tolerancja <= 1);

  final double tolerancja;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final wynik = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (wynik.passed || wynik.diffPercent <= tolerancja) {
      wynik.dispose();
      return true;
    }
    final blad = await generateFailureOutput(wynik, golden, basedir);
    wynik.dispose();
    throw FlutterError(blad);
  }
}

/// Ułamek pikseli, którymi różnią się dwa obrazy PNG.
Future<double> roznica(List<int> obraz, List<int> wzorzec) async {
  final wynik = await GoldenFileComparator.compareLists(obraz, wzorzec);
  wynik.dispose();
  return wynik.diffPercent;
}
```

Tolerancja liczy **piksele**, a nie to, jak bardzo się różnią. `test/m2_7/tolerancja_test.dart` mierzy to na dwóch zmianach:

| Zmiana | Widać? | Różnych pikseli |
|---|---|---|
| `primary` o jedną jednostkę w kanale niebieskim | nie | 1,67% |
| etykiety statusu pogrubione do `w900` | tak, od razu | 0,29% |

Komparator z tolerancją 0,5% przepuszcza więc wyraźnie widoczną zmianę kroju, a oblewa niewidoczną zmianę koloru. Potwierdza to drugi test w pliku: `matchesGoldenFile` z `PorownanieZTolerancja(tolerancja: 0.005)` przechodzi dla pogrubionych etykiet. Różnice w wygładzaniu tekstu między systemami też dotyczą głównie krawędzi liter, czyli małego odsetka pikseli: tolerancja, która je ukryje, ukryje też zmiany tekstu. Dlatego ten projekt jej nie używa.

<details><summary>Pełny plik: <code>test/m2_7/tolerancja_test.dart</code> (92 linie)</summary>

```dart
// plik: test/m2_7/tolerancja_test.dart
@Tags(['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_7/przeglad.dart';
import 'package:material_ui/material_ui.dart';

import 'fonty.dart';
import 'pomocnicze.dart';
import 'porownanie.dart';

/// Zdjęcie ekranu jako PNG, tak jak robi to matchesGoldenFile.
Future<List<int>> zdjecie(WidgetTester tester) async {
  final element = find.byType(EkranPrzegladu).evaluate().single;
  final png = await tester.runAsync(() async {
    final obraz = await captureImage(element);
    final dane = await obraz.toByteData(format: ui.ImageByteFormat.png);
    obraz.dispose();
    return dane!.buffer.asUint8List();
  });
  return png!;
}

/// Te testy tylko porównują z gotowym goldenem. Przy --update-goldens
/// pomijamy je: na nowym systemie wzorca może jeszcze nie być, bo pliki
/// testów działają równolegle.
final bezWzorca = brakGoldenow || autoUpdateGoldenFiles;

/// Ułamek pikseli różnych od goldenu domyślnej skórki, po polsku, jasno.
Future<double> roznicaOdWzorca(WidgetTester tester) async {
  final wzorzec = File('test/m2_7/$katalog/przeglad_domyslna_pl_light.png')
      .readAsBytesSync();
  final obraz = await zdjecie(tester);
  return (await tester.runAsync(() => roznica(obraz, wzorzec)))!;
}

void main() {
  wczytajSkorkiRaz();
  setUpAll(wczytajFonty);

  testWidgets('primary o jeden odcień: niewidoczne, wiele pikseli', (
    tester,
  ) async {
    await pokaz(
      tester,
      zmiana: (motyw) {
        final s = motyw.colorScheme;
        final niebieski = (s.primary.b * 255).round();
        return motyw.copyWith(
          colorScheme: s.copyWith(primary: s.primary.withBlue(niebieski + 1)),
        );
      },
    );
    final wynik = await roznicaOdWzorca(tester);
    // Ponad 1,5% pikseli, choć gołym okiem różnicy nie widać.
    expect(wynik, greaterThan(0.015));
  }, skip: bezWzorca);

  testWidgets('pogrubione etykiety statusu: widoczne, mało pikseli', (
    tester,
  ) async {
    await pokaz(
      tester,
      zmiana: (motyw) => motyw.copyWith(
        textTheme: motyw.textTheme.copyWith(
          labelMedium: motyw.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
    final wynik = await roznicaOdWzorca(tester);
    // Poniżej 0,5% pikseli, choć zmianę widać od razu.
    expect(wynik, lessThan(0.005));
    expect(wynik, greaterThan(0));

    // Porównanie z tolerancją 0,5% tę zmianę przepuści.
    final zwykle = goldenFileComparator as LocalFileComparator;
    goldenFileComparator = PorownanieZTolerancja(
      zwykle.basedir.resolve('tolerancja_test.dart'),
      tolerancja: 0.005,
    );
    addTearDown(() => goldenFileComparator = zwykle);
    await expectLater(
      find.byType(EkranPrzegladu),
      matchesGoldenFile('$katalog/przeglad_domyslna_pl_light.png'),
    );
  }, skip: bezWzorca);
}
```

</details>

> **Pułapka:** komparator najprościej byłoby ustawić w `flutter_test_config.dart` w katalogu `test/m2_7`. `flutter test` szuka tego pliku od katalogu testu w górę i używa **pierwszego** znalezionego, a szukanie kończy na katalogu z `pubspec.yaml` (`test_config.dart` w `flutter_tools`). Plik w `test/m2_7` zastąpiłby więc `test/flutter_test_config.dart`, który przed każdym testem czyści preferencje, i testy goldenów zaczęłyby dziedziczyć zapis z poprzednich testów. Jeśli potrzebujesz własnego komparatora dla katalogu, wywołaj w nim także główny `testExecutable`. W tym module komparator z tolerancją ustawia tylko jeden test, a `addTearDown` przywraca poprzedni.

**3. Jedno środowisko do goldenów.** Obrazy generuje i sprawdza zawsze ten sam system, najczęściej Linux w kontenerze, który działa tak samo na komputerze programisty i w CI. Obraz kontenera z Flutterem w tej samej wersji co lokalnie najprościej zbudować samemu. Do testów (także golden) nie trzeba narzędzi do budowania aplikacji linuksowych, wystarczy Debian, git i Flutter:

```dockerfile
# plik: tool/flutter.Containerfile
# Flutter 3.50.2 na Debianie: środowisko do testów golden.
FROM docker.io/library/debian:bookworm-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       ca-certificates curl git unzip xz-utils \
    && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 -b 3.50.2 https://github.com/flutter/flutter.git \
       /opt/flutter \
    && git config --global --add safe.directory /opt/flutter
ENV PATH=/opt/flutter/bin:$PATH
RUN flutter config --no-analytics && flutter precache --universal
```

`precache --universal` pobiera do obrazu narzędzia wspólne dla wszystkich platform, w tym `flutter_tester`, na którym działają testy. Dzięki temu kolejne uruchomienia nie pobierają nic z sieci poza pakietami. Budowanie trwa kilka minut, a obraz zajmuje około 1,5 GB:

```console
$ podman build -t localhost/flutter-golden:3.50.2 -f tool/flutter.Containerfile tool
```

Uwaga na `.dart_tool/package_config.json`: zawiera bezwzględne ścieżki do pakietów, np. `file:///Users/…/.pub-cache/…`. `flutter pub get` w kontenerze zamontowanym na katalogu projektu nadpisałby je ścieżkami z kontenera i po powrocie na macOS trzeba by znowu uruchomić `flutter pub get`. Dlatego goldeny generujemy na kopii projektu bez `build/` i `.dart_tool/`, a potem kopiujemy z powrotem tylko obrazy:

```console
$ mkdir -p ~/goldeny_kopia
$ tar --exclude=./build --exclude=./.dart_tool -cf - . | tar -xf - -C ~/goldeny_kopia
$ podman run --rm -v ~/goldeny_kopia:/app -w /app localhost/flutter-golden:3.50.2 \
    sh -c 'flutter pub get && flutter test --tags golden --update-goldens'
$ cp -R ~/goldeny_kopia/test/m2_7/goldeny/linux test/m2_7/goldeny/
$ rm -rf ~/goldeny_kopia
```

> **Pułapka:** na macOS Podman uruchamia kontenery w maszynie wirtualnej, która widzi tylko część katalogów Maca (m.in. katalog domowy). Kopia w `/tmp` nie zadziała: `/tmp` to w maszynie jej własny katalog, a `podman run -v /tmp/goldeny:/app` kończy się błędem `Error: statfs /tmp/goldeny: no such file or directory`. Dlatego kopia leży w katalogu domowym.

Przy pierwszym generowaniu na nowym systemie katalogu `goldeny/linux/` jeszcze nie ma, a pliki testów działają równolegle. Testy z `tolerancja_test.dart` czytają gotowy golden, więc w trybie `--update-goldens` są pomijane (`bezWzorca`). Inaczej pierwszy przebieg kończyłby się błędem `PathNotFoundException: Cannot open file, path = 'test/m2_7/goldeny/linux/przeglad_domyslna_pl_light.png'`. Dzięki temu oba przebiegi w kontenerze przechodzą: `+24 ~2: All tests passed!` przy generowaniu i `+26: All tests passed!` przy porównaniu.

W kontenerze `Platform.operatingSystem` to `linux`, więc obrazy trafią do `goldeny/linux/`. Na macOS nadal działają `goldeny/macos/`, a w CI na Linuksie, w tym samym obrazie, nowy komplet. Kontener na Macu z procesorem Apple to Linux arm64. Nie zakładaj, że goldeny z arm64 i x86_64 są identyczne: CI powinno używać tej samej architektury co obraz, w którym je wygenerowano.

Który sposób wybrać? Gdy cały zespół i CI pracują na jednym systemie, wystarczą goldeny tego systemu. Gdy systemy są różne, lepsze jest jedno środowisko w kontenerze niż tolerancja.

## 7. Goldeny w `tool/ci.sh`

Skrypt kontroli z modułu 1.7 dostaje osobny krok dla testów golden. Najpierw wszystkie testy poza goldenami, potem same goldeny. Błąd w drugim kroku oznacza zmianę wyglądu, a nie logiki, i od razu wiadomo, gdzie szukać:

```diff
 #!/bin/sh
-# Kontrola tłumaczeń przed scaleniem zmian. Uruchom z katalogu projektu:
-# sh tool/ci.sh
+# Kontrola tłumaczeń i wyglądu przed scaleniem zmian. Uruchom z katalogu
+# projektu: sh tool/ci.sh
 # Argumenty skryptu trafiają do flutter test, np. sh tool/ci.sh -j 2
 set -e
 flutter gen-l10n
 dart run tool/sprawdz_arb.dart
 flutter analyze
-flutter test "$@"
+flutter test --exclude-tags golden "$@"
+# Testy golden osobno: ich błąd to zmiana wyglądu, a nie logiki.
+flutter test --tags golden "$@"
```

<details><summary>Pełny plik po zmianach: <code>tool/ci.sh</code> (11 linii)</summary>

```sh
#!/bin/sh
# Kontrola tłumaczeń i wyglądu przed scaleniem zmian. Uruchom z katalogu
# projektu: sh tool/ci.sh
# Argumenty skryptu trafiają do flutter test, np. sh tool/ci.sh -j 2
set -e
flutter gen-l10n
dart run tool/sprawdz_arb.dart
flutter analyze
flutter test --exclude-tags golden "$@"
# Testy golden osobno: ich błąd to zmiana wyglądu, a nie logiki.
flutter test --tags golden "$@"
```

</details>

Na systemie bez goldenów drugi krok nie oblewa, tylko pomija testy, co widać w wyniku po znaku `~`. Przechodzi tylko test ćwiczenia 2, który porównuje dwa zdjęcia zrobione w teście i plików nie potrzebuje:

```console
$ flutter test -j 2 --tags golden
00:02 +1 ~25: All tests passed!
```

Jeśli CI działa na innym systemie niż ten, dla którego są goldeny, takie pominięcie trzeba zauważyć: albo dodać goldeny dla systemu CI, albo uruchamiać testy golden w środowisku z sekcji 6.

## Ćwiczenia

### Ćwiczenie 1: Która zmiana przejdzie (Przewidź wynik)

Komparator ma tolerancję 1% pikseli. W skórce domyślnej ktoś (a) zmienia `primary` o jedną jednostkę w kanale niebieskim, (b) pogrubia etykiety statusu do `w900`. Która zmiana przejdzie test golden?

<details><summary>Odpowiedź</summary>

Przejdzie (b), choć widać ją od razu: zmienia 0,29% pikseli. Obleje (a), choć jest niewidoczna: zmienia 1,67% pikseli, bo kolor `primary` wypełnia cały przycisk. Tolerancja liczy piksele, które różnią się choć trochę, a nie to, jak bardzo się różnią. Wartości mierzy `test/m2_7/tolerancja_test.dart`.

</details>

### Ćwiczenie 2: Prostokąty zamiast arabskiego (Znajdź błąd)

Test ładuje Roboto i Noto Sans Arabic przez `wczytajFonty`, ale robi zdjęcie w zwykłym `ThemeData()`. Polskie teksty wyglądają dobrze, a arabskie to rząd jednakowych prostokątów. Dlaczego i jak to naprawić?

<details><summary>Odpowiedź</summary>

Załadowanie kroju tylko go rejestruje. Styl tekstu wskazuje rodzinę `Roboto`, a w niej nie ma liter arabskich; w teście nie ma systemowego wyboru zapasowego kroju, więc każda litera dostaje pusty znak zastępczy. Naprawa: `zFontamiTestu(motyw)`, czyli `textTheme.apply(fontFamilyFallback: ['Noto Sans Arabic'])`. Można to sprawdzić testem bez oglądania obrazów: bez listy zapasowej dwa różne arabskie słowa z tych samych czterech liter dają identyczne zdjęcia, a z listą różne. W takim teście łatwo wpaść w pułapkę z sekcji 4: zdjęcie bez `pumpAndSettle` po zmianie motywu pokazuje jeszcze stary motyw.

</details>

### Ćwiczenie 3: Golden z tekstem 200% (Zadanie)

Dodaj golden `przeglad_ar_200.png`: ekran przeglądu po arabsku przy skali tekstu 2,0. Obejrzyj obraz: co rośnie, a co nie?

<details><summary>Rozwiązanie referencyjne</summary>

```dart nocheck
  testWidgets('ćwiczenie 3: tekst 200%', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pokaz(tester, jezyk: 'ar');
    await expectLater(
      find.byType(EkranPrzegladu),
      matchesGoldenFile('$katalog/przeglad_ar_200.png'),
    );
  }, skip: brakGoldenow);
```

Na obrazie tekst treści jest dwa razy większy, a tytuł paska tylko o jedną trzecią (ograniczenie `AppBar` z [modułu 2.6](06-dostepnosc.md#kiedy-wolno-ograniczyć-skalę)). Ikony paska i pola wyszukiwania mają dawny rozmiar, bo nie mają `applyTextScaling` (ćwiczenie 3 modułu 2.6). Przyciski mają mniejsze poziome marginesy: Material zmniejsza je przy powiększonym tekście z 24 do 12 pikseli (`ButtonStyleButton.scaledPadding`). Ekran jest dłuższy niż okno, a lista się przewija, więc druga karta jest ucięta na dole zdjęcia; to nie błąd układu, tylko granica obrazu.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Uwagi |
|---|---|---|
| `matchesGoldenFile('plik.png')` | porównuje zdjęcie z plikiem | ścieżka względem pliku testu |
| `--update-goldens` | zapisuje zdjęcia zamiast porównywać | obejrzyj obrazy przed zatwierdzeniem |
| `autoUpdateGoldenFiles` | czy test działa z `--update-goldens` | dostępne już w `main()` |
| `LocalFileComparator` | domyślne porównanie piksel po pikselu | każdy kanał, bez tolerancji |
| `failures/` | `_masterImage`, `_testImage`, `_maskedDiff`, `_isolatedDiff` | do `.gitignore` |
| `FlutterTest` | czcionka testowa: znak = kwadrat | dobra do układu, zła do goldenów |
| `FontLoader(rodzina)..addFont(…)` | rejestruje krój w teście | nazwa rodziny jak w motywie |
| `fontFamilyFallback` | zapasowe rodziny | w teście jedyny sposób na arabski |
| `rootBundle.load('fonts/MaterialIcons-Regular.otf')` | ikony Material w teście | rodzina `MaterialIcons` |
| `@Tags(['golden'])` + `dart_test.yaml` | oznacza testy | `--tags`, `--exclude-tags` |
| `goldeny/${Platform.operatingSystem}` | osobne obrazy dla systemu | inne systemy pomijają |
| `GoldenFileComparator.compareLists` | wynik z `diffPercent` | ułamek różnych pikseli |
| tolerancja | przepuszcza do X% pikseli | ukrywa też małe widoczne zmiany |
| `flutter_test_config.dart` | konfiguracja testów katalogu | wygrywa najbliższy, tylko jeden |
| `pumpAndSettle` przed zdjęciem | koniec animacji motywu | inaczej zdjęcie starego motywu |

## Podsumowanie

1. Test golden porównuje zdjęcie widgetu z obrazem w repozytorium piksel po pikselu. `--update-goldens` zapisuje nowe obrazy; trzeba je obejrzeć przed zatwierdzeniem. Przy błędzie katalog `failures` pokazuje, co się zmieniło.
2. Mały ekran z elementami motywu i macierz pl/en/ar × jasny/ciemny × skórki, z wysokim kontrastem i pseudolokalizacją, pilnują wyglądu wszystkich kombinacji jednym plikiem testów.
3. Bez krojów testy rysują czcionką testową `FlutterTest`. `FontLoader` ładuje Roboto, Noto Sans Arabic i ikony Material; pliki z licencjami leżą w `test/fonty`, a arabski wymaga `fontFamilyFallback`.
4. Rasteryzacja tekstu zależy od systemu. Projekt trzyma osobne goldeny dla systemu i pomija testy tam, gdzie ich nie ma; tolerancja ukrywa także zmiany tekstu, a jedno środowisko w kontenerze rozwiązuje problem dla zespołu z różnymi systemami.
5. `tool/ci.sh` uruchamia goldeny w osobnym kroku, oznaczonym tagiem `golden`.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.6 Dostępność wyglądu](06-dostepnosc.md) · **Następny moduł:** [3.1 Projekt: ustawienia tablicy](../03-projekt/01-ustawienia-tablicy.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
