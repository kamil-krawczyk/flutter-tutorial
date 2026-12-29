---
id: "2.3"
title: "Animacja zmiany motywu"
difficulty: "intermediate"
section: "02-motywy"
prerequisites:
  - "Tokeny projektowe"
  - "Przełączanie języka w trakcie działania"
---

# 2.3 Animacja zmiany motywu

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Tokeny projektowe](02-tokeny.md), [Przełączanie języka w trakcie działania](../01-jezyki/04-przelaczanie.md); z części 2 moduł [Ustawienia: język i motyw jako providery](../../02-riverpod/02-aplikacja/07-ustawienia.md)
- **Cele nauki:**
  1. Wiedzieć, jak `MaterialApp` animuje zmianę motywu i jak ustawić czas i krzywą przejścia
  2. Przewidzieć, które części `ThemeData` przenikają się płynnie, a które przeskakują
  3. Napisać `lerp` rozszerzenia tak, żeby tokeny nie przeskakiwały, i rozpoznać błędne wersje
  4. Przełączać i zapamiętywać tryb motywu synchronicznym providerem
  5. Uszanować prośbę systemu o ograniczenie animacji i wiedzieć, które platformy ją zgłaszają
  6. Rozumieć koszt przejścia i nie uruchamiać go bez potrzeby
  7. Testować animację motywu przez `pump(duration)`

---

Z [części 1](../../01-podstawy/02-wyglad/01-motyw.md) i z [modułu 2.7 części 2](../../02-riverpod/02-aplikacja/07-ustawienia.md) wiesz, że `MaterialApp` nie przeskakuje między motywami, tylko przenika je przez 200 ms. Tamte moduły na tym poprzestały. Ten sprawdza, co dokładnie dzieje się w tych 200 ms: skąd biorą się kolory pośrednie, dlaczego jasność motywu zmienia się w połowie, co robią z tokenami z [modułu 2.2](02-tokeny.md) błędnie napisane `lerp`, ile przebudów kosztuje jedno przejście i co, gdy użytkownik poprosił system o ograniczenie animacji.

Dla palety i komponentów Flutter liczy kolory pośrednie sam, choć i tam w połowie drogi zdarzają się niespodzianki. Za własne rozszerzenia odpowiadasz ty: błąd w `lerp` widać jako skok koloru w środku płynnej zmiany, a brak rozszerzenia w jednym z motywów wychodzi dopiero wtedy, gdy ktoś się na ten motyw przełączy.

Zbudujesz ekran z przełącznikiem trybu (jasny, ciemny, jak w systemie) nad kartami projektów z modułu 2.2. Tryb zapamięta synchroniczny provider w stylu [modułu 1.4](../01-jezyki/04-przelaczanie.md), a testy sprawdzą motyw w konkretnych chwilach przejścia.

## 1. `AnimatedTheme` w `MaterialApp`

`MaterialApp` wybiera motyw w `_materialBuilder` (`material_ui/lib/src/app.dart`): z `theme`, `darkTheme`, `themeMode`, jasności platformy i wysokiego kontrastu. Wybrany `ThemeData` nie trafia od razu do widgetu `Theme`, tylko do **`AnimatedTheme`** z czasem `themeAnimationDuration` (domyślnie `kThemeAnimationDuration`, czyli 200 ms) i krzywą `themeAnimationCurve` (domyślnie `Curves.linear`). Trzeci parametr, `themeAnimationStyle`, nadpisuje oba, a wartość `AnimationStyle.noAnimation` zamienia `AnimatedTheme` na zwykły `Theme`.

`AnimatedTheme` to widget animowany niejawnie (`ImplicitlyAnimatedWidget`), jak `AnimatedContainer`. Nie trzeba mu mówić „animuj”, wystarczy podać nowe dane:

```mermaid
flowchart TD
    klik(["użytkownik wybiera „Ciemny”"]) --> ustaw["WybranyMotyw.ustaw(dark):<br/>stan od razu, zapis w tle"]
    ustaw --> app["AplikacjaMotywu.build:<br/>MaterialApp(themeMode: dark)"]
    app --> por{"nowy ThemeData<br/>różny (!=) od celu?"}
    por -- nie --> nic["bez animacji"]
    por -- tak --> start["AnimatedTheme: begin = motyw z tej klatki,<br/>end = nowy, start od t = 0"]
    start --> klatka["klatka: Theme(data:<br/>ThemeData.lerp(begin, end, krzywa(t)))"]
    klatka --> zal["przebudowa widgetów<br/>zależnych od Theme.of"]
    zal --> koniec{"t = 1?"}
    koniec -- nie --> klatka
    koniec -- tak --> cel["Theme(data: end):<br/>dokładnie nowy motyw"]
```

Według źródeł (`widgets/implicit_animations.dart`, `material_ui/lib/src/theme.dart`):

1. Przy każdej przebudowie `AnimatedTheme` porównuje nowe dane z celem bieżącej animacji przez `!=`, czyli `ThemeData ==`. Gdy są różne, początkiem staje się motyw z bieżącej klatki (także w środku poprzedniego przejścia), końcem nowy motyw, i animacja rusza od zera.
2. W każdej klatce `ThemeDataTween` liczy `ThemeData.lerp(begin, end, t)`, gdzie `t` to postęp po przejściu przez krzywą, a `AnimatedTheme` buduje z wyniku zwykły `Theme`.
3. `Tween.transform` dla `t` równego 0 i 1 nie woła `lerp`, tylko zwraca `begin` albo `end`. Ostatnia klatka ma więc dokładnie nowy motyw, a nie wynik interpolacji. To będzie ważne w sekcji 3.

Dla tła palety wygląda to tak: po 50 ms to `Color.lerp(jasne, ciemne, 0.25)`, po 100 ms połowa drogi, po 200 ms paleta ciemna.

To samo przejście uruchamia każda inna zmiana wybranego motywu, nie tylko `themeMode`. W trybie „jak w systemie” przenika się także zmiana jasności systemu. Zmiana języka, jak pokazał [moduł 1.4](../01-jezyki/04-przelaczanie.md#1-co-się-dzieje-po-zmianie-języka), animacji nie ma.

## 2. `ThemeData.lerp`: co się przenika, a co przeskakuje

`ThemeData.lerp` (`theme_data.dart`) buduje nowy `ThemeData.raw` pole po polu. Pola, dla których istnieje sensowna interpolacja, interpoluje, a pozostałe przełącza w połowie: `t < 0.5 ? a.pole : b.pole`.

| Przenikają się | Przeskakują przy `t = 0,5` |
|---|---|
| `colorScheme` (każda rola przez `Color.lerp`) | `brightness` (w `ColorScheme.lerp`), więc też `ThemeData.brightness` |
| `textTheme`, `primaryTextTheme`, `typography` | `platform` |
| motywy komponentów: `cardTheme`, `filledButtonTheme`, `appBarTheme` i większość innych | `materialTapTargetSize`, `pageTransitionsTheme`, `splashFactory`, `useMaterial3` |
| `visualDensity`, `iconTheme` | `inputDecorationTheme`, `buttonTheme`, `cupertinoOverrideTheme` |
| `extensions` (przez `lerp` każdego rozszerzenia) | |

Przeskok widać, gdy porównasz wynik dla `t` równego 0,49 i 0,5. Dwie konsekwencje dla twojego kodu:

- **Kod, który wybiera coś według `Theme.of(context).brightness`, przełącza się w połowie przejścia**, a nie płynnie. Jeśli ikona słońca i księżyca zależy od jasności, zmieni się w 100. milisekundzie.
- **`inputDecorationTheme` nie ma interpolacji.** Pola tekstowe z motywem, który różni się między jasnym a ciemnym (np. wypełnieniem), zmienią wygląd skokowo. Kolory pól z palety przenikną się normalnie, bo pole tekstowe bierze je z `colorScheme`.

### Połowa drogi

Interpolacja w sRGB ma jedną nieprzyjemną cechę przy przejściu jasny ↔ ciemny. Tło idzie od prawie białego do prawie czarnego, a tekst odwrotnie, więc w połowie oba są szare. Kontrast `onSurface` na `surface` wynosi w połowie przejścia poniżej 1,2 (w jasnym motywie ponad 15). Tak wygląda ekran tego modułu w trakcie przełączania na ciemny:

![Ekran „Motyw w locie” w połowie przejścia z jasnego na ciemny: wszystko szare, tytuł paska, nazwy projektów i napisy na znacznikach statusów prawie niewidoczne, znaczniki jako kolorowe plamy; tylko linie „Ukończono 12 z 12 zadań” itd. są nadal ciemne i czytelne](img/m2_3_w_polowie.png)

Trwa to kilka klatek, więc w zwykłym użyciu nikt tego nie zauważy, ale to jeden z powodów, żeby przejście było krótkie. Zrzut pokazuje też drugą rzecz: linie „Ukończono…” są ciemniejsze od reszty tekstu.

> **Pułapka:** tekst bez własnego stylu „goni” motyw z opóźnieniem. Bierze kolor z `DefaultTextStyle`, który ustawia najbliższy widget `Material` (tu: karta), a `Material` robi to przez `AnimatedDefaultTextStyle` z własnym czasem `kThemeChangeDuration`, 200 ms (`material.dart`). W każdej klatce przejścia motywu ta druga animacja dostaje nowy cel i rusza od nowa, więc zostaje w tyle. W chwili, gdy motyw jest już ciemny, kolor takiego tekstu nadal nie jest docelowy. Staje się nim dopiero 200 ms później. Teksty ze stylem z `textTheme` (`style: tekst.titleMedium`) zmieniają się razem z motywem.

## 3. `lerp` w rozszerzeniach

`ThemeData.lerp` woła `lerp` każdego rozszerzenia (moduł 2.2, sekcja 2), więc o tym, jak przechodzą tokeny, decyduje twój kod. `KoloryStatusow.lerp` interpoluje każdą rolę przez `Color.lerp`, dlatego znaczniki na zrzucie wyżej są w połowie drogi, tak jak tło.

Jak wygląda błędne `lerp`? Najczęstsze skróty to dwa:

- `t < 0.5 ? this : other`: token przeskakuje w połowie, a reszta ekranu przechodzi płynnie (ćwiczenie 1),
- `=> this`, czyli bez interpolacji:

```dart nocheck
  Leniwe lerp(Leniwe? other, double t) => this;
```

> **Pułapka:** `lerp`, które zwraca `this`, nie zostawia starych tokenów na zawsze, choć tak wygląda w kodzie. Przez całe przejście zwraca stary token, a w ostatniej klatce `Tween.transform(1.0)` zwraca motyw docelowy bez wołania `lerp` (sekcja 1). Tokeny stoją więc w miejscu, kiedy wszystko inne się przenika, i przeskakują na samym końcu. Przy domyślnych 200 ms po 190 ms nadal widać stary token.

Trzeci przypadek to rozszerzenie, którego brak w jednym z motywów. Dla rozszerzenia obecnego tylko w motywie startowym `ThemeData.lerp` woła `lerp(null, t)`, które zwraca stare wartości, a ostatnia klatka zabiera rozszerzenie całkiem. Skutki opisuje ćwiczenie 2.

## 4. Przełącznik trybu w trakcie działania

### Provider

[Riverpod 2.7](../../02-riverpod/02-aplikacja/07-ustawienia.md) trzymał tryb motywu w `AsyncNotifier`, bo czytał preferencje asynchronicznie. [Moduł 1.4](../01-jezyki/04-przelaczanie.md#2-zapamiętany-wybór-bez-czekania) pokazał prostszą drogę dla języka: `SharedPreferencesWithCache` utworzone przed `runApp` i synchroniczny `Notifier`. Tryb motywu dostaje dokładnie ten sam wzorzec i ten sam provider preferencji, `preferencjeProvider` z modułu 1.4. Odczyt nieznanej nazwy przez `ThemeMode.values.asNameMap()` to pomysł z Riverpoda 2.7: zapis z innej wersji aplikacji daje wartość początkową zamiast wyjątku.

Utwórz `lib/m2_3/tryb_motywu.dart`:

```dart
// plik: lib/m2_3/tryb_motywu.dart
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_4/preferencje.dart';
import '../wspolne/aplikacja.dart';

part 'tryb_motywu.g.dart';

/// Tryb motywu wybrany przez użytkownika: jasny, ciemny albo jak w systemie.
@Riverpod(keepAlive: true)
class WybranyMotyw extends _$WybranyMotyw {
  static const klucz = 'animacja.motyw';

  @override
  ThemeMode build() {
    final zapisany = ref.watch(preferencjeProvider).getString(klucz);
    // Brak zapisu albo nazwa nieznana tej wersji: wartość początkowa.
    return ThemeMode.values.asNameMap()[zapisany] ?? trybMotywuUruchomienia();
  }

  Future<void> ustaw(ThemeMode tryb) async {
    state = tryb;
    await ref.read(preferencjeProvider).setString(klucz, tryb.name);
  }
}
```

i uruchom generator:

```console
$ dart run build_runner build
```

`state = tryb` powiadamia obserwatorów synchronicznie, więc animacja rusza w następnej klatce, a zapis na dysk albo do `localStorage` idzie za nią.

### Rama z animacją

Rama `AplikacjaMotywu` łączy oba ustawienia: język z `jezykAplikacjiProvider` (moduł 1.4) i tryb z `wybranyMotywProvider`. Przejście trwa 400 ms z krzywą `Curves.easeInOut`, która zaczyna i kończy łagodnie, więc dłuższy czas nie wygląda na ociężały. Utwórz `lib/m2_3/aplikacja_motywu.dart`:

```dart
// plik: lib/m2_3/aplikacja_motywu.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../m1_4/jezyk.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/pseudo.dart';
import '../wspolne/wybor_jezyka.dart';
import 'tryb_motywu.dart';

/// Czas przejścia między motywami (domyślnie w MaterialApp 200 ms).
const czasPrzejscia = Duration(milliseconds: 400);

/// Rama przykładów z językiem i trybem motywu z providerów.
class AplikacjaMotywu extends ConsumerWidget {
  const AplikacjaMotywu({super.key, required this.ekran});

  final Widget ekran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.tytulAplikacji,
      theme: motyw(Brightness.light),
      darkTheme: motyw(Brightness.dark),
      themeMode: ref.watch(wybranyMotywProvider),
      themeAnimationDuration: czasPrzejscia,
      themeAnimationCurve: Curves.easeInOut,
      localizationsDelegates: delegatyTekstow,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: ref.watch(jezykAplikacjiProvider),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
      home: ekran,
    );
  }
}
```

Motywy powstają w `build` przy każdej przebudowie ramy, a ta przebudowuje się po każdej zmianie języka albo trybu. Dzięki `==` w rozszerzeniach z modułu 2.2 nowy, równy motyw nie uruchamia animacji (sekcja 6).

### Ekran

Ekran ma `SegmentedButton` z trzema trybami, znany z [modułu 2.1 części 1](../../01-podstawy/02-wyglad/01-motyw.md#6-przełącznik-jasny-i-ciemny), a pod nim `ListaProjektow` z modułu 2.2. Wybrany segment pochodzi z providera, a zmiana woła `ustaw`:

```dart nocheck
              selected: {ref.watch(wybranyMotywProvider)},
              onSelectionChanged: (wybor) =>
                  ref.read(wybranyMotywProvider.notifier).ustaw(wybor.single),
```

`main` tworzy preferencje z obydwoma kluczami na liście `allowList`. To ta lista, o której mówi pułapka z [modułu 1.4](../01-jezyki/04-przelaczanie.md#wybór-użytkownika): bez `WybranyMotyw.klucz` pierwszy odczyt trybu kończy się `ArgumentError`.

```dart nocheck
      allowList: {WybranyJezyk.klucz, WybranyMotyw.klucz},
```

Wiersz pod przełącznikiem pojawia się tylko wtedy, gdy system prosi o ograniczenie animacji (sekcja 5). Utwórz `lib/m2_3/animacja.dart`:

<details><summary>Pełny plik: <code>lib/m2_3/animacja.dart</code> (77 linii)</summary>

```dart
// plik: lib/m2_3/animacja.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m1_4/jezyk.dart';
import '../m1_4/preferencje.dart';
import '../m2_2/statusy.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/tokeny.dart';
import 'aplikacja_motywu.dart';
import 'tryb_motywu.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      // Każde ustawienie czytane przez providery musi być na liście.
      allowList: {WybranyJezyk.klucz, WybranyMotyw.klucz},
    ),
  );
  runApp(
    ProviderScope(
      overrides: [preferencjeProvider.overrideWithValue(preferencje)],
      child: const AplikacjaMotywu(ekran: EkranAnimacji()),
    ),
  );
}

/// Przełącznik trybu motywu nad kartami projektów z modułu 2.2.
class EkranAnimacji extends ConsumerWidget {
  const EkranAnimacji({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final wymiary = context.wymiary;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.animacjaTytul)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.all(wymiary.odstepDuzy),
            child: SegmentedButton<ThemeMode>(
              segments: [
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: const Icon(Icons.light_mode),
                  label: Text(l10n.animacjaJasny),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: const Icon(Icons.dark_mode),
                  label: Text(l10n.animacjaCiemny),
                ),
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: const Icon(Icons.brightness_auto),
                  label: Text(l10n.animacjaSystem),
                ),
              ],
              selected: {ref.watch(wybranyMotywProvider)},
              onSelectionChanged: (wybor) =>
                  ref.read(wybranyMotywProvider.notifier).ustaw(wybor.single),
            ),
          ),
          if (MediaQuery.disableAnimationsOf(context))
            Padding(
              padding: EdgeInsets.symmetric(horizontal: wymiary.odstepDuzy),
              child: Text(l10n.animacjaBezAnimacji),
            ),
          const Expanded(child: ListaProjektow()),
        ],
      ),
    );
  }
}
```

</details>

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "animacjaTytul": "Motyw w locie",
  "@animacjaTytul": {"description": "Tytuł ekranu z przełącznikiem trybu motywu (moduł 2.3)", "x-ekran": "EkranAnimacji, pasek aplikacji"},
  "animacjaJasny": "Jasny",
  "@animacjaJasny": {"description": "Segment przełącznika: jasny motyw", "x-ekran": "EkranAnimacji, przełącznik trybu"},
  "animacjaCiemny": "Ciemny",
  "@animacjaCiemny": {"description": "Segment przełącznika: ciemny motyw", "x-ekran": "EkranAnimacji, przełącznik trybu"},
  "animacjaSystem": "Jak w systemie",
  "@animacjaSystem": {"description": "Segment przełącznika: motyw według ustawień systemu lub przeglądarki", "x-ekran": "EkranAnimacji, przełącznik trybu"},
  "animacjaBezAnimacji": "System prosi o ograniczenie animacji, więc motyw zmienia się od razu.",
  "@animacjaBezAnimacji": {"description": "Informacja pod przełącznikiem, gdy system wyłączył animacje", "x-ekran": "EkranAnimacji, pod przełącznikiem"}
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "animacjaTytul": "Theme on the fly",
  "animacjaJasny": "Light",
  "animacjaCiemny": "Dark",
  "animacjaSystem": "System",
  "animacjaBezAnimacji": "The system asks for reduced motion, so the theme changes instantly."
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "animacjaTytul": "تبديل السمة مباشرة",
  "animacjaJasny": "فاتح",
  "animacjaCiemny": "داكن",
  "animacjaSystem": "حسب النظام",
  "animacjaBezAnimacji": "يطلب النظام تقليل الحركة، لذلك تتغير السمة فورًا."
```

Wygeneruj klasy i uruchom przykład:

```console
$ flutter gen-l10n
$ dart run tool/generuj_pseudo.dart
$ flutter run -d chrome -t lib/m2_3/animacja.dart --dart-define=JEZYK=pl
```

Kliknij „Ciemny”. Zrzut z połowy przejścia jest w sekcji 2, a tak wygląda koniec:

![Ekran „Motyw w locie” w ciemnym motywie: zaznaczony segment „Ciemny”, pod nim cztery karty projektów ze znacznikami Gotowe, W toku, Zagrożone i Zablokowane na ciemnych tłach](img/m2_3_ciemny.png)

Odśwież stronę: aplikacja startuje od razu w ciemnym motywie, bez przejścia, bo tryb jest wczytany przed pierwszą klatką.

### Testy z `pump(duration)`

`pumpAndSettle` przewija animację do końca i nie pozwala zobaczyć jej środka. Do sprawdzania przejścia służy `pump(duration)`: przesuwa zegar testu o podany czas i rysuje jedną klatkę. Pierwsze `pump()` po kliknięciu rysuje klatkę, w której animacja startuje (czas 0), a kolejne przesuwają ją dalej:

```dart nocheck
    await tester.tap(find.text('Ciemny'));
    await tester.pump(); // klatka, w której startuje animacja
    await tester.pump(czasPrzejscia ~/ 4);
    final t = Curves.easeInOut.transform(0.25);
    expect(t, closeTo(0.1287, 0.0001));
```

Po 100 ms z 400 upłynęła jedna czwarta czasu, ale krzywa `easeInOut` daje dopiero 12,87% drogi. Test liczy oczekiwany kolor tak samo jak Flutter, przez `Color.lerp` z tym `t`, a w połowie czasu sprawdza przeskok jasności:

```dart nocheck
    await tester.pump(czasPrzejscia ~/ 4); // połowa: t = 0,5
    m = motywEkranu(tester);
    expect(m.brightness, Brightness.dark); // przeskok w połowie
```

Motyw porównuj przez `colorScheme` i rozszerzenia, a nie cały `ThemeData`. `Theme.of` zwraca motyw po `localize` (moduł 2.1, sekcja 4), z rozmiarami w stylach tekstu, więc nie jest równy temu z `motyw()`. Preferencje w teście muszą dopuszczać oba klucze: języka i motywu.

```console
$ flutter test -j 2 test/m2_3
…
00:01 +16: All tests passed!
```

## 5. Ograniczanie animacji

Część użytkowników źle znosi ruch na ekranie i włącza w systemie ograniczenie animacji. Flutter dostaje to jako `AccessibilityFeatures.disableAnimations`, a w drzewie widgetów jako `MediaQuery.disableAnimationsOf(context)`. Skąd bierze się ta wartość, zależy od platformy:

- **Web:** silnik nasłuchuje zapytania `(prefers-reduced-motion: reduce)` i ustawia jednocześnie `reduceMotion` i `disableAnimations`, także po zmianie w trakcie działania (`_updateReducedMotion` w `lib/web_ui/lib/src/engine/platform_dispatcher.dart`).
- **Linux:** embedder czyta ustawienie GNOME `org.gnome.desktop.interface enable-animations` (`fl_settings_portal.cc`) i przy wartości `false` ustawia flagę `kFlutterAccessibilityFeatureDisableAnimations`, ponownie po każdej zmianie ustawień (`fl_settings_handler.cc`).
- **macOS:** w źródłach embeddera macOS (`shell/platform/darwin/macos`) nie ma odwołania do tej flagi. Systemowe „Ogranicz ruch” nie dociera do aplikacji i `disableAnimations` jest zawsze `false`.

### Co Flutter robi sam

Kod `MaterialApp` flagi nie sprawdza. Robi to za niego `AnimationController`, którego używa `AnimatedTheme` i każdy inny widget animowany niejawnie. Kontroler z domyślnym `AnimationBehavior.normal` przy włączonej fladze skraca czas animacji do 5%. Komentarz w `animation_controller.dart` wyjaśnia, dlaczego nie do zera: „it's run at 5% of the normal duration to limit most animations to a single frame”, bo animacja powtarzana w kółko z czasem zerowym mogłaby zawiesić pętlę klatek. 400 ms przejścia zamienia się więc w 20 ms, czyli jedną, najwyżej dwie klatki. To samo dotyczy przejść między ekranami, efektów dotyku i wszystkich innych animacji opartych na `AnimationController`.

Dla przejścia motywu nie musisz więc nic robić. Własną decyzję podejmujesz tam, gdzie ruch nie pochodzi z `AnimationController` z domyślnym zachowaniem: kontroler z `AnimationBehavior.preserve` (domyślnym np. dla `AnimationController.unbounded`), animacja wideo, automatycznie przewijana karuzela. Wtedy czytasz `MediaQuery.disableAnimationsOf(context)`, tak jak ekran tego modułu przy wierszu z informacją. Jeśli chcesz, żeby także przejście motywu nie miało ani jednej klatki pośredniej, podaj `themeAnimationStyle: AnimationStyle.noAnimation`. `MediaQuery` jest dostępne nawet w widgecie, który buduje `MaterialApp`: według `app.dart` „MaterialApp never introduces its own MediaQuery; the View widget takes care of that”, a `View` wstawia `MediaQuery.fromView` (`widgets/view.dart`).

> **Na webie:** w Chrome ograniczenie ruchu da się włączyć bez zmiany ustawień systemu: w narzędziach dla programistów, w panelu „Rendering”, opcja „Emulate CSS media feature prefers-reduced-motion”. Aplikacja dostaje zmianę w trakcie działania i wiersz pod przełącznikiem pojawi się bez odświeżania.

## 6. Wydajność

### Co kosztuje jedno przejście

W każdej klatce przejścia `AnimatedTheme` daje widgetowi `Theme` nowy `ThemeData`. `Theme` powiadamia wtedy wszystkie widgety zależne od `Theme.of(context)`, a więc praktycznie każdy widget Material na ekranie, łącznie ze skrótami `context.statusy` i `context.wymiary`. W teście, który przewija 200 ms w klatkach co 16 ms (jak przy 60 Hz), widget, który czyta `Theme.of`, buduje się 13 razy, a widget, który tego nie robi, ani razu.

Z tego wynikają trzy zasady:

- **Przejście ma być krótkie.** 200–400 ms to kilkanaście do kilkudziesięciu przebudów całego ekranu, i to tylko w chwili zmiany motywu.
- **`build` widgetów zależnych od motywu ma być lekki.** Sortowanie, formatowanie długich list albo parsowanie w `build` zostaje wykonane w każdej klatce przejścia. Licz to wcześniej (w providerze) albo w widgecie, który od motywu nie zależy.
- **Widgety `const` bez `Theme.of` nie kosztują nic**, bo Flutter nie ma powodu ich przebudować.

### Przejście, którego nie było

Najdroższe przejście to takie, którego nikt nie zamówił. `AnimatedTheme` rusza, gdy nowy motyw jest różny od starego według `ThemeData ==`, a ten porównuje rozszerzenia ich własnym `==`. Rozszerzenie bez `==` sprawia, że dwa motywy zbudowane z tych samych wartości są różne.

Weźmy korzeń, który przy każdym `build` tworzy nową instancję rozszerzenia z prawdziwym `lerp`, ale bez `==`. Przebudowa korzenia z tym samym trybem (w aplikacji wystarczy zmiana języka) uruchamia pełne przejście i 13 przebudów ekranu, choć na ekranie nic się nie zmienia. Z `motyw()` z modułu 2.2 ta sama przebudowa nie uruchamia niczego. Dlatego `KoloryStatusow` i `Wymiary` mają `==` i `hashCode`.

Gdyby korzeń przebudowywał się bardzo często, zbuduj motywy raz, np. w providerze, zamiast w `build`: `motyw()` liczy przy każdym wywołaniu cztery palety (aplikacji i trzech statusów). W tym projekcie korzeń przebudowuje się tylko po zmianie języka albo trybu, więc nie ma takiej potrzeby.

## Ćwiczenia

### Ćwiczenie 1: Przełącznik w połowie (Przewidź wynik)

Rozszerzenie ma takie `lerp`:

```dart nocheck
  Polowkowe lerp(Polowkowe? other, double t) =>
      t < 0.5 ? this : (other ?? this);
```

Przejście trwa domyślne 200 ms, liniowo. Kiedy zmieni się wartość tokenu i jak to będzie wyglądać na tle reszty ekranu?

<details>
<summary>Odpowiedź</summary>

W 100. milisekundzie, czyli przy `t = 0,5`, jednym skokiem. Paleta, tekst i karty przenikają się w tym czasie płynnie, więc elementy w kolorach tokenu wyglądają jak doklejone: najpierw stoją w miejscu, potem nagle przeskakują, razem z `brightness`. Poprawne `lerp` interpoluje każde pole, jak `KoloryStatusow.lerp`.

</details>

### Ćwiczenie 2: Tokeny tylko w jasnym motywie (Znajdź błąd)

Ktoś zbudował ciemny motyw na skróty, bez `motyw()`:

```dart nocheck
        motywy: () => (jasny, ThemeData(colorScheme: ciemny.colorScheme)),
```

Aplikacja startuje w jasnym motywie i działa. Użytkownik wybiera „Ciemny”. Co zobaczy w trakcie przejścia, a co na końcu? Co by się stało, gdyby aplikacja wystartowała od razu w ciemnym motywie?

<details>
<summary>Odpowiedź</summary>

W trakcie przejścia znaczniki statusów zostają jasne, choć reszta ekranu ciemnieje: ciemny motyw nie ma `KoloryStatusow`, więc `ThemeData.lerp` woła `jasne.lerp(null, t)`, które zwraca jasne wartości. W ostatniej klatce `Tween` zwraca motyw docelowy, bez rozszerzeń, i skrót `context.statusy` rzuca `Null check operator used on a null value`. Start w ciemnym motywie kończy się tym samym wyjątkiem od pierwszej klatki. Poprawka: oba motywy z `motyw()`, który dokłada rozszerzenia dla każdej jasności.

</details>

### Ćwiczenie 3: Podgląd z własnym przejściem (Zadanie)

`AnimatedTheme` to zwykły widget, którego możesz użyć sam. Napisz w `lib/m2_3/cwiczenie_podglad.dart` widget `PodgladKarty`: przełącznik z etykietą `animacjaCiemny` i pod nim pierwszą kartę z `projektyPrzykladowe`, która po przełączeniu płynnie (przez `czasPrzejscia`, krzywa `easeInOut`) zmienia motyw na ciemny i z powrotem, niezależnie od motywu aplikacji.

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: lib/m2_3/cwiczenie_podglad.dart
import 'package:material_ui/material_ui.dart';

import '../m2_2/statusy.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import 'aplikacja_motywu.dart';

/// Karta projektu w podglądzie, który płynnie zmienia motyw
/// niezależnie od motywu aplikacji.
class PodgladKarty extends StatefulWidget {
  const PodgladKarty({super.key});

  @override
  State<PodgladKarty> createState() => _PodgladKartyState();
}

class _PodgladKartyState extends State<PodgladKarty> {
  var _ciemny = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile(
          title: Text(context.l10n.animacjaCiemny),
          value: _ciemny,
          onChanged: (ciemny) => setState(() => _ciemny = ciemny),
        ),
        AnimatedTheme(
          data: motyw(_ciemny ? Brightness.dark : Brightness.light),
          duration: czasPrzejscia,
          curve: Curves.easeInOut,
          child: KartaProjektu(projektyPrzykladowe.first),
        ),
      ],
    );
  }
}
```

Stan „ciemny podgląd” jest lokalny dla tego widgetu, więc wystarczy `setState` (zasada tutorialu: Riverpod dla stanu aplikacji, `setState` dla stanu widgetu). `AnimatedTheme` dostaje cały motyw z `motyw()`, razem z rozszerzeniami, więc znacznik w karcie przenika się jak w aplikacji. Przełącznik nad nim zostaje w motywie aplikacji.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Uwagi |
|---|---|---|
| `themeAnimationDuration` | czas przejścia motywu | domyślnie 200 ms (`kThemeAnimationDuration`) |
| `themeAnimationCurve` | krzywa przejścia | domyślnie `Curves.linear` |
| `themeAnimationStyle` | nadpisuje oba | `AnimationStyle.noAnimation`: `Theme` zamiast `AnimatedTheme` |
| `AnimatedTheme` | `Theme` animowany niejawnie | rusza, gdy nowy `ThemeData` `!=` celu |
| `ThemeData.lerp` | motyw pośredni | `brightness`, `platform`, `inputDecorationTheme` i kilka innych przeskakują przy 0,5 |
| `Tween.transform(0 / 1)` | zwraca `begin` / `end` | ostatnia klatka bez `lerp` |
| `lerp` rozszerzenia | tokeny w przejściu | `=> this`: skok na końcu; `t < 0.5`: skok w połowie |
| `AnimatedDefaultTextStyle` w `Material` | kolor tekstu bez stylu | goni motyw o 200 ms |
| `pump()` + `pump(czas)` | klatka startu + przesunięcie zegara | `pumpAndSettle` przeskakuje do końca |
| `Curves.easeInOut.transform(0.25)` | postęp po krzywej | 0,1287 |
| `MediaQuery.disableAnimationsOf` | prośba o ograniczenie ruchu | web: `prefers-reduced-motion`, Linux: GNOME `enable-animations`, macOS: nie zgłasza |
| `AnimationBehavior.normal` | 5% czasu przy `disableAnimations` | dotyczy też `AnimatedTheme` |
| `==` w rozszerzeniach | brak zbędnych przejść | bez `==` każda przebudowa korzenia animuje motyw |
| `WybranyMotyw` | `Notifier<ThemeMode>` z zapisem | klucz w `allowList` |

## Podsumowanie

1. `MaterialApp` owija motyw w `AnimatedTheme`, który przy każdej zmianie motywu interpoluje stary i nowy `ThemeData` przez `ThemeData.lerp`, a w ostatniej klatce daje dokładnie nowy motyw.
2. Kolory, style tekstu, motywy komponentów i rozszerzenia przenikają się, a jasność, platforma, `inputDecorationTheme` i kilka innych pól przeskakują w połowie. W połowie przejścia jasny ↔ ciemny tekst prawie znika na tle, więc przejście powinno być krótkie.
3. O tokenach decyduje `lerp` rozszerzenia. `=> this` daje skok na końcu, `t < 0.5 ? …` skok w połowie, a brak rozszerzenia w jednym z motywów kończy się wyjątkiem.
4. Tryb motywu trzyma synchroniczny `Notifier` z `SharedPreferencesWithCache`, jak język w module 1.4; każdy nowy klucz trzeba dopisać do `allowList`.
5. Prośbę o ograniczenie animacji zgłaszają web i Linux, macOS nie. `AnimationController` sam skraca wtedy animacje do 5%, także przejście motywu. `MediaQuery.disableAnimationsOf` czytasz dla ruchu spoza kontrolerów.
6. Każda klatka przejścia przebudowuje widgety zależne od `Theme`. `==` w rozszerzeniach chroni przed przejściami, których nikt nie zamówił.
7. `pump(duration)` pozwala sprawdzić motyw w dowolnej chwili przejścia; oczekiwane kolory licz przez `Color.lerp` z wartością krzywej.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.2 Tokeny projektowe](02-tokeny.md) · **Następny moduł:** [2.4 Kolor akcentu wybierany przez użytkownika](04-akcent.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
