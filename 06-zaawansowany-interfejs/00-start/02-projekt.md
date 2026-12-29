---
id: "0.2"
title: "Projekt interfejs"
difficulty: "beginner"
section: "00-start"
prerequisites:
  - "Trzy drzewa i potok klatki w pigułce"
---

# 0.2 Projekt `interfejs`

## Informacje o module

- **Poziom trudności:** beginner
- **Wymagania wstępne:** [Trzy drzewa i potok klatki w pigułce](01-w-pigulce.md); z [części 1](../../README.md#część-1-flutter-od-podstaw) moduł [Narzędzia i pierwszy projekt](../../01-podstawy/00-start/02-narzedzia-i-projekt.md); z [części 3](../../README.md#część-3-języki-i-motywy) moduł [Arabski: pismo od prawej do lewej](../../03-jezyki-i-motywy/01-jezyki/05-rtl.md)
- **Cele nauki:**
  1. Utworzyć projekt ćwiczeniowy `interfejs` dla platform macOS i web z Riverpodem 3 i `go_router`
  2. Skonfigurować tłumaczenia ARB dla trzech języków (`pl`, `en`, `ar`) oraz wspólną ramę przykładów obsługującą własne rozszerzenia motywu
  3. Uruchomić testy widgetów sprawdzające wszystkie trzy języki i kierunek RTL
  4. Zweryfikować budowanie projektu na macOS i w przeglądarce Chrome

---

Ta część dotyka miejsc, w których łatwo zapomnieć o języku i kierunku pisma: tekstów rysowanych na płótnie, etykiet dla czytników ekranu, własnego układu liczącego współrzędne od lewej krawędzi. Obsługa języków dopisana na końcu wymaga przeróbki każdego z nich, a błąd po arabsku widać dopiero po przełączeniu języka. Dlatego projekt od pierwszej chwili ma trzy języki, motyw jasny i ciemny oraz testy, które to sprawdzają. Gdy w dalszych modułach coś pójdzie nie tak, będzie wiadomo, że przyczyny trzeba szukać w nowym kodzie, a nie w konfiguracji.

W tym module przygotujesz projekt ćwiczeniowy `interfejs`, w którym powstaną wszystkie przykłady działów 1–4. Układ jest taki sam jak w poprzednich częściach: każdy moduł tworzy własny katalog `lib/mX_Y/` z niezależnymi punktami wejścia (uruchamianymi przez `-t lib/mX_Y/plik.dart`) i odpowiadający mu katalog `test/mX_Y/`. Projekt końcowy — edytor diagramów z [modułu 5.1](../05-projekt/01-edytor-diagramow.md) — powstanie osobno, żeby był czystą, samodzielną aplikacją.

Kroki znane z poprzednich części podajemy zwięźle, z odnośnikami do szerszych wyjaśnień. Nowością w ramie przykładów jest obsługa trzech języków od samego początku — od razu z arabskim (RTL), który będzie potrzebny przy własnym `RenderObject` i testach dostępności — oraz możliwość przekazania własnego `ThemeData` (np. z rozszerzeniem `ThemeExtension` dla czasów animacji lub stylu wykresu).

## 1. Tworzymy projekt i dodajemy pakiety

Tym razem polecenie `flutter create` włącza dwie platformy docelowe tej części: `macos` i `web`.

```console
$ flutter create --empty --platforms macos,web --org pl.tutorial interfejs
Creating project interfejs...
Got dependencies in `interfejs`.
Wrote 45 files.
```

`--empty` tworzy projekt bez przykładowego licznika, `--platforms` ogranicza katalogi natywne do tych, których użyjesz, a `--org` jest początkiem identyfikatora aplikacji (tu `pl.tutorial.interfejs`).

Wejdź do katalogu `interfejs` i dodaj podstawowe zależności: Riverpod 3 do stanu, `intl` do formatowania, `go_router` (przyda się w [module 1.2](../01-animacje/02-przejscia-i-fizyka.md) przy niestandardowych przejściach stron) oraz generatory kodu.

```console
$ cd interfejs
$ flutter pub add flutter_riverpod riverpod_annotation intl go_router
$ flutter pub add dev:build_runner dev:riverpod_generator
```

W pliku `pubspec.yaml` włącz generowanie lokalizacji (`generate: true` w sekcji `flutter:`):

```yaml
flutter:
  uses-material-design: true
  generate: true
```

W `analysis_options.yaml` dodaj wtyczkę `riverpod_lint`, aby analizator pilnował poprawności providerów:

```yaml
include: package:flutter_lints/flutter.yaml

analyzer:
  exclude:
    - build/**
    - web/**
    - macos/**

plugins:
  riverpod_lint: ^3.2.0
```

## 2. Konfiguracja języków: polski, angielski i arabski

Utwórz plik `l10n.yaml` w katalogu głównym projektu. Szablonem jest polski (`app_pl.arb`), domyślnym językiem zapasowym angielski (`preferred-supported-locales: [en]`), a opcja `required-resource-attributes: true` wymusza opisy `@klucz` przy każdym nowym tekście.

```yaml
arb-dir: lib/l10n
template-arb-file: app_pl.arb
output-localization-file: app_localizations.dart
nullable-getter: false
preferred-supported-locales: [en]
required-resource-attributes: true
```

Utwórz katalog `lib/l10n/` i trzy pliki ARB. Pierwsze cztery klucze obsługują tytuł aplikacji oraz prosty ekran startowy, który od razu potwierdzi działanie kierunku LTR i RTL.

Zapisz jako `lib/l10n/app_pl.arb`:

```json
{
  "@@locale": "pl",
  "tytulAplikacji": "Zaawansowany interfejs",
  "@tytulAplikacji": {
    "description": "Tytuł aplikacji przykładowej i karty przeglądarki"
  },
  "startPowitanie": "Projekt ćwiczeniowy jest gotowy.",
  "@startPowitanie": {
    "description": "Komunikat na ekranie startowym w module 0.2"
  },
  "startKierunekLtr": "Kierunek układu: od lewej do prawej (LTR)",
  "@startKierunekLtr": {
    "description": "Etykieta kierunku tekstu od lewej do prawej na ekranie startowym"
  },
  "startKierunekRtl": "Kierunek układu: od prawej do lewej (RTL)",
  "@startKierunekRtl": {
    "description": "Etykieta kierunku tekstu od prawej do lewej na ekranie startowym"
  }
}
```

Zapisz jako `lib/l10n/app_en.arb`:

```json
{
  "@@locale": "en",
  "tytulAplikacji": "Advanced UI",
  "startPowitanie": "The exercise project is ready.",
  "startKierunekLtr": "Layout direction: left-to-right (LTR)",
  "startKierunekRtl": "Layout direction: right-to-left (RTL)"
}
```

Zapisz jako `lib/l10n/app_ar.arb`:

```json
{
  "@@locale": "ar",
  "tytulAplikacji": "واجهة متقدمة",
  "startPowitanie": "مشروع التمرين جاهز.",
  "startKierunekLtr": "اتجاه التخطيط: من اليسار إلى اليمين (LTR)",
  "startKierunekRtl": "اتجاه التخطيط: من اليمين إلى اليسار (RTL)"
}
```

Wygeneruj klasę `AppLocalizations`:

```console
$ flutter gen-l10n
```

> **Pułapka:** `flutter analyze` i `flutter test` nie uruchamiają `gen-l10n` automatycznie. Po każdej zmianie w plikach `lib/l10n/*.arb` uruchom `flutter gen-l10n` (albo `flutter pub get`), inaczej kompilator zgłosi brak nowo dopisanego gettera.

## 3. Wspólna rama przykładów

Rama w `lib/wspolne/` oszczędza powtarzania `MaterialApp` w każdym przykładzie, a jednocześnie pozwala przełączać język i motyw parametrami `--dart-define=JEZYK=pl|en|ar` i `--dart-define=MOTYW=jasny|ciemny`, tak samo jak w częściach 4 i 5.

Plik `lib/wspolne/motyw.dart` buduje jasny i ciemny motyw Material 3 z jednego koloru źródłowego:

```dart
// plik: lib/wspolne/motyw.dart
import 'package:material_ui/material_ui.dart';

/// Kolor źródłowy: Material 3 wylicza z niego całą paletę barw.
const kolorZrodlowy = Color(0xFF3F6FB5);

/// Motyw jasny i ciemny z tego samego koloru źródłowego.
ThemeData motyw(Brightness jasnosc, {Color zrodlo = kolorZrodlowy}) =>
    ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: zrodlo, brightness: jasnosc),
    );
```

Plik `lib/wspolne/wybor_jezyka.dart` dopasowuje listę języków systemu do obsługiwanych przez aplikację (`pl`, `en`, `ar`). Własna funkcja zamiast domyślnego dopasowania ma jeden cel: zwraca cały wpis użytkownika, razem z regionem, dzięki czemu formatowanie dat i liczb wie, czy angielski to `en_GB`, czy `en_US`:

```dart
// plik: lib/wspolne/wybor_jezyka.dart
import 'package:material_ui/material_ui.dart';

/// Wybiera język aplikacji z listy języków użytkownika.
///
/// Zwraca pierwszy język z listy, który aplikacja zna, razem z regionem
/// i skryptem (np. en_GB, a nie samo en). Gdy żaden nie pasuje, zwraca null
/// i Flutter użyje swojego algorytmu, czyli pierwszego z supportedLocales.
Locale? wybierzJezyk(List<Locale>? preferowane, Iterable<Locale> obslugiwane) {
  final znane = {for (final jezyk in obslugiwane) jezyk.languageCode};
  for (final jezyk in preferowane ?? const <Locale>[]) {
    if (znane.contains(jezyk.languageCode)) return jezyk;
  }
  return null;
}
```

W `lib/wspolne/aplikacja.dart` dodajemy dwa opcjonalne parametry: `motywJasny` i `motywCiemny`. Dzięki temu kolejne moduły mogą podpiąć własne rozszerzenia `ThemeExtension` (np. czasy trwania animacji albo grubości linii wykresu) bez pisania osobnego `MaterialApp`:

Reszta pliku to elementy znane z części 3, zebrane w jednym miejscu: `onGenerateTitle` pobiera tytuł z tłumaczeń (zwykły `title` nie ma jeszcze dostępu do `context` z lokalizacją), `locale` jest `null`, dopóki nie wymusisz języka przez `--dart-define`, a rozszerzenie `Tlumaczenia` skraca każde odwołanie do tekstu do `context.l10n`.

```dart
// plik: lib/wspolne/aplikacja.dart
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'motyw.dart';
import 'wybor_jezyka.dart';

/// Język wymuszony przy uruchomieniu (--dart-define=JEZYK=pl|en|ar) albo null,
/// gdy decyduje system lub przeglądarka.
Locale? jezykUruchomienia() {
  const jezyk = String.fromEnvironment('JEZYK');
  return jezyk.isEmpty ? null : Locale(jezyk);
}

/// Motyw wymuszony przy uruchomieniu (--dart-define=MOTYW=jasny|ciemny).
ThemeMode trybMotywuUruchomienia() =>
    switch (const String.fromEnvironment('MOTYW')) {
      'jasny' => ThemeMode.light,
      'ciemny' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

/// Wspólna rama przykładów: motyw jasny i ciemny oraz języki (pl, en, ar).
class AplikacjaPrzykladu extends StatelessWidget {
  const AplikacjaPrzykladu({
    super.key,
    required this.ekran,
    this.motywJasny,
    this.motywCiemny,
  });

  /// Ekran, który pokazuje dany przykład.
  final Widget ekran;

  /// Opcjonalny własny motyw jasny (np. z dodatkowymi rozszerzeniami motywu).
  final ThemeData? motywJasny;

  /// Opcjonalny własny motyw ciemny.
  final ThemeData? motywCiemny;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.tytulAplikacji,
      theme: motywJasny ?? motyw(Brightness.light),
      darkTheme: motywCiemny ?? motyw(Brightness.dark),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: jezykUruchomienia(),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
      home: ekran,
    );
  }
}

/// Skrót: context.l10n zamiast AppLocalizations.of(context).
extension Tlumaczenia on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
```

## 4. Ekran startowy i pierwsze testy

Ekran w `lib/main.dart` sprawdza, że projekt ma działający motyw, tłumaczenia w trzech językach oraz poprawne wykrywanie kierunku układu (`Directionality.of(context)`). Ani jeden tekst i kolor nie jest wpisany na sztywno: napisy pochodzą z `l10n`, style i barwy z `Theme.of(context)`, a `Directionality` mówi, którą z dwóch etykiet kierunku pokazać.

```dart
// plik: lib/main.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'wspolne/aplikacja.dart';

void main() => runApp(
  const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
);

class EkranStartowy extends StatelessWidget {
  const EkranStartowy({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kierunek = Directionality.of(context);
    final motyw = Theme.of(context);
    final opisKierunku = kierunek == TextDirection.rtl
        ? l10n.startKierunekRtl
        : l10n.startKierunekLtr;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tytulAplikacji)),
      body: Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                Text(l10n.startPowitanie, style: motyw.textTheme.headlineSmall),
                Text(
                  opisKierunku,
                  style: motyw.textTheme.bodyMedium?.copyWith(
                    color: motyw.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

Zanim uruchomisz aplikację, napisz testy widgetów w `test/m0_2/start_test.dart`, które sprawdzają polski, angielski i arabski (wraz z kierunkiem `TextDirection.rtl`). Pamiętaj, że w testach widgetów domyślnym językiem jest angielski, więc każdy test ustawia `platformDispatcher.localesTestValue` i sprząta je w `addTearDown`.

```dart
// plik: test/m0_2/start_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interfejs/main.dart';
import 'package:interfejs/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('ekran startowy pokazuje polski tekst i kierunek LTR', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );

    expect(find.text('Zaawansowany interfejs'), findsOneWidget);
    expect(find.text('Projekt ćwiczeniowy jest gotowy.'), findsOneWidget);
    expect(
      find.text('Kierunek układu: od lewej do prawej (LTR)'),
      findsOneWidget,
    );
    expect(
      Directionality.of(tester.element(find.byType(EkranStartowy))),
      TextDirection.ltr,
    );
  });

  testWidgets('ekran startowy działa po angielsku', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );

    expect(find.text('Advanced UI'), findsOneWidget);
    expect(find.text('The exercise project is ready.'), findsOneWidget);
  });

  testWidgets('ekran startowy przełącza układ na RTL dla języka arabskiego', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('ar')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );

    expect(find.text('واجهة متقدمة'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(EkranStartowy))),
      TextDirection.rtl,
    );
  });
}
```

Sprawdź formatowanie, analizę statyczną i testy (`-j 2` ogranicza do dwóch liczbę plików testów uruchamianych równocześnie; tę opcję możesz pominąć):

```console
$ dart format lib/main.dart lib/wspolne/ test/m0_2/
$ flutter analyze
Analyzing interfejs...
No issues found!
$ flutter test -j 2
00:00 +3: All tests passed!
```

## 5. Uruchomienie i budowanie na macOS i w Chrome

Sprawdź oba cele projektu: aplikację natywną macOS oraz aplikację webową w Chrome.

Testy z poprzedniej sekcji działają w maszynie wirtualnej Darta i nie budują aplikacji dla żadnej z platform. Zielony wynik nie mówi więc, że projekt skompiluje się dla macOS i dla przeglądarki.

```console
$ flutter build macos --debug
$ flutter build web --no-tree-shake-icons --dart-define=JEZYK=pl --dart-define=MOTYW=jasny
```

`--no-tree-shake-icons` wyłącza przycinanie czcionki ikon. Tu służy tylko do sprawdzenia, że projekt się buduje; w buildzie produkcyjnym pomiń tę opcję, bo pobierana czcionka będzie większa.

W codziennej pracy możesz uruchamiać dowolny przykład z podaniem punktu wejścia `-t`, języka i motywu:

```console
$ flutter run -d macos -t lib/main.dart --dart-define=JEZYK=pl --dart-define=MOTYW=jasny
$ flutter run -d chrome -t lib/main.dart --dart-define=JEZYK=ar --dart-define=MOTYW=ciemny
```

Tak wygląda ekran startowy po polsku w jasnym motywie oraz po arabsku (z układem RTL) w ciemnym motywie:

![Ekran startowy po polsku w jasnym motywie](img/m0_2_start_pl.png)

![Ekran startowy po arabsku w ciemnym motywie (RTL)](img/m0_2_start_ar_ciemny.png)

## Ćwiczenia

### Ćwiczenie 1: Własny kolor źródłowy przez ramę

Wyobraź sobie (albo sprawdź w krótkim teście) `AplikacjaPrzykladu` z własnym `motywJasny: motyw(Brightness.light, zrodlo: const Color(0xFF2E7D32))`. Co zmieni się na ekranie `EkranStartowy`, mimo że sam widget nigdzie nie podaje żadnego koloru?

<details><summary>Odpowiedź</summary>

`ColorScheme.fromSeed` wyliczy całą paletę barw z nowego koloru zielonego (`surface`, `surfaceContainerLow` karty `Card`, `onSurface`, `onSurfaceVariant` drugiego wiersza tekstu), a `EkranStartowy` pobierze te barwy z `Theme.of(context)`. Dzięki temu zmiana wyglądu wymaga modyfikacji wyłącznie motywu.

</details>

### Ćwiczenie 2: Dlaczego `addTearDown` przy `localesTestValue`?

Co się stanie w pliku z wieloma testami, jeśli jeden test ustawi `tester.platformDispatcher.localesTestValue = const [Locale('ar')]` i nie wywoła `addTearDown(tester.platformDispatcher.clearLocalesTestValue)`?

<details><summary>Odpowiedź</summary>

`platformDispatcher` jest współdzielony między testami w tym samym pliku. Kolejny test, który nie nadpisze lokalizacji jawnie, wystartuje z językiem arabskim i kierunkiem `TextDirection.rtl` zamiast domyślnego angielskiego, a wynik testów zacznie zależeć od kolejności ich uruchamiania.

</details>

## Ściągawka

| Polecenie / plik | Zastosowanie |
|---|---|
| `flutter create --empty --platforms macos,web --org pl.tutorial interfejs` | Utworzenie pustego projektu dla macOS i webu |
| `flutter gen-l10n` | Wygenerowanie `AppLocalizations` po każdej zmianie w `lib/l10n/*.arb` |
| `AplikacjaPrzykladu(ekran: ..., motywJasny: ..., motywCiemny: ...)` | Wspólna rama przykładów z motywem, językami `pl`/`en`/`ar` i `--dart-define` |
| `flutter run -d macos -t lib/mX_Y/plik.dart` | Uruchomienie pojedynczego przykładu na macOS |
| `flutter run -d chrome -t lib/mX_Y/plik.dart --dart-define=JEZYK=ar --dart-define=MOTYW=ciemny` | Uruchomienie przykładu w Chrome po arabsku i w ciemnym motywie |
| `flutter test -j 2` | Uruchomienie testów widgetów z ograniczoną współbieżnością |

## Podsumowanie

1. Projekt `interfejs` obsługuje macOS i Chrome i korzysta z Riverpoda 3, `go_router` i `riverpod_lint`.
2. Pliki ARB obejmują język polski (szablon), angielski i arabski (RTL), a każdy klucz szablonu musi mieć opis.
3. Wspólna rama `AplikacjaPrzykladu` pozwala każdemu modułowi przekazać własny motyw z rozszerzeniami `ThemeExtension`.
4. Trzy testy widgetów potwierdzają poprawne tłumaczenia i kierunek tekstu LTR/RTL, a oba buildy (macOS i web) przechodzą bez błędów.
5. W [module 1.1](../01-animacje/01-animacje.md) zbudujesz pierwsze animacje niejawne i jawne z czasami trwania pobieranymi z motywu i obsługą ustawienia ograniczania ruchu.

<!-- nawigacja -->

---

**Poprzedni moduł:** [0.1 Trzy drzewa i potok klatki w pigułce](01-w-pigulce.md) · **Następny moduł:** [1.1 Animacje](../01-animacje/01-animacje.md) · [Spis treści](../../README.md#część-6-zaawansowany-interfejs)
