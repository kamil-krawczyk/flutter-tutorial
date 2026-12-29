---
id: "3.1"
title: "CustomPainter: rysowanie na płótnie"
difficulty: "intermediate"
section: "03-rysowanie"
prerequisites:
  - "Trzy drzewa i potok klatki w pigułce"
  - "Tokeny projektowe"
---

# 3.1 `CustomPainter`: rysowanie na płótnie

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Trzy drzewa i potok klatki w pigułce](../00-start/01-w-pigulce.md); z [części 3](../../README.md#część-3-języki-i-motywy) moduł [Tokeny projektowe](../../03-jezyki-i-motywy/02-motywy/02-tokeny.md) oraz [Testy golden](../../03-jezyki-i-motywy/02-motywy/07-golden.md)
- **Cele nauki:**
  1. Rysować własną grafikę wektorową (`Path`, `Paint`, `LinearGradient`, `Canvas`) wewnątrz `CustomPainter` z kolorami i grubościami pobieranymi z motywu
  2. Poprawnie implementować `shouldRepaint` oraz izolować kosztowne płótno za pomocą `RepaintBoundary`
  3. Obsługiwać trafienia wskaźnikiem (myszą i kliknięciem) na podstawie współrzędnych płótna
  4. Zabezpieczać wygląd własnego rysowania testem golden (`matchesGoldenFile`)

---

Gdy potrzebujesz wykresu, schematu, osi czasu albo podglądu edytora, składanie go z dziesiątek `Positioned` i `Container` jest wolne i niewygodne. `CustomPaint` wchodzi bezpośrednio w fazę **`paint`** potoku klatki i oddaje ci obiekt `Canvas`, czyli to samo niskopoziomowe API rysujące, z którego korzystają wbudowane widgety Fluttera.

Płótno daje pełną swobodę i zabiera to, co widgety robią same. `Text` bierze kolor z motywu, zna kierunek pisma i ma opis dla czytnika ekranu, a przycisk wie, że ktoś trzyma nad nim kursor. Na `Canvas` jest tylko to, co narysujesz: linia nie reaguje na mysz, punkt nie ma etykiety, a wpisany na sztywno kolor zostaje taki sam po przełączeniu na ciemny motyw. Tę pracę wykonujesz samodzielnie i łatwiej zaplanować ją od razu, niż dopisywać do gotowego rysunku.

W kodzie z `CustomPainter` często trafiają się dwa błędy: kolory i grubości linii wpisane na sztywno (`Colors.blue`, `strokeWidth = 3`) oraz `shouldRepaint`, które zawsze zwraca `true`, przez co płótno rysuje się od nowa przy każdej przebudowie rodzica. W tym module pokażemy, jak połączyć `CustomPainter` z `ThemeExtension`, trafieniami myszą i testem golden.

## 1. Klucze tłumaczeń modułu 3.1

Dopisz klucze z prefiksem `plotno` do wszystkich trzech plików ARB.

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "plotnoTytul": "Wykres na Canvas",
  "@plotnoTytul": {
    "description": "Tytuł ekranu CustomPainter w module 3.1"
  },
  "plotnoWybranyPunkt": "Punkt {indeks}: {wartosc} ms",
  "@plotnoWybranyPunkt": {
    "description": "Etykieta wybranego punktu na wykresie",
    "placeholders": {
      "indeks": {
        "type": "int"
      },
      "wartosc": {
        "type": "int"
      }
    }
  },
  "plotnoBrakWyboru": "Najedź na punkt wykresu lub kliknij go",
  "@plotnoBrakWyboru": {
    "description": "Podpowiedź wyświetlana przed wskazaniem punktu na wykresie"
  }
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "plotnoTytul": "Canvas chart",
  "plotnoWybranyPunkt": "Point {indeks}: {wartosc} ms",
  "plotnoBrakWyboru": "Hover or click a chart point"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "plotnoTytul": "مخطط على Canvas",
  "plotnoWybranyPunkt": "النقطة {indeks}: {wartosc} مللي ثانية",
  "plotnoBrakWyboru": "مرر المؤشر أو انقر على نقطة في المخطط"
```

```console
$ flutter gen-l10n
```

## 2. Tokeny stylu wykresu w `ThemeExtension`

Zamiast przekazywać do `MalarzWykresu` siedem luźnych parametrów albo korzystać z `Colors.*`, zamykamy wszystkie kolory i wymiary wykresu w rozszerzeniu `StylWykresu` (`lib/m3_1/styl_wykresu.dart`). Fabryka `StylWykresu.zPalety(ColorScheme)` wylicza domyślny zestaw barw z aktywnego motywu (jasnego lub ciemnego), więc wykres od razu reaguje na zmianę motywu.

<details><summary>Pełny plik: <code>lib/m3_1/styl_wykresu.dart</code> (78 linii)</summary>

```dart
// plik: lib/m3_1/styl_wykresu.dart
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// Kolory i wymiary wykresu zdefiniowane jako rozszerzenie motywu.
@immutable
class StylWykresu extends ThemeExtension<StylWykresu> {
  const StylWykresu({
    required this.kolorLinii,
    required this.kolorWypelnienia,
    required this.kolorSiatki,
    required this.kolorPunktu,
    required this.kolorWybranego,
    required this.gruboscLinii,
    required this.promienPunktu,
  });

  factory StylWykresu.zPalety(ColorScheme kolory) => StylWykresu(
    kolorLinii: kolory.primary,
    kolorWypelnienia: kolory.primary.withValues(alpha: 0.18),
    kolorSiatki: kolory.outlineVariant,
    kolorPunktu: kolory.primary,
    kolorWybranego: kolory.tertiary,
    gruboscLinii: 3.0,
    promienPunktu: 6.0,
  );

  final Color kolorLinii;
  final Color kolorWypelnienia;
  final Color kolorSiatki;
  final Color kolorPunktu;
  final Color kolorWybranego;
  final double gruboscLinii;
  final double promienPunktu;

  @override
  StylWykresu copyWith({
    Color? kolorLinii,
    Color? kolorWypelnienia,
    Color? kolorSiatki,
    Color? kolorPunktu,
    Color? kolorWybranego,
    double? gruboscLinii,
    double? promienPunktu,
  }) => StylWykresu(
    kolorLinii: kolorLinii ?? this.kolorLinii,
    kolorWypelnienia: kolorWypelnienia ?? this.kolorWypelnienia,
    kolorSiatki: kolorSiatki ?? this.kolorSiatki,
    kolorPunktu: kolorPunktu ?? this.kolorPunktu,
    kolorWybranego: kolorWybranego ?? this.kolorWybranego,
    gruboscLinii: gruboscLinii ?? this.gruboscLinii,
    promienPunktu: promienPunktu ?? this.promienPunktu,
  );

  @override
  StylWykresu lerp(StylWykresu? other, double t) {
    if (other == null) return this;
    return StylWykresu(
      kolorLinii: Color.lerp(kolorLinii, other.kolorLinii, t)!,
      kolorWypelnienia: Color.lerp(
        kolorWypelnienia,
        other.kolorWypelnienia,
        t,
      )!,
      kolorSiatki: Color.lerp(kolorSiatki, other.kolorSiatki, t)!,
      kolorPunktu: Color.lerp(kolorPunktu, other.kolorPunktu, t)!,
      kolorWybranego: Color.lerp(kolorWybranego, other.kolorWybranego, t)!,
      gruboscLinii: lerpDouble(gruboscLinii, other.gruboscLinii, t)!,
      promienPunktu: lerpDouble(promienPunktu, other.promienPunktu, t)!,
    );
  }
}

extension StylWykresuZMotywu on BuildContext {
  StylWykresu get stylWykresu =>
      Theme.of(this).extension<StylWykresu>() ??
      StylWykresu.zPalety(Theme.of(this).colorScheme);
}
```

</details>

Rozszerzenie ma ten sam szkielet co czasy animacji, ale dwie rzeczy są tu nowe. Po pierwsze, `zPalety` wyprowadza barwy z `ColorScheme`, a getter `stylWykresu` sięga po tę fabrykę, gdy motyw nie zarejestrował rozszerzenia. Dzięki temu ekran działa w każdej aplikacji, a kto chce innych kolorów, podaje własny obiekt w `ThemeData.extensions`. Po drugie, `lerp` miesza kolory przez `Color.lerp`, a wymiary przez `lerpDouble`, więc przy zmianie motywu wykres przechodzi płynnie razem z resztą interfejsu.

Klasa nie nadpisuje `==`, a bez zarejestrowanego rozszerzenia getter tworzy przy każdym wywołaniu nowy obiekt. Porównanie stylów w `shouldRepaint` zgłosi więc zmianę po każdej przebudowie ekranu. Tutaj to nie szkodzi, bo ekran przebudowuje się rzadko; przy częstych przebudowach zarejestruj jeden obiekt w motywie albo porównuj pola.

## 3. Jak to działa: `Canvas`, `shouldRepaint` i trafienia myszą

`CustomPainter` ma dwie obowiązkowe metody:
- `paint(Canvas canvas, Size size)` — rysuje po płótnie o rozmiarze `size` (punkt `(0, 0)` to lewy górny róg);
- `shouldRepaint(covariant MalarzWykresu oldDelegate)` — zwraca `true` **tylko wtedy**, gdy zmieniły się dane wejściowe wpływające na obraz (`wybrany`, `styl` lub `wartosci`). Jeśli zwróci `false`, sama przebudowa nie wywoła `paint`. Nie jest to jednak gwarancja: gdy na tej samej warstwie przerysowuje się coś innego, Flutter wywoła `paint` także dla twojego płótna. Przed tym chroni dopiero osobna warstwa, czyli `RepaintBoundary`.

W `lib/m3_1/wykres.dart` oddzielamy geometrię (`pozycjePunktow` i `znajdzPunkt`) od samego rysowania. Wzór w `pozycjePunktow` jest krótki. Od rozmiaru płótna odejmuje margines z obu stron, dzieli szerokość na równe odstępy między punktami, a wysokość skaluje tak, by największa wartość sięgnęła górnego marginesu. Oś `y` płótna rośnie w dół, dlatego wartość odejmuje się od dolnej krawędzi. Dzięki rozdzieleniu **ten sam wzór matematyczny** ustawia kółka na `Canvas` i wyznacza, który punkt trafił użytkownik podczas najechania myszą (`MouseRegion.onHover`) lub kliknięcia (`GestureDetector.onTapDown`). Samo `CustomPaint` owijamy w `RepaintBoundary`, aby zmiana tekstu nad wykresem nie wymuszała przerysowania wykresu (i odwrotnie).

Rysowanie na `Canvas` to lista poleceń wykonywanych w kolejności, a każde następne przykrywa poprzednie: najpierw siatka, potem wypełnienie pod wykresem, linia i na końcu punkty. `Path` opisuje kształt (`moveTo`, `lineTo`, `close`), a `Paint` mówi, jak go narysować: kolor, wypełnienie albo obrys (`style`), grubość, gradient jako `shader`. Ścieżka pola powstaje z kopii linii wykresu domkniętej wzdłuż dolnego marginesu.

Fragment metody `paint`:

```dart nocheck
    final sciezkaPola = Path.from(sciezkaLinii)
      ..lineTo(punkty.last.dx, size.height - _margines)
      ..lineTo(punkty.first.dx, size.height - _margines)
      ..close();

    final pedzelPola = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          styl.kolorWypelnienia,
          styl.kolorWypelnienia.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromLTWH(0, _margines, size.width, wysokosc));
    canvas.drawPath(sciezkaPola, pedzelPola);

    final pedzelLinii = Paint()
      ..color = styl.kolorLinii
      ..style = PaintingStyle.stroke
      ..strokeWidth = styl.gruboscLinii
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(sciezkaLinii, pedzelLinii);
```

> **Pułapka:** `CustomPaint` bez dziecka (`child == null`) ma domyślnie rozmiar `Size.zero`, chyba że podasz parametr `size` albo owiniesz go w `SizedBox.expand` / `LayoutBuilder`. Jeśli wykres nic nie rysuje, najpierw sprawdź, czy `size` w metodzie `paint` nie wynosi `Size(0.0, 0.0)`.

Czytnik ekranu nie zobaczy z tego wykresu nic poza etykietą nad nim. Jak opisać płótno przez `Semantics`, pokazuje [moduł 4.1](../04-dostepnosc/01-dostepnosc.md).

<details><summary>Pełny plik: <code>lib/m3_1/wykres.dart</code> (201 linii)</summary>

```dart
// plik: lib/m3_1/wykres.dart
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'styl_wykresu.dart';

void main() => runApp(
  const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranWykresu())),
);

class MalarzWykresu extends CustomPainter {
  const MalarzWykresu({
    required this.wartosci,
    required this.styl,
    this.wybrany,
  });

  final List<double> wartosci;
  final StylWykresu styl;
  final int? wybrany;

  static const double _margines = 24;

  /// Przelicza indeks punktu na współrzędne na płótnie o podanym [rozmiarze].
  List<Offset> pozycjePunktow(Size rozmiar) {
    if (wartosci.isEmpty) return const [];
    final szerokosc = math.max(1.0, rozmiar.width - 2 * _margines);
    final wysokosc = math.max(1.0, rozmiar.height - 2 * _margines);
    final maxWartosc = wartosci.reduce(math.max);
    final skalaY = maxWartosc <= 0 ? 1.0 : maxWartosc;
    final krokX = wartosci.length > 1 ? szerokosc / (wartosci.length - 1) : 0.0;

    return [
      for (var i = 0; i < wartosci.length; i++)
        Offset(
          _margines + i * krokX,
          rozmiar.height - _margines - (wartosci[i] / skalaY) * wysokosc,
        ),
    ];
  }

  /// Zwraca indeks najbliższego punktu w promieniu [prog], albo null.
  int? znajdzPunkt(Offset pozycja, Size rozmiar, {double prog = 24}) {
    final punkty = pozycjePunktow(rozmiar);
    int? najlepszy;
    var minDystans = prog;
    for (var i = 0; i < punkty.length; i++) {
      final d = (punkty[i] - pozycja).distance;
      if (d <= minDystans) {
        minDystans = d;
        najlepszy = i;
      }
    }
    return najlepszy;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final pedzelSiatki = Paint()
      ..color = styl.kolorSiatki
      ..strokeWidth = 1;
    const liniePoziome = 4;
    final wysokosc = size.height - 2 * _margines;
    for (var i = 0; i <= liniePoziome; i++) {
      final y = _margines + wysokosc * (i / liniePoziome);
      canvas.drawLine(
        Offset(_margines, y),
        Offset(size.width - _margines, y),
        pedzelSiatki,
      );
    }

    final punkty = pozycjePunktow(size);
    if (punkty.isEmpty) return;

    final sciezkaLinii = Path()..moveTo(punkty.first.dx, punkty.first.dy);
    for (var i = 1; i < punkty.length; i++) {
      sciezkaLinii.lineTo(punkty[i].dx, punkty[i].dy);
    }

    final sciezkaPola = Path.from(sciezkaLinii)
      ..lineTo(punkty.last.dx, size.height - _margines)
      ..lineTo(punkty.first.dx, size.height - _margines)
      ..close();

    final pedzelPola = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          styl.kolorWypelnienia,
          styl.kolorWypelnienia.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromLTWH(0, _margines, size.width, wysokosc));
    canvas.drawPath(sciezkaPola, pedzelPola);

    final pedzelLinii = Paint()
      ..color = styl.kolorLinii
      ..style = PaintingStyle.stroke
      ..strokeWidth = styl.gruboscLinii
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(sciezkaLinii, pedzelLinii);

    for (var i = 0; i < punkty.length; i++) {
      final aktywny = i == wybrany;
      final pedzelPunktu = Paint()
        ..color = aktywny ? styl.kolorWybranego : styl.kolorPunktu;
      canvas.drawCircle(
        punkty[i],
        aktywny ? styl.promienPunktu * 1.45 : styl.promienPunktu,
        pedzelPunktu,
      );
    }
  }

  @override
  bool shouldRepaint(covariant MalarzWykresu oldDelegate) =>
      oldDelegate.wybrany != wybrany ||
      oldDelegate.styl != styl ||
      !listEquals(oldDelegate.wartosci, wartosci);
}

class EkranWykresu extends StatefulWidget {
  const EkranWykresu({super.key});

  static const przykladoweWartosci = <double>[14, 22, 18, 31, 27, 42, 35, 29];

  @override
  State<EkranWykresu> createState() => _EkranWykresuState();
}

class _EkranWykresuState extends State<EkranWykresu> {
  int? _wybrany;

  void _obsluzWskaznik(Offset pozycja, Size rozmiar, StylWykresu styl) {
    final malarz = MalarzWykresu(
      wartosci: EkranWykresu.przykladoweWartosci,
      styl: styl,
      wybrany: _wybrany,
    );
    final trafiony = malarz.znajdzPunkt(pozycja, rozmiar);
    if (trafiony != _wybrany) setState(() => _wybrany = trafiony);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final styl = context.stylWykresu;
    final etykieta = _wybrany == null
        ? l10n.plotnoBrakWyboru
        : l10n.plotnoWybranyPunkt(
            _wybrany! + 1,
            EkranWykresu.przykladoweWartosci[_wybrany!].round(),
          );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.plotnoTytul)),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            Text(etykieta, style: Theme.of(context).textTheme.titleMedium),
            Expanded(
              child: Card(
                child: LayoutBuilder(
                  builder: (context, ograniczenia) {
                    final rozmiar = ograniczenia.biggest;
                    return MouseRegion(
                      onHover: (z) =>
                          _obsluzWskaznik(z.localPosition, rozmiar, styl),
                      child: GestureDetector(
                        onTapDown: (z) =>
                            _obsluzWskaznik(z.localPosition, rozmiar, styl),
                        child: RepaintBoundary(
                          child: CustomPaint(
                            size: rozmiar,
                            painter: MalarzWykresu(
                              wartosci: EkranWykresu.przykladoweWartosci,
                              styl: styl,
                              wybrany: _wybrany,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

</details>

Ekran łączy malarza z myszą. `LayoutBuilder` daje jeden `rozmiar`, który trafia i do `CustomPaint`, i do obsługi wskaźnika, więc rysowanie i trafienia liczą punkty w tym samym układzie współrzędnych. `_obsluzWskaznik` tworzy tymczasowy `MalarzWykresu` tylko po to, żeby skorzystać z jego geometrii; to zwykły, tani obiekt, który niczego nie rysuje. `znajdzPunkt` przyjmuje punkt odległy najwyżej o 24 px, bo trafienie w kółko o promieniu 6 byłoby męczące. Warunek `trafiony != _wybrany` ma znaczenie przy `onHover`, które przychodzi przy każdym ruchu myszy: bez niego ekran przebudowywałby się bez przerwy. Na ekranie dotykowym najechania nie ma, dlatego obsługujemy też `onTapDown`.

Widok wykresu po polsku w jasnym motywie i po angielsku w ciemnym:

![Wykres CustomPainter po polsku w jasnym motywie](img/m3_1_wykres.png)

![Wykres CustomPainter po angielsku w ciemnym motywie](img/m3_1_wykres_en.png)

## 4. Testy `shouldRepaint`, trafień i golden

Własne rysowanie na `Canvas` nie tworzy w drzewie osobnych widgetów dla linii ani punktów, więc `find.text` nie sprawdzi, czy wykres wygląda poprawnie. Dlatego w `test/m3_1/wykres_test.dart` łączymy trzy rodzaje testów:
1. test jednostkowy `shouldRepaint`,
2. test interakcji (`tester.tapAt` we współrzędne 6. punktu),
3. test golden (`matchesGoldenFile('goldeny/wykres_jasny.png')`), uruchamiany na macOS (`skip: !Platform.isMacOS`), który porównuje wyrenderowane piksele z wzorcem.

```dart
// plik: test/m3_1/wykres_test.dart
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interfejs/m3_1/styl_wykresu.dart';
import 'package:interfejs/m3_1/wykres.dart';
import 'package:interfejs/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test(
    'shouldRepaint zwraca false dla tych samych danych i true po zmianie',
    () {
      final styl = StylWykresu.zPalety(
        ColorScheme.fromSeed(seedColor: const Color(0xFF3F6FB5)),
      );
      final a = MalarzWykresu(wartosci: const [10, 20], styl: styl);
      final b = MalarzWykresu(wartosci: const [10, 20], styl: styl);
      final c = MalarzWykresu(wartosci: const [10, 20], styl: styl, wybrany: 1);

      expect(a.shouldRepaint(b), isFalse);
      expect(a.shouldRepaint(c), isTrue);
    },
  );

  testWidgets('kliknięcie punktu wykresu aktualizuje etykietę', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranWykresu())),
    );
    expect(find.text('Najedź na punkt wykresu lub kliknij go'), findsOneWidget);

    // Mierzymy samo płótno: Card jest od niego większa o margines.
    final plotno = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is MalarzWykresu,
    );
    final rozmiar = tester.getSize(plotno);
    final styl = StylWykresu.zPalety(
      ColorScheme.fromSeed(seedColor: const Color(0xFF3F6FB5)),
    );
    final punkt = MalarzWykresu(
      wartosci: EkranWykresu.przykladoweWartosci,
      styl: styl,
    ).pozycjePunktow(rozmiar)[5];

    await tester.tapAt(tester.getTopLeft(plotno) + punkt);
    await tester.pump();
    expect(find.text('Punkt 6: 42 ms'), findsOneWidget);
  });

  testWidgets('golden wykresu w jasnym motywie (macOS)', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranWykresu())),
    );
    await expectLater(
      find.byType(EkranWykresu),
      matchesGoldenFile('goldeny/wykres_jasny.png'),
    );
  }, skip: !Platform.isMacOS);
}
```

Pierwszy test działa, bo wszystkie trzy malarze dostają ten sam obiekt `styl`. Gdy każdy dostanie własne `StylWykresu.zPalety(...)`, `a.shouldRepaint(b)` zwróci `true` i asercja padnie. Drugi test nie zgaduje współrzędnych, tylko pyta o nie `pozycjePunktow`, więc przetrwa zmianę marginesu czy danych. Rozmiar i narożnik bierze z samego płótna: predykat wskazuje ten `CustomPaint`, którego `painter` to `MalarzWykresu`, niezależnie od tego, ile innych `CustomPaint` jest w drzewie. Otaczająca go `Card` się do tego nie nadaje, bo ma domyślny margines 4 px z każdej strony, więc punkt liczony od niej wypada kilka pikseli obok i kliknięcie trafia tylko dzięki progowi 24 px. Liczony od płótna trafia także przy progu 2 px.

Test z `shouldRepaint` i test kliknięcia działają na każdym systemie. Golden pilnuje tego, czego one nie widzą: kolorów, grubości linii i wypełnienia.

Pierwsze wygenerowanie wzorca i uruchomienie testów:

```console
$ flutter test --update-goldens -j 2 test/m3_1/wykres_test.dart
$ flutter test -j 2 test/m3_1/wykres_test.dart
00:00 +3: All tests passed!
```

## Ćwiczenia

### Ćwiczenie 1: Animacja w `CustomPainter` bez `setState`

Jak napędzić płynną animację w `CustomPainter` (np. rysowanie wykresu od lewej do prawej), nie wywołując `setState` w rodzicu w każdej klatce?

<details><summary>Odpowiedź</summary>

Przekaż `Animation<double>` (np. `AnimationController`) do konstruktora bazowego: `super(repaint: postep)`. `RenderCustomPaint` zasubskrybuje ten `Listenable` i przy każdym tyknięciu wywoła `markNeedsPaint()` bezpośrednio na obiekcie renderującym, z pominięciem faz `build` i `layout`.

</details>

### Ćwiczenie 2: `==` i `hashCode` w `StylWykresu`

W `shouldRepaint` porównujemy `oldDelegate.styl != styl`. Jeśli ktoś w motywie tworzy nowy obiekt `StylWykresu.zPalety(colorScheme)` przy każdym `build`, co się stanie bez nadpisania `operator ==` i `hashCode` w `StylWykresu`?

<details><summary>Odpowiedź</summary>

Domyślne porównanie w Darcie sprawdza tożsamość referencji (`identical`), więc dwie instancje o identycznych polach będą uznane za różne i `shouldRepaint` zawsze zwróci `true`. Dotyczy to też przykładu z tego modułu: `main` nie rejestruje `StylWykresu` w motywie, więc `context.stylWykresu` tworzy nowy obiekt przy każdej przebudowie. Gdy `StylWykresu` trzymasz jako stałą instancję w `ThemeData.extensions` (albo nadpiszesz `==` i `hashCode` po polach), porównanie działa poprawnie i unika zbędnych przerysowań.

</details>

## Ściągawka

| Klasa / metoda | Zastosowanie |
|---|---|
| `CustomPaint(painter: ..., foregroundPainter: ..., child: ...)` | Widget wpinający `CustomPainter` w fazę `paint` |
| `Canvas` (`drawLine`, `drawPath`, `drawCircle`, `drawRRect`) | Polecenia rysowania wektorowego |
| `Paint` (`color`, `style`, `strokeWidth`, `shader`) | Styl pędzla (wypełnienie, obrys, gradient, shader) |
| `shouldRepaint` | Decyzja, czy zmiana delegata wymaga ponownego wywołania `paint` |
| `super(repaint: listenable)` | Przerysowanie płótna na tyknięciu animacji bez `setState` |
| `RepaintBoundary` | Wydzielenie płótna na osobną warstwę kompozycji |
| `matchesGoldenFile(...)` | Test regresji wizualnej wyrenderowanego płótna |

## Podsumowanie

1. Kolory, grubości i promienie rysowane w `CustomPainter` pobieraj z motywu (`ThemeExtension` + `ColorScheme`), żeby płótno automatycznie wspierało jasny i ciemny motyw.
2. Wspólna geometria (`pozycjePunktow`) ułatwia precyzyjną obsługę najechania myszą i kliknięcia na płótnie.
3. Poprawne `shouldRepaint` i `RepaintBoundary` ograniczają pracę w fazie `paint` do zmian danych.
4. Testy golden weryfikują wygląd pikseli tam, gdzie zwykłe `Finder`y nie zaglądają.
5. W [module 3.2](02-shadery.md) zejdziesz jeszcze niżej — do własnych shaderów GLSL uruchamianych przez `FragmentProgram` na GPU.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.2 Wirtualizacja 2D: TableView i TwoDimensionalScrollView](../02-przewijanie/02-wirtualizacja-2d.md) · **Następny moduł:** [3.2 Shadery FragmentProgram](02-shadery.md) · [Spis treści](../../README.md#część-6-zaawansowany-interfejs)
