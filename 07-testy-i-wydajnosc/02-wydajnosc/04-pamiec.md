---
id: "2.4"
title: "Pamięć i leak_tracker"
difficulty: "intermediate"
section: "02-wydajnosc"
prerequisites:
  - "Klatka i zacięcia"
---

# 2.4 Pamięć i `leak_tracker`

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Klatka i zacięcia](02-klatka-i-zaciecia.md)
- **Cele nauki:**
  1. Rozpoznawać najczęstsze źródła wycieków pamięci we Flutterze (`AnimationController`, `TextEditingController`, `ScrollController`, `StreamSubscription`)
  2. Automatycznie wykrywać niezwolnione obiekty w testach widgetów za pomocą pakietu `leak_tracker_flutter_testing` (`experimentalLeakTesting`)
  3. Wiedzieć, kiedy używać karty Memory w DevTools (zrzuty sterty, Diff Snapshots) do diagnozy wycieków w działającej aplikacji

---

Wycieku zwykle nie widać przy ręcznym sprawdzaniu. Ekran otwarty trzeci raz działa tak samo jak za pierwszym, więc aplikacja z takim błędem przechodzi przeglądy i wydanie. Zgłoszenie przychodzi później i brzmi „po całym dniu robi się wolna”, bez kroków do odtworzenia, bo winny ekran otwiera się po drodze do innych.

Wyciek pamięci w aplikacji desktopowej lub webowej (która bywa otwarta w karcie przeglądarki przez cały dzień) objawia się stopniowym wzrostem zużycia RAM-u i coraz częstszymi pauzami odśmiecacza pamięci (GC). Typowa przyczyna we Flutterze: obiekt posiadający słuchaczy lub zasób natywny (`TextEditingController`, `AnimationController`, `ScrollController`, `FocusNode`, `StreamSubscription`) został utworzony w `State`, ale nigdy nie wywołano na nim `dispose()` ani `cancel()`.

Dart ma odśmiecacz pamięci, więc skąd wycieki? GC usuwa tylko obiekty, do których nic już się nie odwołuje. Kontroler, do którego zapisał się słuchacz, albo subskrypcja długo żyjącego strumienia pozostają osiągalne, a razem z nimi wszystko, co trzymają w domknięciach, często cały `State` zamkniętego ekranu. `dispose()` i `cancel()` zrywają te powiązania i zwalniają zasoby po stronie silnika.

## 1. Wykrywanie wycieków w testach przez `leak_tracker_flutter_testing`

Zamiast szukać brakujących `dispose()` ręcznie w przeglądach kodu, Flutter udostępnia oficjalny pakiet **`leak_tracker_flutter_testing`** (w `katalog_perf` w wersji `3.0.10`), zintegrowany bezpośrednio z `testWidgets` przez parametr `experimentalLeakTesting`. Klasy Fluttera wymagające sprzątania, np. `ChangeNotifier`, zgłaszają w testach swoje utworzenie i zwolnienie. Po ostatnim teście w pliku `leak_tracker` wypisuje obiekty, które powstały, ale nigdy nie dostały `dispose()`.

W `lib/narzedzia/wyciek_demo.dart` zestawiamy obok siebie dwa minimalne widgety: `PolePoprawne` (wywołuje `_kontroler.dispose()`) oraz `PoleZWyciekiem` (celowo pomija `dispose()`):

```dart
// plik: lib/narzedzia/wyciek_demo.dart
import 'package:material_ui/material_ui.dart';

/// Poprawny widget: zwalnia TextEditingController w dispose().
class PolePoprawne extends StatefulWidget {
  const PolePoprawne({super.key});

  @override
  State<PolePoprawne> createState() => _PolePoprawneState();
}

class _PolePoprawneState extends State<PolePoprawne> {
  final TextEditingController _kontroler = TextEditingController();

  @override
  void dispose() {
    _kontroler.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(controller: _kontroler);
}

/// Celowy błąd do demonstracji leak_tracker: brak dispose() kontrolera.
class PoleZWyciekiem extends StatefulWidget {
  const PoleZWyciekiem({super.key});

  @override
  State<PoleZWyciekiem> createState() => _PoleZWyciekiemState();
}

class _PoleZWyciekiemState extends State<PoleZWyciekiem> {
  final TextEditingController _kontroler = TextEditingController();

  @override
  Widget build(BuildContext context) => TextField(controller: _kontroler);
}
```

Śledzenie jest domyślnie wyłączone, żeby nie spowalniać testów. Włącza je `LeakTesting.enable()`. Wołamy je w pliku `test/flutter_test_config.dart`, który Flutter znajduje po nazwie i uruchamia przed testami z tego katalogu:

```dart
// plik: test/flutter_test_config.dart
import 'dart:async';

import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  LeakTesting.enable();
  await testMain();
}
```

W `test/pamiec_test.dart` pierwszy test potwierdza, że po odmontowaniu `PolePoprawne` (`pumpWidget(const SizedBox.shrink())`) nie zostają żadne niezwolnione obiekty `ChangeNotifier` / `TextEditingController`. Drugi pokazuje, jak w jednym teście celowo zignorować wyciek (`withIgnored(allNotDisposed: true)`). Bez tego `leak_tracker` zgłosiłby na końcu pliku niezwolniony `TextEditingController` i nazwę testu, w którym powstał. Parametr `experimentalLeakTesting` zmienia tylko ustawienia jednego testu; sam śledzenia nie włącza:

```dart
// plik: test/pamiec_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_perf/narzedzia/wyciek_demo.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('PolePoprawne nie zostawia niezwolnionych obiektów', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: PolePoprawne())),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  }, experimentalLeakTesting: LeakTesting.settings.withTrackedAll());

  testWidgets(
    'PoleZWyciekiem zgłasza wyciek notDisposed w leak_tracker',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: PoleZWyciekiem())),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
    experimentalLeakTesting: LeakTesting.settings.withTrackedAll().withIgnored(
      allNotDisposed: true,
    ),
  );
}
```

```console
$ flutter test -j 2 test/pamiec_test.dart
00:00 +2: All tests passed!
```

> **Pułapka:** bez `LeakTesting.enable()` oba testy przechodzą zawsze, także wtedy, gdy kontroler wycieka. Zanim uznasz zielony wynik za dowód, usuń na chwilę `withIgnored` i upewnij się, że test pada. To dobry nawyk przy każdym teście, który ma pilnować regresji.

> **Pułapka:** wyciek jest zgłaszany dopiero po ostatnim teście w pliku, w bloku `(tearDownAll)`, a nie przy teście, który go spowodował. Winowajcę wskazuje pole `test:` w raporcie. Odmontowywać widgetu ręcznie nie musisz, bo `testWidgets` po każdym teście sam usuwa drzewo, więc `dispose()` się wykonuje. Jawne `pumpWidget(const SizedBox.shrink())` przydaje się wtedy, gdy asercje mają sprawdzić coś już po sprzątaniu.

**Czego to nie złapie.** `leak_tracker` widzi tylko obiekty, które zgłaszają mu swoje życie. Zapomnianego `cancel()` na `StreamSubscription` nie zauważy i test przejdzie. Niezatrzymany `Timer` wykryje za to sam `testWidgets`, który kończy taki test błędem `A Timer is still pending`. Kolekcji rosnącej bez końca nie wykryje żadne z nich.

## 2. Karta Memory w Flutter DevTools

Testy `leak_tracker` łapią brakujące `dispose()`, ale nie zastąpią analizy sterty w działającej aplikacji (np. gdy nieskończenie rośnie `Map` w pamięci podręcznej). *Sterta* to obszar pamięci, w którym żyją obiekty, a jej *zrzut* to spis tego, co w niej jest w danej chwili. Jeden zrzut mówi niewiele, bo aplikacja zawsze ma tysiące obiektów, dlatego porównujesz dwa:
1. Uruchom aplikację w trybie `profile` (`flutter run -d macos --profile`).
2. W DevTools otwórz kartę **Memory → Diff Snapshots**.
3. Zrób zrzut sterty (#1), otwórz i zamknij badany ekran kilka razy, wymuś GC (ikona kosza), zrób zrzut (#2).
4. Porównaj różnicę (`Diff`) — każda klasa, której liczba instancji rośnie proporcjonalnie do liczby otwarć ekranu, jest podejrzanym o wyciek.

## Ćwiczenia

### Ćwiczenie 1: Cztery klasy, które zawsze wymagają sprzątania w `dispose()`

Wymień cztery typy obiektów z Fluttera lub Darta, których niezwolnienie w `State.dispose()` najczęściej powoduje wycieki pamięci.

<details><summary>Odpowiedź</summary>

1. `AnimationController` (utrzymuje aktywny `Ticker`),
2. `TextEditingController` / `ScrollController` / `FocusNode` (obiekty `ChangeNotifier` ze słuchaczami),
3. `StreamSubscription` (wymaga `cancel()`),
4. `Timer` (wymaga `cancel()`, szczególnie `Timer.periodic`) oraz natywne zasoby jak `FragmentShader` z [części 6, moduł 3.2](../../06-zaawansowany-interfejs/03-rysowanie/02-shadery.md).

Subskrypcji bez `cancel()` `leak_tracker` nie pokaże, więc pilnuj ich osobnym testem albo przeglądem kodu.

</details>

### Ćwiczenie 2: Co obejmuje `LeakTesting.enable()`?

Usuń z `PoleZWyciekiem` cały parametr `experimentalLeakTesting` i uruchom testy. Czy wyciek zostanie zgłoszony? Kiedy ten parametr jest potrzebny?

<details><summary>Odpowiedź</summary>

Tak, test pada. `LeakTesting.enable()` obejmuje wszystkie testy widgetów w katalogu `test/`, a domyślne ustawienia śledzą każdy obiekt, na którym nie wywołano `dispose()`. Parametr `experimentalLeakTesting` przydaje się, gdy jeden test ma mieć inne ustawienia: `withIgnored(...)` pomija znany wyciek, np. z cudzego pakietu, a `withTrackedAll()` przywraca śledzenie, jeśli w konfiguracji katalogu wyłączysz je przez `withIgnoredAll()`.

</details>

## Ściągawka

| Narzędzie / metoda | Zastosowanie |
|---|---|
| `leak_tracker_flutter_testing` | Automatyczne wykrywanie niezwolnionych obiektów (`notDisposed`) w `flutter test` |
| `LeakTesting.enable()` w `test/flutter_test_config.dart` | Włączenie śledzenia we wszystkich testach widgetów z katalogu |
| `experimentalLeakTesting: LeakTesting.settings.withTrackedAll()` / `.withIgnored(...)` | Ustawienia śledzenia dla jednego testu; działają dopiero po `LeakTesting.enable()` |
| `pumpWidget(const SizedBox.shrink())` | Odmontowanie widgetu, gdy test ma sprawdzić stan po `dispose()` |
| DevTools → Memory → Diff Snapshots | Porównanie liczby instancji na stercie przed i po akcji użytkownika |

## Podsumowanie

1. Najczęstsze wycieki we Flutterze wynikają z niezwolnionych kontrolerów, subskrypcji strumieni i timerów w `State.dispose()`.
2. `leak_tracker_flutter_testing` łapie brakujące `dispose()` podczas zwykłego `flutter test`, o ile włączysz go przez `LeakTesting.enable()`. Subskrypcji bez `cancel()` nie widzi.
3. Do diagnostyki rosnących kolekcji w działającej aplikacji używaj **Diff Snapshots** w karcie Memory w DevTools (w trybie `profile`).
4. W [module 2.5](05-isolate.md) przeniesiesz ciężkie obliczenia poza wątek UI za pomocą `Isolate.run` i `compute`.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.3 Silniki renderowania](03-silniki-renderowania.md) · **Następny moduł:** [2.5 Isolate'y w aplikacji](05-isolate.md) · [Spis treści](../../README.md#część-7-testy-i-wydajność)
