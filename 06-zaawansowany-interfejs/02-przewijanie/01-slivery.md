---
id: "2.1"
title: "Slivery i CustomScrollView"
difficulty: "intermediate"
section: "02-przewijanie"
prerequisites:
  - "Trzy drzewa i potok klatki w pigułce"
  - "Przejścia stron, Hero i fizyka gestów"
---

# 2.1 Slivery i `CustomScrollView`

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Trzy drzewa i potok klatki w pigułce](../00-start/01-w-pigulce.md); [Przejścia stron, Hero i fizyka gestów](../01-animacje/02-przejscia-i-fizyka.md)
- **Cele nauki:**
  1. Łączyć zwijane paski (`SliverAppBar`), przyklejane nagłówki (`SliverPersistentHeader`), siatki (`SliverGrid`) i listy (`SliverList`) w jednym przewijaniu `CustomScrollView`
  2. Pisać własny `SliverPersistentHeaderDelegate` reagujący na `shrinkOffset` i `overlapsContent`
  3. Zrozumieć protokół `SliverConstraints` → `SliverGeometry` i napisać własny `RenderSliver` dziedziczący po `RenderSliverSingleBoxAdapter`
  4. Testować leniwe budowanie elementów w `CustomScrollView` za pomocą `tester.scrollUntilVisible`

---

Jeśli w jednym ekranie masz zwijany nagłówek, siatkę kafelków, a pod nią długą listę wpisów, narzuca się rozwiązanie: `GridView(shrinkWrap: true)` i `ListView(shrinkWrap: true)` w `SingleChildScrollView`. Działa, dopóki danych jest mało. `shrinkWrap: true` zmusza oba widoki do zbudowania i zmierzenia **wszystkich** dzieci naraz, wyłączając wirtualizację.

Rozwiązaniem Fluttera są **slivery** w `CustomScrollView`. Zamiast zagnieżdżać osobne listy, dzielisz jeden obszar przewijania na współpracujące wycinki (`RenderSliver`), które rozmawiają z tym samym `Viewport`em i budują tylko to, co aktualnie mieści się na ekranie (plus niewielki margines bufora, ustawiany parametrem `scrollCacheExtent`).

Różnica wychodzi dopiero przy większych danych. Ekran z dwudziestoma wpisami działa płynnie w obu wariantach, więc błąd łatwo przechodzi przez przegląd kodu i ręczne testy, a gdy lista urośnie, otwarcie widoku zaczyna trwać zauważalnie długo. `ListView` i `GridView` same są zbudowane ze sliverów, więc schodząc poziom niżej, nie uczysz się innego mechanizmu, tylko zaczynasz składać go samodzielnie. Zbudujesz ekran ze zwijanym paskiem, przyklejanymi nagłówkami, siatką i listą, a do tego jeden własny sliver, na którym widać, o co okno przewijania pyta swoje dzieci.

## 1. Klucze tłumaczeń modułu 2.1

Dopisz klucze z prefiksem `slivery` do trzech plików ARB.

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "sliveryTytul": "Katalog ze sliverami",
  "@sliveryTytul": {
    "description": "Tytuł ekranu CustomScrollView w module 2.1"
  },
  "sliverySekcjaSiatka": "Siatka komponentów",
  "@sliverySekcjaSiatka": {
    "description": "Nagłówek przyklejany sekcji siatki"
  },
  "sliverySekcjaLista": "Lista wpisów",
  "@sliverySekcjaLista": {
    "description": "Nagłówek przyklejany sekcji listy"
  },
  "sliveryKafelek": "Kafelek {numer}",
  "@sliveryKafelek": {
    "description": "Etykieta kafelka w SliverGrid",
    "placeholders": {
      "numer": {
        "type": "int"
      }
    }
  },
  "sliveryWpis": "Wpis nr {numer}",
  "@sliveryWpis": {
    "description": "Etykieta elementu w SliverList",
    "placeholders": {
      "numer": {
        "type": "int"
      }
    }
  },
  "sliveryBaner": "Własny RenderSliver — przewiń w dół, aby go wygasić",
  "@sliveryBaner": {
    "description": "Tekst w banerze używającym własnego RenderSliver"
  }
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "sliveryTytul": "Sliver catalog",
  "sliverySekcjaSiatka": "Component grid",
  "sliverySekcjaLista": "Entry list",
  "sliveryKafelek": "Tile {numer}",
  "sliveryWpis": "Entry #{numer}",
  "sliveryBaner": "Custom RenderSliver — scroll down to fade out"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "sliveryTytul": "دليل الشرائح",
  "sliverySekcjaSiatka": "شبكة العناصر",
  "sliverySekcjaLista": "قائمة السجلات",
  "sliveryKafelek": "مربع {numer}",
  "sliveryWpis": "سجل رقم {numer}",
  "sliveryBaner": "RenderSliver مخصص — مرر للأسفل للتلاشي"
```

```console
$ flutter gen-l10n
```

## 2. Jak to działa: własny `RenderSliver`

Zanim złożymy pełny ekran w `CustomScrollView`, spójrzmy na najniższą warstwę przewijania. Z [modułu 0.1](../00-start/01-w-pigulce.md#3-dwa-protokoły-układu-pudełka-i-slivery) wiesz, że `RenderSliver` nie dostaje `BoxConstraints`, tylko **`SliverConstraints`** — z polami takimi jak `scrollOffset` (ile pikseli tego slivera już uciekło za górną krawędź) i `remainingPaintExtent` (ile pikseli zostało w widocznym oknie). W odpowiedzi musi ustawić **`geometry`** (`SliverGeometry`):
- `scrollExtent` — całkowita wysokość zawartości slivera,
- `paintExtent` — ile pikseli maluje w tej klatce (nie może przekroczyć `constraints.remainingPaintExtent`!),
- `cacheExtent` — ile zajmuje w strefie bufora poza ekranem,
- `maxPaintExtent` — maksymalna wysokość malowania.

Przykład na liczbach: załóżmy, że baner ma 80 px wysokości, a przewinięcie przesunęło go o 30 px za górną krawędź (`scrollOffset` = 30). `scrollExtent` i `maxPaintExtent` nadal wynoszą 80, bo tyle miejsca baner zajmuje w całej przewijanej treści, `paintExtent` spada do 50, bo tyle go widać, a przezroczystość to 1 − 30/80, czyli ok. 0,63.

W `lib/m2_1/wlasny_sliver.dart` budujemy `SliverZnikajacyBaner` dziedziczący po `RenderSliverSingleBoxAdapter`. Podczas `performLayout()` mierzy pojedyncze pudełkowe dziecko (`constraints.asBoxConstraints()`), wylicza jego `paintExtent` pomocnikiem `calculatePaintOffset`, a dodatkowo oblicza przezroczystość proporcjonalnie do `constraints.scrollOffset / wysokoscDziecka`. W `paint()` używa `context.pushOpacity`, więc baner płynnie znika w miarę przewijania w dół, bez przebudowywania widgetów w fazie `build`. Przezroczystość też kosztuje: silnik rysuje wtedy dziecko do osobnego bufora i dopiero potem nakłada je na ekran. Dla jednego banera to nieistotne, dla każdego elementu listy już nie.

```dart nocheck
    _przezroczystosc = wysokoscDziecka <= 0
        ? 1.0
        : (1.0 - (constraints.scrollOffset / wysokoscDziecka)).clamp(0.0, 1.0);

    geometry = SliverGeometry(
      scrollExtent: wysokoscDziecka,
      paintExtent: widoczne,
      cacheExtent: zasieg,
      maxPaintExtent: wysokoscDziecka,
      hitTestExtent: widoczne,
      hasVisualOverflow:
          wysokoscDziecka > constraints.remainingPaintExtent ||
          constraints.scrollOffset > 0.0,
    );
```

> **Pułapka:** `SliverGeometry.paintExtent` nigdy nie może być większe niż `constraints.remainingPaintExtent` — w trybie debug Flutter zgłosi asercję (`SliverGeometry is not valid`). Dlatego używaj wbudowanych metod `calculatePaintOffset` i `calculateCacheOffset` z klasy `RenderSliver`.

<details><summary>Pełny plik: <code>lib/m2_1/wlasny_sliver.dart</code> (70 linii)</summary>

```dart
// plik: lib/m2_1/wlasny_sliver.dart
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Własny sliver, który wygasza swoje dziecko proporcjonalnie do tego,
/// jak bardzo zostało przewinięte poza górną krawędź okna.
class SliverZnikajacyBaner extends SingleChildRenderObjectWidget {
  const SliverZnikajacyBaner({super.key, required super.child});

  @override
  RenderSliverZnikajacyBaner createRenderObject(BuildContext context) =>
      RenderSliverZnikajacyBaner();
}

class RenderSliverZnikajacyBaner extends RenderSliverSingleBoxAdapter {
  double _przezroczystosc = 1.0;

  @override
  void performLayout() {
    if (child == null) {
      geometry = SliverGeometry.zero;
      return;
    }
    child!.layout(constraints.asBoxConstraints(), parentUsesSize: true);
    final wysokoscDziecka = switch (constraints.axis) {
      Axis.vertical => child!.size.height,
      Axis.horizontal => child!.size.width,
    };
    final widoczne = calculatePaintOffset(
      constraints,
      from: 0,
      to: wysokoscDziecka,
    );
    final zasieg = calculateCacheOffset(
      constraints,
      from: 0,
      to: wysokoscDziecka,
    );
    _przezroczystosc = wysokoscDziecka <= 0
        ? 1.0
        : (1.0 - (constraints.scrollOffset / wysokoscDziecka)).clamp(0.0, 1.0);

    geometry = SliverGeometry(
      scrollExtent: wysokoscDziecka,
      paintExtent: widoczne,
      cacheExtent: zasieg,
      maxPaintExtent: wysokoscDziecka,
      hitTestExtent: widoczne,
      hasVisualOverflow:
          wysokoscDziecka > constraints.remainingPaintExtent ||
          constraints.scrollOffset > 0.0,
    );
    setChildParentData(child!, constraints, geometry!);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null || !geometry!.visible) return;
    final alfa = math.min(255, math.max(0, (_przezroczystosc * 255).round()));
    if (alfa == 0) return;
    final dane = child!.parentData! as SliverPhysicalParentData;
    context.pushOpacity(offset + dane.paintOffset, alfa, (
      PaintingContext ctx,
      Offset przesuniecie,
    ) {
      ctx.paintChild(child!, przesuniecie);
    });
  }
}
```

</details>

W pełnym pliku są też linie, bez których sliver zachowuje się źle. `setChildParentData` zapisuje przesunięcie, z jakim dziecko ma być namalowane, przy przewijaniu w dół równe `-scrollOffset`; bez tego wywołania zostałoby ono zerowe i baner gasłby w miejscu, zamiast wyjeżdżać za krawędź. `hasVisualOverflow` informuje viewport, że coś wystaje i trzeba to przyciąć. Gałąź `child == null` musi mimo wszystko ustawić `geometry` (na `SliverGeometry.zero`), bo każdy `performLayout` slivera ma obowiązek je przypisać. W `paint` dwa wczesne `return` pomijają rysowanie banera, którego i tak nie widać, więc nie powstaje dla niego warstwa z przezroczystością.

## 3. `CustomScrollView`, przyklejane nagłówki oraz siatka i lista razem

Teraz łączymy wszystkie elementy w `lib/m2_1/slivery.dart`:
1. **`SliverAppBar(pinned: true, expandedHeight: 132)`** — zwija się przy przewijaniu i zostaje przypięty u góry ekranu.
2. **`SliverZnikajacyBaner`** — nasz własny `RenderSliver` z sekcji 2.
3. **`SliverPersistentHeader(pinned: true)`** z klasą `DelegatNaglowka` — przyklejany nagłówek sekcji, który między `maxExtent` (64) a `minExtent` (48) zmienia wysokość i — gdy `shrinkOffset > 0 || overlapsContent` — podnosi się delikatnie (`elevation: 2`) oraz zmienia tło na `colorScheme.surfaceContainerHigh`. Używamy `AlignmentDirectional.centerStart` i `EdgeInsetsDirectional`, dzięki czemu po arabsku (RTL) wyrównuje się automatycznie do prawej.
4. **`SliverPadding` + `SliverGrid.builder`** — responsywna siatka kafelków.
5. Drugi **`SliverPersistentHeader`** oraz **`SliverList.builder`** z 40 wpisami budowanymi leniwie.

Delegat to obiekt, który opisuje nagłówek: ile ma miejsca i z jakich widgetów się składa. `maxExtent` i `minExtent` to wysokość rozwinięta i zwinięta, `build` dostaje `shrinkOffset` (o ile nagłówek został już ściśnięty) i `overlapsContent` (czy treść wsunęła się pod niego), a `shouldRebuild` mówi, czy nowy delegat wygląda inaczej niż stary. Siatka używa `SliverGridDelegateWithMaxCrossAxisExtent`: zamiast liczby kolumn podajesz maksymalną szerokość kafelka, a liczba kolumn wynika z szerokości okna.

Fragment z delegatem przyklejanego nagłówka:

```dart nocheck
class DelegatNaglowka extends SliverPersistentHeaderDelegate {
  const DelegatNaglowka({required this.tytul});

  final String tytul;

  @override
  double get minExtent => 48;

  @override
  double get maxExtent => 64;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final kolory = Theme.of(context).colorScheme;
    final zwiniety = shrinkOffset > 0 || overlapsContent;
    return Material(
      color: zwiniety ? kolory.surfaceContainerHigh : kolory.surface,
      elevation: zwiniety ? 2 : 0,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
          child: Text(tytul, style: Theme.of(context).textTheme.titleMedium),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant DelegatNaglowka oldDelegate) =>
      oldDelegate.tytul != tytul;
}
```

<details><summary>Pełny plik: <code>lib/m2_1/slivery.dart</code> (120 linii)</summary>

```dart
// plik: lib/m2_1/slivery.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'wlasny_sliver.dart';

void main() => runApp(
  const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranSliverow())),
);

class DelegatNaglowka extends SliverPersistentHeaderDelegate {
  const DelegatNaglowka({required this.tytul});

  final String tytul;

  @override
  double get minExtent => 48;

  @override
  double get maxExtent => 64;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final kolory = Theme.of(context).colorScheme;
    final zwiniety = shrinkOffset > 0 || overlapsContent;
    return Material(
      color: zwiniety ? kolory.surfaceContainerHigh : kolory.surface,
      elevation: zwiniety ? 2 : 0,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
          child: Text(tytul, style: Theme.of(context).textTheme.titleMedium),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant DelegatNaglowka oldDelegate) =>
      oldDelegate.tytul != tytul;
}

class EkranSliverow extends StatelessWidget {
  const EkranSliverow({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kolory = Theme.of(context).colorScheme;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 132,
            flexibleSpace: FlexibleSpaceBar(title: Text(l10n.sliveryTytul)),
          ),
          SliverZnikajacyBaner(
            child: Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: kolory.tertiaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                l10n.sliveryBaner,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(color: kolory.onTertiaryContainer),
              ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: DelegatNaglowka(tytul: l10n.sliverySekcjaSiatka),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverGrid.builder(
              itemCount: 8,
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 180,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.4,
              ),
              itemBuilder: (context, indeks) => Card(
                color: kolory.secondaryContainer,
                child: Center(
                  child: Text(
                    l10n.sliveryKafelek(indeks + 1),
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(color: kolory.onSecondaryContainer),
                  ),
                ),
              ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: DelegatNaglowka(tytul: l10n.sliverySekcjaLista),
          ),
          SliverList.builder(
            itemCount: 40,
            itemBuilder: (context, indeks) => ListTile(
              leading: CircleAvatar(child: Text('${indeks + 1}')),
              title: Text(l10n.sliveryWpis(indeks + 1)),
            ),
          ),
        ],
      ),
    );
  }
}
```

</details>

Tak wygląda ekran po polsku (jasny motyw) i po angielsku (ciemny motyw):

![Katalog ze sliverami po polsku w jasnym motywie](img/m2_1_slivery.png)

![Katalog ze sliverami po angielsku w ciemnym motywie](img/m2_1_slivery_en.png)

## 4. Testowanie leniwego przewijania

Na oko lista leniwa i zbudowana w całości wyglądają identycznie. Różnią się liczbą istniejących widgetów, a to akurat test potrafi sprawdzić.

W `test/m2_1/slivery_test.dart` sprawdzamy, że przed przewinięciem wpis nr 35 nie istnieje, że po przewinięciu przez `tester.scrollUntilVisible` wpis się pojawia i że przyklejany nagłówek „Lista wpisów” pozostaje widoczny:

```dart
// plik: test/m2_1/slivery_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interfejs/m2_1/slivery.dart';
import 'package:interfejs/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'CustomScrollView pokazuje baner, siatkę i leniwie buduje listę',
    (tester) async {
      tester.platformDispatcher.localesTestValue = const [Locale('pl')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);

      await tester.pumpWidget(
        const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranSliverow())),
      );

      expect(
        find.text('Własny RenderSliver — przewiń w dół, aby go wygasić'),
        findsOneWidget,
      );
      expect(find.text('Siatka komponentów'), findsOneWidget);
      expect(find.text('Kafelek 1'), findsOneWidget);
      // Wpis 35 nie jest jeszcze zbudowany przed przewinięciem, także poza
      // ekranem.
      expect(find.text('Wpis nr 35', skipOffstage: false), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Wpis nr 35'),
        300,
        scrollable: find.byType(Scrollable),
      );
      expect(find.text('Wpis nr 35'), findsOneWidget);
      // Przyklejany nagłówek sekcji listy pozostaje widoczny na górze.
      expect(find.text('Lista wpisów'), findsOneWidget);
    },
  );

  testWidgets('ekran sliverów działa po angielsku', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranSliverow())),
    );

    expect(find.text('Sliver catalog'), findsOneWidget);
    expect(find.text('Component grid'), findsOneWidget);
    expect(find.text('Tile 1'), findsOneWidget);
  });
}
```

`scrollUntilVisible` przeciąga wskazany `Scrollable` po 300 pikseli i po każdym kroku szuka wpisu, najwyżej 50 razy. `find.byType(Scrollable)` wystarcza, bo na tym ekranie jest tylko jeden; po dodaniu pola tekstowego trzeba by zawęzić wyszukiwanie. Ostatnia asercja naprawdę pilnuje przypięcia: z `pinned: false` nagłówek „Lista wpisów” wyjechałby za górną krawędź i test by padł.

W pierwszym `findsNothing` istotny jest `skipOffstage: false`. Finder domyślnie pomija widgety, których nie widać, więc samo `find.text('Wpis nr 35')` nic nie znajduje także wtedy, gdy listę zastąpisz `SliverToBoxAdapter` z `Column` budującą wszystkie 40 wierszy naraz. Z tym parametrem finder przeszukuje wszystko, co istnieje w drzewie: przy `SliverList.builder` wpisu nr 35 nadal nie ma, a przy `Column` jest i test pada. Używaj go zawsze, gdy sprawdzasz, czy widget w ogóle istnieje, a nie czy go widać.

```console
$ flutter analyze
No issues found!
$ flutter test -j 2 test/m2_1/slivery_test.dart
00:00 +2: All tests passed!
```

## Ćwiczenia

### Ćwiczenie 1: `SliverToBoxAdapter` a `RenderSliverSingleBoxAdapter`

Kiedy wystarczy wbudowany `SliverToBoxAdapter`, a kiedy musisz napisać własny `RenderSliverSingleBoxAdapter` jak `SliverZnikajacyBaner`?

<details><summary>Odpowiedź</summary>

`SliverToBoxAdapter` wystarcza, gdy chcesz wstawić zwykły widget pudełkowy (np. baner, kartę, przycisk) do `CustomScrollView` bez zmieniania jego geometrii ani wyglądu w trakcie przewijania. Własny `RenderSliverSingleBoxAdapter` ma sens wtedy, gdy efekt zależy bezpośrednio od `SliverConstraints` (`scrollOffset`, `overlap`, `remainingPaintExtent`), np. wygaszanie, paralaksa albo rozciąganie w fazie `layout`/`paint` bez przebudowywania widgetów.

</details>

### Ćwiczenie 2: Dlaczego `shouldRebuild` w `SliverPersistentHeaderDelegate` ma znaczenie?

Co się stanie, jeśli w `DelegatNaglowka.shouldRebuild` na stałe zwrócisz `false`, a użytkownik w locie przełączy język z polskiego na angielski?

<details><summary>Odpowiedź</summary>

`SliverPersistentHeader` porównuje stary i nowy delegat metodą `shouldRebuild`. Jeśli zwróci `false`, nie poinformuje obiektu renderującego o potrzebie odświeżenia, więc nagłówek może utknąć ze starym polskim tytułem aż do kolejnego przewinięcia. Porównanie `oldDelegate.tytul != tytul` gwarantuje przebudowę natychmiast po zmianie języka.

</details>

## Ściągawka

| Klasa / element | Zastosowanie |
|---|---|
| `CustomScrollView` | Jedno przewijanie łączące wiele różnych sliverów |
| `SliverAppBar(pinned: true)` | Pasek górny, który zwija się przy przewijaniu i zostaje na górze |
| `SliverPersistentHeader` + `SliverPersistentHeaderDelegate` | Własny nagłówek sekcji (przyklejany lub pływający) reagujący na `shrinkOffset` |
| `SliverGrid.builder` / `SliverList.builder` | Leniwie budowana siatka i lista w tym samym obszarze przewijania (`Viewport`) |
| `SliverPadding` | Margines wokół innego slivera (zwykły `Padding` nie przyjmuje sliverów) |
| `RenderSliverSingleBoxAdapter` | Baza dla własnego slivera opakowującego jedno dziecko pudełkowe (`RenderBox`) |
| `calculatePaintOffset` / `calculateCacheOffset` | Bezpieczne wyznaczanie `paintExtent` i `cacheExtent` z `SliverConstraints` |

## Podsumowanie

1. Zamiast łączyć listy przez `shrinkWrap: true` w `SingleChildScrollView`, używaj `CustomScrollView` ze sliverami, aby zachować pełną wirtualizację.
2. `SliverPersistentHeaderDelegate` daje pełną kontrolę nad przyklejanymi nagłówkami między `minExtent` a `maxExtent`.
3. Własny `RenderSliver` przyjmuje `SliverConstraints` i zwraca `SliverGeometry`, co pozwala realizować efekty zależne od pozycji przewijania bez przebudowy w `build`.
4. W [module 2.2](02-wirtualizacja-2d.md) rozszerzysz wirtualizację na dwie osie jednocześnie: duże tabele z `TableView` i stałymi kolumnami.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.2 Przejścia stron, Hero i fizyka gestów](../01-animacje/02-przejscia-i-fizyka.md) · **Następny moduł:** [2.2 Wirtualizacja 2D](02-wirtualizacja-2d.md) · [Spis treści](../../README.md#część-6-zaawansowany-interfejs)
