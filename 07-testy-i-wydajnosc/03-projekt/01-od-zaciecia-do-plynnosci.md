---
id: "3.1"
title: "Projekt: od zacinającej się aplikacji do płynnej"
difficulty: "advanced"
section: "03-projekt"
prerequisites:
  - "DevTools i przebudowy"
  - "Klatka i zacięcia"
  - "Pamięć i leak_tracker"
  - "Isolate'y w aplikacji"
---

# 3.1 Projekt: od zacinającej się aplikacji do płynnej

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** wszystkie poprzednie moduły tej części, w szczególności [DevTools i przebudowy](../02-wydajnosc/01-devtools-i-przebudowy.md), [Klatka i zacięcia](../02-wydajnosc/02-klatka-i-zaciecia.md), [Pamięć i leak_tracker](../02-wydajnosc/04-pamiec.md) i [Isolate'y w aplikacji](../02-wydajnosc/05-isolate.md)
- **Cele nauki:**
  1. Przeprowadzić systematyczną optymalizację `katalog_perf` krok po kroku, bez zgadywania
  2. Zastąpić szerokie `ref.watch` podziałem na mniejsze widgety z `select` oraz pochodnym `przefiltrowaneWpisyProvider`
  3. Usunąć `Opacity` (`saveLayer`), dodać stałą wysokość wiersza (`itemExtent: 72`) i `const`
  4. Przenieść obliczenie raportu do `compute` i potwierdzić każdą poprawkę automatycznym testem oraz wynikiem `tool/ci.sh`

---

Przy optymalizacji trzymaj się kolejności: **zmierz, zmień jedną rzecz, zmierz ponownie i uruchom testy**. Wąskie gardła `katalog_perf` znamy już z działu 2. Teraz poprawimy je po kolei.

Gdy aplikacja się zacina, kusi, żeby poprawić wszystko naraz: przepisać ekran, dodać `const`, przenieść obliczenia i zobaczyć, czy „jest lepiej”. Po takiej zmianie nie wiadomo, która poprawka pomogła, która nic nie dała, a która coś zepsuła. Tutaj każdy problem ma własne potwierdzenie, a testy z działu 1 pilnują, żeby aplikacja po zmianach robiła to samo co przedtem. Praca idzie warstwami: najpierw stan i obliczenia, potem ekran, na końcu testy, które nie pozwolą problemom wrócić.

Ten moduł potwierdza zmiany testami: liczy przebudowy, sprawdza brak `Opacity` i zgodność wyników. Nie zawiera czasów klatek przed poprawkami i po nich. Zanim zaczniesz, zbierz je u siebie przez `ZbieraczKlatek` w trybie `profile`, żeby na końcu mieć z czym porównać.

## 1. Diagnoza przed poprawkami

Tabela jest planem pracy: dla każdego problemu mówi, co było, do czego zmierzamy i czym to sprawdzimy. Ostatnia kolumna jest najważniejsza, bo poprawka bez testu przetrwa tylko do pierwszej większej zmiany.

| Problem | Stan przed (moduł 0.2) | Stan po (moduł 3.1) | Jak potwierdzamy |
|---|---|---|---|
| Zbędne przebudowy i filtrowanie | Szerokie `ref.watch(katalogProvider)` na całym ekranie — **6** przebudów i **5** przeliczeń listy przy 5 niezwiązanych zmianach | Podział na `_PrzyciskRaportu`, `_PasekFiltra`, `_PasekPodsumowania`, `_ListaPomiarow` + `select` + `przefiltrowaneWpisyProvider` — **0** zbędnych przeliczeń | `test/optymalizacja_test.dart` |
| Kosztowne `saveLayer` i pomiar wysokości | `Opacity(0.92)` na każdym wierszu (po jednym `saveLayer` na każdym wierszu z czasem do 16 ms) + zmienny pomiar wysokości | Brak `Opacity` (przezroczystość koloru `withValues(alpha: 0.92)`), **0** `saveLayer`, stałe `itemExtent: 72`, `const` | `expect(find.byType(Opacity), findsNothing)` + aktualizacja goldena (różnica 4,12%) |
| Blokowanie wątku UI | `policzRaportSynchronicznie()` blokujące klatki podczas pętli 4 mln iteracji | `policzRaportAsynchronicznie()` delegujące do `compute` (`policzRaportWTle`) | `test/isolate_test.dart` + `test/katalog_test.dart` (`runAsync`) |
| Wycieki pamięci | Brak globalnej weryfikacji odmontowania pełnej aplikacji | Pełna aplikacja `AplikacjaKatalog` przechodzi `LeakTesting.settings.withTrackedAll()` z **0** wycieków | `test/optymalizacja_test.dart` |

## 2. Krok 1: Pochodny provider i obliczenia w tle (`lib/stan/katalog_stan.dart`)

Do `lib/stan/katalog_stan.dart` dopisujemy asynchroniczną metodę `policzRaportAsynchronicznie()` korzystającą z `policzRaportWTle` (`compute`) oraz pochodny `przefiltrowaneWpisyProvider`, który przelicza filtr wyłącznie przy zmianie `wpisy`, `zapytanie` albo `tylkoUlubione`.

*Pochodny* provider nie ma własnych danych, tylko wylicza je z innych i zapamiętuje wynik. Dopóki żadna z obserwowanych wartości się nie zmieni, kolejne odczyty dostają tę samą listę bez ponownego przechodzenia przez 500 wpisów. Trzy osobne `select` są potrzebne właśnie po to: `licznikOdswiezen` i wynik raportu nie należą do tego, co provider obserwuje. Dla `wpisy` porównanie list po referencji działa na naszą korzyść, bo metody notifiera przekazują starą listę dalej, a nową tworzy tylko `przelaczUlubiony`. Metoda raportu mierzy `Stopwatch` wokół `await`, więc pokazany czas obejmuje także uruchomienie isolate'a.

```diff
 import 'package:flutter_riverpod/flutter_riverpod.dart';
 import 'package:material_ui/material_ui.dart';
+
+import '../narzedzia/obliczenia.dart';
 
 @immutable
 class WpisPomiaru {
 …
       licznikOdswiezen: state.licznikOdswiezen,
     );
   }
+
+  /// Wersja zoptymalizowana (moduł 3.1): obliczenie w osobnym isolacie przez compute.
+  Future<void> policzRaportAsynchronicznie({int iteracje = 4000000}) async {
+    final stoper = Stopwatch()..start();
+    final suma = await policzRaportWTle(iteracje);
+    stoper.stop();
+    zapiszWynikRaportu(suma, stoper.elapsedMilliseconds);
+  }
 }
 
 final katalogProvider = NotifierProvider<KatalogNotifier, StanKatalogu>(
   KatalogNotifier.new,
 );
+
+/// Pochodny provider: przelicza filtr tylko przy zmianie wpisów, zapytania lub ulubionych.
+final przefiltrowaneWpisyProvider = Provider<List<WpisPomiaru>>((ref) {
+  final wpisy = ref.watch(katalogProvider.select((s) => s.wpisy));
+  final zapytanie = ref.watch(katalogProvider.select((s) => s.zapytanie));
+  final tylkoUlubione = ref.watch(
+    katalogProvider.select((s) => s.tylkoUlubione),
+  );
+  final fraza = zapytanie.trim();
+  return [
+    for (final w in wpisy)
+      if ((!tylkoUlubione || w.ulubiony) &&
+          (fraza.isEmpty || '${w.id}'.contains(fraza)))
+        w,
+  ];
+});
```

<details><summary>Pełny plik po zmianach: <code>lib/stan/katalog_stan.dart</code> (171 linii)</summary>

```dart
// plik: lib/stan/katalog_stan.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../narzedzia/obliczenia.dart';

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

  /// Wersja zoptymalizowana (moduł 3.1): obliczenie w osobnym isolacie przez compute.
  Future<void> policzRaportAsynchronicznie({int iteracje = 4000000}) async {
    final stoper = Stopwatch()..start();
    final suma = await policzRaportWTle(iteracje);
    stoper.stop();
    zapiszWynikRaportu(suma, stoper.elapsedMilliseconds);
  }
}

final katalogProvider = NotifierProvider<KatalogNotifier, StanKatalogu>(
  KatalogNotifier.new,
);

/// Pochodny provider: przelicza filtr tylko przy zmianie wpisów, zapytania lub ulubionych.
final przefiltrowaneWpisyProvider = Provider<List<WpisPomiaru>>((ref) {
  final wpisy = ref.watch(katalogProvider.select((s) => s.wpisy));
  final zapytanie = ref.watch(katalogProvider.select((s) => s.zapytanie));
  final tylkoUlubione = ref.watch(
    katalogProvider.select((s) => s.tylkoUlubione),
  );
  final fraza = zapytanie.trim();
  return [
    for (final w in wpisy)
      if ((!tylkoUlubione || w.ulubiony) &&
          (fraza.isEmpty || '${w.id}'.contains(fraza)))
        w,
  ];
});
```

</details>

## 3. Krok 2: Podział `EkranKatalogu`, `select`, `const`, `itemExtent` i usunięcie `Opacity`

Przepisujemy `lib/ui/ekran_katalogu.dart`, wydzielając cztery małe widgety (`_PrzyciskRaportu`, `_PasekFiltra`, `_PasekPodsumowania`, `_ListaPomiarow`). Sam `EkranKatalogu` staje się `StatelessWidget` z `const Column`, każdy wiersz ma stałą wysokość `itemExtent: 72`, a `Opacity` zastępujemy przez `kolory.onSurface.withValues(alpha: 0.92)`.

Zasada podziału jest jedna: każdy widget obserwuje tylko to, co sam wyświetla. Pasek filtra słucha `tylkoUlubione`, pasek podsumowania liczb i wyniku raportu, lista przefiltrowanych wpisów, a przycisk raportu niczego. `const Column` sprawia, że przebudowa `EkranKatalogu` (np. po zmianie języka) nie ciągnie za sobą tych dzieci, chyba że same zależą od tego, co się zmieniło. `itemExtent: 72` mówi liście, że każdy wiersz ma dokładnie 72 piksele logiczne wysokości, więc nie musi tego mierzyć.

Zamiana `Opacity` nie jest w pełni równoważna wizualnie: dawniej przygasał cały wiersz razem z awatarem i gwiazdką, teraz tylko tytuł. Przy alfie 0,92 różnica jest ledwo widoczna, ale test golden ją wyłapie.

<details><summary>Pełny plik po zmianach: <code>lib/ui/ekran_katalogu.dart</code> (190 linii)</summary>

```dart
// plik: lib/ui/ekran_katalogu.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../stan/katalog_stan.dart';

class EkranKatalogu extends StatelessWidget {
  const EkranKatalogu({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tytulAplikacji),
        actions: const [_PrzyciskRaportu(), SizedBox(width: 12)],
      ),
      body: const Column(
        children: [
          _PasekFiltra(),
          _PasekPodsumowania(),
          Expanded(child: _ListaPomiarow()),
        ],
      ),
    );
  }
}

class _PrzyciskRaportu extends ConsumerWidget {
  const _PrzyciskRaportu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return FilledButton.tonal(
      onPressed: () =>
          ref.read(katalogProvider.notifier).policzRaportAsynchronicznie(),
      child: Text(l10n.policzRaport),
    );
  }
}

class _PasekFiltra extends ConsumerStatefulWidget {
  const _PasekFiltra();

  @override
  ConsumerState<_PasekFiltra> createState() => _PasekFiltraState();
}

class _PasekFiltraState extends ConsumerState<_PasekFiltra> {
  final TextEditingController _kontrolerFiltra = TextEditingController();

  @override
  void dispose() {
    _kontrolerFiltra.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tylkoUlubione = ref.watch(
      katalogProvider.select((s) => s.tylkoUlubione),
    );

    return Padding(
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
              onChanged: ref.read(katalogProvider.notifier).ustawZapytanie,
            ),
          ),
          FilterChip(
            label: Text(l10n.tylkoUlubione),
            selected: tylkoUlubione,
            onSelected: ref
                .read(katalogProvider.notifier)
                .przelaczTylkoUlubione,
          ),
        ],
      ),
    );
  }
}

class _PasekPodsumowania extends ConsumerWidget {
  const _PasekPodsumowania();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final kolory = Theme.of(context).colorScheme;
    final liczbaWidocznych = ref.watch(
      przefiltrowaneWpisyProvider.select((lista) => lista.length),
    );
    final liczbaWszystkich = ref.watch(
      katalogProvider.select((s) => s.wpisy.length),
    );
    final wynikRaportu = ref.watch(
      katalogProvider.select((s) => s.wynikRaportu),
    );
    final czasRaportuMs = ref.watch(
      katalogProvider.select((s) => s.czasRaportuMs),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: kolory.surfaceContainerLow,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(l10n.liczbaWpisow(liczbaWidocznych, liczbaWszystkich)),
          if (wynikRaportu != null && czasRaportuMs != null)
            Text(
              l10n.wynikRaportu(wynikRaportu, czasRaportuMs),
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: kolory.primary),
            ),
        ],
      ),
    );
  }
}

class _ListaPomiarow extends ConsumerWidget {
  const _ListaPomiarow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final widoczne = ref.watch(przefiltrowaneWpisyProvider);
    final kolory = Theme.of(context).colorScheme;

    if (widoczne.isEmpty) {
      return Center(child: Text(l10n.brakWynikow));
    }

    return ListView.builder(
      itemExtent: 72,
      itemCount: widoczne.length,
      itemBuilder: (context, indeks) {
        final wpis = widoczne[indeks];
        final przekroczony = wpis.czasMs > 16;
        final kolorTekstu = przekroczony
            ? kolory.onSurface
            : kolory.onSurface.withValues(alpha: 0.92);

        return ListTile(
          leading: CircleAvatar(
            backgroundColor: przekroczony
                ? kolory.errorContainer
                : kolory.primaryContainer,
            child: Text(
              '${wpis.czasMs}',
              style: TextStyle(
                color: przekroczony
                    ? kolory.onErrorContainer
                    : kolory.onPrimaryContainer,
              ),
            ),
          ),
          title: Text(
            l10n.wpisTytul(wpis.id),
            style: TextStyle(color: kolorTekstu),
          ),
          subtitle: Text(l10n.wpisCzas(wpis.czasMs)),
          trailing: IconButton(
            tooltip: l10n.dodajDoUlubionych,
            onPressed: () =>
                ref.read(katalogProvider.notifier).przelaczUlubiony(wpis.id),
            icon: Icon(
              wpis.ulubiony ? Icons.star : Icons.star_border,
              color: wpis.ulubiony ? kolory.primary : null,
            ),
          ),
        );
      },
    );
  }
}
```

</details>

## 4. Krok 3: Testy regresji wydajności, wycieków i aktualizacja testów

Po przeniesieniu obliczenia raportu do asynchronicznego `compute`, test w `test/katalog_test.dart` czeka na zakończenie prawdziwego isolate'a w `tester.runAsync(...)`. Sztuczny zegar testu widgetów nie dostarczy wiadomości z innego isolate'a; `runAsync` na chwilę wraca do prawdziwej pętli zdarzeń. Stałe opóźnienie 250 ms to najprostsze rozwiązanie, ale na obciążonym serwerze CI może okazać się za krótkie. Jeśli test zacznie losowo padać, zastąp je pętlą czekającą na warunek, taką jak `czekajNa` z [modułu 1.3](../01-testy/03-integration-test.md), z opóźnieniem wykonywanym w `runAsync`.

```diff
     expect(find.text('Metrics catalog'), findsOneWidget);
 
     await tester.tap(find.text('Compute report'));
+    await tester.runAsync(
+      () => Future<void>.delayed(const Duration(milliseconds: 250)),
+    );
     await tester.pump();
     expect(find.textContaining('Checksum:'), findsOneWidget);
   });
```

Dwie rzeczy zostały do zrobienia. Przycisk raportu nie blokuje się na czas obliczeń, więc dwa szybkie kliknięcia uruchomią dwa isolate'y, a na ekranie zostanie wynik tego, który skończy później. W Chrome `compute` działa w głównym wątku, więc tam przycisk nadal zamraża stronę ([moduł 2.5](../02-wydajnosc/05-isolate.md)).

W nowym pliku `test/optymalizacja_test.dart` sprawdzamy trzy pozostałe zmiany (brak `Opacity`, brak zbędnych przeliczeń `przefiltrowaneWpisyProvider`, 0 wycieków w `leak_tracker`):

```dart
// plik: test/optymalizacja_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_perf/main.dart';
import 'package:katalog_perf/stan/katalog_stan.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('zoptymalizowana lista nie używa Opacity (zero saveLayer)', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(const ProviderScope(child: AplikacjaKatalog()));
    expect(find.byType(Opacity), findsNothing);
    expect(find.byType(ListTile), findsWidgets);
  });

  testWidgets(
    'przefiltrowaneWpisyProvider nie przelicza się przy zmianie licznika',
    (tester) async {
      final kontener = ProviderContainer();
      addTearDown(kontener.dispose);

      var przeliczenia = 0;
      kontener.listen(przefiltrowaneWpisyProvider, (_, _) => przeliczenia++);
      kontener.read(przefiltrowaneWpisyProvider);

      for (var i = 0; i < 5; i++) {
        kontener.read(katalogProvider.notifier).zwiekszLicznikOdswiezen();
        kontener.read(przefiltrowaneWpisyProvider);
      }
      expect(przeliczenia, 0);
    },
  );

  testWidgets(
    'AplikacjaKatalog odmontowuje się bez wycieków pamięci (leak_tracker)',
    (tester) async {
      tester.platformDispatcher.localesTestValue = const [Locale('pl')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);

      await tester.pumpWidget(const ProviderScope(child: AplikacjaKatalog()));
      await tester.pumpWidget(const SizedBox.shrink());
    },
    experimentalLeakTesting: LeakTesting.settings.withTrackedAll(),
  );
}
```

> **Pułapka:** oba ostatnie testy łatwo napisać tak, że niczego nie pilnują. Riverpod przelicza pochodny provider dopiero przy odczycie albo później, asynchronicznie, więc bez `kontener.read(przefiltrowaneWpisyProvider)` w pętli licznik pokazałby 0 także dla szerokiego `ref.watch(katalogProvider)`. Z odczytem szeroka wersja daje 5, a wersja z `select` nadal 0. Test wycieków działa dzięki `LeakTesting.enable()` w `test/flutter_test_config.dart` z [modułu 2.4](../02-wydajnosc/04-pamiec.md).

Po zmianie `Opacity` i `itemExtent: 72` test golden z [modułu 1.2](../01-testy/02-golden-i-fonty.md) celowo zgłosił różnicę **4,12%** (powyżej progu 1%) — po obejrzeniu zmiany świadomie zaktualizowaliśmy wzorzec poleceniem `flutter test --update-goldens -j 2 test/golden_tolerancja_test.dart`.

Końcowe uruchomienie całego potoku `tool/ci.sh`:

```console
$ bash tool/ci.sh
…
Analyzing katalog_perf...
No issues found!
00:05 +13: All tests passed!
```

## Ćwiczenia

### Ćwiczenie 1: Dlaczego `itemExtent: 72` przyspiesza `ListView.builder`?

Co musi robić `ListView.builder` przy szybkim skoku `jumpTo` lub przewijaniu suwakiem bez `itemExtent`, a co zyskuje z `itemExtent: 72`?

<details><summary>Odpowiedź</summary>

Bez `itemExtent` `ListView.builder` nie zna wysokości niezbudowanych wierszy, więc musi szacować zakres paska przewijania i mierzyć każdy wiersz podczas przesuwania. Z jawnym `itemExtent: 72` położenie dowolnego wiersza `i` to proste mnożenie `i * 72`, co skraca fazę `layout`, a suwak paska przewijania nie skacze. Kosztem jest sztywna wysokość: przy dużej czcionce systemowej dwie linie tekstu mogą się nie zmieścić w 72 px. Jeśli wysokość ma zależeć od treści, ale jest wszędzie taka sama, użyj `prototypeItem`.

</details>

### Ćwiczenie 2: Kolejność kroków przy realnej optymalizacji

Dlaczego w prawdziwym projekcie warto wprowadzać `select`, usunięcie `Opacity` i `compute` osobno i po każdym kroku uruchamiać `tool/ci.sh`, zamiast zrobić wszystko w jednym commicie?

<details><summary>Odpowiedź</summary>

Każda zmiana osobno pozwala zmierzyć jej wpływ i od razu wykryć regresję (np. zmianę zachowania raportu z synchronicznego na asynchroniczny w `katalog_test.dart` czy zmianę wizualną w teście golden).

</details>

## Ściągawka

| Optymalizacja | Efekt |
|---|---|
| `przefiltrowaneWpisyProvider` + `select` | Zero zbędnych przeliczeń filtra i przebudów paska przy zmianie innych pól stanu |
| Usunięcie `Opacity` → `Color.withValues(alpha: ...)` | Zero `saveLayer` podczas przewijania listy |
| `itemExtent: 72` + `const` | Szybszy `layout` listy i pomijanie przebudowy stałych poddrzew |
| `policzRaportAsynchronicznie()` (`compute`) | Wątek UI nie zamarza podczas ciężkiego obliczenia na desktopie |
| `test/optymalizacja_test.dart` + `leak_tracker` | Ochrona przed powrotem problemów w CI |

## Podsumowanie

1. `katalog_perf` ma poprawione trzy obszary (przebudowy, rasteryzację i wątek UI), a test potwierdza, że aplikacja nie zostawia niezwolnionych obiektów.
2. Zmiany pilnują testy (`13` w `tool/ci.sh`), ale test regresji ma wartość dopiero wtedy, gdy wiadomo, że na starym kodzie pada.
3. To ostatni moduł tutorialu. Do własnej aplikacji przenieś z niego kolejność pracy: pomiar, jedna zmiana, ponowny pomiar.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.5 Isolate'y w aplikacji](../02-wydajnosc/05-isolate.md) · **Koniec tutorialu!** · [Spis treści](../../README.md#część-7-testy-i-wydajność)
