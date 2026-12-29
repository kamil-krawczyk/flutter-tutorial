---
id: "1.1"
title: "Animacje niejawne i jawne"
difficulty: "intermediate"
section: "01-animacje"
prerequisites:
  - "Projekt interfejs"
  - "Tokeny projektowe"
---

# 1.1 Animacje niejawne i jawne

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Projekt interfejs](../00-start/02-projekt.md); z [części 3](../../README.md#część-3-języki-i-motywy) moduł [Tokeny projektowe](../../03-jezyki-i-motywy/02-motywy/02-tokeny.md)
- **Cele nauki:**
  1. Przechowywać czasy trwania i krzywe animacji w rozszerzeniu motywu `ThemeExtension` zamiast wpisywać je na sztywno
  2. Respektować systemowe ustawienie ograniczania ruchu (`MediaQuery.disableAnimationsOf`)
  3. Używać animacji niejawnych (`AnimatedContainer`, `AnimatedSwitcher`, `TweenAnimationBuilder`) tam, gdzie wystarczy płynne przejście między dwoma stanami
  4. Sterować cyklem życia animacji jawnej przez `AnimationController`, `SingleTickerProviderStateMixin`, `CurvedAnimation` i `AnimatedBuilder` z parametrem `child`
  5. Testować postęp animacji w czasie przy użyciu `tester.pump(Duration)` i `tester.pumpAndSettle()`

---

Animacja pokazuje użytkownikowi, skąd wziął się nowy element i dokąd zniknął poprzedni. Flutter dzieli animacje na dwie rodziny. **Animacje niejawne** (implicit) same zarządzają zegarem — podajesz tylko nową wartość docelową, a widget płynnie do niej przechodzi. **Animacje jawne** (explicit) oddają ci w ręce obiekt `AnimationController`, dzięki czemu możesz je zatrzymywać, cofać, zapętlać i łączyć kilka przekształceń na jednej osi czasu.

Bez znajomości tego podziału ruch w aplikacji powstaje przypadkiem: jeden ekran dostaje przenikanie, drugi nic, a tam, gdzie gotowy widget nie wystarczył, ktoś uruchamia `Timer` i woła `setState` co kilkanaście milisekund. Taka animacja nie jest zsynchronizowana z odświeżaniem ekranu, przebudowuje więcej, niż trzeba, i przy niezatrzymanym zegarze działa dalej po wyjściu z widoku. Gotowe mechanizmy załatwiają to za ciebie, a wybór między obiema rodzinami sprowadza się do pytania, czy wystarczy powiedzieć „ma wyglądać tak”, czy trzeba sterować przebiegiem w czasie.

Najpierw jednak dwie sprawy, które trudno dodać później: stałe `Duration(milliseconds: 250)` rozrzucone po dziesiątkach plików oraz użytkownicy, którzy włączyli w systemie opcję „Ogranicz ruch”, bo ruch na ekranie im szkodzi.

Po nich przychodzą oba rodzaje animacji i testy, w których czas przesuwasz ręcznie.

## 1. Czasy trwania w motywie i ograniczanie ruchu

Jeśli czasy animacji trzymasz w `ThemeExtension` (znanym z [części 3](../../03-jezyki-i-motywy/02-motywy/02-tokeny.md)), cała aplikacja korzysta z tego samego rytmu: krótkich przejść dla mikrointerakcji (150 ms), średnich dla zmian układu kart (300 ms) i dłuższych dla złożonych ruchów (600 ms).

Drugą zaletą centralnego rozszerzenia jest jedno miejsce na obsługę `MediaQuery.disableAnimationsOf(context)`. W Chrome flaga ta odpowiada zapytaniu mediów `prefers-reduced-motion: reduce`, które przeglądarka wypełnia ustawieniem systemu. Natywna aplikacja macOS jej nie dostaje: silnik Fluttera 3.50 dla macOS nie przekazuje ustawienia „Ogranicz ruch” i `disableAnimations` ma tam zawsze wartość `false` ([część 3, moduł 2.3](../../03-jezyki-i-motywy/02-motywy/03-animacja.md#5-ograniczanie-animacji)). Jeśli to dla twoich użytkowników ważne, dodaj na desktopie własny przełącznik w ustawieniach aplikacji. Gdy flaga jest włączona, metoda `czasDla` zwraca `Duration.zero`, więc każda animacja niejawna przeskakuje do stanu docelowego. Sam `AnimationController` też reaguje na ograniczenie animacji, ale tylko skraca czas do 5%.

> **Jak czytać kod.** Pliki krótsze niż ~60 linii pokazujemy w całości. Dłuższe rozbijamy najpierw na fragmenty do omówienia, a pełny plik umieszczamy w rozwijanym bloku na końcu sekcji.

Zapisz rozszerzenie motywu w `lib/m1_1/czasy_animacji.dart`:

```dart
// plik: lib/m1_1/czasy_animacji.dart
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// Czasy trwania i krzywa animacji jako rozszerzenie motywu.
@immutable
class CzasyAnimacji extends ThemeExtension<CzasyAnimacji> {
  const CzasyAnimacji({
    required this.krotki,
    required this.sredni,
    required this.dlugi,
    required this.krzywa,
  });

  static const domyslne = CzasyAnimacji(
    krotki: Duration(milliseconds: 150),
    sredni: Duration(milliseconds: 300),
    dlugi: Duration(milliseconds: 600),
    krzywa: Curves.easeOutCubic,
  );

  final Duration krotki;
  final Duration sredni;
  final Duration dlugi;
  final Curve krzywa;

  /// Zwraca [bazowy] czas albo [Duration.zero], gdy system prosi o ograniczenie ruchu.
  Duration czasDla(BuildContext context, Duration bazowy) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : bazowy;

  @override
  CzasyAnimacji copyWith({
    Duration? krotki,
    Duration? sredni,
    Duration? dlugi,
    Curve? krzywa,
  }) => CzasyAnimacji(
    krotki: krotki ?? this.krotki,
    sredni: sredni ?? this.sredni,
    dlugi: dlugi ?? this.dlugi,
    krzywa: krzywa ?? this.krzywa,
  );

  @override
  CzasyAnimacji lerp(CzasyAnimacji? other, double t) {
    if (other == null) return this;
    Duration skaluj(Duration a, Duration b) => Duration(
      microseconds: lerpDouble(a.inMicroseconds, b.inMicroseconds, t)!.round(),
    );
    return CzasyAnimacji(
      krotki: skaluj(krotki, other.krotki),
      sredni: skaluj(sredni, other.sredni),
      dlugi: skaluj(dlugi, other.dlugi),
      krzywa: t < 0.5 ? krzywa : other.krzywa,
    );
  }
}

/// Skrót do odczytu [CzasyAnimacji] z aktualnego motywu.
extension CzasyZMotywu on BuildContext {
  CzasyAnimacji get czasyAnimacji =>
      Theme.of(this).extension<CzasyAnimacji>() ?? CzasyAnimacji.domyslne;
}
```

`lerp` jest obowiązkowe w każdym `ThemeExtension`. Flutter wywołuje je w trakcie płynnego przejścia między motywami, a o tym, jak połączyć dwie wartości, decydujesz ty: czasy interpolujemy przez `lerpDouble`, a krzywa przeskakuje w połowie, bo dwóch krzywych nie da się uśrednić.

## 2. Klucze tłumaczeń modułu 1.1

Zgodnie z zasadą tutorialu wszystkie etykiety przycisków i komunikatów trafiają do plików ARB z prefiksem `animacje`.

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "animacjeTytulNiejawne": "Animacje niejawne",
  "@animacjeTytulNiejawne": {
    "description": "Tytuł ekranu z animacjami niejawnymi w module 1.1"
  },
  "animacjeTytulJawne": "Animacja jawna",
  "@animacjeTytulJawne": {
    "description": "Tytuł ekranu z AnimationController w module 1.1"
  },
  "animacjeRozwin": "Rozwiń kartę",
  "@animacjeRozwin": {
    "description": "Przycisk rozwijający kartę w przykładzie animacji niejawnych"
  },
  "animacjeZwin": "Zwiń kartę",
  "@animacjeZwin": {
    "description": "Przycisk zwijający kartę w przykładzie animacji niejawnych"
  },
  "animacjePostep": "Postęp: {procent}%",
  "@animacjePostep": {
    "description": "Etykieta postępu w procentach",
    "placeholders": {
      "procent": {
        "type": "int"
      }
    }
  },
  "animacjeStart": "Uruchom",
  "@animacjeStart": {
    "description": "Przycisk uruchamiający AnimationController"
  },
  "animacjePauza": "Wstrzymaj",
  "@animacjePauza": {
    "description": "Przycisk wstrzymujący AnimationController"
  },
  "animacjeReset": "Od początku",
  "@animacjeReset": {
    "description": "Przycisk resetujący AnimationController"
  },
  "animacjeOgraniczonyRuch": "Tryb ograniczonego ruchu jest włączony",
  "@animacjeOgraniczonyRuch": {
    "description": "Informacja wyświetlana gdy system prosi o ograniczenie animacji"
  }
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "animacjeTytulNiejawne": "Implicit animations",
  "animacjeTytulJawne": "Explicit animation",
  "animacjeRozwin": "Expand card",
  "animacjeZwin": "Collapse card",
  "animacjePostep": "Progress: {procent}%",
  "animacjeStart": "Start",
  "animacjePauza": "Pause",
  "animacjeReset": "Reset",
  "animacjeOgraniczonyRuch": "Reduced motion is enabled"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "animacjeTytulNiejawne": "حركات ضمنية",
  "animacjeTytulJawne": "حركة صريحة",
  "animacjeRozwin": "توسيع البطاقة",
  "animacjeZwin": "طي البطاقة",
  "animacjePostep": "التقدم: {procent}%",
  "animacjeStart": "تشغيل",
  "animacjePauza": "إيقاف مؤقت",
  "animacjeReset": "إعادة ضبط",
  "animacjeOgraniczonyRuch": "وضع تقليل الحركة مفعل"
```

Po edycji plików ARB zaktualizuj wygenerowane klasy:

```console
$ flutter gen-l10n
```

## 3. Animacje niejawne: `AnimatedContainer`, `AnimatedSwitcher` i `TweenAnimationBuilder`

Animacje niejawne pasują tam, gdzie stan interfejsu można opisać jedną lub kilkoma zmiennymi (np. `_rozwinieta` i `_celPostepu`). Nie tworzysz kontrolera ani `TickerProvider` — robi to za ciebie klasa bazowa `ImplicitlyAnimatedWidget`.

Mechanizm jest wszędzie ten sam. Widget pamięta poprzednią wartość, a gdy przy przebudowie dostaje inną, przez czas `duration` pokazuje wartości pośrednie. *Krzywa* (`curve`) mówi, jak upływ czasu przekłada się na postęp zmiany: `easeOutCubic` rusza szybko i łagodnie hamuje. Jeśli nowa wartość przyjdzie w połowie ruchu, animacja skręca ku niej z miejsca, w którym akurat jest.

W przykładzie `lib/m1_1/niejawne.dart` łączymy trzy najważniejsze widgety tej grupy:
- **`AnimatedContainer`** płynnie zmienia szerokość, padding, kolor tła i zaokrąglenie narożników z jednej zmiany `setState`.
- **`AnimatedSwitcher`** krzyżowo przenika (`FadeTransition`) między starym a nowym dzieckiem, **pod warunkiem że dzieci różnią się kluczem** (`key: ValueKey(_rozwinieta)`). Bez klucza Flutter uzna, że to ten sam widget `Text` i podmieni napis natychmiast, bez animacji.
- **`TweenAnimationBuilder<double>`** pozwala animować dowolną wartość liczbową bez pisania własnego `StatefulWidget` z kontrolerem — tutaj płynnie przesuwa pasek postępu i licznik procentów. `Tween` (od *between*) opisuje przejście między wartościami; podajemy tylko `end`, więc każda zmiana rusza od wartości pokazywanej w tej chwili, a przy pierwszym zbudowaniu nic się nie porusza.

Najpierw fragment odpowiedzialny za kartę i pasek postępu:

```dart nocheck
              AnimatedContainer(
                duration: czas,
                curve: czasy.krzywa,
                width: _rozwinieta ? 360 : 220,
                padding: EdgeInsets.all(_rozwinieta ? 24 : 16),
                decoration: BoxDecoration(
                  color: _rozwinieta
                      ? kolory.primaryContainer
                      : kolory.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(_rozwinieta ? 24 : 12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    AnimatedSwitcher(
                      duration: czasy.czasDla(context, czasy.krotki),
                      child: Text(
                        _rozwinieta ? l10n.animacjeZwin : l10n.animacjeRozwin,
                        key: ValueKey(_rozwinieta),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: _rozwinieta
                                  ? kolory.onPrimaryContainer
                                  : kolory.onSurface,
                            ),
                      ),
                    ),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: _celPostepu),
                      duration: czas,
                      curve: czasy.krzywa,
                      builder: (context, wartosc, _) {
                        return Column(
                          spacing: 8,
                          children: [
                            LinearProgressIndicator(value: wartosc),
                            Text(
                              l10n.animacjePostep((wartosc * 100).round()),
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
```

> **Pułapka:** w `AnimatedSwitcher` dwa widgety tego samego typu (np. `Text` i `Text`) bez różnych kluczy nie uruchomią przejścia — `Element` zaktualizuje istniejący tekst w miejscu. Dawaj dzieciom `ValueKey` powiązany ze stanem, który ma wywołać animację.

`AnimatedContainer` ma też koszt, którego nie widać w kodzie: animowana szerokość i padding wymuszają w każdej klatce nowy układ karty i wszystkiego, co od niej zależy. Przy jednej karcie to bez znaczenia. W długiej liście tańsza będzie zmiana, która dotyczy samego malowania, np. kolor albo `Transform`.

<details><summary>Pełny plik: <code>lib/m1_1/niejawne.dart</code> (117 linii)</summary>

```dart
// plik: lib/m1_1/niejawne.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import 'czasy_animacji.dart';

void main() => runApp(
  ProviderScope(
    child: AplikacjaPrzykladu(
      motywJasny: motyw(Brightness.light)
          .copyWith(extensions: const [CzasyAnimacji.domyslne]),
      motywCiemny: motyw(Brightness.dark)
          .copyWith(extensions: const [CzasyAnimacji.domyslne]),
      ekran: const EkranNiejawnych(),
    ),
  ),
);

class EkranNiejawnych extends StatefulWidget {
  const EkranNiejawnych({super.key});

  @override
  State<EkranNiejawnych> createState() => _EkranNiejawnychState();
}

class _EkranNiejawnychState extends State<EkranNiejawnych> {
  bool _rozwinieta = false;
  double _celPostepu = 0.35;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kolory = Theme.of(context).colorScheme;
    final czasy = context.czasyAnimacji;
    final czas = czasy.czasDla(context, czasy.sredni);
    final ograniczonyRuch = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.animacjeTytulNiejawne)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 20,
            children: [
              if (ograniczonyRuch)
                Text(
                  l10n.animacjeOgraniczonyRuch,
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: kolory.tertiary),
                ),
              AnimatedContainer(
                duration: czas,
                curve: czasy.krzywa,
                width: _rozwinieta ? 360 : 220,
                padding: EdgeInsets.all(_rozwinieta ? 24 : 16),
                decoration: BoxDecoration(
                  color: _rozwinieta
                      ? kolory.primaryContainer
                      : kolory.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(_rozwinieta ? 24 : 12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    AnimatedSwitcher(
                      duration: czasy.czasDla(context, czasy.krotki),
                      child: Text(
                        _rozwinieta ? l10n.animacjeZwin : l10n.animacjeRozwin,
                        key: ValueKey(_rozwinieta),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: _rozwinieta
                                  ? kolory.onPrimaryContainer
                                  : kolory.onSurface,
                            ),
                      ),
                    ),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: _celPostepu),
                      duration: czas,
                      curve: czasy.krzywa,
                      builder: (context, wartosc, _) {
                        return Column(
                          spacing: 8,
                          children: [
                            LinearProgressIndicator(value: wartosc),
                            Text(
                              l10n.animacjePostep((wartosc * 100).round()),
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: () => setState(() {
                  _rozwinieta = !_rozwinieta;
                  _celPostepu = _rozwinieta ? 0.85 : 0.35;
                }),
                child: Text(
                  _rozwinieta ? l10n.animacjeZwin : l10n.animacjeRozwin,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```

</details>

Po uruchomieniu `flutter run -d chrome -t lib/m1_1/niejawne.dart` (lub `-d macos`) ekran wygląda tak:

![Animacje niejawne po polsku w jasnym motywie](img/m1_1_niejawne.png)

## 4. Jak to działa: animacja jawna i `AnimationController`

Gdy potrzebujesz pełnej kontroli — przycisku pauzy, cofania w połowie ruchu, synchronizacji kilku właściwości (np. obrotu i skali z różnymi krzywymi) albo podpięcia animacji bezpośrednio do `CustomPainter` — sięgasz po `AnimationController`.

`AnimationController` potrzebuje źródła tyknięć zsynchronizowanego z odświeżaniem ekranu (`vsync`). Dostarcza je domieszka `SingleTickerProviderStateMixin` (gdy stan ma jeden kontroler) lub `TickerProviderStateMixin` (gdy ma ich kilka). `vsync` dba o to, by animacja nie marnowała zasobów, gdy drzewo jest zasłonięte lub nieaktywne.

W środku są cztery klocki, które dobrze rozróżniać:

- **`Ticker`** wywołuje funkcję przy każdym odświeżeniu ekranu.
- **`AnimationController`** na podstawie tych wywołań prowadzi jedną liczbę, domyślnie od `0.0` do `1.0`, w czasie `duration`. Możesz ją puścić w przód, w tył, zatrzymać albo ustawić ręcznie.
- **`Tween`** przekłada tę liczbę na potrzebny zakres, np. skalę od `0.85` do `1.15` albo kąt od `0` do `2π`.
- **`CurvedAnimation`** nakłada krzywą, więc dwie właściwości napędzane jednym kontrolerem mogą poruszać się w różnym rytmie.

Kontroler powstaje w `initState`, ale czas z motywu trafia do niego w `didChangeDependencies`: w `initState` nie wolno jeszcze czytać `Theme.of(context)`, a `didChangeDependencies` uruchomi się ponownie po każdej zmianie motywu.

Zwróć uwagę na cztery rzeczy w `lib/m1_1/jawne.dart`:
1. **Parametr `child` w `AnimatedBuilder`** — statyczne pudełko z ikoną przekazujemy jako `child`, a nie budujemy go wewnątrz `builder`. Dzięki temu przy każdej z 60 klatek na sekundę przebudowują się tylko dwa lekkie widgety `Transform`, a całe wnętrze kontenera jest tworzone raz.
2. **Obsługa ograniczonego ruchu** — przy `MediaQuery.disableAnimationsOf(context)` metoda `_przelacz` zamiast `forward()`/`reverse()` ustawia `_kontroler.value` bezpośrednio na `1.0` albo `0.0`.
3. **Zawsze wołaj `_kontroler.dispose()`** w `dispose()` przed `super.dispose()`. W trybie debug Flutter zgłosi błąd, ale tylko wtedy, gdy animacja akurat trwa w chwili usuwania widgetu. Brak `dispose()` przy zatrzymanym kontrolerze przejdzie więc przez testy niezauważony.
4. **`addStatusListener` odświeża przycisk.** Etykieta „Uruchom”/„Wstrzymaj” zależy od `isAnimating`, a koniec animacji sam z siebie nie wywołuje `build`. Słuchacz statusu działa tylko przy zmianach stanu (start, koniec, cofanie), a nie w każdej klatce, więc `setState` jest tu tani. Metoda `stop()` nie zmienia statusu, dlatego `_przelacz` woła `setState` także sama.

Fragment konfiguracji kontrolera i krzywych:

```dart nocheck
  @override
  void initState() {
    super.initState();
    _kontroler = AnimationController(
      vsync: this,
      duration: CzasyAnimacji.domyslne.dlugi,
    )..addStatusListener((_) => setState(() {}));
    _skala = Tween<double>(
      begin: 0.85,
      end: 1.15,
    ).animate(CurvedAnimation(parent: _kontroler, curve: Curves.easeInOut));
    _obrot = Tween<double>(begin: 0, end: 2 * math.pi).animate(
      CurvedAnimation(parent: _kontroler, curve: Curves.easeInOutCubic),
    );
  }
```

A tak wygląda `AnimatedBuilder` z wydzielonym `child` oraz `ListenableBuilder` aktualizujący wyłącznie napis z procentem postępu:

```dart nocheck
            AnimatedBuilder(
              animation: _kontroler,
              builder: (context, child) => Transform.rotate(
                angle: _obrot.value,
                child: Transform.scale(scale: _skala.value, child: child),
              ),
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  color: kolory.primaryContainer,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: kolory.primary, width: 2),
                ),
                child: Icon(
                  Icons.explore_outlined,
                  size: 48,
                  color: kolory.onPrimaryContainer,
                ),
              ),
            ),
            ListenableBuilder(
              listenable: _kontroler,
              builder: (context, _) => Text(
                l10n.animacjePostep((_kontroler.value * 100).round()),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
```

<details><summary>Pełny plik: <code>lib/m1_1/jawne.dart</code> (148 linii)</summary>

```dart
// plik: lib/m1_1/jawne.dart
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import 'czasy_animacji.dart';

void main() => runApp(
  ProviderScope(
    child: AplikacjaPrzykladu(
      motywJasny: motyw(Brightness.light)
          .copyWith(extensions: const [CzasyAnimacji.domyslne]),
      motywCiemny: motyw(Brightness.dark)
          .copyWith(extensions: const [CzasyAnimacji.domyslne]),
      ekran: const EkranJawnych(),
    ),
  ),
);

class EkranJawnych extends StatefulWidget {
  const EkranJawnych({super.key});

  @override
  State<EkranJawnych> createState() => _EkranJawnychState();
}

class _EkranJawnychState extends State<EkranJawnych>
    with SingleTickerProviderStateMixin {
  late final AnimationController _kontroler;
  late Animation<double> _obrot;
  late Animation<double> _skala;

  @override
  void initState() {
    super.initState();
    _kontroler = AnimationController(
      vsync: this,
      duration: CzasyAnimacji.domyslne.dlugi,
    )..addStatusListener((_) => setState(() {}));
    _skala = Tween<double>(
      begin: 0.85,
      end: 1.15,
    ).animate(CurvedAnimation(parent: _kontroler, curve: Curves.easeInOut));
    _obrot = Tween<double>(begin: 0, end: 2 * math.pi).animate(
      CurvedAnimation(parent: _kontroler, curve: Curves.easeInOutCubic),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final czasy = context.czasyAnimacji;
    _kontroler.duration = czasy.dlugi;
  }

  @override
  void dispose() {
    _kontroler.dispose();
    super.dispose();
  }

  void _przelacz() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _kontroler.value = _kontroler.value < 0.5 ? 1.0 : 0.0;
      setState(() {});
      return;
    }
    if (_kontroler.isAnimating) {
      _kontroler.stop();
    } else if (_kontroler.isCompleted) {
      _kontroler.reverse();
    } else {
      _kontroler.forward();
    }
    setState(() {});
  }

  void _resetuj() {
    _kontroler.reset();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kolory = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.animacjeTytulJawne)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 24,
          children: [
            AnimatedBuilder(
              animation: _kontroler,
              builder: (context, child) => Transform.rotate(
                angle: _obrot.value,
                child: Transform.scale(scale: _skala.value, child: child),
              ),
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  color: kolory.primaryContainer,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: kolory.primary, width: 2),
                ),
                child: Icon(
                  Icons.explore_outlined,
                  size: 48,
                  color: kolory.onPrimaryContainer,
                ),
              ),
            ),
            ListenableBuilder(
              listenable: _kontroler,
              builder: (context, _) => Text(
                l10n.animacjePostep((_kontroler.value * 100).round()),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                FilledButton(
                  onPressed: _przelacz,
                  child: Text(
                    _kontroler.isAnimating
                        ? l10n.animacjePauza
                        : l10n.animacjeStart,
                  ),
                ),
                OutlinedButton(
                  onPressed: _resetuj,
                  child: Text(l10n.animacjeReset),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
```

</details>

Widok ekranu animacji jawnej po angielsku w ciemnym motywie:

![Animacja jawna po angielsku w ciemnym motywie](img/m1_1_jawne_en.png)

## 5. Testowanie animacji w czasie

W testach widgetów czas nie płynie sam — steruje nim sztuczny zegar `FakeAsync`. Dlatego testy animacji są szybkie i deterministyczne:
- `tester.pump(Duration(milliseconds: 300))` przesuwa zegar o 300 ms i renderuje jedną klatkę;
- `tester.pumpAndSettle()` przesuwa zegar klatka po klatce, aż wszystkie aktywne `Ticker`y się zatrzymają (uwaga: przy animacji zapętlonej przez `repeat()` zakończy się błędem przekroczenia limitu czasu).

> **Pułapka:** po wywołaniu `tester.tap(...)`, które uruchamia `AnimationController.forward()`, pierwsze wywołanie `pump()` dopiero rejestruje czas startu `Ticker`a (`t = 0`). Jeśli od razu napiszesz `await tester.pump(Duration(milliseconds: 300))` bez wcześniejszego `await tester.pump()`, kontroler w tej klatce wciąż będzie miał wartość `0.0`. Zawsze najpierw wywołaj `await tester.pump()`, a dopiero potem `await tester.pump(czas)`.

Testy w `test/m1_1/animacje_test.dart` weryfikują interpolację `CzasyAnimacji.lerp`, animację niejawną, natychmiastowy przeskok przy `disableAnimations: true` oraz płynny postęp po angielsku. Ograniczenie ruchu udaje w nich widget `MediaQuery` z `disableAnimations: true`, a sprawdzenie „50% po 300 ms” działa dlatego, że kontroler ma 600 ms, a jego wartość, którą pokazuje licznik, rośnie liniowo (krzywe z `CurvedAnimation` dotyczą tylko skali i obrotu):

<details><summary>Pełny plik: <code>test/m1_1/animacje_test.dart</code> (98 linii)</summary>

```dart
// plik: test/m1_1/animacje_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interfejs/m1_1/czasy_animacji.dart';
import 'package:interfejs/m1_1/jawne.dart';
import 'package:interfejs/m1_1/niejawne.dart';
import 'package:interfejs/wspolne/aplikacja.dart';
import 'package:interfejs/wspolne/motyw.dart';
import 'package:material_ui/material_ui.dart';

Widget _opakuj(Widget ekran, {bool ograniczRuch = false}) => ProviderScope(
  child: MediaQuery(
    data: MediaQueryData(disableAnimations: ograniczRuch),
    child: AplikacjaPrzykladu(
      motywJasny: motyw(Brightness.light)
          .copyWith(extensions: const [CzasyAnimacji.domyslne]),
      ekran: ekran,
    ),
  ),
);

void main() {
  test('CzasyAnimacji.lerp interpoluje czasy trwania', () {
    const a = CzasyAnimacji(
      krotki: Duration(milliseconds: 100),
      sredni: Duration(milliseconds: 200),
      dlugi: Duration(milliseconds: 400),
      krzywa: Curves.linear,
    );
    const b = CzasyAnimacji(
      krotki: Duration(milliseconds: 300),
      sredni: Duration(milliseconds: 600),
      dlugi: Duration(milliseconds: 800),
      krzywa: Curves.easeOut,
    );
    final polowa = a.lerp(b, 0.5);
    expect(polowa.krotki, const Duration(milliseconds: 200));
    expect(polowa.sredni, const Duration(milliseconds: 400));
    expect(polowa.dlugi, const Duration(milliseconds: 600));
    expect(polowa.krzywa, Curves.easeOut);
  });

  testWidgets('animacja niejawna zmienia postęp po kliknięciu', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(_opakuj(const EkranNiejawnych()));
    await tester.pumpAndSettle();
    expect(find.text('Postęp: 35%'), findsOneWidget);

    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.text('Postęp: 85%'), findsOneWidget);
  });

  testWidgets('animacja jawna przeskakuje od razu przy ograniczonym ruchu', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      ProviderScope(
        child: AplikacjaPrzykladu(
          motywJasny: motyw(Brightness.light)
              .copyWith(extensions: const [CzasyAnimacji.domyslne]),
          ekran: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: EkranJawnych(),
          ),
        ),
      ),
    );
    expect(find.text('Postęp: 0%'), findsOneWidget);

    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(find.text('Postęp: 100%'), findsOneWidget);
  });

  testWidgets('animacja jawna działa po angielsku i osiąga 100% po czasie', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(_opakuj(const EkranJawnych()));
    expect(find.text('Progress: 0%'), findsOneWidget);

    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Progress: 50%'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Progress: 100%'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
  });
}
```

</details>

Uruchom analizę i testy:

```console
$ flutter analyze
No issues found!
$ flutter test -j 2 test/m1_1/animacje_test.dart
00:00 +4: All tests passed!
```

## Ćwiczenia

### Ćwiczenie 1: Dlaczego `ListenableBuilder` zamiast `setState`?

W `EkranJawnych` można by w `initState` dodać `_kontroler.addListener(() => setState(() {}))` i zrezygnować z `AnimatedBuilder` oraz `ListenableBuilder`. Co wtedy działoby się w fazie `build` każdej klatki animacji?

<details><summary>Odpowiedź</summary>

Każde tyknięcie `Ticker`a (60 lub 120 razy na sekundę) przebudowywałoby cały `EkranJawnych`: `Scaffold`, `AppBar`, przyciski `FilledButton` i `OutlinedButton` oraz kontener z ikoną. Z `AnimatedBuilder(child: ...)` i `ListenableBuilder` przebudowują się wyłącznie dwa małe poddrzewa, które zależą od wartości kontrolera.

</details>

### Ćwiczenie 2: Zapętlona animacja w teście

Dlaczego test wywołujący `await tester.pumpAndSettle()` na ekranie z `_kontroler.repeat()` zawsze zakończy się błędem, i jak taki ekran przetestować?

<details><summary>Odpowiedź</summary>

`pumpAndSettle` czeka, aż nie będzie żadnych zaplanowanych klatek animacji. Zapętlony kontroler planuje kolejną klatkę w nieskończoność, więc `pumpAndSettle` przekracza limit czasu (domyślnie 10 minut sztucznego zegara). Zamiast niego użyj jawnych kroków `await tester.pump(const Duration(milliseconds: 200))` i sprawdzaj stan w wybranych momentach.

</details>

## Ściągawka

| Narzędzie / klasa | Kiedy używać |
|---|---|
| `ThemeExtension<CzasyAnimacji>` | Centralne czasy i krzywe animacji w motywie zamiast stałych w widgetach |
| `MediaQuery.disableAnimationsOf(context)` | Wykrywanie systemowej opcji „Ogranicz ruch” (`prefers-reduced-motion`) |
| `AnimatedContainer` / `AnimatedOpacity` | Proste przejścia między stanami bez własnego kontrolera |
| `AnimatedSwitcher` | Płynna podmiana widgetu na inny (wymaga różnych `Key` dla tego samego typu) |
| `TweenAnimationBuilder<T>` | Animacja dowolnej wartości bez tworzenia `AnimationController` |
| `AnimationController` + `SingleTickerProviderStateMixin` | Pełna kontrola: pauza, cofanie, powtarzanie, wiele krzywych na jednej osi czasu |
| `AnimatedBuilder(child: ...)` | Izolacja przebudowy tylko do transformacji; statyczne `child` nie jest przebudowywane |
| `tester.pump(Duration)` / `pumpAndSettle()` | Deterministyczne testowanie klatek pośrednich i stanu końcowego animacji |

## Podsumowanie

1. Czasy trwania i krzywe animacji warto trzymać w `ThemeExtension`, a przed uruchomieniem animacji sprawdzać `MediaQuery.disableAnimationsOf(context)`.
2. Animacje niejawne (`AnimatedContainer`, `AnimatedSwitcher`, `TweenAnimationBuilder`) zdejmują z ciebie zarządzanie kontrolerem i `dispose()`.
3. Gdy potrzebujesz pauzy, cofania lub synchronizacji wielu przekształceń, użyj `AnimationController` z `SingleTickerProviderStateMixin` i zawsze zwalniaj go w `dispose()`.
4. Parametr `child` w `AnimatedBuilder` chroni statyczne poddrzewa przed przebudową w każdej klatce.
5. W [module 1.2](02-przejscia-i-fizyka.md) przejdziesz do niestandardowych przejść tras w `go_router`, animacji `Hero` i gestów napędzanych fizyką sprężyny.

<!-- nawigacja -->

---

**Poprzedni moduł:** [0.2 Projekt interfejs](../00-start/02-projekt.md) · **Następny moduł:** [1.2 Przejścia stron, Hero i fizyka gestów](02-przejscia-i-fizyka.md) · [Spis treści](../../README.md#część-6-zaawansowany-interfejs)
