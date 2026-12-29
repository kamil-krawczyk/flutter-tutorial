---
id: "2.2"
title: "Wirtualizacja 2D: TableView i TwoDimensionalScrollView"
difficulty: "intermediate"
section: "02-przewijanie"
prerequisites:
  - "Slivery i CustomScrollView"
---

# 2.2 Wirtualizacja 2D: `TableView` i `TwoDimensionalScrollView`

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Slivery i CustomScrollView](01-slivery.md)
- **Cele nauki:**
  1. Wiedzieć, dlaczego zagnieżdżanie `ListView` w `SingleChildScrollView` nie wirtualizuje w dwóch osiach i gdzie we Flutterze 3.50 leży stabilne API 2D
  2. Zbudować dużą tabelę (500 × 30 komórek) z przyklejonym wierszem nagłówkowym i przyklejoną pierwszą kolumną w `TableView.builder` z pakietu `two_dimensional_scrollables`
  3. Zrozumieć fundament SDK — `TwoDimensionalScrollView`, `TwoDimensionalViewport` i `RenderTwoDimensionalViewport` — i napisać własną siatkę 2D budującą tylko widoczny prostokąt
  4. Przetestować leniwe budowanie komórek w obu osiach

---

Klasyczny `CustomScrollView` ze sliverami z [modułu 2.1](01-slivery.md) wirtualizuje w **jednej osi** — pionowej albo poziomej. Jeśli spróbujesz zbudować arkusz kalkulacyjny albo tabelę danych z 500 wierszami i 30 kolumnami, wkładając `ListView` do poziomego `SingleChildScrollView`, każdy widoczny wiersz zbuduje wszystkie 30 kolumn naraz (nawet te poza ekranem). Przy układzie odwrotnym (poziomy `ListView` z pionowymi listami) tracisz wspólną synchronizację przewijania i stały nagłówek.

Koszt rośnie tu jak iloczyn obu wymiarów. Tabela z przykładu ma piętnaście tysięcy komórek, a na ekranie widać naraz tylko ich drobną część. Kto buduje wszystkie, płaci za to przy otwarciu widoku i przy każdej przebudowie. Wirtualizacja w dwóch osiach oznacza, że o istnieniu komórki decyduje przecięcie widocznych wierszy z widocznymi kolumnami.

We Flutterze 3.50 fundament wirtualizacji dwuwymiarowej leży bezpośrednio w SDK (`TwoDimensionalScrollView`, `TwoDimensionalViewport`, `RenderTwoDimensionalViewport`), a gotowe widgety wysokiego poziomu — przede wszystkim **`TableView`** (oraz `TreeView`) — dostarcza oficjalny pakiet zespołu Fluttera **`two_dimensional_scrollables`** (sprawdzona wersja `0.5.9`). Pakiet nie ma jeszcze wersji 1.0, więc przy podnoszeniu `0.5` do `0.6` licz się ze zmianami w API.

Najpierw użyjesz gotowego `TableView`, a potem napiszesz małą siatkę na klasach z SDK, żeby zobaczyć, co tabela robi za ciebie.

## 1. Dodanie pakietu i klucze tłumaczeń

Dodaj `two_dimensional_scrollables` do projektu `interfejs`:

```console
$ flutter pub add two_dimensional_scrollables
```

Dopisz klucze z prefiksem `siatka2d` do trzech plików ARB.

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "siatka2dTytulTabeli": "Tabela 2D (500 × 30)",
  "@siatka2dTytulTabeli": {
    "description": "Tytuł ekranu TableView w module 2.2"
  },
  "siatka2dTytulWlasna": "Własny TwoDimensionalScrollView",
  "@siatka2dTytulWlasna": {
    "description": "Tytuł ekranu z własnym TwoDimensionalViewport w module 2.2"
  },
  "siatka2dNaroznik": "W / K",
  "@siatka2dNaroznik": {
    "description": "Etykieta lewego górnego narożnika tabeli (wiersz / kolumna)"
  },
  "siatka2dKolumna": "Kol. {numer}",
  "@siatka2dKolumna": {
    "description": "Nagłówek kolumny tabeli",
    "placeholders": {
      "numer": {
        "type": "int"
      }
    }
  },
  "siatka2dWiersz": "Wiersz {numer}",
  "@siatka2dWiersz": {
    "description": "Nagłówek wiersza tabeli",
    "placeholders": {
      "numer": {
        "type": "int"
      }
    }
  },
  "siatka2dKomorka": "{wiersz}:{kolumna}",
  "@siatka2dKomorka": {
    "description": "Wartość w komórce tabeli lub siatki 2D",
    "placeholders": {
      "wiersz": {
        "type": "int"
      },
      "kolumna": {
        "type": "int"
      }
    }
  }
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "siatka2dTytulTabeli": "2D Table (500 × 30)",
  "siatka2dTytulWlasna": "Custom TwoDimensionalScrollView",
  "siatka2dNaroznik": "R / C",
  "siatka2dKolumna": "Col {numer}",
  "siatka2dWiersz": "Row {numer}",
  "siatka2dKomorka": "{wiersz}:{kolumna}"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "siatka2dTytulTabeli": "جدول ثنائي الأبعاد (500 × 30)",
  "siatka2dTytulWlasna": "TwoDimensionalScrollView مخصص",
  "siatka2dNaroznik": "ص / ع",
  "siatka2dKolumna": "عمود {numer}",
  "siatka2dWiersz": "صف {numer}",
  "siatka2dKomorka": "{wiersz}:{kolumna}"
```

```console
$ flutter gen-l10n
```

## 2. Duża tabela z `TableView.builder` i stałymi nagłówkami

`TableView.builder` działa jak `ListView.builder` w dwóch wymiarach: nie dostaje gotowych komórek, tylko funkcje, o które pyta, gdy coś ma się pojawić na ekranie. Położenie komórki to `TableVicinity`, czyli para numerów wiersza i kolumny. Konfiguracja ma cztery główne elementy:
- `pinnedRowCount: 1` i `pinnedColumnCount: 1` — pierwszy wiersz i pierwsza kolumna zostają przyklejone podczas przewijania w obu osiach, a narożnik `(0, 0)` nie rusza się wcale;
- `columnBuilder` i `rowBuilder` — dla każdej kolumny i każdego wiersza zwracają `TableSpan` określający szerokość/wysokość (`FixedTableSpanExtent`) oraz dekorację tła i krawędzi (z `ColorScheme`, bez kolorów na sztywno);
- `cellBuilder(context, TableVicinity)` — wywoływany **wyłącznie dla komórek aktualnie widocznych** (plus bufor);
- `diagonalDragBehavior: DiagonalDragBehavior.free` — pozwala przewijać po skosie jednym ruchem myszy lub gładzika.

Na desktopie i w przeglądarce użytkownik oczekuje obu pasków przewijania. W `lib/m2_2/tabela.dart` owijamy `TableView` dwoma widgetami `Scrollbar` z osobnymi kontrolerami `_pionowy` i `_poziomy` — drugi `Scrollbar` ma `notificationPredicate: (n) => n.depth == 1`, aby nasłuchiwał wewnętrznego `Scrollable` (poziomego), a nie zewnętrznego (pionowego).

Fragment z konfiguracją `TableView.builder`:

```dart nocheck
          child: TableView.builder(
            verticalDetails: ScrollableDetails.vertical(controller: _pionowy),
            horizontalDetails: ScrollableDetails.horizontal(
              controller: _poziomy,
              reverse: Directionality.of(context) == TextDirection.rtl,
            ),
            diagonalDragBehavior: DiagonalDragBehavior.free,
            pinnedRowCount: 1,
            pinnedColumnCount: 1,
            rowCount: _liczbaWierszy + 1,
            columnCount: _liczbaKolumn + 1,
            columnBuilder: (kolumna) => TableSpan(
              extent: FixedTableSpanExtent(kolumna == 0 ? 120 : 104),
              backgroundDecoration: TableSpanDecoration(
                color: kolumna == 0 ? kolory.surfaceContainerHigh : null,
                border: TableSpanBorder(trailing: obramowanie),
              ),
            ),
            rowBuilder: (wiersz) => TableSpan(
              extent: const FixedTableSpanExtent(44),
              backgroundDecoration: TableSpanDecoration(
                color: wiersz == 0
                    ? kolory.primaryContainer
                    : wiersz.isEven
                    ? kolory.surfaceContainerLowest
                    : kolory.surfaceContainerLow,
                border: TableSpanBorder(trailing: obramowanie),
              ),
            ),
```

> **Pułapka:** przy dwóch zagnieżdżonych `Scrollbar`ach dla przewijania 2D oba domyślnie słuchają powiadomień o głębokości `depth == 0`. Bez `notificationPredicate: (n) => n.depth == 1` na wewnętrznym `Scrollbar`ze oba paski podepną się do tej samej osi i poziomy pasek nie będzie reagował.

<details><summary>Pełny plik: <code>lib/m2_2/tabela.dart</code> (112 linii)</summary>

```dart
// plik: lib/m2_2/tabela.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

import '../wspolne/aplikacja.dart';

void main() => runApp(
  const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranTabeli())),
);

class EkranTabeli extends StatefulWidget {
  const EkranTabeli({super.key});

  @override
  State<EkranTabeli> createState() => _EkranTabeliState();
}

class _EkranTabeliState extends State<EkranTabeli> {
  final ScrollController _pionowy = ScrollController();
  final ScrollController _poziomy = ScrollController();

  static const _liczbaWierszy = 500;
  static const _liczbaKolumn = 30;

  @override
  void dispose() {
    _pionowy.dispose();
    _poziomy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kolory = Theme.of(context).colorScheme;
    final obramowanie = BorderSide(color: kolory.outlineVariant);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.siatka2dTytulTabeli)),
      body: Scrollbar(
        controller: _pionowy,
        thumbVisibility: true,
        child: Scrollbar(
          controller: _poziomy,
          thumbVisibility: true,
          notificationPredicate: (n) => n.depth == 1,
          child: TableView.builder(
            verticalDetails: ScrollableDetails.vertical(controller: _pionowy),
            horizontalDetails: ScrollableDetails.horizontal(
              controller: _poziomy,
              reverse: Directionality.of(context) == TextDirection.rtl,
            ),
            diagonalDragBehavior: DiagonalDragBehavior.free,
            pinnedRowCount: 1,
            pinnedColumnCount: 1,
            rowCount: _liczbaWierszy + 1,
            columnCount: _liczbaKolumn + 1,
            columnBuilder: (kolumna) => TableSpan(
              extent: FixedTableSpanExtent(kolumna == 0 ? 120 : 104),
              backgroundDecoration: TableSpanDecoration(
                color: kolumna == 0 ? kolory.surfaceContainerHigh : null,
                border: TableSpanBorder(trailing: obramowanie),
              ),
            ),
            rowBuilder: (wiersz) => TableSpan(
              extent: const FixedTableSpanExtent(44),
              backgroundDecoration: TableSpanDecoration(
                color: wiersz == 0
                    ? kolory.primaryContainer
                    : wiersz.isEven
                    ? kolory.surfaceContainerLowest
                    : kolory.surfaceContainerLow,
                border: TableSpanBorder(trailing: obramowanie),
              ),
            ),
            cellBuilder: (context, polozenie) {
              final w = polozenie.row;
              final k = polozenie.column;
              final tekst = switch ((w, k)) {
                (0, 0) => l10n.siatka2dNaroznik,
                (0, _) => l10n.siatka2dKolumna(k),
                (_, 0) => l10n.siatka2dWiersz(w),
                _ => l10n.siatka2dKomorka(w, k),
              };
              final naglowek = w == 0 || k == 0;
              return TableViewCell(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 12,
                    ),
                    child: Text(
                      tekst,
                      style: naglowek
                          ? Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: w == 0
                                  ? kolory.onPrimaryContainer
                                  : kolory.onSurface,
                            )
                          : Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
```

</details>

> **Pułapka:** `TableView` nie odwraca się samo w językach pisanych od prawej do lewej: bez parametru `reverse` przyklejona kolumna zostałaby po arabsku po lewej stronie, choć tekst w komórkach wyrównuje się do prawej. Dlatego kierunek osi poziomej ustawiamy z `Directionality`. Własna siatka z sekcji 3 nie ma nagłówków ani kolejności czytania, więc zostaje przy jednym kierunku.

Dwa szczegóły pełnego pliku łatwo zepsuć przy przeróbkach. `rowCount` i `columnCount` są o jeden większe od liczby danych, bo wiersz 0 i kolumna 0 to nagłówki; bez `+ 1` zniknąłby ostatni wiersz i ostatnia kolumna. W `switch ((w, k))` liczy się kolejność: przypadek `(0, 0)` musi stać przed `(0, _)`, inaczej narożnik dostałby tytuł kolumny z numerem 0. Znak `_` pasuje do dowolnej wartości, więc ostatnia gałąź obsługuje wszystkie zwykłe komórki.

Widok tabeli 500 × 30 po polsku w jasnym motywie:

![Tabela 2D z przyklejonym nagłówkiem i pierwszą kolumną](img/m2_2_tabela.png)

## 3. Jak to działa: własny `TwoDimensionalScrollView` z SDK

Gdy potrzebujesz nietypowego układu dwuwymiarowego — np. mapy kafelkowej, osi czasu albo planszy — nie musisz korzystać z tabeli. Możesz sięgnąć po klasy wbudowane w SDK Fluttera:
1. **`TwoDimensionalScrollView`** zarządza dwoma kontrolerami przewijania i delegatem `TwoDimensionalChildBuilderDelegate`.
2. **`TwoDimensionalViewport`** tworzy obiekt renderujący dziedziczący po **`RenderTwoDimensionalViewport`**.
3. W metodzie **`layoutChildSequence()`** samodzielnie wyliczasz zakres widocznych indeksów `(startX..koniecX)` oraz `(startY..koniecY)` na podstawie `horizontalOffset.pixels`, `verticalOffset.pixels` i `viewportDimension`, wywołujesz `buildOrObtainChildFor(ChildVicinity(xIndex: x, yIndex: y))`, mierzysz tylko te dzieci i ustawiasz ich `layoutOffset`. Na końcu informujesz obie osie o całkowitym zakresie przewijania przez `applyContentDimensions`.

Dzieci spoza widocznego prostokąta są automatycznie usuwane z drzewa przez `RenderTwoDimensionalViewport`, więc siatka 100 × 40 (4000 kafelków) w `lib/m2_2/siatka_2d.dart` utrzymuje w pamięci naraz tylko kilkadziesiąt widgetów.

Ta wersja układa tylko to, co widać, i pomija bufor `cacheExtent`, więc kafelek powstaje w klatce, w której wjeżdża na ekran. Przy lekkich kafelkach to nie przeszkadza. Jeśli budowa jednego trwa długo (obrazy, wykresy), poszerz zakres indeksów o bufor, inaczej przewijanie będzie się zacinać.

Metoda `layoutChildSequence()` ma trzy kroki. Po pierwsze liczy indeksy: przy kafelku 96 px i przewinięciu poziomym o 200 px pierwsza widoczna kolumna to `floor(200 / 96)`, czyli 2, a ostatnią wyznacza prawa krawędź okna. Po drugie dla każdej pary indeksów prosi o dziecko, mierzy je sztywnymi ograniczeniami i ustawia `layoutOffset` względem lewego górnego rogu okna, stąd odejmowanie przewinięcia. Po trzecie (w pełnym pliku) zgłasza zakres przewijania: rozmiar całej siatki minus rozmiar okna:

```dart nocheck
    final startX = math.max(
      0,
      (horizontalOffset.pixels / _rozmiarKafelka).floor(),
    );
    final koniecX = math.min(
      maxX,
      ((horizontalOffset.pixels + viewportDimension.width) / _rozmiarKafelka)
          .ceil(),
    );
    final startY = math.max(
      0,
      (verticalOffset.pixels / _rozmiarKafelka).floor(),
    );
    final koniecY = math.min(
      maxY,
      ((verticalOffset.pixels + viewportDimension.height) / _rozmiarKafelka)
          .ceil(),
    );

    final ograniczenia = BoxConstraints.tight(Size.square(_rozmiarKafelka));
    for (var x = startX; x <= koniecX; x++) {
      for (var y = startY; y <= koniecY; y++) {
        final polozenie = ChildVicinity(xIndex: x, yIndex: y);
        final dziecko = buildOrObtainChildFor(polozenie)!;
        dziecko.layout(ograniczenia);
        parentDataOf(dziecko).layoutOffset = Offset(
          x * _rozmiarKafelka - horizontalOffset.pixels,
          y * _rozmiarKafelka - verticalOffset.pixels,
        );
      }
    }
```

<details><summary>Pełny plik: <code>lib/m2_2/siatka_2d.dart</code> (196 linii)</summary>

```dart
// plik: lib/m2_2/siatka_2d.dart
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

void main() => runApp(
  const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranSiatki2d())),
);

class EkranSiatki2d extends StatelessWidget {
  const EkranSiatki2d({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kolory = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.siatka2dTytulWlasna)),
      body: ProstaSiatka2d(
        wiersze: 100,
        kolumny: 40,
        rozmiarKafelka: 96,
        builder: (context, polozenie) {
          final parzysta = (polozenie.xIndex + polozenie.yIndex).isEven;
          return Container(
            margin: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: parzysta
                  ? kolory.secondaryContainer
                  : kolory.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                l10n.siatka2dKomorka(
                  polozenie.yIndex + 1,
                  polozenie.xIndex + 1,
                ),
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          );
        },
      ),
    );
  }
}

class ProstaSiatka2d extends TwoDimensionalScrollView {
  ProstaSiatka2d({
    super.key,
    required int wiersze,
    required int kolumny,
    required this.rozmiarKafelka,
    required TwoDimensionalIndexedWidgetBuilder builder,
  }) : super(
         diagonalDragBehavior: DiagonalDragBehavior.free,
         delegate: TwoDimensionalChildBuilderDelegate(
           maxXIndex: kolumny - 1,
           maxYIndex: wiersze - 1,
           builder: builder,
         ),
       );

  final double rozmiarKafelka;

  @override
  Widget buildViewport(
    BuildContext context,
    ViewportOffset verticalOffset,
    ViewportOffset horizontalOffset,
  ) => _ViewportSiatki(
    verticalOffset: verticalOffset,
    verticalAxisDirection: verticalDetails.direction,
    horizontalOffset: horizontalOffset,
    horizontalAxisDirection: horizontalDetails.direction,
    delegate: delegate,
    mainAxis: mainAxis,
    rozmiarKafelka: rozmiarKafelka,
  );
}

class _ViewportSiatki extends TwoDimensionalViewport {
  const _ViewportSiatki({
    required super.verticalOffset,
    required super.verticalAxisDirection,
    required super.horizontalOffset,
    required super.horizontalAxisDirection,
    required super.delegate,
    required super.mainAxis,
    required this.rozmiarKafelka,
  });

  final double rozmiarKafelka;

  @override
  RenderTwoDimensionalViewport createRenderObject(BuildContext context) =>
      _RenderViewportuSiatki(
        horizontalOffset: horizontalOffset,
        horizontalAxisDirection: horizontalAxisDirection,
        verticalOffset: verticalOffset,
        verticalAxisDirection: verticalAxisDirection,
        delegate: delegate as TwoDimensionalChildBuilderDelegate,
        mainAxis: mainAxis,
        childManager: context as TwoDimensionalChildManager,
        rozmiarKafelka: rozmiarKafelka,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderViewportuSiatki renderObject,
  ) {
    renderObject
      ..horizontalOffset = horizontalOffset
      ..horizontalAxisDirection = horizontalAxisDirection
      ..verticalOffset = verticalOffset
      ..verticalAxisDirection = verticalAxisDirection
      ..mainAxis = mainAxis
      ..delegate = delegate
      ..rozmiarKafelka = rozmiarKafelka;
  }
}

class _RenderViewportuSiatki extends RenderTwoDimensionalViewport {
  _RenderViewportuSiatki({
    required super.horizontalOffset,
    required super.horizontalAxisDirection,
    required super.verticalOffset,
    required super.verticalAxisDirection,
    required TwoDimensionalChildBuilderDelegate super.delegate,
    required super.mainAxis,
    required super.childManager,
    required this._rozmiarKafelka,
  });

  double _rozmiarKafelka;
  double get rozmiarKafelka => _rozmiarKafelka;
  set rozmiarKafelka(double wartosc) {
    if (_rozmiarKafelka == wartosc) return;
    _rozmiarKafelka = wartosc;
    markNeedsLayout();
  }

  @override
  void layoutChildSequence() {
    final delegat = delegate as TwoDimensionalChildBuilderDelegate;
    final maxX = delegat.maxXIndex ?? 0;
    final maxY = delegat.maxYIndex ?? 0;

    final startX = math.max(
      0,
      (horizontalOffset.pixels / _rozmiarKafelka).floor(),
    );
    final koniecX = math.min(
      maxX,
      ((horizontalOffset.pixels + viewportDimension.width) / _rozmiarKafelka)
          .ceil(),
    );
    final startY = math.max(
      0,
      (verticalOffset.pixels / _rozmiarKafelka).floor(),
    );
    final koniecY = math.min(
      maxY,
      ((verticalOffset.pixels + viewportDimension.height) / _rozmiarKafelka)
          .ceil(),
    );

    final ograniczenia = BoxConstraints.tight(Size.square(_rozmiarKafelka));
    for (var x = startX; x <= koniecX; x++) {
      for (var y = startY; y <= koniecY; y++) {
        final polozenie = ChildVicinity(xIndex: x, yIndex: y);
        final dziecko = buildOrObtainChildFor(polozenie)!;
        dziecko.layout(ograniczenia);
        parentDataOf(dziecko).layoutOffset = Offset(
          x * _rozmiarKafelka - horizontalOffset.pixels,
          y * _rozmiarKafelka - verticalOffset.pixels,
        );
      }
    }

    horizontalOffset.applyContentDimensions(
      0,
      math.max(0, (maxX + 1) * _rozmiarKafelka - viewportDimension.width),
    );
    verticalOffset.applyContentDimensions(
      0,
      math.max(0, (maxY + 1) * _rozmiarKafelka - viewportDimension.height),
    );
  }
}
```

</details>

Pozostała część pliku to trzy klasy, które odpowiadają podziałowi na widget przewijalny, widget viewportu i obiekt renderujący. `createRenderObject` działa raz, a `updateRenderObject` po każdej przebudowie. Jeśli pominiesz w nim któreś pole, np. `rozmiarKafelka`, zmiana tej wartości w widgecie nie będzie miała żadnego skutku. Setter porównuje starą wartość z nową i dopiero wtedy woła `markNeedsLayout()`. `context as TwoDimensionalChildManager` przekazuje obiektowi renderującemu element, który na żądanie z `buildOrObtainChildFor` tworzy widgety w trakcie układu. `applyContentDimensions` nie wolno pominąć: bez tych dwóch wywołań test tej siatki pada na asercji w `performLayout`. Taką klasę pisz wtedy, gdy układ nie jest tabelą; dla wierszy i kolumn z nagłówkami `TableView` ma to wszystko gotowe.

Widok własnej siatki 2D po angielsku w ciemnym motywie:

![Własna siatka 2D po angielsku w ciemnym motywie](img/m2_2_siatka_en.png)

## 4. Testy wirtualizacji 2D

W `test/m2_2/siatka2d_test.dart` sprawdzamy, że ani `TableView`, ani `ProstaSiatka2d` nie budują odległych komórek przed przewinięciem, że nagłówki tabeli zostają przyklejone i że kafelki własnej siatki leżą tam, gdzie wynika z przewinięcia:

```dart
// plik: test/m2_2/siatka2d_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interfejs/m2_2/siatka_2d.dart';
import 'package:interfejs/m2_2/tabela.dart';
import 'package:interfejs/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('TableView buduje leniwie tylko widoczne komórki', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranTabeli())),
    );

    expect(find.text('W / K'), findsOneWidget);
    expect(find.text('Kol. 1'), findsOneWidget);
    expect(find.text('Wiersz 1'), findsOneWidget);
    expect(find.text('1:1'), findsOneWidget);
    // Odległa komórka (250, 20) nie istnieje w drzewie przed przewinięciem.
    expect(find.text('250:20'), findsNothing);

    // Przypięty wiersz nagłówków zostaje po przewinięciu w dół.
    await tester.drag(find.byType(EkranTabeli), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Wiersz 1'), findsNothing);
    expect(find.text('Kol. 1'), findsOneWidget);

    // Przypięta kolumna zostaje po przewinięciu w bok.
    await tester.drag(find.byType(EkranTabeli), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Kol. 1'), findsNothing);
    expect(find.text('W / K'), findsOneWidget);
  });

  testWidgets('własny TwoDimensionalScrollView wirtualizuje w obu osiach', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranSiatki2d())),
    );

    expect(find.text('Custom TwoDimensionalScrollView'), findsOneWidget);
    expect(find.text('1:1'), findsOneWidget);
    expect(find.text('80:30'), findsNothing);

    await tester.drag(find.byType(ProstaSiatka2d), const Offset(-400, -400));
    await tester.pumpAndSettle();
    expect(find.text('1:1'), findsNothing);

    // Ustawiamy przewinięcie na znane wartości i sprawdzamy położenie kafelka.
    final [pionowe, poziome] = tester
        .stateList<ScrollableState>(
          find.descendant(
            of: find.byType(ProstaSiatka2d),
            matching: find.bySubtype<Scrollable>(),
          ),
        )
        .toList();
    pionowe.position.jumpTo(150);
    poziome.position.jumpTo(100);
    await tester.pump();

    // Kafelek 3:3 to indeksy (2, 2), a bok kafelka ma 96 px.
    final kafelek = find.ancestor(
      of: find.text('3:3'),
      matching: find.byType(Container),
    );
    expect(
      tester.getTopLeft(kafelek) -
          tester.getTopLeft(find.byType(ProstaSiatka2d)),
      const Offset(2 * 96 - 100, 2 * 96 - 150),
    );
  });
}
```

Leniwe budowanie oba testy sprawdzają tak samo: szukają komórki, której nie powinno być. W pierwszym dwa przeciągnięcia po 600 px pilnują przypięcia. Po ruchu w dół `Wiersz 1` znika, a `Kol. 1` zostaje dzięki `pinnedRowCount`. Po ruchu w bok znika `Kol. 1`, a narożnik `W / K` zostaje, bo przypięte są i wiersz, i kolumna.

W drugim teście przeciągnięcie o `(-400, -400)` to ruch wskaźnika w lewo i w górę, więc treść przewija się w prawo i w dół; przy kafelku 96 px komórka `1:1` wypada poza zakres indeksów i znika z drzewa. To jednak nie mówi, gdzie leżą pozostałe kafelki: siatka, która nie odejmuje przewinięcia w `layoutOffset`, też przestaje budować `1:1`, tylko resztę rysuje w złym miejscu. Dlatego test ustawia potem przewinięcie na znane wartości i porównuje położenie kafelka `3:3` z wyliczonym: indeks razy 96 px minus przewinięcie, czyli `(92, 42)`.

`TwoDimensionalScrollView` ma dwa `Scrollable`, po jednym na oś (pionowy na zewnątrz). Są to prywatne podklasy, więc szukamy ich przez `find.bySubtype<Scrollable>()`, bo `find.byType` dopasowuje tylko dokładny typ i nie znalazłby żadnego. `jumpTo` ustawia pozycję co do piksela, czego przeciągnięcie nie gwarantuje, bo część ruchu pochłania próg gestu.

```console
$ flutter analyze
No issues found!
$ flutter test -j 2 test/m2_2/siatka2d_test.dart
00:00 +2: All tests passed!
```

## Ćwiczenia

### Ćwiczenie 1: Liczba aktywnych komórek w `TableView`

W oknie 800 × 500 px z komórkami 104 × 44 px tabela ma 500 wierszy i 30 kolumn (15 000 komórek). Ile mniej więcej komórek faktycznie istnieje w drzewie widgetów naraz?

<details><summary>Odpowiedź</summary>

W oknie mieści się ok. 8 kolumn × 11 wierszy, czyli niespełna 90 komórek. Do tego dochodzi pas bufora wokół krawędzi (parametr `scrollCacheExtent`, dawniej `cacheExtent`). W teście z takim oknem w drzewie było 180 komórek zamiast 15 000. Zużycie pamięci i czas `layout` zależą więc od rozmiaru ekranu, a nie od rozmiaru danych.

</details>

### Ćwiczenie 2: Różne szerokości kolumn w `TableView`

Jak w `TableView.builder` ustawić kolumnę, która zajmuje 25% szerokości okna, ale nie mniej niż 120 px?

<details><summary>Odpowiedź</summary>

Zamiast `FixedTableSpanExtent` użyj `MaxTableSpanExtent(const FixedTableSpanExtent(120), const FractionalTableSpanExtent(0.25))` — pakiet `two_dimensional_scrollables` udostępnia kombinatory `MaxTableSpanExtent`, `MinTableSpanExtent`, `FractionalTableSpanExtent` i `RemainingTableSpanExtent`.

</details>

## Ściągawka

| Klasa / opcja | Zastosowanie |
|---|---|
| `two_dimensional_scrollables` (`TableView.builder`) | Wirtualizowana tabela 2D z przyklejanymi wierszami i kolumnami |
| `pinnedRowCount` / `pinnedColumnCount` | Liczba stałych wierszy nagłówkowych i kolumn po stronie początkowej |
| `TableSpan` + `FixedTableSpanExtent` | Rozmiar i dekoracja tła/krawędzi kolumny lub wiersza |
| `DiagonalDragBehavior.free` | Swobodne przewijanie w dwóch osiach jednocześnie |
| `TwoDimensionalScrollView` + `RenderTwoDimensionalViewport` | Fundament SDK do własnych widoków 2D (mapy, osie czasu, plansze) |
| `ChildVicinity(xIndex, yIndex)` + `buildOrObtainChildFor` | Leniwe budowanie i recykling dzieci dla widocznego prostokąta |
| `applyContentDimensions(min, max)` | Zgłoszenie zakresu przewijania dla osi poziomej i pionowej |

## Podsumowanie

1. Do tabel z setkami wierszy i dziesiątkami kolumn używaj `TableView.builder` z pakietu `two_dimensional_scrollables`, a nie zagnieżdżonych list jednowymiarowych.
2. `pinnedRowCount` i `pinnedColumnCount` przyklejają nagłówki bez utraty wirtualizacji.
3. Gdy potrzebujesz własnego układu 2D, SDK udostępnia `TwoDimensionalScrollView` i `RenderTwoDimensionalViewport`, w którym `layoutChildSequence()` buduje wyłącznie widoczny wycinek.
4. W [module 3.1](../03-rysowanie/01-custom-painter.md) przejdziesz do fazy `paint`: rysowania na płótnie `Canvas` przez `CustomPainter`, trafień myszą i testów golden.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.1 Slivery i CustomScrollView](01-slivery.md) · **Następny moduł:** [3.1 CustomPainter](../03-rysowanie/01-custom-painter.md) · [Spis treści](../../README.md#część-6-zaawansowany-interfejs)
