---
id: "1.1"
title: "Zaawansowane testy widgetów"
difficulty: "intermediate"
section: "01-testy"
prerequisites:
  - "Projekt katalog_perf"
  - "Testy widgetów ze stanem"
---

# 1.1 Zaawansowane testy widgetów

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Projekt katalog_perf](../00-start/02-projekt.md); z [części 2](../../README.md#część-2-stan-aplikacji-z-riverpodem) moduł [Testy widgetów ze stanem](../../02-riverpod/03-testy/02-testy-widgetow.md)
- **Cele nauki:**
  1. Pisać własne, czytelne `Finder`y i `Matcher`y ukrywające szczegóły struktury drzewa widgetów
  2. Testować przewijanie długich list przez `tester.scrollUntilVisible` bez pułapki wielokrotnych `Scrollable`
  3. Nadpisywać `Notifier`y w `ProviderScope(overrides: [...])`, aby tworzyć deterministyczne, małe zestawy danych testowych
  4. Sterować czasem i animacjami w testach widgetów (`FakeAsync`)

---

Proste testy z `find.text(...)` szybko stają się kruche, gdy ekran rośnie. W `katalog_perf` każdy wiersz ma ikonę gwiazdki, awatar z czasem klatki i dwa napisy. Jeśli w teście szukasz trzeciego `IconButton` na ekranie (`find.byType(IconButton).at(2)`), dowolna zmiana kolejności lub nowy przycisk w `AppBar` zepsuje test.

Rozwiązaniem są **własne `Finder`y i `Matcher`y** pisane w języku domeny aplikacji (np. `znajdzWierszPomiaru(1)` i `maIkoneUlubionych(Icons.star)`) oraz **nadpisywanie providerów** Riverpoda małymi, deterministycznymi danymi testowymi.

Kruchy test kosztuje podwójnie. Pada po zmianie, która niczego nie zepsuła, więc ktoś szuka błędu, którego nie ma, a po kilku takich razach zespół zaczyna poprawiać testy odruchowo, byle znów były zielone. Wtedy przestają chronić przed czymkolwiek. Drugim źródłem kłopotów są dane i czas: domyślne pięćset wpisów może się zmienić razem z aplikacją, a animacja może skończyć się w innym momencie, niż zakłada test. Ten moduł pokazuje, jak uniezależnić test od tych rzeczy: wyszukiwanie w pojęciach aplikacji, własne dane podstawione przez Riverpoda i przewijanie, które szuka elementu zamiast zgadywać odległość.

## 1. Własne `Finder`y, `Matcher`y i nadpisywanie Riverpoda

`Finder` to zapytanie o drzewo widgetów („wszystkie `ListTile`”, „napis `Pomiar #3`”). Nic nie przechowuje: wykonuje się od nowa przy każdym użyciu, więc ten sam obiekt możesz sprawdzić przed kliknięciem i po nim. `Matcher` to druga połowa asercji `expect(co, jak)`: odpowiada, czy wartość spełnia warunek, i opisuje, czego oczekiwał, gdy nie spełnia.

W `test/zaawansowane_widgety_test.dart` budujemy trzy klocki wielokrotnego użytku:
1. **`znajdzWierszPomiaru(int numer)`** — łączy `find.ancestor` z `find.text('Pomiar #$numer')` i `find.byType(ListTile)`. Niezależnie od tego, ile przycisków przybędzie w pasku górnym, ten `Finder` trafi w jeden wiersz.
2. **`maIkoneUlubionych(IconData oczekiwana)`** — własny `Matcher` (podklasa klasy `Matcher`), który sprawdza ikonę w `trailing` bez ręcznego rzutowania w każdym teście i wypisuje czytelny komunikat błędu w `describe`.
3. **`_StalyKatalog extends KatalogNotifier`** — podklasa wstrzykiwana przez `katalogProvider.overrideWith(...)`, dzięki której test nie zależy od domyślnych 500 wpisów i może sprawdzić przejście `star_border` → `star`.

W kodzie zwróć uwagę na trzy rzeczy. `matches` zaczyna od sprawdzenia typu (`item is! ListTile`), bo `Matcher` przyjmuje dowolny obiekt; po każdym `is!` z `return false` Dart wie już, z jakim typem ma do czynienia, i nie trzeba rzutować. `overrideWith` zastępuje sposób tworzenia notifiera: aplikacja nadal czyta `katalogProvider`, ale dostaje podklasę, której `build()` zwraca dwa wpisy. Metody takie jak `przelaczUlubiony` są odziedziczone, więc test sprawdza prawdziwą logikę na małych danych. Wreszcie `tester.tap` tylko wysyła dotknięcie, a nowy stan widać dopiero po `tester.pump()`, które buduje następną klatkę.

## 2. Przewijanie i pułapka wielu `Scrollable`

W drugim teście sprawdzamy, że `ListView.builder` wirtualizuje listę, czyli buduje tylko wiersze widoczne i niewielki zapas wokół nich. Wpis #120 przed przewinięciem nie istnieje w drzewie, więc `find` go nie znajdzie, choć jest w danych. `tester.scrollUntilVisible` przewija wskazany `Scrollable` krokami po 400 pikseli logicznych i po każdym sprawdza, czy szukany widget już się pojawił; po domyślnych 50 krokach bez skutku test pada.

> **Pułapka:** wywołanie `tester.scrollUntilVisible(find.text('Pomiar #120'), 400, scrollable: find.byType(Scrollable))` na ekranie zawierającym `TextField` kończy się wyjątkiem `Bad state: Too many elements`. Dlaczego? `TextField` wewnętrznie posiada własny poziomy `Scrollable` (`EditableText`). Zawężaj wyszukiwanie przez `find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable))`.

Własne `Finder`y i `Matcher`y też trzeba utrzymywać. `maIkoneUlubionych` zagląda do pól `ListTile`, więc przestanie działać, gdy gwiazdka trafi w inne miejsce wiersza, choć dla użytkownika nic się nie zmieni. Trzymaj takie pomocniki w jednym pliku: zmiana układu poprawi się wtedy w jednym miejscu, a nie w każdym teście.

Pełny plik `test/zaawansowane_widgety_test.dart`:

<details><summary>Pełny plik: <code>test/zaawansowane_widgety_test.dart</code> (106 linii)</summary>

```dart
// plik: test/zaawansowane_widgety_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_perf/main.dart';
import 'package:katalog_perf/stan/katalog_stan.dart';
import 'package:material_ui/material_ui.dart';

/// Własny Finder: odnajduje kafelek ListTile dla pomiaru o danym numerze.
Finder znajdzWierszPomiaru(int numer) => find.ancestor(
  of: find.text('Pomiar #$numer'),
  matching: find.byType(ListTile),
);

/// Własny Matcher: sprawdza, czy ListTile zawiera oczekiwaną ikonę gwiazdki.
Matcher maIkoneUlubionych(IconData oczekiwana) => _MatcherIkony(oczekiwana);

class _MatcherIkony extends Matcher {
  const _MatcherIkony(this.oczekiwana);

  final IconData oczekiwana;

  @override
  bool matches(Object? item, Map<dynamic, dynamic> matchState) {
    if (item is! ListTile) return false;
    final trailing = item.trailing;
    if (trailing is! IconButton) return false;
    final ikona = trailing.icon;
    return ikona is Icon && ikona.icon == oczekiwana;
  }

  @override
  Description describe(Description description) =>
      description.add('ListTile z ikoną $oczekiwana');
}

class _StalyKatalog extends KatalogNotifier {
  _StalyKatalog(this._poczatek);
  final StanKatalogu _poczatek;

  @override
  StanKatalogu build() => _poczatek;
}

void main() {
  testWidgets('własny Finder i Matcher sprawdzają przełączanie ulubionych', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    const daneTestowe = StanKatalogu(
      wpisy: [
        WpisPomiaru(id: 1, czasMs: 10, ulubiony: false),
        WpisPomiaru(id: 2, czasMs: 22, ulubiony: true),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          katalogProvider.overrideWith(() => _StalyKatalog(daneTestowe)),
        ],
        child: const AplikacjaKatalog(),
      ),
    );

    expect(
      tester.widget<ListTile>(znajdzWierszPomiaru(1)),
      maIkoneUlubionych(Icons.star_border),
    );
    expect(
      tester.widget<ListTile>(znajdzWierszPomiaru(2)),
      maIkoneUlubionych(Icons.star),
    );

    await tester.tap(
      find.descendant(
        of: znajdzWierszPomiaru(1),
        matching: find.byType(IconButton),
      ),
    );
    await tester.pump();

    expect(
      tester.widget<ListTile>(znajdzWierszPomiaru(1)),
      maIkoneUlubionych(Icons.star),
    );
  });

  testWidgets('przewijanie listy odsłania odległy wpis #120', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(const ProviderScope(child: AplikacjaKatalog()));
    expect(find.text('Pomiar #120'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Pomiar #120'),
      400,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(znajdzWierszPomiaru(120), findsOneWidget);
  });
}
```

</details>

Uruchomienie:

```console
$ flutter test -j 2 test/zaawansowane_widgety_test.dart
00:00 +2: All tests passed!
```

## Ćwiczenia

### Ćwiczenie 1: Czas w testach widgetów

Dlaczego w testach z `AnimationController` (jak w [części 6, moduł 1.1](../../06-zaawansowany-interfejs/01-animacje/01-animacje.md)) nie wolno używać `Future.delayed(Duration(milliseconds: 300))` zamiast `tester.pump(Duration(milliseconds: 300))`?

<details><summary>Odpowiedź</summary>

Testy widgetów działają w strefie `FakeAsync`, w której timery odpalają się dopiero wtedy, gdy test przesunie sztuczny zegar. `await Future.delayed(...)` czeka więc na timer, którego nikt nie ruszy, i test zawisa aż do przekroczenia limitu czasu. Czas przesuwasz przez `tester.pump(Duration)` lub `tester.pumpAndSettle()`.

</details>

### Ćwiczenie 2: Dlaczego `overrideWith` na `NotifierProvider` przyjmuje funkcję fabryczną?

W `katalogProvider.overrideWith(() => _StalyKatalog(daneTestowe))` przekazujemy funkcję `() => ...`, a nie gotową instancję. Dlaczego?

<details><summary>Odpowiedź</summary>

To Riverpod decyduje, kiedy powstaje instancja: tworzy ją w danym kontenerze przy pierwszym użyciu providera, a ponownie dopiero po zniszczeniu jego stanu (np. przez `autoDispose`). Samo przebudowanie providera, także po `ref.invalidate`, zostawia ten sam obiekt i tylko ponownie woła `build()`. Jeden obiekt `Notifier` może przy tym należeć tylko do jednego providera w jednym kontenerze (próba ponownego użycia kończy się `StateError`), więc jednej gotowej instancji nie dałoby się współdzielić między testami z osobnymi `ProviderScope`.

</details>

## Ściągawka

| Narzędzie | Zastosowanie |
|---|---|
| `find.ancestor` / `find.descendant` | Precyzyjne własne `Finder`y odporne na zmiany układu |
| `class _MojMatcher extends Matcher` | Czytelne, wielokrotnego użytku asercje na widgetach |
| `ProviderScope(overrides: [p.overrideWith(...)])` | Deterministyczne dane testowe w Riverpodzie 3 |
| `tester.scrollUntilVisible(..., scrollable: find.descendant(...))` | Bezpieczne przewijanie na ekranach z `TextField` |
| `tester.pump(Duration)` / `pumpAndSettle()` | Sterowanie czasem w `FakeAsync` |

## Podsumowanie

1. Własne `Finder`y i `Matcher`y sprawiają, że testy opisują zachowanie aplikacji zamiast kruchych indeksów w drzewie widgetów.
2. Na ekranach z `TextField` zawsze zawężaj `scrollable` w `scrollUntilVisible` do konkretnego `ListView` lub `CustomScrollView`.
3. Nadpisywanie `Notifier`a w `ProviderScope(overrides: ...)` izoluje test od dużych lub zmiennych danych startowych.
4. W [module 1.2](02-golden-i-fonty.md) zajmiesz się stabilnymi testami golden, ładowaniem fontów i kontrolowaną tolerancją różnic pikseli.

<!-- nawigacja -->

---

**Poprzedni moduł:** [0.2 Projekt katalog_perf](../00-start/02-projekt.md) · **Następny moduł:** [1.2 Golden i różnice fontów](02-golden-i-fonty.md) · [Spis treści](../../README.md#część-7-testy-i-wydajność)
