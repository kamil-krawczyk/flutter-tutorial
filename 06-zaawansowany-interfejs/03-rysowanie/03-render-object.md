---
id: "3.3"
title: "Własny RenderObject"
difficulty: "advanced"
section: "03-rysowanie"
prerequisites:
  - "Trzy drzewa i potok klatki w pigułce"
  - "CustomPainter: rysowanie na płótnie"
---

# 3.3 Własny `RenderObject`

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** [Trzy drzewa i potok klatki w pigułce](../00-start/01-w-pigulce.md); [CustomPainter: rysowanie na płótnie](01-custom-painter.md)
- **Cele nauki:**
  1. Wiedzieć, kiedy zejść na poziom `MultiChildRenderObjectWidget` i `RenderBox`
  2. Zaimplementować pełny cykl `RenderBox`: `setupParentData`, `performLayout` (ograniczenia i rozmiar), `paint` oraz `hitTestChildren`
  3. Rozróżniać `markNeedsLayout()` od `markNeedsPaint()` w setterach właściwości obiektu renderującego
  4. Obsługiwać kierunek od prawej do lewej (`TextDirection.rtl`, język arabski) i zweryfikować go testem współrzędnych

---

`CustomPainter` pozwala malować na płótnie, ale nie potrafi mierzyć ani ustawiać dzieci. Czasem jednak potrzebujesz układu, w którym pozycja i rysowanie zależą od rzeczywistych rozmiarów dzieci — np. wiersza spisu treści lub tabeli parametrów z kropkowaną linią prowadzącą między etykietą po stronie początkowej a wartością (lub przyciskiem!) po stronie końcowej.

Dopóki etykieta jest krótka, wystarczy `Row` z trzema dziećmi: etykieta, `Expanded` z `CustomPaint` na kropki i wartość. Problem zaczyna się przy długiej etykiecie. `Row` mierzy ją bez ograniczenia szerokości, więc wiersz się przepełnia, a etykieta opakowana we `Flexible` dzieli wolne miejsce z kropkami po równo, zamiast wziąć tyle, ile potrzebuje. Własny `RenderBox` ustala tę kolejność sam: najpierw mierzy wartość, resztę szerokości oddaje etykiecie, a kropki rysuje w tym, co zostało.

Zejście na ten poziom ma swoją cenę. Gotowe widgety same pilnują rozmiarów, trafień i kierunku pisma, a we własnym `RenderBox` odpowiadasz za każdą z tych rzeczy. Pominięta metoda zwykle nie daje błędu kompilacji, tylko dziwne zachowanie u kogoś, kto użył twojego widgetu w nietypowym miejscu. Dlatego przykład jest celowo mały: dwoje dzieci i linia między nimi wystarczą, żeby przejść cały protokół.

## 1. Klucze tłumaczeń modułu 3.3

Dopisz klucze z prefiksem `render` do trzech plików ARB.

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "renderTytul": "Własny RenderObject",
  "@renderTytul": {
    "description": "Tytuł ekranu z własnym RenderObject w module 3.3"
  },
  "renderKlatki": "Czas klatki",
  "@renderKlatki": {
    "description": "Etykieta pierwszego wiersza w przykładzie RenderObject"
  },
  "renderPamiec": "Pamięć GPU",
  "@renderPamiec": {
    "description": "Etykieta drugiego wiersza w przykładzie RenderObject"
  },
  "renderWarstwy": "Liczba warstw",
  "@renderWarstwy": {
    "description": "Etykieta trzeciego wiersza w przykładzie RenderObject"
  },
  "renderOdswiez": "Odśwież",
  "@renderOdswiez": {
    "description": "Przycisk testujący trafienia myszą wewnątrz własnego RenderObject"
  },
  "renderLicznik": "Odświeżeń: {ile}",
  "@renderLicznik": {
    "description": "Licznik kliknięć przycisku w wierszu RenderObject",
    "placeholders": {
      "ile": {
        "type": "int"
      }
    }
  }
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "renderTytul": "Custom RenderObject",
  "renderKlatki": "Frame time",
  "renderPamiec": "GPU memory",
  "renderWarstwy": "Layer count",
  "renderOdswiez": "Refresh",
  "renderLicznik": "Refreshes: {ile}"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "renderTytul": "كائن RenderObject مخصص",
  "renderKlatki": "زمن الإطار",
  "renderPamiec": "ذاكرة GPU",
  "renderWarstwy": "عدد الطبقات",
  "renderOdswiez": "تحديث",
  "renderLicznik": "التحديثات: {ile}"
```

```console
$ flutter gen-l10n
```

## 2. Jak to działa: `RenderBox`, `ParentData`, układ, malowanie i trafienia

Układ w Flutterze to rozmowa w dwie strony: rodzic przekazuje dziecku ograniczenia (`BoxConstraints`), dziecko w tych granicach wybiera swój rozmiar, a rodzic decyduje, gdzie je położyć. Położenie nie należy do dziecka, więc rodzic zapisuje je w `parentData`, czyli schowku, który sam zakłada każdemu dziecku w `setupParentData`. Widget jest przy każdej przebudowie tworzony na nowo, ale obiekt renderujący zostaje: `createRenderObject` działa raz, a potem `updateRenderObject` tylko przepisuje do niego nowe wartości.

W `lib/m3_3/wiersz_kropkowany.dart` tworzymy dwie klasy:
1. **`WierszZLinia extends MultiChildRenderObjectWidget`** — lekki widget przyjmujący `etykieta`, `wartosc`, `kolorKropek` i `odstep`. Przekazuje je do `createRenderObject` i `updateRenderObject` razem z aktualnym kierunkiem `Directionality.of(context)`.
2. **`RenderWierszZLinia extends RenderBox`** z domieszkami `ContainerRenderObjectMixin` (dwukierunkowa lista dzieci) oraz `RenderBoxContainerDefaultsMixin` (gotowe `defaultPaint` i `defaultHitTestChildren`).

Najważniejsze są cztery elementy:
- **Settery i minimalne odświeżanie:** zmiana `kolorKropek` woła tylko **`markNeedsPaint()`** (układ dzieci się nie zmienił!), natomiast zmiana `odstep` lub `kierunek` woła **`markNeedsLayout()`** (trzeba przeliczyć pozycje dzieci).
- **`performLayout()`:** najpierw mierzymy drugie dziecko (`wartosc`) z luźnymi ograniczeniami i `parentUsesSize: true`, odejmujemy jego szerokość i `odstep` od dostępnej szerokości, a resztę oddajemy pierwszemu dziecku (`etykieta`). Następnie ustawiamy `daneEtykiety.offset` i `daneWartosci.offset` w zależności od `_kierunek == TextDirection.ltr` albo `TextDirection.rtl`.
- **`paint()`:** najpierw maluje dzieci (`defaultPaint`), a potem rysuje kropki między nimi na `context.canvas`.
- **`hitTestChildren()`:** deleguje do `defaultHitTestChildren`, dzięki czemu kliknięcie w przycisk `FilledButton.tonal` osadzony jako `wartosc` działa zarówno w LTR, jak i w RTL.

W `paint` (cała metoda jest w pełnym pliku) argument `offset` to położenie naszego pudełka na płótnie, które dzielimy z innymi, dlatego każdą współrzędną kropki trzeba do niego dodać. Kropki stoją co 8 pikseli od końca jednego dziecka do początku drugiego, a gdy miejsca nie ma, rysowanie się nie zaczyna.

Fragment metody `performLayout()`:

```dart nocheck
    // Najpierw mierzymy wartość (krawędź końcowa), potem dajemy resztę etykiecie.
    wartosc.layout(luzne, parentUsesSize: true);
    final pozostalaSzer = math.max(0.0, maxSzer - wartosc.size.width - _odstep);
    etykieta.layout(
      BoxConstraints(maxWidth: pozostalaSzer, maxHeight: constraints.maxHeight),
      parentUsesSize: true,
    );

    final wysokosc = math.max(etykieta.size.height, wartosc.size.height);
    size = constraints.constrain(Size(maxSzer, wysokosc));

    final daneEtykiety = etykieta.parentData! as _DaneDzieckaWiersza;
    final daneWartosci = wartosc.parentData! as _DaneDzieckaWiersza;

    final yEtykiety = (size.height - etykieta.size.height) / 2;
    final yWartosci = (size.height - wartosc.size.height) / 2;

    if (_kierunek == TextDirection.ltr) {
      daneEtykiety.offset = Offset(0, yEtykiety);
      daneWartosci.offset = Offset(size.width - wartosc.size.width, yWartosci);
    } else {
      daneEtykiety.offset = Offset(size.width - etykieta.size.width, yEtykiety);
      daneWartosci.offset = Offset(0, yWartosci);
    }
```

> **Pułapka:** jeśli zapomnisz nadpisać `hitTestChildren` we własnym `RenderBox` z dziećmi, wszystko będzie wyglądać dobrze, ale żaden przycisk ani pole tekstowe w środku nie zareaguje na kliknięcie myszą — domyślna implementacja w `RenderBox` zawsze zwraca `false`.

> **Pułapka:** ten `RenderBox` nie jest kompletny. Nie nadpisuje metod `computeMinIntrinsicHeight`, `computeMaxIntrinsicHeight` (i odpowiedników dla szerokości) ani `computeDryLayout`, którymi niektórzy rodzice pytają o rozmiar przed właściwym układem. W teście wewnątrz `IntrinsicHeight` wiersz dostał wysokość 0 i zniknął bez żadnego błędu, a `getDryLayout` zgłosił w trybie debug brak implementacji. Jeśli piszesz obiekt renderujący dla innych zespołów, uzupełnij te metody.

<details><summary>Pełny plik: <code>lib/m3_3/wiersz_kropkowany.dart</code> (151 linii)</summary>

```dart
// plik: lib/m3_3/wiersz_kropkowany.dart
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Układa dwa dzieci na przeciwległych krawędziach (z obsługą LTR i RTL)
/// i maluje między nimi kropkowaną linię prowadzącą.
class WierszZLinia extends MultiChildRenderObjectWidget {
  WierszZLinia({
    super.key,
    required Widget etykieta,
    required Widget wartosc,
    required this.kolorKropek,
    this.odstep = 12,
  }) : super(children: [etykieta, wartosc]);

  final Color kolorKropek;
  final double odstep;

  @override
  RenderWierszZLinia createRenderObject(BuildContext context) =>
      RenderWierszZLinia(
        kolorKropek: kolorKropek,
        odstep: odstep,
        kierunek: Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderWierszZLinia renderObject,
  ) {
    renderObject
      ..kolorKropek = kolorKropek
      ..odstep = odstep
      ..kierunek = Directionality.of(context);
  }
}

class _DaneDzieckaWiersza extends ContainerBoxParentData<RenderBox> {}

class RenderWierszZLinia extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _DaneDzieckaWiersza>,
        RenderBoxContainerDefaultsMixin<RenderBox, _DaneDzieckaWiersza> {
  RenderWierszZLinia({
    required this._kolorKropek,
    required this._odstep,
    required this._kierunek,
  });

  Color _kolorKropek;
  Color get kolorKropek => _kolorKropek;
  set kolorKropek(Color wartosc) {
    if (_kolorKropek == wartosc) return;
    _kolorKropek = wartosc;
    markNeedsPaint();
  }

  double _odstep;
  double get odstep => _odstep;
  set odstep(double wartosc) {
    if (_odstep == wartosc) return;
    _odstep = wartosc;
    markNeedsLayout();
  }

  TextDirection _kierunek;
  TextDirection get kierunek => _kierunek;
  set kierunek(TextDirection wartosc) {
    if (_kierunek == wartosc) return;
    _kierunek = wartosc;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _DaneDzieckaWiersza) {
      child.parentData = _DaneDzieckaWiersza();
    }
  }

  @override
  void performLayout() {
    final etykieta = firstChild;
    final wartosc = etykieta != null ? childAfter(etykieta) : null;
    if (etykieta == null || wartosc == null) {
      size = constraints.smallest;
      return;
    }

    final maxSzer = constraints.hasBoundedWidth ? constraints.maxWidth : 400.0;
    final luzne = BoxConstraints(
      maxWidth: maxSzer,
      maxHeight: constraints.maxHeight,
    );

    // Najpierw mierzymy wartość (krawędź końcowa), potem dajemy resztę etykiecie.
    wartosc.layout(luzne, parentUsesSize: true);
    final pozostalaSzer = math.max(0.0, maxSzer - wartosc.size.width - _odstep);
    etykieta.layout(
      BoxConstraints(maxWidth: pozostalaSzer, maxHeight: constraints.maxHeight),
      parentUsesSize: true,
    );

    final wysokosc = math.max(etykieta.size.height, wartosc.size.height);
    size = constraints.constrain(Size(maxSzer, wysokosc));

    final daneEtykiety = etykieta.parentData! as _DaneDzieckaWiersza;
    final daneWartosci = wartosc.parentData! as _DaneDzieckaWiersza;

    final yEtykiety = (size.height - etykieta.size.height) / 2;
    final yWartosci = (size.height - wartosc.size.height) / 2;

    if (_kierunek == TextDirection.ltr) {
      daneEtykiety.offset = Offset(0, yEtykiety);
      daneWartosci.offset = Offset(size.width - wartosc.size.width, yWartosci);
    } else {
      daneEtykiety.offset = Offset(size.width - etykieta.size.width, yEtykiety);
      daneWartosci.offset = Offset(0, yWartosci);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);

    final etykieta = firstChild;
    final wartosc = etykieta != null ? childAfter(etykieta) : null;
    if (etykieta == null || wartosc == null) return;

    final lewyKoniec = _kierunek == TextDirection.ltr
        ? etykieta.size.width + _odstep
        : wartosc.size.width + _odstep;
    final prawyStart = _kierunek == TextDirection.ltr
        ? size.width - wartosc.size.width - _odstep
        : size.width - etykieta.size.width - _odstep;

    if (prawyStart <= lewyKoniec) return;

    final pedzel = Paint()..color = _kolorKropek;
    final y = offset.dy + size.height / 2;
    for (var x = lewyKoniec; x <= prawyStart; x += 8) {
      context.canvas.drawCircle(Offset(offset.dx + x, y), 1.5, pedzel);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
```

</details>

## 3. Ekran demonstracyjny i obsługa RTL

W `lib/m3_3/ekran_render.dart` używamy `WierszZLinia` zarówno dla par tekstowych, jak i dla wiersza z klikalnym przyciskiem „Odśwież”:

<details><summary>Pełny plik: <code>lib/m3_3/ekran_render.dart</code> (73 linie)</summary>

```dart
// plik: lib/m3_3/ekran_render.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'wiersz_kropkowany.dart';

void main() => runApp(
  const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranRenderObject())),
);

class EkranRenderObject extends StatefulWidget {
  const EkranRenderObject({super.key});

  @override
  State<EkranRenderObject> createState() => _EkranRenderObjectState();
}

class _EkranRenderObjectState extends State<EkranRenderObject> {
  int _odswiezenia = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kolory = Theme.of(context).colorScheme;
    final tekst = Theme.of(context).textTheme.bodyLarge;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.renderTytul)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 16,
                children: [
                  WierszZLinia(
                    kolorKropek: kolory.outlineVariant,
                    etykieta: Text(l10n.renderKlatki, style: tekst),
                    wartosc: Text('8.4 ms', style: tekst),
                  ),
                  WierszZLinia(
                    kolorKropek: kolory.outlineVariant,
                    etykieta: Text(l10n.renderPamiec, style: tekst),
                    wartosc: Text('42 MB', style: tekst),
                  ),
                  WierszZLinia(
                    kolorKropek: kolory.outlineVariant,
                    etykieta: Text(l10n.renderWarstwy, style: tekst),
                    wartosc: Text('5', style: tekst),
                  ),
                  WierszZLinia(
                    kolorKropek: kolory.outlineVariant,
                    etykieta: Text(
                      l10n.renderLicznik(_odswiezenia),
                      style: tekst,
                    ),
                    wartosc: FilledButton.tonal(
                      onPressed: () => setState(() => _odswiezenia++),
                      child: Text(l10n.renderOdswiez),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
```

</details>

Ekran pokazuje, że `WierszZLinia` przyjmuje dowolne widgety: w ostatnim wierszu „wartością” jest przycisk, a wysokość wiersza rośnie do wyższego z dzieci, przy czym napis zostaje wyśrodkowany w pionie. `ConstrainedBox(maxWidth: 460)` nie jest ozdobą. Nasz obiekt renderujący zajmuje całą dostępną szerokość, więc bez ograniczenia w szerokim oknie etykietę od wartości dzieliłby bardzo długi rząd kropek. Po kliknięciu `setState` tworzy nowe widgety, ale obiekty renderujące zostają; zmienia się tylko tekst etykiety, a jego nowa szerokość wymusza ponowny układ wiersza.

Porównaj wygląd po polsku (LTR, jasny motyw) i po arabsku (RTL, ciemny motyw) — w wersji arabskiej etykiety przechodzą na prawą krawędź, a wartości i przycisk na lewą, z linią kropek pomiędzy nimi:

![Własny RenderObject po polsku (LTR, jasny motyw)](img/m3_3_render_pl.png)

![Własny RenderObject po arabsku (RTL, ciemny motyw)](img/m3_3_render_ar_rtl.png)

## 4. Testy układu LTR/RTL i trafień myszą

Test porównuje współrzędne, a nie obraz, więc nie zależy od fontu ani systemu, a mimo to wykrywa typowy błąd własnego układu: pozycje liczone od lewej krawędzi także wtedy, gdy tekst biegnie od prawej.

W `test/m3_3/render_test.dart` sprawdzamy fizyczne współrzędne `dx` obu dzieci (`lessThan` dla polskiego LTR, `greaterThan` dla arabskiego RTL) oraz kliknięcie przycisku wewnątrz `RenderWierszZLinia` w obu kierunkach:

```dart
// plik: test/m3_3/render_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interfejs/m3_3/ekran_render.dart';
import 'package:interfejs/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'LTR układa etykietę po lewej, wartość po prawej i obsługuje klik',
    (tester) async {
      tester.platformDispatcher.localesTestValue = const [Locale('pl')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);

      await tester.pumpWidget(
        const ProviderScope(
          child: AplikacjaPrzykladu(ekran: EkranRenderObject()),
        ),
      );

      final lewy = tester.getTopLeft(find.text('Czas klatki')).dx;
      final prawy = tester.getTopLeft(find.text('8.4 ms')).dx;
      expect(lewy, lessThan(prawy));

      expect(find.text('Odświeżeń: 0'), findsOneWidget);
      await tester.tap(find.text('Odśwież'));
      await tester.pump();
      expect(find.text('Odświeżeń: 1'), findsOneWidget);
    },
  );

  testWidgets('RTL (arabski) odwraca kolejność dzieci w RenderWierszZLinia', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('ar')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      const ProviderScope(
        child: AplikacjaPrzykladu(ekran: EkranRenderObject()),
      ),
    );

    final etykietaDx = tester.getTopLeft(find.text('زمن الإطار')).dx;
    final wartoscDx = tester.getTopLeft(find.text('8.4 ms')).dx;
    // W RTL etykieta jest po prawej stronie (większe dx niż wartość).
    expect(etykietaDx, greaterThan(wartoscDx));

    await tester.tap(find.text('تحديث'));
    await tester.pump();
    expect(find.text('التحديثات: 1'), findsOneWidget);
  });
}
```

`getTopLeft(...).dx` to pozioma współrzędna lewego górnego rogu widgetu na ekranie. Porównanie dwóch takich liczb sprawdza kolejność dzieci bez zakładania konkretnych pikseli, więc nie zepsuje go zmiana marginesu ani fontu. `tester.tap` przechodzi przez prawdziwe testowanie trafień: po usunięciu `hitTestChildren` kliknięcie nie dociera do przycisku, licznik zostaje na zerze i padają oba testy. Jeśli z kolei `performLayout` zawsze układa dzieci jak w LTR, pada tylko test arabski. Dlatego warto mieć oba kierunki.

Kropek te testy nie widzą: usunięcie pętli z `paint` niczego nie zapali. Do tego służy golden.

```console
$ flutter analyze
No issues found!
$ flutter test -j 2 test/m3_3/render_test.dart
00:00 +2: All tests passed!
```

## Ćwiczenia

### Ćwiczenie 1: Kiedy `parentUsesSize: true`?

Dlaczego w `performLayout()` przekazujemy `parentUsesSize: true` do `wartosc.layout(...)` i `etykieta.layout(...)`, a co Flutter robi, gdy ustawisz `parentUsesSize: false`?

<details><summary>Odpowiedź</summary>

`parentUsesSize: true` informuje Fluttera, że rozmiar lub pozycja rodzica zależy od rozmiaru dziecka, więc gdy dziecko zgłosi `markNeedsLayout()`, rodzic też musi przeliczyć swój układ. Gdy podasz `parentUsesSize: false` (domyślna wartość), odczyt `dziecko.size` w trybie debug zgłosi błąd asercji. To ograniczenie ma swoją korzyść: dziecko staje się granicą przeliczania układu (*relayout boundary*), więc jego ponowny układ nie pociąga za sobą rodzica.

</details>

### Ćwiczenie 2: `markNeedsPaint()` kontra `markNeedsLayout()`

Dlaczego w setterze `kolorKropek` wywołujemy `markNeedsPaint()`, a nie `markNeedsLayout()`?

<details><summary>Odpowiedź</summary>

Zmiana koloru kropek nie wpływa na rozmiar żadnego dziecka ani na ich położenie (`offset`). Wywołanie `markNeedsPaint()` omija fazę `layout` i odświeża tylko fazę `paint`.

</details>

## Ściągawka

| Klasa / metoda | Rola |
|---|---|
| `MultiChildRenderObjectWidget` | Widget tworzący i aktualizujący `RenderObject` z wieloma dziećmi |
| `ContainerRenderObjectMixin` + `RenderBoxContainerDefaultsMixin` | Lista dzieci, `defaultPaint` i `defaultHitTestChildren` |
| `setupParentData` | Przypisanie `ContainerBoxParentData` przechowującego `offset` dziecka |
| `performLayout()` | Zmierzenie dzieci (`layout(..., parentUsesSize: true)`), ustawienie `size` i `offset` |
| `paint(PaintingContext, Offset)` | Malowanie dzieci (`defaultPaint`) i własnych kształtów na `context.canvas` |
| `hitTestChildren` | Przekazanie trafień wskaźnika do dzieci (`defaultHitTestChildren`) |
| `markNeedsLayout()` / `markNeedsPaint()` | Zgłoszenie minimalnej fazy potoku do ponownego wykonania |

## Podsumowanie

1. Własny `RenderBox` warto pisać wtedy, gdy układ dzieci i własne rysowanie zależą od siebie nawzajem.
2. W `performLayout()` przestrzegaj protokołu ograniczeń: przekaż ograniczenia dzieciom, oblicz własny `size` przez `constraints.constrain(...)` i zapisz pozycje w `ParentData.offset`.
3. Zawsze uwzględniaj `TextDirection` z `Directionality.of(context)` i nadpisuj `hitTestChildren`, aby interaktywne dzieci działały w LTR i RTL.
4. W [module 4.1](../04-dostepnosc/01-dostepnosc.md) zamkniesz potok klatki jego ostatnią fazą — dostępnością, drzewem `Semantics`, klawiaturą i inspekcją drzewa dostępności w Chrome.

<!-- nawigacja -->

---

**Poprzedni moduł:** [3.2 Shadery FragmentProgram](02-shadery.md) · **Następny moduł:** [4.1 Dostępność i Semantics](../04-dostepnosc/01-dostepnosc.md) · [Spis treści](../../README.md#część-6-zaawansowany-interfejs)
