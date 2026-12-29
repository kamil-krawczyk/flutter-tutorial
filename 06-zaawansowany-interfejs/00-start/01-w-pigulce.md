---
id: "0.1"
title: "Trzy drzewa i potok klatki w pigułce"
difficulty: "beginner"
section: "00-start"
prerequisites:
  - "Flutter w pigułce"
  - "Aplikacja desktopowa Fluttera w pigułce"
  - "Aplikacja webowa Fluttera w pigułce"
---

# 0.1 Trzy drzewa i potok klatki w pigułce

## Informacje o module

- **Poziom trudności:** beginner
- **Wymagania wstępne:** z [części 1](../../README.md#część-1-flutter-od-podstaw) moduł [Flutter w pigułce](../../01-podstawy/00-start/01-flutter-w-pigulce.md); z [części 3](../../README.md#część-3-języki-i-motywy) moduł [Tokeny projektowe](../../03-jezyki-i-motywy/02-motywy/02-tokeny.md)
- **Cele nauki:**
  1. Rozróżniać trzy drzewa Fluttera — `Widget`, `Element` i `RenderObject` — i wiedzieć, dlaczego framework potrzebuje wszystkich trzech
  2. Prześledzić potok pojedynczej klatki od tyknięcia zegara (`vsync`) przez etapy animacji, `build`, `layout`, `paint`, `compositing` aż do semantyki
  3. Znać różnicę między protokołem pudełkowym (`RenderBox`) a protokołem sliverów (`RenderSliver`)
  4. Wskazać, na którym etapie potoku działa każdy temat tej części: animacje, slivery, wirtualizacja 2D, `CustomPainter`, shadery, własny `RenderObject` i `Semantics`
  5. Znać plan tej części i zasady tutorialu obowiązujące w przykładach

---

W pięciu poprzednich częściach interfejs powstawał z gotowych widgetów: kolumn, wierszy, list, pól tekstowych i kart z `material_ui`. W większości ekranów aplikacji biznesowej nic więcej nie potrzeba. Gotowy katalog kończy się przy takich zadaniach jak niestandardowa animacja napędzana gestem, tabela z dziesiątkami tysięcy komórek przewijana w dwóch osiach, interaktywne płótno z własną grafiką, efekt w shaderze GPU albo układ, którego nie da się wyrazić przez `Row`, `Column` i `Stack`.

Przy takich elementach trzeba wiedzieć, jak drzewo widgetów zamienia się w piksele na ekranie. Bez tego trudno przewidzieć, co spowolni klatkę i czego nie zobaczy czytnik ekranu. Ten moduł opisuje architekturę renderowania Fluttera i pokazuje, do której jej części odnosi się każdy kolejny moduł.

Typowa sytuacja: ekran z animowanym paskiem postępu zaczyna się zacinać. Kto zna tylko widgety, dokłada `const` i klucze na oślep, bo nie wie, czy czas zjada `build`, układ czy rysowanie, a każda z tych faz ma inne lekarstwo. Podobnie z własnym wykresem: wygląda dobrze, ale czytnik ekranu go nie widzi, a o tym, w który punkt trafiło kliknięcie, musisz rozstrzygać samodzielnie. Nazwy i kolejność faz z tego modułu są mapą dla reszty części: gdy dalej pada `markNeedsPaint` albo „sliver”, wiadomo, o którym piętrze mowa.

Mapa pojęć:

| Pojęcie | Jednym zdaniem | Gdzie dalej |
|---|---|---|
| trzy drzewa | `Widget` (opis), `Element` (cykl życia), `RenderObject` (układ i rysowanie) | sekcja 1, [3.3](../03-rysowanie/03-render-object.md) |
| potok klatki | kolejność faz w 16,6 ms: animacje → `build` → `layout` → `paint` → `compositing` → `semantics` | sekcja 2 |
| `Ticker` i `AnimationController` | tyknięcia zsynchronizowane z odświeżaniem ekranu, napędzające zmianę wartości | [1.1](../01-animacje/01-animacje.md), [1.2](../01-animacje/02-przejscia-i-fizyka.md) |
| `RenderSliver` | obiekt renderujący, który zna pozycję w oknie przewijania i układa tylko widoczny wycinek | [2.1](../02-przewijanie/01-slivery.md), [2.2](../02-przewijanie/02-wirtualizacja-2d.md) |
| `Canvas` i `CustomPainter` | bezpośrednie polecenia rysowania w fazie `paint` bez pisania własnego układu | [3.1](../03-rysowanie/01-custom-painter.md) |
| `FragmentProgram` | własny program GLSL uruchomiony na karcie graficznej dla każdego piksela | [3.2](../03-rysowanie/02-shadery.md) |
| `RenderObject` | najniższa warstwa frameworka: własne ograniczenia, układ, malowanie i trafienia myszą | [3.3](../03-rysowanie/03-render-object.md) |
| `Semantics` | równoległe drzewo opisujące interfejs czytnikom ekranu i testom dostępności | [4.1](../04-dostepnosc/01-dostepnosc.md) |

## 1. Jak to działa: trzy drzewa

Kiedy w metodzie `build` zwracasz `Padding(padding: ..., child: Text(...))`, nie tworzysz jeszcze niczego, co potrafiłoby zmierzyć swój rozmiar ani narysować się na ekranie. Tworzysz lekką, niezmienną konfigurację — **widget**. Gdy stan się zmienia, Flutter wyrzuca stare obiekty `Widget` i buduje nowe, ale nie niszczy całego ekranu.

Za ciągłość odpowiadają dwa pozostałe drzewa, które żyją znacznie dłużej niż pojedyncze wywołanie `build`:

- **Drzewo `Widget`** to niezmienny opis tego, jak interfejs powinien wyglądać w tej chwili. Jest tanie w tworzeniu i może być budowane na nowo w każdej klatce.
- **Drzewo `Element`** to żywa instancja widgetu w konkretnym miejscu drzewa. `Element` przechowuje referencję do aktualnego widgetu, utrzymuje obiekt `State` (dla `StatefulWidget`) i decyduje, czy przy przebudowie da się zaktualizować istniejący węzeł (`Widget.canUpdate` sprawdza `runtimeType` i `key`), czy trzeba go zastąpić nowym. To właśnie `Element` implementuje `BuildContext`.
- **Drzewo `RenderObject`** odpowiada za geometrię i rysowanie: liczy rozmiary dzieci, ustawia ich pozycje, maluje na `Canvas`, obsługuje trafienia wskaźnikiem (`hitTest`) i buduje dane semantyczne. Nie każdy widget ma własny `RenderObject` — `StatelessWidget` i `StatefulWidget` tylko składają inne widgety, a obiekty renderujące tworzą dopiero widgety dziedziczące po `RenderObjectWidget` (np. `Padding`, `RichText`, `CustomPaint`, `Align`).

```mermaid
flowchart LR
    subgraph W["Drzewo Widget (niezmienna konfiguracja)"]
        W1["Padding"] --> W2["CustomPaint"]
        W2 --> W3["RichText"]
    end
    subgraph E["Drzewo Element (cykl życia i BuildContext)"]
        E1["SingleChildRenderObjectElement"] --> E2["SingleChildRenderObjectElement"]
        E2 --> E3["LeafRenderObjectElement"]
    end
    subgraph R["Drzewo RenderObject (layout, paint, hitTest)"]
        R1["RenderPadding"] --> R2["RenderCustomPaint"]
        R2 --> R3["RenderParagraph"]
    end
    W1 -. "tworzy / aktualizuje" .-> E1
    W2 -. "tworzy / aktualizuje" .-> E2
    W3 -. "tworzy / aktualizuje" .-> E3
    E1 --> R1
    E2 --> R2
    E3 --> R3
```

W tej części rozróżnienie wraca w dwóch miejscach:
- Gdy zmieniasz kolor w `AnimatedContainer` albo parametr `CustomPainter`, nie tworzysz nowego `RenderObject` — Flutter tylko przekazuje nową konfigurację do istniejącego obiektu renderującego i prosi go o samo przerysowanie (`markNeedsPaint`), bez liczenia układu na nowo.
- Gdy piszesz własny `RenderObject` w [module 3.3](../03-rysowanie/03-render-object.md), pracujesz bezpośrednio na trzecim drzewie: to w twoim kodzie zapada decyzja, czy zmiana właściwości wymaga przeliczenia układu (`markNeedsLayout`), przerysowania (`markNeedsPaint`), czy aktualizacji semantyki (`markNeedsSemanticsUpdate`).

## 2. Jak to działa: potok pojedynczej klatki

Na monitorze 60 Hz między kolejnymi odświeżeniami mija 16,67 ms (na ekranie 120 Hz — 8,33 ms). Gdy aplikacja ma coś do pokazania, silnik prosi system (macOS lub przeglądarkę) o sygnał kolejnego odświeżenia (`vsync`), a framework wykonuje stałą sekwencję faz. Animacje działają w `handleBeginFrame`, pozostałe fazy w `WidgetsBinding.drawFrame`:

```mermaid
flowchart LR
    V["vsync"] --> A["1. Animacje<br/>(Ticker)"]
    A --> B["2. Build<br/>(Element)"]
    B --> L["3. Layout<br/>(RenderObject)"]
    L --> P["4. Paint<br/>(Canvas)"]
    P --> C["5. Compositing<br/>(Layer tree)"]
    C --> S["6. Semantics<br/>(jeśli włączona)"]
    S --> G["Silnik graficzny<br/>Impeller / CanvasKit / Skwasm"]
```

1. **Animacje (`handleBeginFrame`)** — uruchamiają się zarejestrowane `Ticker`y (m.in. z `AnimationController`). Aktualizują wartości animacji i mogą oznaczyć widgety do przebudowy (`setState`), albo — co tańsze — oznaczyć obiekt renderujący do przerysowania bez wywoływania `build` (np. przekazując `Animation` jako argument `repaint` do `CustomPainter`).
2. **Build (`buildOwner.buildScope`)** — przebudowują się wyłącznie „brudne” elementy (oznaczone przez `setState`, zmianę `InheritedWidget` lub providera Riverpoda).
3. **Layout (`pipelineOwner.flushLayout`)** — obiekty oznaczone `markNeedsLayout` są układane w jednym przejściu w dół i w górę drzewa: rodzic przekazuje dziecku ograniczenia (`Constraints`), a dziecko zwraca rozmiar (`Size`). Dzięki jednemu przebiegowi czas układu rośnie zwykle liniowo z liczbą węzłów. Wyjątkiem są widgety, które mierzą dzieci dodatkowo przed układem, np. `IntrinsicHeight`; zagnieżdżone potrafią ten koszt zwielokrotnić.
4. **Paint (`pipelineOwner.flushPaint`)** — obiekty oznaczone `markNeedsPaint` zapisują polecenia rysowania do `PictureRecorder` przez obiekt `Canvas`. Nie powstają tu jeszcze piksele — powstaje lista poleceń (display list).
5. **Compositing (`renderView.compositeFrame`)** — warstwy (np. wydzielone przez `RepaintBoundary`, `Opacity` albo transformacje) są łączone w drzewo `Scene` i wysyłane do silnika graficznego. Na macOS rasteryzacją zajmuje się Impeller (Metal), a w Chrome — CanvasKit lub Skwasm (WebGL). (To, które obiekty potrzebują własnej warstwy, framework ustala wcześniej, w `flushCompositingBits` między układem a malowaniem.)
6. **Semantics (`pipelineOwner.flushSemantics`)** — jeśli włączono dostępność (czytnik ekranu, narzędzia deweloperskie Chrome albo test `Semantics`), Flutter aktualizuje drzewo węzłów semantycznych i wysyła je do platformy.

Budżet 16,67 ms nie jest wspólny dla całej tej listy. Na macOS fazy 1–6 wykonuje kod Darta, a rasteryzację osobny wątek, który może pracować już nad poprzednią klatką. Klatka zacina się więc z dwóch różnych powodów: za wolny Dart albo za droga scena dla GPU. W Chrome bez wielowątkowego Skwasm obie części dzielą jeden wątek. Jak to zmierzyć, pokazuje następna część.

> **W przeglądarce:** na webie warstwa semantyki jest domyślnie wyłączona do czasu kliknięcia ukrytego przycisku dostępności lub jawnego wywołania `SemanticsBinding.instance.ensureSemantics()`, o czym mówi [część 5](../../05-web/00-start/01-w-pigulce.md#4-co-flutter-wstawia-do-strony). Dzięki temu faza 6 nie obciąża klatki, gdy nikt z niej nie korzysta.

## 3. Dwa protokoły układu: pudełka i slivery

W fazie `layout` nie wszystkie obiekty renderujące rozmawiają tym samym językiem:

- **Protokół pudełkowy (`RenderBox`)** dotyczy zwykłych widgetów. Rodzic przekazuje `BoxConstraints` (minimalną i maksymalną szerokość oraz wysokość), a dziecko zwraca `Size`. Dziecko nie wie, gdzie leży na ekranie ani czy mieści się w oknie przewijania — o jego pozycji decyduje rodzic.
- **Protokół sliverów (`RenderSliver`)** dotyczy przewijalnych fragmentów wewnątrz `Viewport` (używanego przez `CustomScrollView`, `ListView` czy `GridView`). Rodzic przekazuje `SliverConstraints` (m.in. aktualne przesunięcie `scrollOffset`, ile miejsca pozostało w oknie `remainingPaintExtent`, kierunek przewijania), a dziecko zwraca `SliverGeometry` (ile miejsca zajęło w oknie i ile zajmuje cała zawartość). Dzięki temu sliver buduje i maluje tylko widoczne elementy.

W [module 2.1](../02-przewijanie/01-slivery.md) napiszesz własny `RenderSliver`, a w [module 2.2](../02-przewijanie/02-wirtualizacja-2d.md) zobaczysz rozszerzenie tego pomysłu na dwie osie (`TwoDimensionalViewport` i `TableView`), gdzie wirtualizacja ucina zarówno niewidoczne wiersze, jak i niewidoczne kolumny.

## 4. Gdzie wchodzi każdy moduł tej części

Każdy dział tej części dotyczy innego poziomu potoku klatki. Im niżej schodzisz, tym więcej kodu piszesz i utrzymujesz we własnym zakresie, dlatego wybieraj najpłytszy poziom, który rozwiązuje problem:

| Dział i moduły | Etap potoku | Po co schodzisz na ten poziom |
|---|---|---|
| **1. Animacje i fizyka** ([1.1](../01-animacje/01-animacje.md), [1.2](../01-animacje/02-przejscia-i-fizyka.md)) | Animacje + `build` / `compositing` | Płynna zmiana stanu w czasie, przejścia tras w `go_router`, symulacje fizyczne i reakcja na gesty, z poszanowaniem ustawienia „Ogranicz ruch” |
| **2. Przewijanie i wirtualizacja** ([2.1](../02-przewijanie/01-slivery.md), [2.2](../02-przewijanie/02-wirtualizacja-2d.md)) | `layout` (slivery i 2D) | Mieszanie list, siatek i przyklejanych nagłówków w jednym przewijaniu; duże tabele z wirtualizacją w dwóch osiach |
| **3. Własne rysowanie i układ** ([3.1](../03-rysowanie/01-custom-painter.md), [3.2](../03-rysowanie/02-shadery.md), [3.3](../03-rysowanie/03-render-object.md)) | `paint`, GPU, `layout` + `hitTest` | Wykresy i płótna przez `CustomPainter`, efekty pikselowe w shaderach GLSL, własny `RenderObject` z obsługą RTL |
| **4. Dostępność** ([4.1](../04-dostepnosc/01-dostepnosc.md)) | `semantics` + fokus | Udostępnienie własnych widgetów i płócien klawiaturze oraz czytnikom ekranu |
| **5. Projekt końcowy** ([5.1](../05-projekt/01-edytor-diagramow.md)) | Cały potok | Osobna aplikacja — wielojęzyczny, ostylowywalny edytor diagramów na macOS i w Chrome |

Zasady całego tutorialu pozostają bez zmian:
- **Platformy:** wszystkie przykłady działają na **macOS** i w **Google Chrome**.
- **Języki:** żaden tekst nie trafia na sztywno do kodu. Każda etykieta — w tym komunikaty `Semantics` — pochodzi z plików ARB (`pl`, `en`, `ar`), dzięki czemu w każdym przykładzie możemy sprawdzić układ od prawej do lewej (RTL).
- **Motyw:** żadne kolory, grubości linii ani czasy animacji nie są wpisane na sztywno w widgetach — pochodzą z `ColorScheme`, `TextTheme` lub własnych rozszerzeń `ThemeExtension`.
- **Stan:** stan aplikacji trzymamy w Riverpodzie 3; `setState` zostawiamy wyłącznie dla lokalnego stanu widgetu (np. `AnimationController` czy chwilowego stanu przeciągania).

## Ćwiczenia

### Ćwiczenie 1: Wybór właściwej warstwy

Dla każdego z poniższych zadań wskaż, czy wystarczy gotowy widget / animacja niejawna, `CustomPainter`, `FragmentProgram`, czy własny `RenderObject` — i uzasadnij w jednym zdaniu:

1. Karta, która po najechaniu myszą płynnie zmienia kolor tła i zaokrąglenie narożników.
2. Wykres liniowy z siatką pomocniczą, reagujący na najechanie wskaźnikiem na punkt danych.
3. Niestandardowy kontener, który układa etykiety w wierszach, ale ostatni element zawsze wyrównuje do przeciwnej krawędzi (z obsługą RTL) i skraca przedostatni, gdy brakuje miejsca.
4. Animowane tło z miękkim szumem proceduralnym liczonym na każdym pikselu.

<details><summary>Odpowiedź</summary>

1. **Animacja niejawna (`AnimatedContainer` + `MouseRegion`)** — układ jest standardowy, zmieniają się tylko właściwości dekoracji.
2. **`CustomPainter`** — układ prostokątnego obszaru jest znany z góry, niestandardowe jest samo rysowanie na `Canvas` i przeliczenie pozycji kursora na najbliższy punkt.
3. **Własny `RenderObject` (`MultiChildRenderObjectWidget`)** — decyzja o rozmiarze jednego dziecka zależy od zmierzonego rozmiaru pozostałych dzieci, więc trzeba ingerować w fazę `layout`.
4. **Shader `FragmentProgram`** — obliczanie koloru dla każdego piksela z osobna na CPU byłoby za wolne; karta graficzna robi to równolegle dla wszystkich pikseli.

</details>

### Ćwiczenie 2: Kolejność faz klatki

Wyobraź sobie, że `CustomPainter` dostaje `AnimationController` jako argument `repaint: controller` w konstruktorze `super(repaint: controller)`, a sam widget `CustomPaint` jest oznaczony `const` albo nie przebudowuje się na każdym tyknięciu. Które fazy potoku klatki wykonają się podczas animacji, a które zostaną pominięte?

<details><summary>Odpowiedź</summary>

Wykonają się: **1. Animacje** (tyknięcie `Ticker`a), **4. Paint** (bo `RenderCustomPaint` nasłuchuje obiektu `repaint` i wywołuje `markNeedsPaint`) oraz **5. Compositing** (wysłanie nowej sceny do silnika graficznego). Pominięte zostaną **2. Build** (żaden `Element` nie jest brudny) oraz **3. Layout** (rozmiar płótna się nie zmienił).

</details>

## Ściągawka

| Pojęcie / klasa | Rola w potoku klatki |
|---|---|
| `Widget` | Niezmienny opis konfiguracji; tani do ponownego tworzenia przy każdym `build` |
| `Element` (`BuildContext`) | Żywy węzeł drzewa; przechowuje `State`, łączy `Widget` z `RenderObject` |
| `RenderObject` | Obiekt odpowiedzialny za `layout`, `paint`, `hitTest` i `semantics` |
| `RenderBox` | Protokół pudełkowy: `BoxConstraints` w dół, `Size` w górę |
| `RenderSliver` | Protokół przewijania: `SliverConstraints` w dół, `SliverGeometry` w górę |
| `markNeedsLayout` / `markNeedsPaint` | Zgłoszenie do `PipelineOwner`, od której fazy trzeba odświeżyć dany węzeł |
| `CustomPainter` | Własne rysowanie w fazie `paint` bez pisania własnego `RenderObject` |
| `FragmentProgram` | Program GLSL kompilowany przy budowaniu przez `impellerc` i uruchamiany na GPU w fazie rysowania |
| `Semantics` | Opis struktury, ról i etykiet dla czytników ekranu oraz testów dostępności |

## Podsumowanie

1. Flutter utrzymuje trzy drzewa: niezmienne `Widget`, trwałe `Element` (cykl życia i `BuildContext`) oraz `RenderObject` (geometria, rysowanie i trafienia).
2. Każda klatka przechodzi przez stały potok: animacje → `build` → `layout` → `paint` → `compositing` → `semantics`.
3. Zwykłe widgety używają protokołu `RenderBox`, a przewijalne wycinki — protokołu `RenderSliver`, który buduje tylko widoczną część zawartości.
4. Schodź tylko tak nisko, jak wymaga problem: od gotowych animacji, przez `CustomPainter` i shadery, aż po własny `RenderObject`.
5. W [module 0.2](02-projekt.md) utworzysz projekt ćwiczeniowy `interfejs` z trzema językami (w tym arabskim RTL) i motywem jasnym oraz ciemnym.

<!-- nawigacja -->

---

**Poprzednia część:** [5. Flutter w przeglądarce](../../05-web/04-projekt/01-tablica-w-przegladarce.md) · **Następny moduł:** [0.2 Projekt interfejs](02-projekt.md) · [Spis treści](../../README.md#część-6-zaawansowany-interfejs)
