---
id: "5.1"
title: "Projekt: edytor diagramów"
difficulty: "advanced"
section: "05-projekt"
prerequisites:
  - "Animacje niejawne i jawne"
  - "CustomPainter: rysowanie na płótnie"
  - "Własny RenderObject"
  - "Dostępność i Semantics"
---

# 5.1 Projekt: edytor diagramów

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** wszystkie poprzednie moduły tej części, w szczególności [Animacje](../01-animacje/01-animacje.md), [CustomPainter](../03-rysowanie/01-custom-painter.md) i [Dostępność i Semantics](../04-dostepnosc/01-dostepnosc.md)
- **Cele nauki:**
  1. Zbudować samodzielną aplikację `diagramy` działającą na macOS i w Chrome
  2. Połączyć `CustomPainter` (siatka i krzywe Beziera z grotami), gesty przeciągania, animację zaznaczenia, Riverpod 3 i `ThemeExtension`
  3. Zapewnić pełną wielojęzyczność (`pl`, `en`, `ar` — w tym przełączanie w locie bez utraty tłumaczeń węzłów) oraz przełączanie motywu jasnego i ciemnego
  4. Udostępnić płótno klawiaturze (strzałki, `Delete`/`Backspace`) i drzewu `Semantics`, a całość pokryć testami

---

Projekt końcowy łączy tematy z działów 1–4. Zbudujesz osobny projekt `diagramy` — lekki edytor diagramów przepływu z węzłami i połączeniami Beziera, działający na **macOS** i w **Chrome**, z wymiennym stylem i trzema językami (`pl`, `en`, `ar`).

Każdy z tych mechanizmów działał dotąd osobno, na małym przykładzie. W edytorze muszą współpracować i to na stykach powstają błędy: klawisz działa na inny węzeł niż ten z fokusem, po zmianie języka etykiety na płótnie zostają po staremu, a usunięcie węzła zostawia połączenie prowadzące donikąd. Żaden z nich nie wynika z nieznajomości pojedynczego API, tylko z decyzji, gdzie trzymać stan i kto za co odpowiada: co należy do modelu, co do płótna, a co do widgetów leżących nad nim.

Wynikiem ma być aplikacja, w której węzły przeciągasz myszą albo przesuwasz strzałkami, dodajesz, łączysz i usuwasz, a wszystko działa w trzech językach i dwóch motywach.

Zanim otworzysz rozwiązania referencyjne, spróbuj zaprojektować architekturę według specyfikacji z sekcji 1 i wskazówek z sekcji 2.

## 1. Specyfikacja

Aplikacja `diagramy` ma spełniać następujące wymagania:

1. **Osobny projekt** dla `macos` i `web` z Riverpodem 3 (`flutter_riverpod`) i `intl` + `gen-l10n` (`pl`, `en`, `ar`).
2. **Stan diagramu w Riverpodzie 3:** lista węzłów (`id`, wielojęzyczna etykieta, pozycja `Offset`), lista połączeń (`odId`, `doId`), identyfikator wybranego węzła oraz akcje: dodaj węzeł, zaznacz, przesuń, połącz z następnym, usuń wybrany, przywróć układ.
3. **Ostylowanie przez `ThemeExtension<StylDiagramu>`:** żadnych kolorów ani rozmiarów wpisanych na sztywno na płótnie. Przełącznik motywu jasny/ciemny w pasku górnym natychmiast przelicza tło, siatkę, węzły i krawędzie.
4. **Wielojęzyczność w locie:** etykiety początkowych i nowo dodanych węzłów to typy modelu (`EtykietaWezla`), a nie zamrożone napisy — dzięki temu kliknięcie ikony tłumaczenia (`pl` → `en` → `ar`) od razu tłumaczy także istniejące węzły na płótnie.
5. **Płótno + gesty + animacja + dostępność:**
   - tło z siatką kropek i krzywe Beziera z grotami rysowane w dwóch `CustomPainter`, każdy we własnym `RepaintBoundary`;
   - przeciąganie węzłów myszą/gładzikiem (`onPanUpdate`) oraz przesuwanie klawiszami strzałek (`Focus.onKeyEvent`), zaznaczanie klawiszem `Enter` i usuwanie klawiszem `Delete`/`Backspace`; klawisze działają na węzeł z fokusem, a fokus jest widoczny;
   - płynne podświetlenie zaznaczonego węzła w `AnimatedContainer` z poszanowaniem `MediaQuery.disableAnimationsOf(context)`;
   - każdy węzeł ma `Semantics(container: true, button: true, selected: ..., label: ...)` z etykietą z ARB.
6. **Testy:** test jednostkowy `EdytorNotifier` (przez `ProviderContainer`) oraz test widgetów sprawdzający dodawanie węzła, `Semantics` i przełączanie języka.

## 2. Utworzenie projektu i tłumaczenia

Utwórz nowy projekt obok `interfejs`:

```console
$ flutter create --empty --platforms macos,web --org pl.tutorial diagramy
$ cd diagramy
$ flutter pub add flutter_riverpod intl
```

W `pubspec.yaml` dodaj `generate: true` w sekcji `flutter:` oraz utwórz `l10n.yaml`:

```yaml
arb-dir: lib/l10n
template-arb-file: app_pl.arb
output-localization-file: app_localizations.dart
nullable-getter: false
preferred-supported-locales: [en]
required-resource-attributes: true
```

Dodaj trzy pliki ARB z pełnym zestawem etykiet aplikacji, paska statusu i komunikatów `Semantics`:

<details><summary>Pełny plik: <code>lib/l10n/app_pl.arb</code> (91 linii)</summary>

```json
{
  "@@locale": "pl",
  "tytulAplikacji": "Edytor diagramów",
  "@tytulAplikacji": {
    "description": "Tytuł aplikacji edytora diagramów"
  },
  "dodajWezel": "Dodaj węzeł",
  "@dodajWezel": {
    "description": "Przycisk dodający nowy węzeł na płótnie"
  },
  "usunWezel": "Usuń wybrany",
  "@usunWezel": {
    "description": "Przycisk usuwający zaznaczony węzeł"
  },
  "polaczWezly": "Połącz z następnym",
  "@polaczWezly": {
    "description": "Przycisk łączący zaznaczony węzeł z kolejnym"
  },
  "resetujDiagram": "Przywróć układ",
  "@resetujDiagram": {
    "description": "Przycisk przywracający domyślny diagram"
  },
  "zmienMotyw": "Przełącz motyw",
  "@zmienMotyw": {
    "description": "Podpowiedź przycisku przełączania jasnego i ciemnego motywu"
  },
  "zmienJezyk": "Zmień język",
  "@zmienJezyk": {
    "description": "Podpowiedź przycisku przełączania języka"
  },
  "wezelStart": "Wejście",
  "@wezelStart": {
    "description": "Domyślna etykieta pierwszego węzła"
  },
  "wezelPrzetwarzanie": "Walidacja",
  "@wezelPrzetwarzanie": {
    "description": "Domyślna etykieta drugiego węzła"
  },
  "wezelWynik": "Zapis",
  "@wezelWynik": {
    "description": "Domyślna etykieta trzeciego węzła"
  },
  "wezelNowy": "Węzeł {numer}",
  "@wezelNowy": {
    "description": "Etykieta nowo dodanego węzła",
    "placeholders": {
      "numer": {
        "type": "int"
      }
    }
  },
  "pasekStatusuBrak": "Węzłów: {liczba} · Kliknij węzeł lub użyj klawiatury",
  "@pasekStatusuBrak": {
    "description": "Pasek statusu gdy żaden węzeł nie jest zaznaczony",
    "placeholders": {
      "liczba": {
        "type": "int"
      }
    }
  },
  "pasekStatusuWybrany": "Wybrany: {nazwa} ({x}, {y} px)",
  "@pasekStatusuWybrany": {
    "description": "Pasek statusu dla zaznaczonego węzła",
    "placeholders": {
      "nazwa": {
        "type": "String"
      },
      "x": {
        "type": "int"
      },
      "y": {
        "type": "int"
      }
    }
  },
  "semantykaWezla": "Węzeł {nazwa}, pozycja {x} na {y}",
  "@semantykaWezla": {
    "description": "Etykieta Semantics dla węzła na płótnie",
    "placeholders": {
      "nazwa": {
        "type": "String"
      },
      "x": {
        "type": "int"
      },
      "y": {
        "type": "int"
      }
    }
  }
}
```

</details>

<details><summary>Pełny plik: <code>lib/l10n/app_en.arb</code> (17 linii)</summary>

```json
{
  "@@locale": "en",
  "tytulAplikacji": "Diagram editor",
  "dodajWezel": "Add node",
  "usunWezel": "Delete selected",
  "polaczWezly": "Connect to next",
  "resetujDiagram": "Reset layout",
  "zmienMotyw": "Toggle theme",
  "zmienJezyk": "Switch language",
  "wezelStart": "Input",
  "wezelPrzetwarzanie": "Validation",
  "wezelWynik": "Save",
  "wezelNowy": "Node {numer}",
  "pasekStatusuBrak": "Nodes: {liczba} · Click a node or use keyboard",
  "pasekStatusuWybrany": "Selected: {nazwa} ({x}, {y} px)",
  "semantykaWezla": "Node {nazwa}, position {x} by {y}"
}
```

</details>

<details><summary>Pełny plik: <code>lib/l10n/app_ar.arb</code> (17 linii)</summary>

```json
{
  "@@locale": "ar",
  "tytulAplikacji": "محرر المخططات",
  "dodajWezel": "إضافة عقدة",
  "usunWezel": "حذف المحدد",
  "polaczWezly": "ربط بالتالي",
  "resetujDiagram": "إعادة التخطيط",
  "zmienMotyw": "تبديل السمة",
  "zmienJezyk": "تغيير اللغة",
  "wezelStart": "إدخال",
  "wezelPrzetwarzanie": "تحقق",
  "wezelWynik": "حفظ",
  "wezelNowy": "عقدة {numer}",
  "pasekStatusuBrak": "العقد: {liczba} · انقر على عقدة أو استخدم لوحة المفاتيح",
  "pasekStatusuWybrany": "المحدد: {nazwa} ({x}، {y} بكسل)",
  "semantykaWezla": "العقدة {nazwa}، الموضع {x} و {y}"
}
```

</details>

```console
$ flutter gen-l10n
```

## 3. Rozwiązanie referencyjne

### 3.1 Motyw płótna (`lib/motyw/styl_diagramu.dart`)

`StylDiagramu` trzyma w jednym miejscu kolory płótna, siatki, krawędzi i węzłów oraz wymiary kafelka. Fabryka `StylDiagramu.zPalety(ColorScheme)` wylicza je dla dowolnej palety Material 3:

<details><summary>Pełny plik: <code>lib/motyw/styl_diagramu.dart</code> (98 linii)</summary>

```dart
// plik: lib/motyw/styl_diagramu.dart
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// Kolory i wymiary płótna edytora diagramów zdefiniowane w motywie.
@immutable
class StylDiagramu extends ThemeExtension<StylDiagramu> {
  const StylDiagramu({
    required this.tloPlotna,
    required this.kolorSiatki,
    required this.tloWezla,
    required this.obramowanieWezla,
    required this.obramowanieWybranego,
    required this.kolorKrawedzi,
    required this.gruboscKrawedzi,
    required this.promienNaroznika,
    required this.rozmiarWezla,
  });

  factory StylDiagramu.zPalety(ColorScheme kolory) => StylDiagramu(
    tloPlotna: kolory.surfaceContainerLowest,
    kolorSiatki: kolory.outlineVariant.withValues(alpha: 0.55),
    tloWezla: kolory.surfaceContainerHigh,
    obramowanieWezla: kolory.outline,
    obramowanieWybranego: kolory.primary,
    kolorKrawedzi: kolory.secondary,
    gruboscKrawedzi: 2.5,
    promienNaroznika: 14.0,
    rozmiarWezla: const Size(148, 60),
  );

  final Color tloPlotna;
  final Color kolorSiatki;
  final Color tloWezla;
  final Color obramowanieWezla;
  final Color obramowanieWybranego;
  final Color kolorKrawedzi;
  final double gruboscKrawedzi;
  final double promienNaroznika;
  final Size rozmiarWezla;

  @override
  StylDiagramu copyWith({
    Color? tloPlotna,
    Color? kolorSiatki,
    Color? tloWezla,
    Color? obramowanieWezla,
    Color? obramowanieWybranego,
    Color? kolorKrawedzi,
    double? gruboscKrawedzi,
    double? promienNaroznika,
    Size? rozmiarWezla,
  }) => StylDiagramu(
    tloPlotna: tloPlotna ?? this.tloPlotna,
    kolorSiatki: kolorSiatki ?? this.kolorSiatki,
    tloWezla: tloWezla ?? this.tloWezla,
    obramowanieWezla: obramowanieWezla ?? this.obramowanieWezla,
    obramowanieWybranego: obramowanieWybranego ?? this.obramowanieWybranego,
    kolorKrawedzi: kolorKrawedzi ?? this.kolorKrawedzi,
    gruboscKrawedzi: gruboscKrawedzi ?? this.gruboscKrawedzi,
    promienNaroznika: promienNaroznika ?? this.promienNaroznika,
    rozmiarWezla: rozmiarWezla ?? this.rozmiarWezla,
  );

  @override
  StylDiagramu lerp(StylDiagramu? other, double t) {
    if (other == null) return this;
    return StylDiagramu(
      tloPlotna: Color.lerp(tloPlotna, other.tloPlotna, t)!,
      kolorSiatki: Color.lerp(kolorSiatki, other.kolorSiatki, t)!,
      tloWezla: Color.lerp(tloWezla, other.tloWezla, t)!,
      obramowanieWezla: Color.lerp(
        obramowanieWezla,
        other.obramowanieWezla,
        t,
      )!,
      obramowanieWybranego: Color.lerp(
        obramowanieWybranego,
        other.obramowanieWybranego,
        t,
      )!,
      kolorKrawedzi: Color.lerp(kolorKrawedzi, other.kolorKrawedzi, t)!,
      gruboscKrawedzi: lerpDouble(gruboscKrawedzi, other.gruboscKrawedzi, t)!,
      promienNaroznika: lerpDouble(
        promienNaroznika,
        other.promienNaroznika,
        t,
      )!,
      rozmiarWezla: Size.lerp(rozmiarWezla, other.rozmiarWezla, t)!,
    );
  }
}

extension StylDiagramuZMotywu on BuildContext {
  StylDiagramu get stylDiagramu =>
      Theme.of(this).extension<StylDiagramu>() ??
      StylDiagramu.zPalety(Theme.of(this).colorScheme);
}
```

</details>

### 3.2 Stan w Riverpodzie 3 (`lib/stan/edytor_stan.dart`)

Etykiety to hierarchia `sealed class EtykietaWezla`: zamiast zapisywać w stanie gotowy napis `"Węzeł 4"`, zapisujemy `EtykietaNumerowana(4)`, a tłumaczenie na `pl`/`en`/`ar` wykonujemy w `build` przez `l10n`. Dzięki temu zmiana języka w locie tłumaczy cały istniejący diagram. `sealed` oznacza, że wszystkie podklasy są w tym samym pliku i kompilator je zna. Stan jest niezmienny, jak w części 2: każda akcja buduje nowe `StanDiagramu`, a usunięcie węzła zabiera też wszystkie jego połączenia, żeby żadne nie wskazywało w próżnię. `przesun` trzyma węzeł w granicach od 16 do 1200 px w poziomie i od 16 do 800 px w pionie, niezależnie od rozmiaru okna. W tym samym pliku żyją także providery motywu i języka (`trybMotywuProvider`, `jezykProvider`).

<details><summary>Pełny plik: <code>lib/stan/edytor_stan.dart</code> (230 linii)</summary>

```dart
// plik: lib/stan/edytor_stan.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// Etykieta węzła: albo wbudowana (tłumaczona w locie), albo numerowana.
@immutable
sealed class EtykietaWezla {
  const EtykietaWezla();
  String tekst(AppLocalizations l10n);
}

class EtykietaStart extends EtykietaWezla {
  const EtykietaStart();
  @override
  String tekst(AppLocalizations l10n) => l10n.wezelStart;
}

class EtykietaPrzetwarzanie extends EtykietaWezla {
  const EtykietaPrzetwarzanie();
  @override
  String tekst(AppLocalizations l10n) => l10n.wezelPrzetwarzanie;
}

class EtykietaWynik extends EtykietaWezla {
  const EtykietaWynik();
  @override
  String tekst(AppLocalizations l10n) => l10n.wezelWynik;
}

class EtykietaNumerowana extends EtykietaWezla {
  const EtykietaNumerowana(this.numer);
  final int numer;
  @override
  String tekst(AppLocalizations l10n) => l10n.wezelNowy(numer);
}

@immutable
class Wezel {
  const Wezel({
    required this.id,
    required this.etykieta,
    required this.pozycja,
  });

  final String id;
  final EtykietaWezla etykieta;
  final Offset pozycja;

  Wezel copyWith({Offset? pozycja}) =>
      Wezel(id: id, etykieta: etykieta, pozycja: pozycja ?? this.pozycja);
}

@immutable
class Polaczenie {
  const Polaczenie({required this.odId, required this.doId});

  final String odId;
  final String doId;
}

@immutable
class StanDiagramu {
  const StanDiagramu({
    required this.wezly,
    required this.polaczenia,
    this.wybranyId,
    this.licznik = 4,
  });

  factory StanDiagramu.poczatkowy() => const StanDiagramu(
    wezly: [
      Wezel(id: 'w1', etykieta: EtykietaStart(), pozycja: Offset(72, 160)),
      Wezel(
        id: 'w2',
        etykieta: EtykietaPrzetwarzanie(),
        pozycja: Offset(312, 100),
      ),
      Wezel(id: 'w3', etykieta: EtykietaWynik(), pozycja: Offset(552, 180)),
    ],
    polaczenia: [
      Polaczenie(odId: 'w1', doId: 'w2'),
      Polaczenie(odId: 'w2', doId: 'w3'),
    ],
    wybranyId: 'w2',
  );

  final List<Wezel> wezly;
  final List<Polaczenie> polaczenia;
  final String? wybranyId;
  final int licznik;

  Wezel? get wybrany {
    if (wybranyId == null) return null;
    return wezly.where((w) => w.id == wybranyId).firstOrNull;
  }
}

class EdytorNotifier extends Notifier<StanDiagramu> {
  @override
  StanDiagramu build() => StanDiagramu.poczatkowy();

  void wybierz(String? id) {
    state = StanDiagramu(
      wezly: state.wezly,
      polaczenia: state.polaczenia,
      wybranyId: id,
      licznik: state.licznik,
    );
  }

  void przesun(String id, Offset delta) {
    final nowe = [
      for (final w in state.wezly)
        if (w.id == id)
          w.copyWith(
            pozycja: Offset(
              (w.pozycja.dx + delta.dx).clamp(16.0, 1200.0),
              (w.pozycja.dy + delta.dy).clamp(16.0, 800.0),
            ),
          )
        else
          w,
    ];
    state = StanDiagramu(
      wezly: nowe,
      polaczenia: state.polaczenia,
      wybranyId: id,
      licznik: state.licznik,
    );
  }

  void dodajWezel() {
    final numer = state.licznik;
    final id = 'w$numer';
    final przesuniecie = ((numer - 1) % 5) * 32.0;
    final nowy = Wezel(
      id: id,
      etykieta: EtykietaNumerowana(numer),
      pozycja: Offset(120 + przesuniecie, 260 + przesuniecie / 2),
    );
    state = StanDiagramu(
      wezly: [...state.wezly, nowy],
      polaczenia: state.polaczenia,
      wybranyId: id,
      licznik: numer + 1,
    );
  }

  void polaczZNastepnym() {
    final id = state.wybranyId;
    if (id == null || state.wezly.length < 2) return;
    final indeks = state.wezly.indexWhere((w) => w.id == id);
    if (indeks < 0) return;
    final cel = state.wezly[(indeks + 1) % state.wezly.length];
    final istnieje = state.polaczenia.any(
      (p) => p.odId == id && p.doId == cel.id,
    );
    if (istnieje) return;
    state = StanDiagramu(
      wezly: state.wezly,
      polaczenia: [
        ...state.polaczenia,
        Polaczenie(odId: id, doId: cel.id),
      ],
      wybranyId: id,
      licznik: state.licznik,
    );
  }

  void usunWybrany() {
    final id = state.wybranyId;
    if (id != null) usun(id);
  }

  void usun(String id) {
    state = StanDiagramu(
      wezly: state.wezly.where((w) => w.id != id).toList(),
      polaczenia: state.polaczenia
          .where((p) => p.odId != id && p.doId != id)
          .toList(),
      wybranyId: state.wybranyId == id ? null : state.wybranyId,
      licznik: state.licznik,
    );
  }

  void resetuj() => state = StanDiagramu.poczatkowy();
}

final edytorProvider = NotifierProvider<EdytorNotifier, StanDiagramu>(
  EdytorNotifier.new,
);

class TrybMotywuNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => switch (const String.fromEnvironment('MOTYW')) {
    'jasny' => ThemeMode.light,
    'ciemny' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  void przelacz(Brightness aktualna) {
    state = aktualna == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
  }
}

final trybMotywuProvider = NotifierProvider<TrybMotywuNotifier, ThemeMode>(
  TrybMotywuNotifier.new,
);

class JezykNotifier extends Notifier<Locale?> {
  static const _kolejnosc = [Locale('pl'), Locale('en'), Locale('ar')];

  @override
  Locale? build() {
    const jezyk = String.fromEnvironment('JEZYK');
    return jezyk.isEmpty ? null : Locale(jezyk);
  }

  void nastepny(Locale aktualny) {
    final indeks = _kolejnosc.indexWhere(
      (l) => l.languageCode == aktualny.languageCode,
    );
    state = _kolejnosc[(indeks + 1) % _kolejnosc.length];
  }
}

final jezykProvider = NotifierProvider<JezykNotifier, Locale?>(
  JezykNotifier.new,
);
```

</details>

### 3.3 Płótno, krzywe Beziera, gesty i `Semantics` (`lib/ui/plotno_diagramu.dart`)

`MalarzSiatki` rysuje tło z kropkami, a `MalarzKrawedzi` gładkie krzywe sześcienne Beziera (`cubicTo`) zakończone grotami strzałek. Nad nimi w `Stack` leżą pozycjonowane kafelki `_KafelekWezla` z `Semantics`, `Focus`, `GestureDetector` (`onPanUpdate`) oraz `AnimatedContainer` reagującym na `disableAnimationsOf`.

Ekran to `Stack` z trzema warstwami: siatka, krawędzie i na wierzchu kafelki ustawione przez `Positioned` w miejscach zapisanych w stanie. Krawędź zaczyna się w połowie prawego boku jednego węzła i kończy w połowie lewego boku drugiego. Krzywa sześcienna potrzebuje do tego dwóch punktów sterujących, które „ciągną” ją w swoją stronę. Oba leżą na wysokości swojego końca, odsunięte w poziomie o `uchwyt`, więc linia wychodzi i wchodzi poziomo, a minimum 48 px sprawia, że zachowuje łuk także wtedy, gdy węzły stoją blisko siebie. Grot to mały trójkąt przy końcu.

W kodzie zwróć uwagę na cztery decyzje:

- **Klawisze działają na węzeł z fokusem.** Fokus i zaznaczenie to dwie różne rzeczy: po klawiszu `Tab` fokus może być na „Wejściu”, gdy zaznaczona jest „Walidacja”. Dlatego kafelek przekazuje do `onUsun` własny identyfikator, a `Enter` i spacja go zaznaczają. Kliknięcie zaznacza węzeł i przenosi na niego fokus.
- **Fokus widać i słychać.** Kafelek z fokusem dostaje obwódkę (`BoxShadow` ze `spreadRadius` i bez rozmycia). `excludeSemantics: true` ukrywa przed czytnikiem także to, co zgłasza sam `Focus`, więc `focusable`, `focused` i `onFocus` podajemy w `Semantics` jawnie.
- **Każdy `Positioned` ma `ValueKey(wezel.id)`.** Bez klucza Flutter po usunięciu węzła dopasowałby pozostałe kafelki według kolejności, a fokus i trwająca animacja przeszłyby na inny węzeł.
- **Siatka ma osobnego malarza.** W dużym oknie to ponad tysiąc kropek. We własnym `RepaintBoundary` nie rysują się od nowa w każdej klatce przeciągania, gdy zmieniają się tylko krawędzie.

<details><summary>Pełny plik: <code>lib/ui/plotno_diagramu.dart</code> (302 linie)</summary>

```dart
// plik: lib/ui/plotno_diagramu.dart
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../motyw/styl_diagramu.dart';
import '../stan/edytor_stan.dart';

/// Rysuje tło i siatkę kropek. Zależy tylko od stylu, nie od węzłów.
class MalarzSiatki extends CustomPainter {
  const MalarzSiatki({required this.styl});

  final StylDiagramu styl;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = styl.tloPlotna);

    final pedzelSiatki = Paint()..color = styl.kolorSiatki;
    const krok = 24.0;
    for (var x = krok; x < size.width; x += krok) {
      for (var y = krok; y < size.height; y += krok) {
        canvas.drawCircle(Offset(x, y), 1.2, pedzelSiatki);
      }
    }
  }

  @override
  bool shouldRepaint(covariant MalarzSiatki oldDelegate) =>
      oldDelegate.styl != styl;
}

/// Rysuje krzywe Beziera łączące węzły diagramu.
class MalarzKrawedzi extends CustomPainter {
  const MalarzKrawedzi({
    required this.wezly,
    required this.polaczenia,
    required this.styl,
  });

  final List<Wezel> wezly;
  final List<Polaczenie> polaczenia;
  final StylDiagramu styl;

  @override
  void paint(Canvas canvas, Size size) {
    final mapa = {for (final w in wezly) w.id: w};
    final pedzelKrawedzi = Paint()
      ..color = styl.kolorKrawedzi
      ..style = PaintingStyle.stroke
      ..strokeWidth = styl.gruboscKrawedzi
      ..strokeCap = StrokeCap.round;
    final pedzelGrotu = Paint()..color = styl.kolorKrawedzi;

    final rozmiar = styl.rozmiarWezla;
    for (final p in polaczenia) {
      final od = mapa[p.odId];
      final cel = mapa[p.doId];
      if (od == null || cel == null) continue;

      final start = Offset(
        od.pozycja.dx + rozmiar.width,
        od.pozycja.dy + rozmiar.height / 2,
      );
      final koniec = Offset(
        cel.pozycja.dx,
        cel.pozycja.dy + rozmiar.height / 2,
      );
      final uchwyt = math.max(48.0, (koniec.dx - start.dx).abs() * 0.45);

      final sciezka = Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(
          start.dx + uchwyt,
          start.dy,
          koniec.dx - uchwyt,
          koniec.dy,
          koniec.dx,
          koniec.dy,
        );
      canvas.drawPath(sciezka, pedzelKrawedzi);

      final grot = Path()
        ..moveTo(koniec.dx, koniec.dy)
        ..lineTo(koniec.dx - 10, koniec.dy - 5)
        ..lineTo(koniec.dx - 10, koniec.dy + 5)
        ..close();
      canvas.drawPath(grot, pedzelGrotu);
    }
  }

  @override
  bool shouldRepaint(covariant MalarzKrawedzi oldDelegate) =>
      oldDelegate.styl != styl ||
      !listEquals(oldDelegate.wezly, wezly) ||
      !listEquals(oldDelegate.polaczenia, polaczenia);
}

class PlotnoDiagramu extends StatelessWidget {
  const PlotnoDiagramu({
    super.key,
    required this.stan,
    required this.onWybierz,
    required this.onPrzesun,
    required this.onUsun,
  });

  final StanDiagramu stan;
  final ValueChanged<String?> onWybierz;
  final void Function(String id, Offset delta) onPrzesun;
  final ValueChanged<String> onUsun;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final styl = context.stylDiagramu;
    final kolory = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: () => onWybierz(null),
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: MalarzSiatki(styl: styl)),
            ),
          ),
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: MalarzKrawedzi(
                  wezly: stan.wezly,
                  polaczenia: stan.polaczenia,
                  styl: styl,
                ),
              ),
            ),
          ),
          for (final wezel in stan.wezly)
            Positioned(
              key: ValueKey(wezel.id),
              left: wezel.pozycja.dx,
              top: wezel.pozycja.dy,
              width: styl.rozmiarWezla.width,
              height: styl.rozmiarWezla.height,
              child: _KafelekWezla(
                wezel: wezel,
                nazwa: wezel.etykieta.tekst(l10n),
                wybrany: wezel.id == stan.wybranyId,
                styl: styl,
                kolory: kolory,
                etykietaSemantyczna: l10n.semantykaWezla(
                  wezel.etykieta.tekst(l10n),
                  wezel.pozycja.dx.round(),
                  wezel.pozycja.dy.round(),
                ),
                onWybierz: () => onWybierz(wezel.id),
                onPrzesun: (delta) => onPrzesun(wezel.id, delta),
                onUsun: () => onUsun(wezel.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _KafelekWezla extends StatefulWidget {
  const _KafelekWezla({
    required this.wezel,
    required this.nazwa,
    required this.wybrany,
    required this.styl,
    required this.kolory,
    required this.etykietaSemantyczna,
    required this.onWybierz,
    required this.onPrzesun,
    required this.onUsun,
  });

  final Wezel wezel;
  final String nazwa;
  final bool wybrany;
  final StylDiagramu styl;
  final ColorScheme kolory;
  final String etykietaSemantyczna;
  final VoidCallback onWybierz;
  final ValueChanged<Offset> onPrzesun;
  final VoidCallback onUsun;

  @override
  State<_KafelekWezla> createState() => _KafelekWezlaState();
}

class _KafelekWezlaState extends State<_KafelekWezla> {
  final _fokus = FocusNode();
  bool _maFokus = false;

  @override
  void dispose() {
    _fokus.dispose();
    super.dispose();
  }

  void _wybierz() {
    _fokus.requestFocus();
    widget.onWybierz();
  }

  KeyEventResult _obsluzKlawisz(FocusNode node, KeyEvent zdarzenie) {
    if (zdarzenie is! KeyDownEvent && zdarzenie is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    const krok = 16.0;
    final klawisz = zdarzenie.logicalKey;
    if (klawisz == LogicalKeyboardKey.arrowRight) {
      widget.onPrzesun(const Offset(krok, 0));
      return KeyEventResult.handled;
    }
    if (klawisz == LogicalKeyboardKey.arrowLeft) {
      widget.onPrzesun(const Offset(-krok, 0));
      return KeyEventResult.handled;
    }
    if (klawisz == LogicalKeyboardKey.arrowUp) {
      widget.onPrzesun(const Offset(0, -krok));
      return KeyEventResult.handled;
    }
    if (klawisz == LogicalKeyboardKey.arrowDown) {
      widget.onPrzesun(const Offset(0, krok));
      return KeyEventResult.handled;
    }
    if (klawisz == LogicalKeyboardKey.delete ||
        klawisz == LogicalKeyboardKey.backspace) {
      widget.onUsun();
      return KeyEventResult.handled;
    }
    if (klawisz == LogicalKeyboardKey.enter ||
        klawisz == LogicalKeyboardKey.space) {
      widget.onWybierz();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final czas = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 150);
    final _KafelekWezla(:nazwa, :wybrany, :styl, :kolory) = widget;

    return Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      selected: wybrany,
      focusable: true,
      focused: _maFokus,
      onFocus: _fokus.requestFocus,
      label: widget.etykietaSemantyczna,
      onTap: _wybierz,
      child: Focus(
        focusNode: _fokus,
        onFocusChange: (f) => setState(() => _maFokus = f),
        onKeyEvent: _obsluzKlawisz,
        child: GestureDetector(
          onTap: _wybierz,
          onPanUpdate: (z) => widget.onPrzesun(z.delta),
          child: AnimatedContainer(
            duration: czas,
            decoration: BoxDecoration(
              color: wybrany ? kolory.primaryContainer : styl.tloWezla,
              borderRadius: BorderRadius.circular(styl.promienNaroznika),
              border: Border.all(
                color: wybrany
                    ? styl.obramowanieWybranego
                    : styl.obramowanieWezla,
                width: wybrany ? 2.5 : 1.2,
              ),
              boxShadow: [
                if (_maFokus)
                  BoxShadow(color: kolory.onSurface, spreadRadius: 3),
              ],
            ),
            child: Center(
              child: Text(
                nazwa,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: wybrany ? kolory.onPrimaryContainer : kolory.onSurface,
                ),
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

### 3.4 Ekran główny i punkt wejścia (`lib/ui/ekran_edytora.dart`, `lib/main.dart`)

Pasek górny udostępnia akcje edycji, przełącznik języka (`pl` → `en` → `ar`) oraz motywu jasnego/ciemnego, a pasek dolny wyświetla nazwę i współrzędne zaznaczonego węzła:

<details><summary>Pełny plik: <code>lib/ui/ekran_edytora.dart</code> (97 linii)</summary>

```dart
// plik: lib/ui/ekran_edytora.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../stan/edytor_stan.dart';
import 'plotno_diagramu.dart';

class EkranEdytora extends ConsumerWidget {
  const EkranEdytora({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final stan = ref.watch(edytorProvider);
    final edytor = ref.read(edytorProvider.notifier);
    final kolory = Theme.of(context).colorScheme;
    final aktualnaJasnosc = Theme.of(context).brightness;
    final aktualnyJezyk = Localizations.localeOf(context);
    final wybrany = stan.wybrany;

    final status = wybrany == null
        ? l10n.pasekStatusuBrak(stan.wezly.length)
        : l10n.pasekStatusuWybrany(
            wybrany.etykieta.tekst(l10n),
            wybrany.pozycja.dx.round(),
            wybrany.pozycja.dy.round(),
          );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tytulAplikacji),
        actions: [
          FilledButton.tonalIcon(
            onPressed: edytor.dodajWezel,
            icon: const Icon(Icons.add),
            label: Text(l10n.dodajWezel),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: wybrany == null ? null : edytor.polaczZNastepnym,
            icon: const Icon(Icons.polyline_outlined),
            label: Text(l10n.polaczWezly),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: l10n.usunWezel,
            onPressed: wybrany == null ? null : edytor.usunWybrany,
            icon: const Icon(Icons.delete_outline),
          ),
          IconButton(
            tooltip: l10n.resetujDiagram,
            onPressed: edytor.resetuj,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: l10n.zmienJezyk,
            onPressed: () =>
                ref.read(jezykProvider.notifier).nastepny(aktualnyJezyk),
            icon: const Icon(Icons.translate),
          ),
          IconButton(
            tooltip: l10n.zmienMotyw,
            onPressed: () =>
                ref.read(trybMotywuProvider.notifier).przelacz(aktualnaJasnosc),
            icon: Icon(
              aktualnaJasnosc == Brightness.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PlotnoDiagramu(
              stan: stan,
              onWybierz: edytor.wybierz,
              onPrzesun: edytor.przesun,
              onUsun: edytor.usun,
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: kolory.surfaceContainer,
            child: Text(
              status,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: kolory.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
```

</details>

`ref.watch(edytorProvider)` przebudowuje ekran po każdej zmianie diagramu, a `ref.read(edytorProvider.notifier)` daje obiekt z metodami, które można wprost podać jako wywołania zwrotne (`onPressed: edytor.dodajWezel`). `onPressed: null` wyłącza przycisk, więc „połącz” i „usuń” są nieaktywne bez zaznaczenia. Przełączniki języka i motywu dostają to, co widać na ekranie (`Localizations.localeOf`, `Theme.of(context).brightness`), a nie stan providera. Ten na starcie może mówić tylko „jak w systemie” (`null` albo `ThemeMode.system`), z czego nie wynika, na co przełączyć.

```dart
// plik: lib/main.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'motyw/styl_diagramu.dart';
import 'stan/edytor_stan.dart';
import 'ui/ekran_edytora.dart';

void main() => runApp(const ProviderScope(child: AplikacjaDiagramy()));

ThemeData _zbudujMotyw(Brightness jasnosc) {
  final kolory = ColorScheme.fromSeed(
    seedColor: const Color(0xFF3F6FB5),
    brightness: jasnosc,
  );
  return ThemeData(
    colorScheme: kolory,
    extensions: [StylDiagramu.zPalety(kolory)],
  );
}

class AplikacjaDiagramy extends ConsumerWidget {
  const AplikacjaDiagramy({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tryb = ref.watch(trybMotywuProvider);
    final jezyk = ref.watch(jezykProvider);

    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).tytulAplikacji,
      theme: _zbudujMotyw(Brightness.light),
      darkTheme: _zbudujMotyw(Brightness.dark),
      themeMode: tryb,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: jezyk,
      debugShowCheckedModeBanner: false,
      home: const EkranEdytora(),
    );
  }
}
```

Punkt wejścia spina trzy rzeczy. `ProviderScope` trzyma stan wszystkich providerów. `_zbudujMotyw` tworzy paletę z jednego koloru i z tej samej palety buduje `StylDiagramu`, więc płótno nie może rozjechać się kolorystycznie z resztą interfejsu. `AplikacjaDiagramy` obserwuje providery motywu i języka, dlatego kliknięcie w pasku przebudowuje `MaterialApp` z nowym `themeMode` lub `locale`, a stan diagramu zostaje, bo żyje w osobnym providerze.

## 4. Testy i weryfikacja na macOS oraz w Chrome

Testy w `test/edytor_test.dart` sprawdzają logikę `EdytorNotifier` w `ProviderContainer` oraz pełną aplikację (dodawanie węzła, etykieta `Semantics`, przełączenie języka z polskiego na angielski, `Delete` i `Enter` na węźle z fokusem):

```dart
// plik: test/edytor_test.dart
import 'package:diagramy/main.dart';
import 'package:diagramy/stan/edytor_stan.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('EdytorNotifier dodaje, przesuwa, łączy i usuwa węzły', () {
    final kontener = ProviderContainer();
    addTearDown(kontener.dispose);

    final edytor = kontener.read(edytorProvider.notifier);
    expect(kontener.read(edytorProvider).wezly.length, 3);

    edytor.dodajWezel();
    expect(kontener.read(edytorProvider).wezly.length, 4);
    final nowyId = kontener.read(edytorProvider).wybranyId!;

    edytor.przesun(nowyId, const Offset(20, -10));
    final przesuniety = kontener.read(edytorProvider).wybrany!;
    expect(przesuniety.pozycja, const Offset(236, 298));

    edytor.polaczZNastepnym();
    expect(kontener.read(edytorProvider).polaczenia.length, 3);

    edytor.usunWybrany();
    expect(kontener.read(edytorProvider).wezly.length, 3);
    expect(kontener.read(edytorProvider).polaczenia.length, 2);
  });

  testWidgets('edytor dodaje węzeł, udostępnia Semantics i przełącza język', (
    tester,
  ) async {
    final uchwyt = tester.ensureSemantics();
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    try {
      await tester.pumpWidget(const ProviderScope(child: AplikacjaDiagramy()));
      expect(find.text('Edytor diagramów'), findsOneWidget);
      expect(find.text('Walidacja'), findsOneWidget);

      expect(find.bySemanticsLabel(RegExp('Węzeł Walidacja')), findsOneWidget);

      await tester.tap(find.text('Dodaj węzeł'));
      await tester.pumpAndSettle();
      expect(find.text('Węzeł 4'), findsOneWidget);

      await tester.tap(find.byTooltip('Zmień język'));
      await tester.pumpAndSettle();
      expect(find.text('Diagram editor'), findsOneWidget);
      expect(find.text('Node 4'), findsOneWidget);
    } finally {
      uchwyt.dispose();
    }
  });

  testWidgets('klawiatura działa na węzeł z fokusem, a nie na zaznaczony', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(const ProviderScope(child: AplikacjaDiagramy()));

    // Na starcie zaznaczona jest „Walidacja”.
    Focus.of(tester.element(find.text('Wejście'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    expect(find.text('Wejście'), findsNothing);
    expect(find.textContaining('Wybrany: Walidacja'), findsOneWidget);

    Focus.of(tester.element(find.text('Zapis'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.textContaining('Wybrany: Zapis'), findsOneWidget);
  });
}
```

Pierwszy test nie buduje żadnego widgetu: `ProviderContainer` wystarcza do sprawdzenia logiki, więc jest szybki i wskazuje błąd dokładnie w notifierze. Liczby w nim wynikają z kodu: czwarty węzeł powstaje w `(216, 308)`, przesunięcie o `(20, -10)` daje `(236, 298)`, a `polaczZNastepnym` łączy go, jako ostatni na liście, z pierwszym.

Drugi test przechodzi przez interfejs i pokazuje, po co etykiety są typami, a nie napisami: po zmianie języka istniejący „Węzeł 4” staje się „Node 4”. Trzeci usuwa węzeł z fokusem, gdy zaznaczony jest inny. Gdyby klawisz `Delete` wywoływał `usunWybrany()`, zniknęłaby „Walidacja” i test by padł. Taki przypadek pisz zawsze, gdy interfejs ma dwa podobne pojęcia, tutaj fokus i zaznaczenie, bo ręcznie zwykle klika się tak, że oba wskazują to samo.

Zweryfikuj analizę, testy i buildy na obu platformach:

```console
$ flutter analyze
No issues found!
$ flutter test -j 2
00:00 +3: All tests passed!
$ flutter build macos --debug
$ flutter build web --no-tree-shake-icons
```

Tak wygląda gotowy edytor diagramów po polsku w jasnym motywie oraz po arabsku (RTL) w ciemnym motywie:

![Edytor diagramów po polsku w jasnym motywie](img/m5_1_edytor_pl.png)

![Edytor diagramów po arabsku w ciemnym motywie (RTL)](img/m5_1_edytor_ar_ciemny.png)

## Ćwiczenia

### Ćwiczenie 1: Przyciąganie do siatki (snap-to-grid)

Jak dodać w `EdytorNotifier.przesun` przyciąganie pozycji węzła do kroku siatki `24 px` po zakończeniu przeciągania (lub na bieżąco)?

<details><summary>Odpowiedź</summary>

Dla przyciągania po zakończeniu przeciągania dodaj akcję `przyciagnijDoSiatki(String id, {double krok = 24})` wywoływaną w `onPanEnd`, która zaokrągla `dx` i `dy` do najbliższej wielokrotności `krok`: `Offset((p.dx / krok).round() * krok, (p.dy / krok).round() * krok)`. Dzięki temu przeciąganie w trakcie gestu pozostaje płynne, a po puszczeniu myszy węzeł równo wskakuje w oczko siatki.

</details>

### Ćwiczenie 2: Płótno z powiększaniem i przesuwaniem (`InteractiveViewer`)

Jaką zmianą w `EkranEdytora` dodasz obsługę powiększania (zoom) i przesuwania całego obszaru roboczego, jeśli diagram urośnie ponad rozmiar okna?

<details><summary>Odpowiedź</summary>

Owiń `PlotnoDiagramu` (z jawnie ustawionym większym `SizedBox(width: 1400, height: 900)`) w `InteractiveViewer(constrained: false, minScale: 0.5, maxScale: 2.0, child: ...)`. Przesuwania węzłów nie trzeba zmieniać: `z.delta` jest podane w układzie współrzędnych widgetu, który odbiera gest, więc Flutter uwzględnił już powiększenie. Dzielenie go jeszcze raz przez skalę sprawiłoby, że węzeł zostaje za kursorem. Inaczej jest z `z.globalPosition`: tę wartość trzeba przeliczyć samemu, np. przez `TransformationController.toScene`.

</details>

## Ściągawka

| Element projektu `diagramy` | Rola |
|---|---|
| `StylDiagramu` (`ThemeExtension`) | Kolory płótna, siatki, węzłów i krawędzi wyliczane z `ColorScheme` |
| `EtykietaWezla` (`sealed class`) | Wielojęzyczne etykiety węzłów tłumaczone w locie przy zmianie języka |
| `EdytorNotifier` (`Notifier`) | Niezmienny stan węzłów, połączeń i zaznaczenia w Riverpodzie 3 |
| `MalarzSiatki` (`CustomPainter`) | Tło i kropki, przerysowywane tylko po zmianie stylu |
| `MalarzKrawedzi` (`CustomPainter`) | Krzywe Beziera (`Path.cubicTo`) z grotami strzałek w `RepaintBoundary` |
| `_KafelekWezla` | Gesty (`onPanUpdate`), klawiatura (`Focus.onKeyEvent`), animacja i `Semantics` |

## Podsumowanie

1. `diagramy` to samodzielna, wielojęzyczna (`pl`, `en`, `ar`) i ostylowywalna aplikacja działająca na macOS i w Chrome.
2. Rysowanie w `CustomPainter` działa tu razem z warstwą interaktywnych węzłów, które obsługują klawiaturę i mają opis w drzewie `Semantics`.
3. Rozdzielenie modelu danych (`EtykietaWezla`, `EdytorNotifier`), stylu (`StylDiagramu`) i renderowania (`MalarzKrawedzi`) pozwala rozwijać aplikację o zapis do pliku, cofanie zmian (undo/redo) i nowe typy węzłów.
4. Ostatnia część — [Testy i wydajność we Flutterze](../../README.md#część-7-testy-i-wydajność) — pokaże, jak mierzyć klatki, pamięć i wycieki oraz pisać testy end-to-end na macOS, Linuksie i w Chrome.

<!-- nawigacja -->

---

**Poprzedni moduł:** [4.1 Dostępność i Semantics](../04-dostepnosc/01-dostepnosc.md) · **Następna część:** [7. Testy i wydajność](../../07-testy-i-wydajnosc/00-start/01-w-pigulce.md) · [Spis treści](../../README.md#część-6-zaawansowany-interfejs)
