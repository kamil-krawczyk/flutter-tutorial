---
id: "0.2"
title: "Projekt katalog_perf"
difficulty: "beginner"
section: "00-start"
prerequisites:
  - "Testy i wydajność we Flutterze w pigułce"
---

# 0.2 Projekt `katalog_perf`

## Informacje o module

- **Poziom trudności:** beginner
- **Wymagania wstępne:** [Testy i wydajność we Flutterze w pigułce](01-w-pigulce.md)
- **Cele nauki:**
  1. Utworzyć aplikację `katalog_perf` dla platform macOS, Linux i web z Riverpodem 3, `integration_test` i `leak_tracker_flutter_testing`
  2. Skonfigurować lokalizacje ARB (`pl`, `en`, `ar`) i motyw jasny/ciemny
  3. Zidentyfikować celowo wprowadzone problemy wydajnościowe, które zmierzysz i naprawisz w kolejnych modułach
  4. Uruchomić pierwsze testy widgetów i sprawdzić wygląd aplikacji w dwóch językach oraz motywach

---

Na pustym przykładzie nie da się nauczyć ani testowania, ani optymalizacji. Licznik z jednym przyciskiem się nie zacina, nie ma w nim czego przewijać i każda technika wygląda na nim jak zbędna ceremonia. Potrzebna jest aplikacja na tyle duża, żeby problemy dało się zmierzyć, i na tyle mała, żeby całość mieściła się w głowie. Musi też działać poprawnie od początku, bo optymalizacja ma zmieniać szybkość, a nie zachowanie, i da się to sprawdzić tylko testami napisanymi przed poprawkami.

Cała ta część pracuje na jednej aplikacji: **`katalog_perf`**. Wyświetla ona listę 500 wpisów pomiarowych z wyszukiwarką, filtrem ulubionych i przyciskiem „Policz raport”. Działa poprawnie i przechodzi testy, ale zawiera **celowo wprowadzone problemy wydajnościowe**: szerokie `ref.watch`, `Opacity` z `saveLayer` na większości wierszy, filtrowanie całej listy przy każdej przebudowie i synchroniczną pętlę na wątku UI. Typowy wyciek pamięci, do złapania przez `leak_tracker`, pokazuje na osobnym przykładzie [moduł 2.4](../02-wydajnosc/04-pamiec.md).

Dzięki temu w dziale 1 napiszesz dla niej komplet testów (widgety, goldeny, `integration_test`, CI), w dziale 2 poznasz sposoby mierzenia klatek, przebudów i pamięci, a w [projekcie 3.1](../03-projekt/01-od-zaciecia-do-plynnosci.md) naprawisz problemy jeden po drugim.

## 1. Utworzenie projektu i zależności

Utwórz projekt z obsługą wszystkich trzech platform tutorialu (`macos`, `linux`, `web`):

```console
$ flutter create --empty --platforms macos,linux,web --org pl.tutorial katalog_perf
$ cd katalog_perf
$ flutter pub add flutter_riverpod intl
$ flutter pub add dev:integration_test --sdk=flutter
$ flutter pub add dev:leak_tracker_flutter_testing
```

W `pubspec.yaml` włącz `generate: true` w sekcji `flutter:` i dodaj `l10n.yaml`:

```yaml
arb-dir: lib/l10n
template-arb-file: app_pl.arb
output-localization-file: app_localizations.dart
nullable-getter: false
preferred-supported-locales: [en]
required-resource-attributes: true
```

Lokalizacje znasz z części 3. Dwa ustawienia mają tu skutki, które zobaczysz dalej: `preferred-supported-locales: [en]` sprawia, że system z nieobsługiwanym językiem dostanie angielski, a `required-resource-attributes: true` przerwie generowanie, gdy któryś klucz w szablonie nie ma opisu `@klucz`.

## 2. Pliki tłumaczeń (`pl`, `en`, `ar`)

Tłumaczenia są tu od początku także dlatego, że testy i goldeny muszą sobie z nimi radzić: napis zależy od języka systemu, a układ po arabsku jest lustrzanym odbiciem.

Dodaj trzy pliki ARB z etykietami wyszukiwarki, filtra, licznika wpisów, raportu i listy:

<details><summary>Pełny plik: <code>lib/l10n/app_pl.arb</code> (69 linii)</summary>

```json
{
  "@@locale": "pl",
  "tytulAplikacji": "Katalog pomiarów",
  "@tytulAplikacji": {
    "description": "Tytuł aplikacji ćwiczeniowej tutorialu 7"
  },
  "szukajEtykieta": "Filtruj wpisy",
  "@szukajEtykieta": {
    "description": "Etykieta pola filtrowania listy"
  },
  "tylkoUlubione": "Tylko ulubione",
  "@tylkoUlubione": {
    "description": "Przełącznik filtrowania ulubionych wpisów"
  },
  "liczbaWpisow": "Widoczne: {widoczne} z {razem}",
  "@liczbaWpisow": {
    "description": "Licznik widocznych wpisów na pasku podsumowania",
    "placeholders": {
      "widoczne": {
        "type": "int"
      },
      "razem": {
        "type": "int"
      }
    }
  },
  "policzRaport": "Policz raport",
  "@policzRaport": {
    "description": "Przycisk uruchamiający ciężkie obliczenie raportu"
  },
  "wynikRaportu": "Suma kontrolna: {suma} ({ms} ms)",
  "@wynikRaportu": {
    "description": "Wynik obliczenia raportu i jego czas w milisekundach",
    "placeholders": {
      "suma": {
        "type": "int"
      },
      "ms": {
        "type": "int"
      }
    }
  },
  "wpisTytul": "Pomiar #{numer}",
  "@wpisTytul": {
    "description": "Tytuł pojedynczego wiersza w katalogu",
    "placeholders": {
      "numer": {
        "type": "int"
      }
    }
  },
  "wpisCzas": "Czas klatki: {ms} ms",
  "@wpisCzas": {
    "description": "Podtytuł wiersza pokazujący czas klatki w ms",
    "placeholders": {
      "ms": {
        "type": "int"
      }
    }
  },
  "dodajDoUlubionych": "Przełącz ulubione",
  "@dodajDoUlubionych": {
    "description": "Podpowiedź przycisku gwiazdki przy wpisie"
  },
  "brakWynikow": "Brak pasujących wpisów.",
  "@brakWynikow": {
    "description": "Komunikat przy pustej liście po filtrowaniu"
  }
}
```

</details>

<details><summary>Pełny plik: <code>lib/l10n/app_en.arb</code> (13 linii)</summary>

```json
{
  "@@locale": "en",
  "tytulAplikacji": "Metrics catalog",
  "szukajEtykieta": "Filter entries",
  "tylkoUlubione": "Favorites only",
  "liczbaWpisow": "Visible: {widoczne} of {razem}",
  "policzRaport": "Compute report",
  "wynikRaportu": "Checksum: {suma} ({ms} ms)",
  "wpisTytul": "Sample #{numer}",
  "wpisCzas": "Frame time: {ms} ms",
  "dodajDoUlubionych": "Toggle favorite",
  "brakWynikow": "No matching entries."
}
```

</details>

<details><summary>Pełny plik: <code>lib/l10n/app_ar.arb</code> (13 linii)</summary>

```json
{
  "@@locale": "ar",
  "tytulAplikacji": "دليل القياسات",
  "szukajEtykieta": "تصفية السجلات",
  "tylkoUlubione": "المفضلة فقط",
  "liczbaWpisow": "الظاهر: {widoczne} من {razem}",
  "policzRaport": "حساب التقرير",
  "wynikRaportu": "المجموع: {suma} ({ms} مللي ثانية)",
  "wpisTytul": "قياس #{numer}",
  "wpisCzas": "زمن الإطار: {ms} مللي ثانية",
  "dodajDoUlubionych": "تبديل المفضلة",
  "brakWynikow": "لا توجد سجلات مطابقة."
}
```

</details>

```console
$ flutter gen-l10n
```

## 3. Stan, ekran z celowymi problemami i punkt wejścia

W `lib/stan/katalog_stan.dart` definiujemy niezmienny stan `StanKatalogu`, funkcję `policzSumeKontrolna` oraz `KatalogNotifier`. Kilka decyzji w tym pliku ma znaczenie dla dalszych modułów:

- **Dane są deterministyczne.** Czas klatki `4 + (i * 7) % 24` daje wartości od 4 do 27 ms, a ulubiony jest co jedenasty wpis (45 z 500). Nie ma losowości, więc testy i goldeny widzą za każdym razem to samo.
- **Każda zmiana tworzy nowy obiekt stanu.** Metody `KatalogNotifier` nie modyfikują pól, tylko budują nowe `StanKatalogu`. Riverpod wykrywa zmianę, porównując starą i nową wartość, a ta klasa nie nadpisuje `==`, więc każdy nowy obiekt liczy się jako zmiana, nawet gdy różni się tylko licznikiem, którego nikt nie wyświetla.
- **`przefiltrowane` to getter, nie pole.** Każde wywołanie przechodzi przez wszystkie 500 wpisów i tworzy nową listę. To celowy problem #3, bo ekran wywołuje ten getter w każdym `build`.
- **`policzSumeKontrolna` to sztuczne obciążenie procesora.** Wynik nic nie znaczy; maska `0x7fffffff` trzyma sumę w 31 bitach.

`policzRaportSynchronicznie` to celowy problem #4: pętla działa na wątku UI, więc dopóki trwa, nie powstaje żadna klatka. Na Macu z Apple Silicon 4 miliony iteracji zajmują w kodzie AOT ok. 7–10 ms, a w Chrome po skompilowaniu do JavaScriptu ok. 21 ms, czyli więcej niż cały budżet klatki 60 Hz. Na słabszym sprzęcie będzie gorzej. Jeśli chcesz zobaczyć zacięcie gołym okiem, zwiększ tymczasowo liczbę iteracji dziesięciokrotnie. W [module 2.5](../02-wydajnosc/05-isolate.md) przeniesiemy obliczenie do osobnego isolate'a.

<details><summary>Pełny plik: <code>lib/stan/katalog_stan.dart</code> (145 linii)</summary>

```dart
// plik: lib/stan/katalog_stan.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class WpisPomiaru {
  const WpisPomiaru({
    required this.id,
    required this.czasMs,
    required this.ulubiony,
  });

  final int id;
  final int czasMs;
  final bool ulubiony;

  WpisPomiaru copyWith({bool? ulubiony}) =>
      WpisPomiaru(id: id, czasMs: czasMs, ulubiony: ulubiony ?? this.ulubiony);
}

@immutable
class StanKatalogu {
  const StanKatalogu({
    required this.wpisy,
    this.zapytanie = '',
    this.tylkoUlubione = false,
    this.wynikRaportu,
    this.czasRaportuMs,
    this.licznikOdswiezen = 0,
  });

  factory StanKatalogu.poczatkowy({int liczba = 500}) => StanKatalogu(
    wpisy: [
      for (var i = 1; i <= liczba; i++)
        WpisPomiaru(id: i, czasMs: 4 + (i * 7) % 24, ulubiony: i % 11 == 0),
    ],
  );

  final List<WpisPomiaru> wpisy;
  final String zapytanie;
  final bool tylkoUlubione;
  final int? wynikRaportu;
  final int? czasRaportuMs;
  final int licznikOdswiezen;

  List<WpisPomiaru> get przefiltrowane {
    final fraza = zapytanie.trim();
    return [
      for (final w in wpisy)
        if ((!tylkoUlubione || w.ulubiony) &&
            (fraza.isEmpty || '${w.id}'.contains(fraza)))
          w,
    ];
  }
}

/// Celowo kosztowne obliczenie używane do pomiaru blokowania wątku UI (moduł 2.5).
int policzSumeKontrolna(int iteracje) {
  var suma = 0;
  for (var i = 1; i <= iteracje; i++) {
    suma = (suma + (i * 31) ^ (i >> 2)) & 0x7fffffff;
  }
  return suma;
}

class KatalogNotifier extends Notifier<StanKatalogu> {
  @override
  StanKatalogu build() => StanKatalogu.poczatkowy();

  void ustawZapytanie(String tekst) {
    state = StanKatalogu(
      wpisy: state.wpisy,
      zapytanie: tekst,
      tylkoUlubione: state.tylkoUlubione,
      wynikRaportu: state.wynikRaportu,
      czasRaportuMs: state.czasRaportuMs,
      licznikOdswiezen: state.licznikOdswiezen,
    );
  }

  void przelaczTylkoUlubione(bool wartosc) {
    state = StanKatalogu(
      wpisy: state.wpisy,
      zapytanie: state.zapytanie,
      tylkoUlubione: wartosc,
      wynikRaportu: state.wynikRaportu,
      czasRaportuMs: state.czasRaportuMs,
      licznikOdswiezen: state.licznikOdswiezen,
    );
  }

  void przelaczUlubiony(int id) {
    state = StanKatalogu(
      wpisy: [
        for (final w in state.wpisy)
          if (w.id == id) w.copyWith(ulubiony: !w.ulubiony) else w,
      ],
      zapytanie: state.zapytanie,
      tylkoUlubione: state.tylkoUlubione,
      wynikRaportu: state.wynikRaportu,
      czasRaportuMs: state.czasRaportuMs,
      licznikOdswiezen: state.licznikOdswiezen,
    );
  }

  void zwiekszLicznikOdswiezen() {
    state = StanKatalogu(
      wpisy: state.wpisy,
      zapytanie: state.zapytanie,
      tylkoUlubione: state.tylkoUlubione,
      wynikRaportu: state.wynikRaportu,
      czasRaportuMs: state.czasRaportuMs,
      licznikOdswiezen: state.licznikOdswiezen + 1,
    );
  }

  /// Celowy problem #4: ciężka pętla synchronicznie na wątku UI.
  void policzRaportSynchronicznie({int iteracje = 4000000}) {
    final stoper = Stopwatch()..start();
    final suma = policzSumeKontrolna(iteracje);
    stoper.stop();
    state = StanKatalogu(
      wpisy: state.wpisy,
      zapytanie: state.zapytanie,
      tylkoUlubione: state.tylkoUlubione,
      wynikRaportu: suma,
      czasRaportuMs: stoper.elapsedMilliseconds,
      licznikOdswiezen: state.licznikOdswiezen,
    );
  }

  void zapiszWynikRaportu(int suma, int czasMs) {
    state = StanKatalogu(
      wpisy: state.wpisy,
      zapytanie: state.zapytanie,
      tylkoUlubione: state.tylkoUlubione,
      wynikRaportu: suma,
      czasRaportuMs: czasMs,
      licznikOdswiezen: state.licznikOdswiezen,
    );
  }
}

final katalogProvider = NotifierProvider<KatalogNotifier, StanKatalogu>(
  KatalogNotifier.new,
);
```

</details>

W `lib/ui/ekran_katalogu.dart` świadomie zostawiamy dwa kolejne problemy:
1. `final stan = ref.watch(katalogProvider);` na samym szczycie `EkranKatalogu` przebudowuje cały ekran (włącznie z paskiem wyszukiwania i nagłówkiem) przy każdej zmianie dowolnego pola stanu (zdiagnozujesz to w [module 2.1](../02-wydajnosc/01-devtools-i-przebudowy.md)).
2. `Opacity(opacity: wpis.czasMs > 16 ? 1.0 : 0.92, ...)` owijający każdy `ListTile` wymusza kosztowny bufor pośredni `saveLayer` dla każdego wiersza z czasem do 16 ms (przy `opacity: 1.0` bufor nie powstaje; zdiagnozujesz to w [module 2.2](../02-wydajnosc/02-klatka-i-zaciecia.md)).

Reszta ekranu to zwykły układ: pole filtra i `FilterChip` w wierszu, pod nimi pasek z licznikiem i wynikiem raportu, a niżej `ListView.builder`, który buduje tylko wiersze widoczne na ekranie i mały zapas wokół nich. `TextEditingController` należy do `State`, więc jest zwalniany w `dispose()`. Akcje wywołują `ref.read(...)`, bo przycisk ma coś zrobić, a nie przebudowywać się po zmianie stanu.

<details><summary>Pełny plik: <code>lib/ui/ekran_katalogu.dart</code> (134 linie)</summary>

```dart
// plik: lib/ui/ekran_katalogu.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../stan/katalog_stan.dart';

class EkranKatalogu extends ConsumerStatefulWidget {
  const EkranKatalogu({super.key});

  @override
  ConsumerState<EkranKatalogu> createState() => _EkranKataloguState();
}

class _EkranKataloguState extends ConsumerState<EkranKatalogu> {
  final TextEditingController _kontrolerFiltra = TextEditingController();

  @override
  void dispose() {
    _kontrolerFiltra.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Celowy problem #1: szerokie ref.watch przebudowuje cały ekran przy każdej zmianie.
    final stan = ref.watch(katalogProvider);
    final widoczne = stan.przefiltrowane;
    final kolory = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tytulAplikacji),
        actions: [
          FilledButton.tonal(
            onPressed: () =>
                ref.read(katalogProvider.notifier).policzRaportSynchronicznie(),
            child: Text(l10n.policzRaport),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              spacing: 16,
              children: [
                Expanded(
                  child: TextField(
                    controller: _kontrolerFiltra,
                    decoration: InputDecoration(
                      labelText: l10n.szukajEtykieta,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: ref
                        .read(katalogProvider.notifier)
                        .ustawZapytanie,
                  ),
                ),
                FilterChip(
                  label: Text(l10n.tylkoUlubione),
                  selected: stan.tylkoUlubione,
                  onSelected: ref
                      .read(katalogProvider.notifier)
                      .przelaczTylkoUlubione,
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: kolory.surfaceContainerLow,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(l10n.liczbaWpisow(widoczne.length, stan.wpisy.length)),
                if (stan.wynikRaportu != null && stan.czasRaportuMs != null)
                  Text(
                    l10n.wynikRaportu(stan.wynikRaportu!, stan.czasRaportuMs!),
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(color: kolory.primary),
                  ),
              ],
            ),
          ),
          Expanded(
            child: widoczne.isEmpty
                ? Center(child: Text(l10n.brakWynikow))
                : ListView.builder(
                    itemCount: widoczne.length,
                    itemBuilder: (context, indeks) {
                      final wpis = widoczne[indeks];
                      // Celowy problem #2: Opacity tworzy kosztowne saveLayer dla każdego wiersza.
                      return Opacity(
                        opacity: wpis.czasMs > 16 ? 1.0 : 0.92,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: wpis.czasMs > 16
                                ? kolory.errorContainer
                                : kolory.primaryContainer,
                            child: Text(
                              '${wpis.czasMs}',
                              style: TextStyle(
                                color: wpis.czasMs > 16
                                    ? kolory.onErrorContainer
                                    : kolory.onPrimaryContainer,
                              ),
                            ),
                          ),
                          title: Text(l10n.wpisTytul(wpis.id)),
                          subtitle: Text(l10n.wpisCzas(wpis.czasMs)),
                          trailing: IconButton(
                            tooltip: l10n.dodajDoUlubionych,
                            onPressed: () => ref
                                .read(katalogProvider.notifier)
                                .przelaczUlubiony(wpis.id),
                            icon: Icon(
                              wpis.ulubiony ? Icons.star : Icons.star_border,
                              color: wpis.ulubiony ? kolory.primary : null,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
```

</details>

Punkt wejścia `lib/main.dart` obsługuje `--dart-define=JEZYK` i `--dart-define=MOTYW`. Są to stałe wkompilowane w aplikację (`String.fromEnvironment`), które pozwalają wymusić język i motyw bez zmiany ustawień systemu. Bez nich `locale` jest `null`, a `themeMode` to `system`, więc aplikacja idzie za systemem.

```dart
// plik: lib/main.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'ui/ekran_katalogu.dart';

void main() => runApp(const ProviderScope(child: AplikacjaKatalog()));

Locale? jezykUruchomienia() {
  const jezyk = String.fromEnvironment('JEZYK');
  return jezyk.isEmpty ? null : Locale(jezyk);
}

ThemeMode trybMotywuUruchomienia() =>
    switch (const String.fromEnvironment('MOTYW')) {
      'jasny' => ThemeMode.light,
      'ciemny' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

class AplikacjaKatalog extends StatelessWidget {
  const AplikacjaKatalog({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).tytulAplikacji,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF3F6FB5),
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF3F6FB5),
          brightness: Brightness.dark,
        ),
      ),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: jezykUruchomienia(),
      debugShowCheckedModeBanner: false,
      home: const EkranKatalogu(),
    );
  }
}
```

## 4. Pierwsze testy i podgląd aplikacji

Test bazowy `test/katalog_test.dart` weryfikuje filtrowanie, przełącznik ulubionych i liczenie raportu w języku polskim i angielskim. Na początku każdego testu `localesTestValue` udaje ustawienie języka w systemie, a `addTearDown` przywraca stan po teście, żeby nie przeciekł do następnego. Po każdej akcji stoi `tester.pump()`: w testach klatka nie powstaje sama, więc bez niego asercja widziałaby ekran sprzed kliknięcia. Fraza `42` pasuje do numerów 42, 142, 242 i dalszych, a z nich ulubiony jest m.in. 242 (22 × 11), dlatego to jego szuka test po włączeniu filtra.

```dart
// plik: test/katalog_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_perf/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('katalog filtruje wpisy i przełącza ulubione po polsku', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(const ProviderScope(child: AplikacjaKatalog()));
    expect(find.text('Katalog pomiarów'), findsOneWidget);
    expect(find.text('Widoczne: 500 z 500'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '42');
    await tester.pump();
    expect(find.text('Pomiar #42'), findsOneWidget);

    await tester.tap(find.text('Tylko ulubione'));
    await tester.pump();
    expect(find.text('Pomiar #242'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '999');
    await tester.pump();
    expect(find.text('Brak pasujących wpisów.'), findsOneWidget);
  });

  testWidgets('katalog działa po angielsku i liczy raport', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(const ProviderScope(child: AplikacjaKatalog()));
    expect(find.text('Metrics catalog'), findsOneWidget);

    await tester.tap(find.text('Compute report'));
    await tester.pump();
    expect(find.textContaining('Checksum:'), findsOneWidget);
  });
}
```

```console
$ flutter analyze
No issues found!
$ flutter test -j 2
00:00 +2: All tests passed!
```

Tak wygląda aplikacja `katalog_perf` po polsku w jasnym motywie i po angielsku w ciemnym motywie:

![Aplikacja katalog_perf po polsku w jasnym motywie](img/m0_2_katalog_pl.png)

![Aplikacja katalog_perf po angielsku w ciemnym motywie](img/m0_2_katalog_en_ciemny.png)

## Ćwiczenia

### Ćwiczenie 1: Dlaczego warto najpierw napisać testy przed optymalizacją?

Zanim poprawisz `ref.watch`, `Opacity` i `policzRaportSynchronicznie`, w dziale 1 rozbudujesz zestaw testów. Jakie ryzyko eliminujesz w ten sposób?

<details><summary>Odpowiedź</summary>

Optymalizacja wydajności niemal zawsze zmienia strukturę drzewa widgetów (dzielenie na mniejsze widgety, `select`, przenoszenie obliczeń do asynchronicznego isolate'a). Bez wcześniejszych testów łatwo przy okazji zepsuć filtrowanie, aktualizację licznika albo obsługę pustej listy. Testy pokazują, że aplikacja robi to samo co przedtem, a pomiary, że robi to szybciej.

</details>

### Ćwiczenie 2: Jak uruchomić `katalog_perf` po arabsku w ciemnym motywie?

Podaj polecenie `flutter run` dla Chrome, które uruchomi `katalog_perf` w języku arabskim (`ar`) i w ciemnym motywie.

<details><summary>Odpowiedź</summary>

```console
$ flutter run -d chrome --dart-define=JEZYK=ar --dart-define=MOTYW=ciemny
```

</details>

## Ściągawka

| Plik projektu `katalog_perf` | Rola |
|---|---|
| `lib/stan/katalog_stan.dart` | Stan 500 wpisów, filtrowanie, celowo ciężkie `policzSumeKontrolna` |
| `lib/ui/ekran_katalogu.dart` | Ekran z celowo szerokim `ref.watch` i `Opacity` na wierszach z czasem do 16 ms |
| `lib/main.dart` | `MaterialApp` z `pl`/`en`/`ar` i przełącznikami `--dart-define` |
| `test/katalog_test.dart` | Bazowe testy filtrowania i raportu |

## Podsumowanie

1. Projekt `katalog_perf` obejmuje macOS, Linuksa i web i korzysta z Riverpoda 3, `integration_test` oraz `leak_tracker_flutter_testing`.
2. Aplikacja działa poprawnie w trzech językach i dwóch motywach, ale zawiera celowe wąskie gardła gotowe do pomiarów.
3. W [module 1.1](../01-testy/01-testy-widgetow.md) rozbudujesz zestaw testów widgetów o czas, przewijanie, własne `Finder`y i `Matcher`y oraz nadpisywanie providerów Riverpoda.

<!-- nawigacja -->

---

**Poprzedni moduł:** [0.1 Testy i wydajność we Flutterze w pigułce](01-w-pigulce.md) · **Następny moduł:** [1.1 Zaawansowane testy widgetów](../01-testy/01-testy-widgetow.md) · [Spis treści](../../README.md#część-7-testy-i-wydajność)
