---
id: "1.2"
title: "Przejścia stron, Hero i fizyka gestów"
difficulty: "intermediate"
section: "01-animacje"
prerequisites:
  - "Animacje niejawne i jawne"
  - "Nawigacja z adresami: go_router"
---

# 1.2 Przejścia stron, `Hero` i fizyka gestów

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Animacje niejawne i jawne](01-animacje.md); z [części 1](../../README.md#część-1-flutter-od-podstaw) moduł [Nawigacja z adresami: go_router](../../01-podstawy/04-nawigacja/02-go-router.md)
- **Cele nauki:**
  1. Budować własne przejścia stron w `go_router` za pomocą `CustomTransitionPage`, z obsługą kierunku RTL i ustawienia ograniczania ruchu
  2. Przenosić wspólny element między ekranami za pomocą widgetu `Hero`
  3. Zastępować stały czas trwania symulacją fizyczną (`SpringSimulation`) uruchamianą przez `AnimationController.unbounded`
  4. Przekazywać prędkość gestu (`details.velocity.pixelsPerSecond`) do symulacji sprężyny, by ruch wyglądał naturalnie

---

W poprzednim module wszystkie animacje miały z góry ustalony czas trwania i krzywą. Przy kliknięciach i przełącznikach to działa, ale nie wystarcza w dwóch sytuacjach: gdy użytkownik przechodzi między ekranami w `go_router` i chce zachować ciągłość przestrzenną (wspólny element `Hero` + własne przejście strony) oraz gdy ruchem steruje bezpośrednio gest przeciągania.

Kiedy użytkownik chwyta kartę, ciągnie ją w bok i puszcza z określoną prędkością, stała krzywa 300 ms wygląda sztucznie — gubi pęd dłoni lub myszy. Zamiast krzywej czasowej używa się wtedy **symulacji fizycznej** z biblioteki `package:flutter/physics.dart`, najczęściej tłumionej sprężyny (`SpringSimulation`), która reaguje na prędkość początkową i sama wyznacza, kiedy obiekt się zatrzyma.

Obie sytuacje łączy to, że ruch zależy od czegoś, czego pojedynczy widget nie wie. Przy przejściu między ekranami stary i nowy widok przez chwilę istnieją jednocześnie, więc trzeba wskazać, który element jednego odpowiada któremu na drugim. Przy geście animacja zaczyna się tam, gdzie skończyła ręka, i powinna przejąć jej prędkość. Bez pierwszego obrazek na ekranie szczegółów pojawia się znikąd, a bez drugiego karta po puszczeniu porusza się tak samo po lekkim muśnięciu i po mocnym rzucie. Zbudujesz galerię z przejściem `Hero` oraz kartę na sprężynie, którą można rzucić i złapać w locie.

## 1. Klucze tłumaczeń modułu 1.2

Dopisz klucze z prefiksem `fizyka` do wszystkich trzech plików ARB.

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "fizykaTytulPrzejscia": "Przejścia i Hero",
  "@fizykaTytulPrzejscia": {
    "description": "Tytuł ekranu z przejściami go_router i Hero w module 1.2"
  },
  "fizykaTytulSprezyna": "Fizyka sprężyny",
  "@fizykaTytulSprezyna": {
    "description": "Tytuł ekranu z symulacją sprężyny w module 1.2"
  },
  "fizykaKartaPierwsza": "Wektor",
  "@fizykaKartaPierwsza": {
    "description": "Nazwa pierwszej karty w galerii Hero"
  },
  "fizykaKartaDruga": "Siatka",
  "@fizykaKartaDruga": {
    "description": "Nazwa drugiej karty w galerii Hero"
  },
  "fizykaKartaTrzecia": "Warstwa",
  "@fizykaKartaTrzecia": {
    "description": "Nazwa trzeciej karty w galerii Hero"
  },
  "fizykaWroc": "Wróć do galerii",
  "@fizykaWroc": {
    "description": "Przycisk powrotu z widoku szczegółów karty"
  },
  "fizykaNieZnaleziono": "Nie znaleziono tej strony.",
  "@fizykaNieZnaleziono": {
    "description": "Komunikat błędu w errorBuilder routera"
  },
  "fizykaPrzeciagnij": "Przeciągnij kartę i puść",
  "@fizykaPrzeciagnij": {
    "description": "Instrukcja na przeciąganej karcie ze sprężyną"
  },
  "fizykaPrzesuniecie": "Przesunięcie: {x}, {y} px",
  "@fizykaPrzesuniecie": {
    "description": "Współrzędne aktualnego przesunięcia karty w pikselach logicznych",
    "placeholders": {
      "x": {
        "type": "int"
      },
      "y": {
        "type": "int"
      }
    }
  }
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "fizykaTytulPrzejscia": "Transitions and Hero",
  "fizykaTytulSprezyna": "Spring physics",
  "fizykaKartaPierwsza": "Vector",
  "fizykaKartaDruga": "Grid",
  "fizykaKartaTrzecia": "Layer",
  "fizykaWroc": "Back to gallery",
  "fizykaNieZnaleziono": "This page was not found.",
  "fizykaPrzeciagnij": "Drag the card and release",
  "fizykaPrzesuniecie": "Offset: {x}, {y} px"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "fizykaTytulPrzejscia": "الانتقالات و Hero",
  "fizykaTytulSprezyna": "فيزياء النابض",
  "fizykaKartaPierwsza": "متجه",
  "fizykaKartaDruga": "شبكة",
  "fizykaKartaTrzecia": "طبقة",
  "fizykaWroc": "العودة إلى المعرض",
  "fizykaNieZnaleziono": "لم يتم العثور على هذه الصفحة.",
  "fizykaPrzeciagnij": "اسحب البطاقة ثم أفلتها",
  "fizykaPrzesuniecie": "الإزاحة: {x}، {y} بكسل"
```

Wygeneruj klasy lokalizacji:

```console
$ flutter gen-l10n
```

## 2. Niestandardowe przejścia w `go_router` i `Hero`

Domyślne przejścia stron (`MaterialPage`) pasują do aplikacji mobilnych, ale na desktopie i w przeglądarce często chcesz lżejszego efektu: krótkiego przenikania (`FadeTransition`) połączonego z delikatnym wsunięciem (`SlideTransition`) zgodnym z kierunkiem pisania (`Directionality.of(context)` — w języku arabskim wsunięcie idzie z przeciwnej strony).

W `go_router` zamiast `builder` używasz `pageBuilder` i zwracasz `CustomTransitionPage`:
- `transitionDuration` i `reverseTransitionDuration` pobierasz przez `czasy.czasDla(context, czasy.sredni)` — przy włączonym ograniczaniu ruchu czas automatycznie spada do `Duration.zero`.
- W `transitionsBuilder` łączysz `FadeTransition` i `SlideTransition`.
- Zawsze definiujesz `errorBuilder` (pamiętasz z [części 1](../../01-podstawy/04-nawigacja/02-go-router.md), że domyślna strona błędu `go_router` ma angielskie teksty na sztywno).

Wspólny element między ekranem galerii a ekranem szczegółów owijasz w `Hero(tag: 'ikona-${element.name}', child: ...)`. Gdy oba ekrany mają `Hero` z tym samym znacznikiem `tag`, Flutter w trakcie przejścia przenosi widget w warstwie `Overlay` i płynnie interpoluje jego położenie oraz rozmiar (z promienia `28` do `56`). `Overlay` to warstwa leżąca nad ekranami, dlatego lecący element nie jest przycinany przez żaden z nich. Przesunięcie w `SlideTransition` podaje się jako ułamek rozmiaru dziecka, nie w pikselach: `0.08` to 8% szerokości strony.

Najpierw definicja trasy z `CustomTransitionPage`:

```dart nocheck
        final czasy = context.czasyAnimacji;
        final czas = czasy.czasDla(context, czasy.sredni);
        return CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration: czas,
          reverseTransitionDuration: czas,
          child: EkranSzczegolow(element: element),
          transitionsBuilder: (context, animacja, _, child) {
            final kierunek = Directionality.of(context) == TextDirection.rtl
                ? -1.0
                : 1.0;
            final przesuniecie = Tween<Offset>(
              begin: Offset(0.08 * kierunek, 0),
              end: Offset.zero,
            ).chain(CurveTween(curve: czasy.krzywa));
            return FadeTransition(
              opacity: animacja,
              child: SlideTransition(
                position: animacja.drive(przesuniecie),
                child: child,
              ),
            );
          },
        );
```

> **Pułapka:** dwa widoczne jednocześnie widgety `Hero` na tym samym ekranie nie mogą mieć identycznego `tag` — Flutter rzuci wyjątek w czasie przelotu (`There are multiple heroes that share the same tag within a subtree`). Dlatego w znaczniku umieszczamy unikalną nazwę elementu (`'ikona-${element.name}'`).

`transitionsBuilder` wywołuje się wiele razy w trakcie przejścia, dlatego krzywą dokładamy przez `chain(CurveTween(...))` i `animacja.drive(...)`. Częsty zapis `.animate(CurvedAnimation(parent: animacja, ...))` przy każdym wywołaniu podpinałby do obiektu `animacja` kolejny `CurvedAnimation`, który zostaje tam aż do usunięcia trasy.

<details><summary>Pełny plik: <code>lib/m1_2/przejscia.dart</code> (216 linii)</summary>

```dart
// plik: lib/m1_2/przejscia.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../m1_1/czasy_animacji.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/wybor_jezyka.dart';

void main() => runApp(const ProviderScope(child: AplikacjaPrzejsc()));

enum ElementGalerii {
  wektor(Icons.polyline_outlined),
  siatka(Icons.grid_4x4_outlined),
  warstwa(Icons.layers_outlined);

  const ElementGalerii(this.ikona);

  final IconData ikona;

  String nazwa(AppLocalizations l10n) => switch (this) {
    ElementGalerii.wektor => l10n.fizykaKartaPierwsza,
    ElementGalerii.siatka => l10n.fizykaKartaDruga,
    ElementGalerii.warstwa => l10n.fizykaKartaTrzecia,
  };
}

GoRouter utworzRouterPrzejsc({String poczatek = '/'}) => GoRouter(
  initialLocation: poczatek,
  errorBuilder: (context, state) => Scaffold(
    appBar: AppBar(title: Text(context.l10n.fizykaTytulPrzejscia)),
    body: Center(child: Text(context.l10n.fizykaNieZnaleziono)),
  ),
  routes: [
    GoRoute(path: '/', builder: (context, state) => const EkranGalerii()),
    GoRoute(
      path: '/element/:id',
      pageBuilder: (context, state) {
        final id = state.pathParameters['id'];
        final element = ElementGalerii.values
            .where((e) => e.name == id)
            .firstOrNull;
        if (element == null) {
          return MaterialPage<void>(
            key: state.pageKey,
            child: Scaffold(
              appBar: AppBar(title: Text(context.l10n.fizykaTytulPrzejscia)),
              body: Center(child: Text(context.l10n.fizykaNieZnaleziono)),
            ),
          );
        }
        final czasy = context.czasyAnimacji;
        final czas = czasy.czasDla(context, czasy.sredni);
        return CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration: czas,
          reverseTransitionDuration: czas,
          child: EkranSzczegolow(element: element),
          transitionsBuilder: (context, animacja, _, child) {
            final kierunek = Directionality.of(context) == TextDirection.rtl
                ? -1.0
                : 1.0;
            final przesuniecie = Tween<Offset>(
              begin: Offset(0.08 * kierunek, 0),
              end: Offset.zero,
            ).chain(CurveTween(curve: czasy.krzywa));
            return FadeTransition(
              opacity: animacja,
              child: SlideTransition(
                position: animacja.drive(przesuniecie),
                child: child,
              ),
            );
          },
        );
      },
    ),
  ],
);

class AplikacjaPrzejsc extends StatefulWidget {
  const AplikacjaPrzejsc({super.key, this.poczatek = '/'});

  final String poczatek;

  @override
  State<AplikacjaPrzejsc> createState() => _AplikacjaPrzejscState();
}

class _AplikacjaPrzejscState extends State<AplikacjaPrzejsc> {
  late final GoRouter _router = utworzRouterPrzejsc(poczatek: widget.poczatek);

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.fizykaTytulPrzejscia,
      theme: motyw(Brightness.light)
          .copyWith(extensions: const [CzasyAnimacji.domyslne]),
      darkTheme: motyw(Brightness.dark)
          .copyWith(extensions: const [CzasyAnimacji.domyslne]),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: jezykUruchomienia(),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
      routerConfig: _router,
    );
  }
}

class EkranGalerii extends StatelessWidget {
  const EkranGalerii({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kolory = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.fizykaTytulPrzejscia)),
      body: Center(
        child: Wrap(
          spacing: 16,
          runSpacing: 16,
          alignment: WrapAlignment.center,
          children: [
            for (final element in ElementGalerii.values)
              Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => context.go('/element/${element.name}'),
                  child: SizedBox(
                    width: 160,
                    height: 140,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 12,
                      children: [
                        Hero(
                          tag: 'ikona-${element.name}',
                          child: CircleAvatar(
                            radius: 28,
                            backgroundColor: kolory.primaryContainer,
                            child: Icon(
                              element.ikona,
                              color: kolory.onPrimaryContainer,
                            ),
                          ),
                        ),
                        Text(
                          element.nazwa(l10n),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class EkranSzczegolow extends StatelessWidget {
  const EkranSzczegolow({super.key, required this.element});

  final ElementGalerii element;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kolory = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(element.nazwa(l10n))),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 24,
          children: [
            Hero(
              tag: 'ikona-${element.name}',
              child: CircleAvatar(
                radius: 56,
                backgroundColor: kolory.primaryContainer,
                child: Icon(
                  element.ikona,
                  size: 48,
                  color: kolory.onPrimaryContainer,
                ),
              ),
            ),
            Text(
              element.nazwa(l10n),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            FilledButton.tonal(
              onPressed: () => context.go('/'),
              child: Text(l10n.fizykaWroc),
            ),
          ],
        ),
      ),
    );
  }
}
```

</details>

W pełnym pliku oprócz samej trasy warto zauważyć trzy rzeczy. Router powstaje raz, w polu `late final` w `State`. Utworzony w `build` zaczynałby po każdej przebudowie aplikacji od `initialLocation`, więc użytkownik traciłby otwarty ekran. Parametr `poczatek` pozwala testowi wystartować od dowolnego adresu bez klikania. „Nie znaleziono” obsługujemy w dwóch miejscach, bo to dwa różne błędy: `errorBuilder` łapie ścieżkę, której nie ma w tabeli tras, a `pageBuilder` poprawną ścieżkę z nieznanym `id`, np. wpisanym ręcznie w pasku adresu przeglądarki. Bez tego drugiego sprawdzenia `element` byłby `null` i nie dałoby się zbudować ekranu szczegółów.

Widok ekranu galerii po polsku w jasnym motywie:

![Galeria kart z przejściami go_router i Hero](img/m1_2_przejscia.png)

## 3. Jak to działa: fizyka sprężyny i gesty

Standardowy `AnimationController` ogranicza swoją wartość do przedziału `[0.0, 1.0]`. Tymczasem sprężyna z niewielkim tłumieniem potrafi na chwilę **przekroczyć** punkt docelowy (overshoot, np. wartość `1.06`), zanim wyhamuje na `1.0`. Jeśli spróbujesz uruchomić ją na zwykłym kontrolerze, wartość zostanie przycięta do `1.0` i stracisz efekt sprężystości.

Dlatego do symulacji fizycznych tworzymy **`AnimationController.unbounded(vsync: this)`**, a uruchamiamy ją metodą `_kontroler.animateWith(symulacja)` zamiast `forward()`.

Symulacja działa inaczej niż krzywa. Nie ma zadanego czasu trwania: odpowiada tylko na pytanie, gdzie jest obiekt po `t` sekundach i czy już się zatrzymał. Jak długo potrwa ruch, wynika z parametrów sprężyny i prędkości początkowej. U nas kontroler prowadzi postęp powrotu od `0` (miejsce puszczenia) do `1` (środek), a `Offset.lerp` zamienia go na położenie. Dla wartości powyżej `1` `lerp` liczy dalej po tej samej prostej, więc karta przelatuje za środek i wraca.

`SpringDescription(mass: 1, stiffness: 180, damping: 16)` opisuje fizykę sprężyny:
- `mass` — masa obiektu (większa = większa bezwładność),
- `stiffness` — sztywność (większa = szybszy, bardziej zdecydowany powrót),
- `damping` — tłumienie (mniejsze = wyraźniejsze odbicie; większe = spokojne wyhamowanie bez drgań).

Gdy użytkownik puszcza kartę w `onPanEnd`, dostajemy wektor prędkości w pikselach na sekundę (`szczegoly.velocity.pixelsPerSecond`). Rzutujemy go na kierunek powrotu do środka i dzielimy przez dystans, aby uzyskać prędkość w jednostkach znormalizowanego postępu (`0` → `1`), której oczekuje `SpringSimulation`:

```dart nocheck
  void _uruchomPowrot(Offset predkoscPx) {
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _przesuniecie = Offset.zero);
      return;
    }
    _startPowrotu = _przesuniecie;
    final dystans = _startPowrotu.distance;
    if (dystans < 1) {
      setState(() => _przesuniecie = Offset.zero);
      return;
    }
    // Rzutujemy prędkość gestu na kierunek powrotu do środka.
    final kierunek = -_startPowrotu / dystans;
    final predkoscWzdluz =
        (predkoscPx.dx * kierunek.dx + predkoscPx.dy * kierunek.dy) / dystans;
    final symulacja = SpringSimulation(_sprezyna, 0, 1, predkoscWzdluz);
    _kontroler.animateWith(symulacja);
  }
```

Karta wraca zawsze po linii prostej: z prędkości gestu bierzemy tylko składową w stronę środka, a ruch w bok przepada. Pełny rzut wymagałby osobnej symulacji dla osi X i Y.

`onPanDown: (_) => _kontroler.stop()` przerywa symulację, gdy użytkownik złapie kartę w locie, i oddaje kontrolę wskaźnikowi. Po puszczeniu trzeba więc uruchomić powrót także wtedy, gdy wskaźnik się nie ruszył. Na tym ekranie o wskaźnik nie konkuruje żaden inny rozpoznawacz gestów, więc samo dotknięcie też kończy się `onPanEnd`, z zerową prędkością. `onPanCancel` przychodzi wtedy, gdy gest nie dochodzi do skutku, np. gdy ta sama karta leży na przewijanej liście i puszczasz ją bez ruchu. Obsługujemy oba wywołania, żeby karta po przeniesieniu w takie miejsce nie została w połowie drogi.

> **Pułapka:** `Transform.translate` przesuwa obraz, ale rodzic przyjmuje kliknięcia tylko we własnym prostokącie. Gdyby `Column` miała rozmiar swojej zawartości (`mainAxisSize: MainAxisSize.min` w `Center`), karty odciągniętej poza ten obszar nie dałoby się złapać. Dlatego `SizedBox.expand` rozciąga kolumnę na cały ekran pod paskiem.

<details><summary>Pełny plik: <code>lib/m1_2/sprezyna.dart</code> (120 linii)</summary>

```dart
// plik: lib/m1_2/sprezyna.dart
import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

void main() => runApp(
  const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranSprezyny())),
);

class EkranSprezyny extends StatefulWidget {
  const EkranSprezyny({super.key});

  @override
  State<EkranSprezyny> createState() => _EkranSprezynyState();
}

class _EkranSprezynyState extends State<EkranSprezyny>
    with SingleTickerProviderStateMixin {
  late final AnimationController _kontroler;
  Offset _przesuniecie = Offset.zero;
  Offset _startPowrotu = Offset.zero;

  static const _sprezyna = SpringDescription(
    mass: 1,
    stiffness: 180,
    damping: 16,
  );

  @override
  void initState() {
    super.initState();
    _kontroler = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        setState(() {
          _przesuniecie = Offset.lerp(
            _startPowrotu,
            Offset.zero,
            _kontroler.value,
          )!;
        });
      });
  }

  @override
  void dispose() {
    _kontroler.dispose();
    super.dispose();
  }

  void _uruchomPowrot(Offset predkoscPx) {
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _przesuniecie = Offset.zero);
      return;
    }
    _startPowrotu = _przesuniecie;
    final dystans = _startPowrotu.distance;
    if (dystans < 1) {
      setState(() => _przesuniecie = Offset.zero);
      return;
    }
    // Rzutujemy prędkość gestu na kierunek powrotu do środka.
    final kierunek = -_startPowrotu / dystans;
    final predkoscWzdluz =
        (predkoscPx.dx * kierunek.dx + predkoscPx.dy * kierunek.dy) / dystans;
    final symulacja = SpringSimulation(_sprezyna, 0, 1, predkoscWzdluz);
    _kontroler.animateWith(symulacja);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kolory = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.fizykaTytulSprezyna)),
      body: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 24,
          children: [
            Transform.translate(
              offset: _przesuniecie,
              child: GestureDetector(
                onPanDown: (_) => _kontroler.stop(),
                onPanUpdate: (szczegoly) =>
                    setState(() => _przesuniecie += szczegoly.delta),
                onPanEnd: (szczegoly) =>
                    _uruchomPowrot(szczegoly.velocity.pixelsPerSecond),
                onPanCancel: () => _uruchomPowrot(Offset.zero),
                child: Card(
                  color: kolory.secondaryContainer,
                  child: SizedBox(
                    width: 240,
                    height: 140,
                    child: Center(
                      child: Text(
                        l10n.fizykaPrzeciagnij,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(color: kolory.onSecondaryContainer),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Text(
              l10n.fizykaPrzesuniecie(
                _przesuniecie.dx.round(),
                _przesuniecie.dy.round(),
              ),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
```

</details>

Reszta pliku pilnuje przypadków brzegowych. `_startPowrotu` to kopia położenia z chwili puszczenia: `lerp` za każdym tyknięciem liczy od tego samego punktu. Gdyby liczył od bieżącego `_przesuniecie`, przekształcenia nakładałyby się i ruch przestałby wynikać z symulacji. Warunek `dystans < 1` chroni przed dzieleniem przez zero, gdy karta stoi już w środku, bo `kierunek` miałby wtedy współrzędne `NaN`. Przy ograniczonym ruchu karta wraca od razu, bez symulacji, więc użytkownik dostaje ten sam stan końcowy. `addListener` z `setState` przebudowuje cały ekran w każdej klatce powrotu. Przy jednej karcie i jednym napisie to w porządku; przy większym drzewie użyj `AnimatedBuilder`, jak w sekcji 4 modułu 1.1.

Widok ekranu ze sprężyną po arabsku (RTL) w ciemnym motywie:

![Karta ze sprężyną po arabsku w ciemnym motywie](img/m1_2_sprezyna_ar.png)

## 4. Testy przejść i gestu przeciągania

W `test/m1_2/fizyka_test.dart` sprawdzamy nawigację przez `go_router` i lot `Hero`, komunikat `errorBuilder` po angielsku oraz przeciągnięcie karty przez `tester.drag` i jej powrót do `Offset.zero` po wygaszeniu sprężyny (`pumpAndSettle`). Dwa ostatnie testy przerywają ten powrót. `tester.drag` wykonuje cały gest naraz, więc wystarcza tylko do rzucenia karty. Do złapania jej służy `tester.startGesture`: zwraca „palec”, który dotyka karty i czeka, więc można sprawdzić, że w tym czasie karta stoi:

<details><summary>Pełny plik: <code>test/m1_2/fizyka_test.dart</code> (127 linii)</summary>

```dart
// plik: test/m1_2/fizyka_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interfejs/m1_2/przejscia.dart';
import 'package:interfejs/m1_2/sprezyna.dart';
import 'package:interfejs/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('galeria otwiera szczegóły z Hero i pozwala wrócić', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(const ProviderScope(child: AplikacjaPrzejsc()));
    expect(find.text('Wektor'), findsOneWidget);

    await tester.tap(find.text('Wektor'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // W locie jest jedna ikona, większa niż w galerii i mniejsza niż docelowa.
    final ikona = find.widgetWithIcon(CircleAvatar, Icons.polyline_outlined);
    expect(ikona, findsOneWidget);
    expect(tester.getSize(ikona).width, inExclusiveRange(56, 112));

    await tester.pumpAndSettle();
    expect(find.text('Wróć do galerii'), findsOneWidget);
    expect(find.byType(Hero), findsOneWidget);

    await tester.tap(find.text('Wróć do galerii'));
    await tester.pumpAndSettle();
    expect(find.text('Siatka'), findsOneWidget);
  });

  testWidgets('nieznana trasa pokazuje ekran błędu po angielsku', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzejsc(poczatek: '/nie-ma')),
    );
    expect(find.text('This page was not found.'), findsOneWidget);
  });

  testWidgets('karta po przeciągnięciu wraca do środka na sprężynie', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranSprezyny())),
    );
    expect(find.text('Przesunięcie: 0, 0 px'), findsOneWidget);

    await tester.drag(find.byType(Card), const Offset(120, -40));
    await tester.pump();
    expect(find.text('Przesunięcie: 0, 0 px'), findsNothing);

    await tester.pumpAndSettle();
    expect(find.text('Przesunięcie: 0, 0 px'), findsOneWidget);
  });

  testWidgets('kartę można złapać w locie, a po dotknięciu wraca dalej', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranSprezyny())),
    );
    await tester.drag(find.byType(Card), const Offset(250, 180));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    // Dotknięcie bez ruchu: karta staje, a po puszczeniu znów wraca.
    final palec = await tester.startGesture(
      tester.getCenter(find.byType(Card)),
    );
    await tester.pump();
    final zatrzymana = tester.getCenter(find.byType(Card));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getCenter(find.byType(Card)), zatrzymana);

    await palec.up();
    await tester.pumpAndSettle();
    expect(find.text('Przesunięcie: 0, 0 px'), findsOneWidget);
  });

  testWidgets('gest przejęty przez listę nie zostawia karty w pół drogi', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    // Przewijany rodzic daje karcie konkurenta do gestu.
    await tester.pumpWidget(
      const ProviderScope(
        child: AplikacjaPrzykladu(
          ekran: SingleChildScrollView(
            child: SizedBox(height: 700, child: EkranSprezyny()),
          ),
        ),
      ),
    );
    // Pierwszy ruch przekracza próg gestu, dopiero drugi przesuwa kartę.
    final ruch = await tester.startGesture(tester.getCenter(find.byType(Card)));
    await ruch.moveBy(const Offset(50, 0));
    await ruch.moveBy(const Offset(200, 0));
    await ruch.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('Przesunięcie: 0, 0 px'), findsNothing);

    // Dotknięcie zatrzymuje powrót, a puszczenie bez ruchu anuluje gest.
    final palec = await tester.startGesture(
      tester.getCenter(find.byType(Card)),
    );
    await palec.up();
    await tester.pumpAndSettle();
    expect(find.text('Przesunięcie: 0, 0 px'), findsOneWidget);
  });
}
```

</details>

Lot `Hero` istnieje tylko w trakcie przejścia, więc pierwszy test zagląda w jego środek: po `pump()` uruchamiającym nawigację i kolejnych 100 ms ikona wektora jest jedna i ma szerokość między 56 px (galeria) a 112 px (szczegóły). Asercja `find.byType(Hero)` po zakończeniu przejścia tego nie zastąpi. Ekran galerii jest wtedy ukryty przed finderami, więc jeden `Hero` widać również przy niepasujących tagach.

Test łapania w locie opiera się na dwóch wywołaniach `getCenter`: jedno zapamiętuje położenie karty, a drugie, po 100 ms, musi dać ten sam punkt. Usunięcie `onPanDown` z ekranu daje w tym miejscu błąd, bo symulacja przesuwa kartę dalej, choć „palec” już na niej leży. Zwróć uwagę na parę `pump()` po `drag` i `pump(16 ms)`: pierwsze uruchamia `Ticker`, drugie przesuwa symulację, żeby łapana karta była rzeczywiście w locie.

Ostatni test pilnuje `onPanCancel`. Na samym `EkranSprezyny` rozpoznawacz przeciągania nie ma konkurencji, więc wygrywa arenę gestów także przy dotknięciu bez ruchu i kończy je wywołaniem `onPanEnd`. Dlatego test wstawia ekran w `SingleChildScrollView`: przewijanie w pionie zgłasza się do tego samego dotknięcia i po puszczeniu palca bez ruchu woła się już `onPanCancel`. Bez tego handlera `onPanDown` zatrzymałby sprężynę i nic by jej ponownie nie uruchomiło. Konkurencja zmienia też przeciąganie: ruch, który dopiero przekracza próg gestu, nie przesuwa jeszcze karty, stąd dwa wywołania `moveBy`.

```console
$ flutter analyze
No issues found!
$ flutter test -j 2 test/m1_2/fizyka_test.dart
00:00 +5: All tests passed!
```

## Ćwiczenia

### Ćwiczenie 1: Dlaczego `AnimationController.unbounded`?

Co zmieni się wizualnie w `EkranSprezyny`, jeśli zamienisz `AnimationController.unbounded(vsync: this)` na zwykły `AnimationController(vsync: this)` i zostawisz `SpringDescription(mass: 1, stiffness: 180, damping: 16)`?

<details><summary>Odpowiedź</summary>

Dla parametrów `mass: 1, stiffness: 180, damping: 16` sprężyna jest niedotłumiona (tłumienie krytyczne to $2\sqrt{1 \cdot 180} \approx 26{,}8$). Zwykły `AnimationController` obcina wartość do przedziału `[0.0, 1.0]`, więc karta uderzy w środek i zatrzyma się gwałtownie bez lekkiego przelotu na drugą stronę i wygaszenia drgań.

</details>

### Ćwiczenie 2: `FrictionSimulation` przy rzucie

W jakich sytuacjach zamiast `SpringSimulation` lepiej użyć `FrictionSimulation` z `package:flutter/physics.dart`?

<details><summary>Odpowiedź</summary>

`SpringSimulation` ma konkretny punkt docelowy, do którego obiekt ma wrócić (np. środek ekranu lub najbliższy punkt przyciągania). `FrictionSimulation` nie ma z góry ustalonego celu — zwalnia obiekt proporcjonalnie do oporu, więc nadaje się do swobodnego „rzutu” (fling), np. przesuwania mapy, przewijania listy albo rzucania płótna w edytorze diagramów.

</details>

## Ściągawka

| Klasa / metoda | Zastosowanie |
|---|---|
| `CustomTransitionPage` | Własne przejście strony w `go_router` (`pageBuilder`) |
| `Hero(tag: ..., child: ...)` | Płynne przeniesienie wspólnego elementu między dwoma ekranami |
| `AnimationController.unbounded` | Kontroler bez limitu `[0, 1]`, wymagany przez niedotłumione sprężyny |
| `SpringDescription(mass, stiffness, damping)` | Parametry fizyczne sprężyny |
| `SpringSimulation` + `animateWith` | Animacja powrotu do punktu docelowego uwzględniająca prędkość początkową |
| `FrictionSimulation` | Swobodne wyhamowanie z prędkości początkowej (efekt rzutu) |
| `GestureDetector.onPanDown` → `_kontroler.stop()` | Przerwanie symulacji w locie, gdy użytkownik ponownie chwyta element |

## Podsumowanie

1. `CustomTransitionPage` w `go_router` pozwala definiować własne przejścia stron zgodne z motywem, kierunkiem RTL i ograniczaniem ruchu.
2. `Hero` animuje wspólny element między ekranami na podstawie unikalnego `tag`.
3. Do animacji napędzanych gestami używaj `AnimationController.unbounded` z `SpringSimulation` (lub `FrictionSimulation`) i przekazuj prędkość z `onPanEnd`.
4. Przerywaj symulację w `onPanDown`, a uruchamiaj ją ponownie w `onPanEnd` i `onPanCancel`, żeby element nie utknął po samym dotknięciu.
5. W [module 2.1](../02-przewijanie/01-slivery.md) przejdziesz do protokołu sliverów: `CustomScrollView`, przyklejanych nagłówków i własnego `RenderSliver`.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.1 Animacje niejawne i jawne](01-animacje.md) · **Następny moduł:** [2.1 Slivery](../02-przewijanie/01-slivery.md) · [Spis treści](../../README.md#część-6-zaawansowany-interfejs)
