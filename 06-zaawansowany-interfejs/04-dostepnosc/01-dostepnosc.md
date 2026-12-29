---
id: "4.1"
title: "Dostępność i Semantics"
difficulty: "intermediate"
section: "04-dostepnosc"
prerequisites:
  - "CustomPainter: rysowanie na płótnie"
  - "Własny RenderObject"
---

# 4.1 Dostępność i `Semantics`

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [CustomPainter: rysowanie na płótnie](../03-rysowanie/01-custom-painter.md); [Własny RenderObject](../03-rysowanie/03-render-object.md)
- **Cele nauki:**
  1. Opisać własny widget rysowany na `Canvas` za pomocą `Semantics` (rola, etykieta z ARB, bieżąca wartość oraz akcje `onIncrease` / `onDecrease`)
  2. Sterować kolejnością czytania (`OrdinalSortKey`), łączyć powiązane węzły (`MergeSemantics`) i ukrywać elementy dekoracyjne i powtórzone (`ExcludeSemantics`)
  3. Zapewnić pełną obsługę klawiaturą (`Focus`, `onKeyEvent`, strzałki, `Home`, `End`) z poszanowaniem kierunku RTL
  4. Weryfikować drzewo dostępności automatycznie: testami `matchesSemantics` w VM oraz przez protokół Chrome DevTools (`Accessibility.getFullAXTree`)

---

Gotowe widgety z `material_ui` — `FilledButton`, `Slider`, `TextField` — same zgłaszają swoje role, etykiety i akcje do drzewa dostępności. Kiedy jednak rysujesz własną kontrolkę na `Canvas` (`CustomPainter`) albo budujesz własny `RenderObject`, dla czytnika ekranu i nawigacji klawiaturą ona nie istnieje.

Tej luki nie widać podczas zwykłej pracy: suwak reaguje na mysz, wygląda jak inne i przechodzi testy, które klikają w piksele. Odkrywa ją dopiero osoba, która nie używa myszy albo nie widzi ekranu, i dla niej cała funkcja po prostu nie działa. Dopisywanie dostępności po fakcie bywa trudne, bo kontrolka musi mieć nazwane akcje i wartość, a tych często brakuje już w jej API.

Faza 6 potoku klatki (**`Semantics`**, [moduł 0.1](../00-start/01-w-pigulce.md#2-jak-to-działa-potok-pojedynczej-klatki)) zamienia drzewo `SemanticsNode` na natywne węzły dostępności (NSAccessibility na macOS oraz ukryte elementy ARIA w `<flt-semantics-host>` w Chrome). W tym module zbudujemy rysowany na `Canvas` suwak powiększenia, który obsłużysz myszą i klawiaturą i który opisuje się czytnikowi ekranu.

Drzewo semantyki to drugi opis tego samego ekranu, przeznaczony dla technologii wspomagających. Każdy węzeł ma etykietę (co to jest), wartość (w jakim jest stanie), rolę (np. suwak) i listę akcji, które czytnik może wywołać. Czytnik ekranu nie widzi pikseli, więc czego nie ma w tym drzewie, tego dla użytkownika nie ma.

## 1. Klucze tłumaczeń modułu 4.1

Etykiety `Semantics` to teksty, które słyszy użytkownik — tak samo jak napisy na ekranie pochodzą wyłącznie z plików ARB.

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "dostepnoscTytul": "Dostępność i Semantics",
  "@dostepnoscTytul": {
    "description": "Tytuł ekranu dostępności w module 4.1"
  },
  "dostepnoscEtykietaSuwaka": "Powiększenie płótna",
  "@dostepnoscEtykietaSuwaka": {
    "description": "Etykieta semantyczna własnego suwaka powiększenia"
  },
  "dostepnoscWartosc": "{procent}%",
  "@dostepnoscWartosc": {
    "description": "Aktualna wartość powiększenia w procentach",
    "placeholders": {
      "procent": {
        "type": "int"
      }
    }
  },
  "dostepnoscPodpowiedz": "Użyj klawiszy strzałek, Home lub End, aby zmienić powiększenie",
  "@dostepnoscPodpowiedz": {
    "description": "Instrukcja obsługi klawiaturą pod suwakiem"
  },
  "dostepnoscZakres": "Zakres",
  "@dostepnoscZakres": {
    "description": "Nazwa wiersza z zakresem suwaka"
  },
  "dostepnoscOdDo": "od {min}% do {max}%",
  "@dostepnoscOdDo": {
    "description": "Najmniejsza i największa wartość suwaka w procentach",
    "placeholders": {
      "min": {
        "type": "int"
      },
      "max": {
        "type": "int"
      }
    }
  },
  "dostepnoscResetuj": "Przywróć 100%",
  "@dostepnoscResetuj": {
    "description": "Przycisk resetujący powiększenie do 100%"
  }
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "dostepnoscTytul": "Accessibility and Semantics",
  "dostepnoscEtykietaSuwaka": "Canvas zoom",
  "dostepnoscWartosc": "{procent}%",
  "dostepnoscPodpowiedz": "Use arrow keys, Home, or End to adjust zoom",
  "dostepnoscZakres": "Range",
  "dostepnoscOdDo": "{min}% to {max}%",
  "dostepnoscResetuj": "Reset to 100%"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "dostepnoscTytul": "إمكانية الوصول و Semantics",
  "dostepnoscEtykietaSuwaka": "تكبير اللوحة",
  "dostepnoscWartosc": "{procent}%",
  "dostepnoscPodpowiedz": "استخدم مفاتيح الأسهم أو Home أو End لتغيير التكبير",
  "dostepnoscZakres": "النطاق",
  "dostepnoscOdDo": "من {min}% إلى {max}%",
  "dostepnoscResetuj": "إعادة إلى 100%"
```

```console
$ flutter gen-l10n
```

## 2. `Semantics`, `MergeSemantics`, `ExcludeSemantics` i kolejność czytania

W `lib/m4_1/suwak_dostepny.dart` stosujemy cztery główne mechanizmy drzewa semantyki:
1. **`ExcludeSemantics`** — ukrywa przed czytnikiem wiersz nad suwakiem: dekoracyjną ikonę lupy, napis „Powiększenie płótna” i wartość „100%”. Etykietę i wartość zgłasza już sam suwak, więc bez tego czytnik podałby je dwa razy.
2. **`MergeSemantics`** — scala napis „Zakres” i wartość „od 50% do 200%” w jeden komunikat.
3. **`OrdinalSortKey(1)`, `(2)`, `(3)`** — jawnie wyznacza kolejność przechodzenia między grupami, niezależnie od kolejności malowania na ekranie.
4. **`Semantics(slider: true, ...)`** w `DostepnySuwak` — nadaje płótnu `CustomPaint` pełną semantykę suwaka: `label` z ARB, `value`, `increasedValue`, `decreasedValue` oraz wywołania zwrotne `onIncrease` i `onDecrease` (zwracające `null` na krańcach zakresu `50%` i `200%`).

Do tego `Focus(onFocusChange: ..., onKeyEvent: ...)` dodaje obsługę klawiszy strzałek (`ArrowLeft`/`ArrowRight` z uwzględnieniem `TextDirection.rtl`, `ArrowUp`/`ArrowDown`), `Home` i `End`, a malarz `_MalarzSuwaka` rysuje pierścień wokół uchwytu, gdy kontrolka ma fokus. Pierścień ma pełny kolor `primary`, bo WCAG wymaga dla wskaźnika fokusu kontrastu co najmniej 3:1 z tłem, a półprzezroczysta poświata go nie daje. Stała `_margines` jest wspólna dla malarza i `_ustawZPozycji`, dzięki czemu uchwyt trafia dokładnie pod kursor.

Suwak zgłasza nie tylko bieżącą wartość. `increasedValue` i `decreasedValue` mówią, co będzie po akcji, a czytnik może to ogłosić bez czekania na przebudowę. Obsługa klawiatury reaguje na `KeyDownEvent` i `KeyRepeatEvent` (przytrzymany klawisz), a dla pozostałych zdarzeń i klawiszy zwraca `KeyEventResult.ignored`, żeby mogły trafić wyżej, np. `Tab` do przejścia na następną kontrolkę. `_ustawZPozycji` przelicza współrzędną kursora na ułamek toru, w RTL go odwraca i zaokrągla wynik do wielokrotności kroku.

Fragment z konfiguracją `Semantics` i `Focus`:

```dart nocheck
    return Semantics(
      container: true,
      slider: true,
      focusable: true,
      focused: _maFokus,
      label: widget.etykieta,
      value: widget.formatWartosci(widget.wartosc),
      increasedValue: widget.formatWartosci(wieksza),
      decreasedValue: widget.formatWartosci(mniejsza),
      onIncrease: widget.wartosc < widget.max ? _zwieksz : null,
      onDecrease: widget.wartosc > widget.min ? _zmniejsz : null,
      child: Focus(
        onFocusChange: (f) => setState(() => _maFokus = f),
        onKeyEvent: _obsluzKlawisz,
        child: LayoutBuilder(
          builder: (context, ograniczenia) => GestureDetector(
            onTapDown: (z) =>
                _ustawZPozycji(z.localPosition.dx, ograniczenia.maxWidth),
            onHorizontalDragUpdate: (z) =>
                _ustawZPozycji(z.localPosition.dx, ograniczenia.maxWidth),
            child: SizedBox(
              height: 48,
              child: CustomPaint(
                painter: _MalarzSuwaka(
                  ulamek: ulamek,
                  maFokus: _maFokus,
                  kierunek: kierunek,
                  kolory: kolory,
                ),
              ),
            ),
          ),
        ),
      ),
    );
```

<details><summary>Pełny plik: <code>lib/m4_1/suwak_dostepny.dart</code> (310 linii)</summary>

```dart
// plik: lib/m4_1/suwak_dostepny.dart
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (const bool.fromEnvironment('SEMANTYKA')) {
    SemanticsBinding.instance.ensureSemantics();
  }
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranDostepnosci())),
  );
}

class EkranDostepnosci extends StatefulWidget {
  const EkranDostepnosci({super.key});

  @override
  State<EkranDostepnosci> createState() => _EkranDostepnosciState();
}

class _EkranDostepnosciState extends State<EkranDostepnosci> {
  int _procent = 100;

  static const _min = 50;
  static const _max = 200;
  static const _krok = 10;

  void _zmien(int nowy) => setState(() => _procent = nowy.clamp(_min, _max));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kolory = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.dostepnoscTytul)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  ExcludeSemantics(
                    child: Row(
                      children: [
                        Icon(Icons.zoom_in_outlined, color: kolory.primary),
                        const SizedBox(width: 8),
                        Text(
                          l10n.dostepnoscEtykietaSuwaka,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const Spacer(),
                        Text(
                          l10n.dostepnoscWartosc(_procent),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(color: kolory.primary),
                        ),
                      ],
                    ),
                  ),
                  Semantics(
                    sortKey: const OrdinalSortKey(1),
                    child: DostepnySuwak(
                      wartosc: _procent,
                      min: _min,
                      max: _max,
                      krok: _krok,
                      etykieta: l10n.dostepnoscEtykietaSuwaka,
                      formatWartosci: l10n.dostepnoscWartosc,
                      onChanged: _zmien,
                    ),
                  ),
                  Semantics(
                    sortKey: const OrdinalSortKey(2),
                    child: MergeSemantics(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(l10n.dostepnoscZakres),
                          Text(l10n.dostepnoscOdDo(_min, _max)),
                        ],
                      ),
                    ),
                  ),
                  Text(
                    l10n.dostepnoscPodpowiedz,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: kolory.onSurfaceVariant),
                  ),
                  Semantics(
                    sortKey: const OrdinalSortKey(3),
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: FilledButton.tonal(
                        onPressed: () => _zmien(100),
                        child: Text(l10n.dostepnoscResetuj),
                      ),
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

/// Własny suwak rysowany na Canvas z pełną obsługą klawiatury i Semantics.
class DostepnySuwak extends StatefulWidget {
  const DostepnySuwak({
    super.key,
    required this.wartosc,
    required this.min,
    required this.max,
    required this.krok,
    required this.etykieta,
    required this.formatWartosci,
    required this.onChanged,
  });

  final int wartosc;
  final int min;
  final int max;
  final int krok;
  final String etykieta;
  final String Function(int) formatWartosci;
  final ValueChanged<int> onChanged;

  @override
  State<DostepnySuwak> createState() => _DostepnySuwakState();
}

class _DostepnySuwakState extends State<DostepnySuwak> {
  /// Odstęp toru od krawędzi, wspólny dla malarza i obsługi myszy.
  static const _margines = 14.0;

  bool _maFokus = false;

  void _zwieksz() => widget.onChanged(
    (widget.wartosc + widget.krok).clamp(widget.min, widget.max),
  );

  void _zmniejsz() => widget.onChanged(
    (widget.wartosc - widget.krok).clamp(widget.min, widget.max),
  );

  KeyEventResult _obsluzKlawisz(FocusNode node, KeyEvent zdarzenie) {
    if (zdarzenie is! KeyDownEvent && zdarzenie is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final klawisz = zdarzenie.logicalKey;
    if (klawisz == LogicalKeyboardKey.arrowRight) {
      rtl ? _zmniejsz() : _zwieksz();
      return KeyEventResult.handled;
    }
    if (klawisz == LogicalKeyboardKey.arrowLeft) {
      rtl ? _zwieksz() : _zmniejsz();
      return KeyEventResult.handled;
    }
    if (klawisz == LogicalKeyboardKey.arrowUp) {
      _zwieksz();
      return KeyEventResult.handled;
    }
    if (klawisz == LogicalKeyboardKey.arrowDown) {
      _zmniejsz();
      return KeyEventResult.handled;
    }
    if (klawisz == LogicalKeyboardKey.home) {
      widget.onChanged(widget.min);
      return KeyEventResult.handled;
    }
    if (klawisz == LogicalKeyboardKey.end) {
      widget.onChanged(widget.max);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _ustawZPozycji(double dx, double szerokosc) {
    final dlugosc = szerokosc - 2 * _margines;
    final ulamek = ((dx - _margines) / dlugosc).clamp(0.0, 1.0);
    final kierunkowy = Directionality.of(context) == TextDirection.rtl
        ? 1.0 - ulamek
        : ulamek;
    final surowa = widget.min + kierunkowy * (widget.max - widget.min);
    final zaokraglona = (surowa / widget.krok).round() * widget.krok;
    widget.onChanged(zaokraglona.clamp(widget.min, widget.max));
  }

  @override
  Widget build(BuildContext context) {
    final kolory = Theme.of(context).colorScheme;
    final kierunek = Directionality.of(context);
    final ulamek = (widget.wartosc - widget.min) / (widget.max - widget.min);
    final wieksza = (widget.wartosc + widget.krok).clamp(
      widget.min,
      widget.max,
    );
    final mniejsza = (widget.wartosc - widget.krok).clamp(
      widget.min,
      widget.max,
    );

    return Semantics(
      container: true,
      slider: true,
      focusable: true,
      focused: _maFokus,
      label: widget.etykieta,
      value: widget.formatWartosci(widget.wartosc),
      increasedValue: widget.formatWartosci(wieksza),
      decreasedValue: widget.formatWartosci(mniejsza),
      onIncrease: widget.wartosc < widget.max ? _zwieksz : null,
      onDecrease: widget.wartosc > widget.min ? _zmniejsz : null,
      child: Focus(
        onFocusChange: (f) => setState(() => _maFokus = f),
        onKeyEvent: _obsluzKlawisz,
        child: LayoutBuilder(
          builder: (context, ograniczenia) => GestureDetector(
            onTapDown: (z) =>
                _ustawZPozycji(z.localPosition.dx, ograniczenia.maxWidth),
            onHorizontalDragUpdate: (z) =>
                _ustawZPozycji(z.localPosition.dx, ograniczenia.maxWidth),
            child: SizedBox(
              height: 48,
              child: CustomPaint(
                painter: _MalarzSuwaka(
                  ulamek: ulamek,
                  maFokus: _maFokus,
                  kierunek: kierunek,
                  kolory: kolory,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MalarzSuwaka extends CustomPainter {
  const _MalarzSuwaka({
    required this.ulamek,
    required this.maFokus,
    required this.kierunek,
    required this.kolory,
  });

  final double ulamek;
  final bool maFokus;
  final TextDirection kierunek;
  final ColorScheme kolory;

  @override
  void paint(Canvas canvas, Size size) {
    const margines = _DostepnySuwakState._margines;
    final y = size.height / 2;
    final dlugosc = size.width - 2 * margines;
    final pozycja = kierunek == TextDirection.ltr
        ? margines + ulamek * dlugosc
        : size.width - margines - ulamek * dlugosc;

    final tor = Paint()
      ..color = kolory.surfaceContainerHighest
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(margines, y), Offset(size.width - margines, y), tor);

    final aktywny = Paint()
      ..color = kolory.primary
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    final poczatek = kierunek == TextDirection.ltr
        ? margines
        : size.width - margines;
    canvas.drawLine(Offset(poczatek, y), Offset(pozycja, y), aktywny);

    if (maFokus) {
      canvas.drawCircle(
        Offset(pozycja, y),
        16,
        Paint()
          ..color = kolory.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    canvas.drawCircle(Offset(pozycja, y), 10, Paint()..color = kolory.primary);
  }

  @override
  bool shouldRepaint(covariant _MalarzSuwaka oldDelegate) =>
      oldDelegate.ulamek != ulamek ||
      oldDelegate.maFokus != maFokus ||
      oldDelegate.kierunek != kierunek ||
      oldDelegate.kolory != kolory;
}
```

</details>

> **Pułapka:** bez `container: true` w `Semantics(...)` Flutter może scalić węzeł własnej kontrolki z sąsiednim tekstem (np. podpowiedzią pod suwakiem) w jeden węzeł semantyczny z wieloliniową etykietą. Dodawaj `container: true` na własnych interaktywnych kontrolkach.

Widok suwaka po polsku (z aktywnym fokusem z klawiatury `Tab`) i po angielsku w ciemnym motywie:

![Dostępny suwak na Canvas po polsku z pierścieniem fokusu](img/m4_1_suwak_pl.png)

![Dostępny suwak na Canvas po angielsku w ciemnym motywie](img/m4_1_suwak_en.png)

## 3. Weryfikacja drzewa dostępności: testy `Semantics` i Chrome DevTools

Dostępność da się weryfikować automatycznie na dwa sposoby:

1. **Testy widgetów z `tester.ensureSemantics()` i `matchesSemantics`** — działają w maszynie wirtualnej na macOS i w CI. `tester.ensureSemantics()` włącza fazę 6 potoku klatki w teście (pamiętaj o `uchwyt.dispose()` w `try ... finally` jeszcze przed końcem ciała testu, bo `WidgetTester` sprawdza zwolnienie uchwytu przed uruchomieniem `addTearDown`), a `matchesSemantics(...)` sprawdza rolę, flagi, etykiety i dostępne akcje.
2. **Protokół Chrome DevTools (`Accessibility.getFullAXTree`)** — po uruchomieniu aplikacji webowej z `--dart-define=SEMANTYKA=true` (co wywołuje `SemanticsBinding.instance.ensureSemantics()`) Chrome buduje pełne drzewo dostępności ARIA, w którym nasz suwak pojawia się z rolą `slider`, etykietą „Powiększenie płótna” i bieżącą wartością „100%”. To samo drzewo obejrzysz bez pisania skryptu w Chrome DevTools: w panelu **Elements**, na karcie **Accessibility**, włącz widok pełnego drzewa dostępności.

> **Niesprawdzone:** odsłuch działania czytnika ekranu **VoiceOver** na macOS nie był testowany w tej części. Weryfikacja na macOS opiera się na testach `Semantics` (`tester.ensureSemantics()` + `matchesSemantics`). Testy sprawdzają, co aplikacja zgłasza, a nie, czy da się z niej wygodnie korzystać. Przed wydaniem przejdź główne ścieżki z włączonym czytnikiem.

Testy w `test/m4_1/dostepnosc_test.dart`:

```dart
// plik: test/m4_1/dostepnosc_test.dart
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interfejs/m4_1/suwak_dostepny.dart';
import 'package:interfejs/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'suwak udostępnia rolę slider, etykietę z ARB i akcje Semantics',
    (tester) async {
      final uchwyt = tester.ensureSemantics();
      tester.platformDispatcher.localesTestValue = const [Locale('pl')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);

      try {
        await tester.pumpWidget(
          const ProviderScope(
            child: AplikacjaPrzykladu(ekran: EkranDostepnosci()),
          ),
        );

        final wezel = tester.getSemantics(find.byType(DostepnySuwak));
        expect(
          wezel,
          matchesSemantics(
            isSlider: true,
            isFocusable: true,
            hasIncreaseAction: true,
            hasDecreaseAction: true,
            label: 'Powiększenie płótna',
            value: '100%',
            increasedValue: '110%',
            decreasedValue: '90%',
          ),
        );
        // Wiersz nad suwakiem powtarza etykietę, więc jest ukryty.
        expect(
          find.bySemanticsLabel(RegExp('Powiększenie płótna')),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Zakres\nod 50% do 200%'), findsOneWidget);
      } finally {
        uchwyt.dispose();
      }
    },
  );

  testWidgets('klawisze strzałek, Home i End sterują suwakiem', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranDostepnosci())),
    );

    await _ustawFokus(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.text('110%'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pump();
    expect(find.text('200%'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    expect(find.text('50%'), findsOneWidget);
  });

  testWidgets('w układzie RTL strzałki w bok działają odwrotnie', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('ar')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranDostepnosci())),
    );
    await _ustawFokus(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(find.text('110%'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.text('100%'), findsOneWidget);
  });
}

Future<void> _ustawFokus(WidgetTester tester) async {
  Focus.of(
    tester.element(
      find.descendant(
        of: find.byType(DostepnySuwak),
        matching: find.byType(LayoutBuilder),
      ),
    ),
  ).requestFocus();
  await tester.pump();
}
```

`matchesSemantics` porównuje węzeł ściśle: flagi i akcje, których nie wymienisz, muszą być wyłączone. Dzięki temu test zauważy także coś, co przybyło, np. rolę przycisku na suwaku. Usunięcie `container: true` zmienia węzeł i od razu daje błąd, a asercja z `\n` w etykiecie pilnuje `MergeSemantics`, bo bez niego taki scalony węzeł nie powstaje. W testach klawiatury `Focus.of(...).requestFocus()` z funkcji `_ustawFokus` jest konieczne: `sendKeyEvent` wysyła klawisz do kontrolki z fokusem, więc bez niego suwak nie zareaguje. `Focus.of` szuka w górę od podanego elementu, dlatego bierzemy element `LayoutBuilder`, który leży pod `Focus` suwaka.

Po `matchesSemantics` etykiety szukamy wyrażeniem regularnym, nie napisem. Napis wymaga identycznej etykiety, a po usunięciu `ExcludeSemantics` powtórzony tekst trafia do węzła z dłuższą etykietą, więc szukanie po napisie nadal znalazłoby jeden węzeł. `RegExp` dopasowuje także fragment etykiety, znajduje wtedy dwa węzły i test pada.

Test klawiatury po angielsku nie zauważy, że strzałki przestały się odwracać, bo w układzie od lewej do prawej nie mają czego odwracać. Pilnuje tego trzeci test, z lokalizacją `ar`: strzałka w lewo ma tam zwiększać wartość, a w prawo zmniejszać.

```console
$ flutter analyze
No issues found!
$ flutter test -j 2 test/m4_1/dostepnosc_test.dart
00:00 +3: All tests passed!
```

## Ćwiczenia

### Ćwiczenie 1: Dlaczego `onIncrease` przyjmuje `null` na maksimum?

W `DostepnySuwak` piszemy `onIncrease: widget.wartosc < widget.max ? _zwieksz : null`. Co się zmienia w drzewie `Semantics` przy `wartosc == 200`, gdy zamiast `null` zawsze przekazywalibyśmy `_zwieksz`?

<details><summary>Odpowiedź</summary>

Gdy `onIncrease` jest różne od `null`, węzeł semantyczny nadal zgłasza flagę `SemanticsAction.increase`, więc czytnik ekranu informuje użytkownika, że wartość można dalej zwiększać, mimo że akcja nic nie robi. Przekazanie `null` na krańcu zakresu usuwa akcję zwiększania z drzewa dostępności.

</details>

### Ćwiczenie 2: Kolejność `OrdinalSortKey` w różnych poddrzewach

Jeśli dwa widgety z `OrdinalSortKey(1)` i `OrdinalSortKey(2)` leżą w różnych gałęziach ekranu i nie mają wspólnego kontenera semantycznego, jak zagwarantować, że sortowanie obejmie je razem?

<details><summary>Odpowiedź</summary>

`OrdinalSortKey` sortuje rodzeństwo w obrębie najbliższego wspólnego węzła `Semantics(explicitChildNodes: true)` (lub jednego wspólnego rodzica semantycznego). Jeśli chcesz kontrolować kolejność w całej karcie, umieść wszystkie sortowane węzły bezpośrednio w tej samej grupie semantycznej z tym samym typem `OrdinalSortKey`.

</details>

## Ściągawka

| Narzędzie / klasa | Zastosowanie |
|---|---|
| `Semantics(slider: true, label:, value:, onIncrease:, onDecrease:)` | Nadanie roli, etykiet i akcji własnej kontrolce rysowanej na `Canvas` |
| `MergeSemantics` | Scalenie etykiety i wartości w jeden komunikat dla czytnika |
| `ExcludeSemantics` | Ukrycie przed czytnikiem ozdobnych ikon i tekstu, który powtarza opis kontrolki |
| `OrdinalSortKey(n)` | Jawna kolejność przechodzenia elementów w drzewie dostępności |
| `Focus(onKeyEvent: ..., onFocusChange: ...)` | Obsługa klawiatury i wizualny wskaźnik fokusu |
| `tester.ensureSemantics()` + `matchesSemantics(...)` | Automatyczna weryfikacja drzewa `Semantics` w testach widgetów |
| `SemanticsBinding.instance.ensureSemantics()` | Włączenie warstwy ARIA w przeglądarce od startu aplikacji |

## Podsumowanie

1. Każda własna kontrolka rysowana na `Canvas` wymaga jawnego `Semantics` z etykietami z ARB oraz `Focus` do obsługi klawiatury.
2. `MergeSemantics`, `ExcludeSemantics` i `OrdinalSortKey` utrzymują drzewo dostępności czytelne i logiczne.
3. Drzewo dostępności weryfikujesz automatycznie testami `matchesSemantics` oraz przez protokół Chrome DevTools (`Accessibility.getFullAXTree`).
4. W [module 5.1](../05-projekt/01-edytor-diagramow.md) połączysz tematy z działów 1–4 w osobnym projekcie: wielojęzycznym, ostylowywalnym edytorze diagramów.

<!-- nawigacja -->

---

**Poprzedni moduł:** [3.3 Własny RenderObject](../03-rysowanie/03-render-object.md) · **Następny moduł:** [5.1 Projekt: edytor diagramów](../05-projekt/01-edytor-diagramow.md) · [Spis treści](../../README.md#część-6-zaawansowany-interfejs)
