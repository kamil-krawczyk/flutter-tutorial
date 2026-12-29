---
id: "1.4"
title: "Stan widgetu: StatefulWidget, setState i klucze"
difficulty: "beginner"
section: "01-widgety"
prerequisites:
  - "Widgety bezstanowe"
  - "Układ: Row, Column, Stack i ograniczenia"
---

# 1.4 Stan widgetu: StatefulWidget, setState i klucze

## Informacje o module

- **Poziom trudności:** beginner
- **Wymagania wstępne:** [Widgety bezstanowe](01-widgety-bezstanowe.md), [Układ: Row, Column, Stack i ograniczenia](02-layout.md)
- **Cele nauki:**
  1. Napisać `StatefulWidget` z klasą `State` i rozumieć, dlaczego to dwie klasy
  2. Wiedzieć, co naprawdę robi `setState` (i czego nie robi)
  3. Znać cykl życia `State`: `initState`, `didChangeDependencies`, `didUpdateWidget`, `dispose`
  4. Tworzyć i zwalniać zasoby (zegary, kontrolery) we właściwych miejscach
  5. Rozpoznać sytuację, w której potrzebny jest klucz (`ValueKey`), i wiedzieć, co się dzieje bez niego
  6. Rozumieć, co hot reload zachowuje, a co resetuje

---

Do tej pory wygląd każdego ekranu wynikał wyłącznie z parametrów widgetu i jego otoczenia (motywu, języka). Prawdziwa aplikacja musi jednak pamiętać rzeczy, które zmieniają się w trakcie działania: liczbę kliknięć, zaznaczone pole, upływający czas. `StatelessWidget` nie ma gdzie ich przechować. Jego pola są `final`, a gdy przebudowuje się rodzic, w miejsce starego obiektu zwykle powstaje nowy.

Próba zapamiętania wartości w zmiennej lokalnej w `build` kończy się dziwnym zachowaniem: kliknięcie zmienia zmienną, a ekran stoi, po przebudowie z innego powodu wartość wraca do początkowej. Przyczyną nie jest usterka Fluttera, tylko to, że widget i stan mają różne czasy życia. Gdy to rozróżnienie jest jasne, `StatefulWidget` przestaje wyglądać na zbędną ceremonię.

W tym module zbudujesz trzy małe przykłady: licznik, czyli najprostszy stan, stoper, na którym prześledzisz cały cykl życia stanu, oraz listę zadań. Na liście zobaczysz, jak po zmianie kolejności zaznaczenie trafia do niewłaściwego zadania i jak naprawia to klucz.

## 1. Pierwszy stan: licznik

Licznik potrzebuje zmiennej, która przetrwa przebudowę. Zmienne pole w samym widgecie by tego nie zapewniło. Widgety są jednorazowe: rodzic podczas przebudowy może utworzyć nowy obiekt `EkranLicznika`, a wtedy licznik wróciłby do zera.

Flutter rozdziela więc konfigurację i stan na dwie klasy:

- **Widget**, czyli podklasa `StatefulWidget`, jest tak samo niezmienny jak `StatelessWidget`. Przechowuje parametry od rodzica i ma metodę `createState()`.
- **Stan**, czyli podklasa `State<T>` (`T` to klasa widgetu), ma zmienne pola i metodę `build`. Flutter tworzy go **raz**, gdy widget pojawia się w drzewie.

Obiekt `State` jest przypisany do elementu, czyli trwałego miejsca w drzewie elementów (to jedno z trzech drzew z [modułu 0.1](../00-start/01-flutter-w-pigulce.md)). Gdy rodzic poda w tym miejscu nowy obiekt tego samego widgetu, element zostaje, a razem z nim `State` i wartość licznika. Dzięki temu podziałowi widgety można tworzyć od nowa tak często, jak trzeba, bez utraty stanu.

W kodzie zwróć uwagę na metodę `_zwieksz`. Zmienia ona pole wewnątrz wywołania `setState`, które informuje Fluttera, że ekran trzeba odświeżyć. Szczegóły są w sekcji 2.

> **Jak czytać kod.** Podkreślnik na początku nazwy (`_EkranLicznikaState`, `_licznik`) oznacza w Darcie prywatność na poziomie biblioteki, czyli zwykle jednego pliku. Klasa stanu jest prywatna, bo tworzy ją tylko `createState()`, a kod z innych plików nie powinien się do niej odwoływać.

```dart
// plik: lib/m1_4/licznik.dart
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

void main() => runApp(const AplikacjaPrzykladu(ekran: EkranLicznika()));

/// Widget: niezmienna konfiguracja. Tu nie ma żadnych pól.
class EkranLicznika extends StatefulWidget {
  const EkranLicznika({super.key});

  @override
  State<EkranLicznika> createState() => _EkranLicznikaState();
}

/// State: obiekt, który przeżywa kolejne wywołania build.
class _EkranLicznikaState extends State<EkranLicznika> {
  int _licznik = 0;

  void _zwieksz() {
    setState(() {
      _licznik++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.stanLicznikTytul)),
      body: Center(
        child: Text(
          l10n.stanLicznikWartosc(_licznik),
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _zwieksz,
        tooltip: l10n.stanLicznikZwieksz,
        child: const Icon(Icons.add),
      ),
    );
  }
}
```

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "stanLicznikTytul": "Licznik",
  "@stanLicznikTytul": {"description": "Tytuł ekranu licznika (moduł 1.4)"},
  "stanLicznikWartosc": "Licznik: {wartosc}",
  "@stanLicznikWartosc": {
    "description": "Aktualna wartość licznika (moduł 1.4)",
    "placeholders": {"wartosc": {"type": "int"}}
  },
  "stanLicznikZwieksz": "Zwiększ",
  "@stanLicznikZwieksz": {"description": "Podpowiedź przycisku zwiększającego licznik (moduł 1.4)"},
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "stanLicznikTytul": "Counter",
  "stanLicznikWartosc": "Counter: {wartosc}",
  "stanLicznikZwieksz": "Increment",
```

Parametr `{wartosc}` z typem `int` sprawia, że `gen-l10n` wygeneruje metodę `stanLicznikWartosc(int wartosc)` zamiast gettera. Szczegóły parametrów (i polskiej liczby mnogiej, której tu celowo unikamy) są w [module 2.4](../02-wyglad/04-jezyki.md).

Uruchom przykład:

```console
$ flutter run -d chrome -t lib/m1_4/licznik.dart
```

Każde kliknięcie przycisku `+` zwiększa liczbę na środku ekranu. Gdy zatrzymasz kursor myszy nad przyciskiem, pokaże się podpowiedź „Zwiększ”.

## 2. Co naprawdę robi `setState`

Nazwa sugeruje, że `setState` „ustawia stan”. W rzeczywistości stan zmieniasz ty, zwykłym przypisaniem, a `setState` informuje o tym framework. W kodzie Fluttera (`packages/flutter/lib/src/widgets/framework.dart`) `setState` po kilku sprawdzeniach w trybie debug robi dwie rzeczy:

1. **Od razu i synchronicznie** wywołuje twoją funkcję (`_licznik++`).
2. Oznacza element jako „brudny” (`markNeedsBuild()`), czyli taki, dla którego w najbliższej klatce trzeba ponownie wywołać `build`.

`setState` nie kopiuje stanu, nie porównuje wartości i niczego od razu nie rysuje. Wynikają z tego cztery praktyczne wnioski.

**Przebudowa czeka na najbliższą klatkę.** Jeśli w jednej metodzie wywołasz `setState` trzy razy, `build` wykona się raz, od razu z końcową wartością. Widać to w teście widgetu (testy omawia [moduł 6.1](../06-testy/01-testy-widgetow.md)): po symulowanym kliknięciu, `tester.tap`, na ekranie wciąż jest 0. Wartość 1 pojawia się dopiero po `tester.pump()`, czyli po narysowaniu klatki.

**Zmiana pola bez `setState` nie odświeża ekranu.** Pole ma nową wartość, ale Flutter o tym nie wie i nie wywołuje `build`. Użytkownik zobaczy ją dopiero wtedy, gdy widget przebuduje się z innego powodu. Taki błąd łatwo przeoczyć, bo podczas sprawdzania coś innego może akurat wymusić przebudowę i ekran wygląda poprawnie.

**Funkcja przekazana do `setState` musi być synchroniczna.** Gdyby była `async`, element zostałby oznaczony od razu, a pole zmieniłoby się dopiero po `await`, być może już po przebudowie. Ekran pokazywałby wtedy starą wartość. Dlatego w trybie debug Flutter zgłasza błąd `setState() callback argument returned a Future.` Najpierw poczekaj na wynik, a potem przypisz go w `setState`.

**Ponownie wykonuje się cały `build` tego `State`.** Flutter nie wie, które pole się zmieniło, więc odtwarza cały opis interfejsu z tej metody. Pomija tylko poddrzewa, których widget jest dokładnie tym samym obiektem, np. `const`. Dlatego stan najlepiej trzymać możliwie nisko, w najmniejszym widgecie, który obejmuje wszystkie miejsca jego użycia. Gdy tej samej wartości potrzebują dwa widgety, trzyma ją ich wspólny przodek i przekazuje w dół przez parametry. Przy danych używanych na wielu ekranach takie przekazywanie staje się uciążliwe. Wtedy `setState` przestaje wystarczać i przydaje się osobne zarządzanie stanem, do którego prowadzi [moduł 5.1](../05-async/01-dane-asynchroniczne.md).

> **Pułapka:** Pole możesz zmienić także tuż przed wywołaniem `setState`, bo liczy się tylko to, żeby zmiana nastąpiła przed najbliższym `build`. Łatwo wtedy jednak pominąć samo wywołanie, np. przez wcześniejszy `return`. Bezpieczniej najpierw wykonać dłuższe obliczenia, a samo przypisanie zostawić w środku: `setState(() => _wynik = obliczony);`.

## 3. Cykl życia `State`

Licznik miał tylko zmienną. Stan, który korzysta z zegara albo strumienia, musi go jeszcze w odpowiednim momencie uruchomić i zatrzymać. `build` się do tego nie nadaje, bo wykonuje się wiele razy. `State` ma więc osobne metody, które Flutter wywołuje w określonych momentach. Nadpisujesz tylko te, których potrzebujesz:

- **`initState()`** — raz, zaraz po utworzeniu `State`, przed pierwszym `build`. Tu tworzysz zasoby: zegary, subskrypcje strumieni i kontrolery, czyli obiekty, przez które sterujesz np. polem tekstowym albo przewijaniem. Nie odczytuj tu danych przodków, takich jak `Theme.of(context)`. `initState` się nie powtarza, więc po zmianie motywu zostałaby stara wartość. W trybie debug Flutter zgłasza taki odczyt jako błąd: `dependOnInheritedWidgetOfExactType<…>() or dependOnInheritedElement() was called before …initState() completed.` Właściwe miejsca to `didChangeDependencies` i `build`.
- **`didChangeDependencies()`** — zaraz po `initState`, a potem po każdej zmianie danych, które ten `State` odczytał od przodków przez `context` (motyw, język, rozmiar okna z `MediaQuery`).
- **`build(context)`** — po wstawieniu do drzewa, a potem po każdym `didUpdateWidget` i `didChangeDependencies` oraz w najbliższej klatce po `setState`.
- **`didUpdateWidget(staryWidget)`** — gdy rodzic się przebudował i podał **nowy obiekt widgetu tego samego typu w tym samym miejscu**. `State` zostaje ten sam, ale `widget` wskazuje już nową konfigurację. Tu reagujesz na zmianę parametrów: jeśli rodzic podał np. inny strumień, anulujesz starą subskrypcję i zakładasz nową. `setState` nie jest tu potrzebne, bo zaraz potem i tak wykona się `build`.
- **`dispose()`** — gdy widget znika z drzewa na stałe. Tu zwalniasz wszystko, co powstało w `initState`.

```mermaid
stateDiagram-v2
    [*] --> initState: createState()
    initState --> didChangeDependencies
    didChangeDependencies --> build
    build --> Gotowy: klatka narysowana
    Gotowy --> build: setState()
    Gotowy --> didUpdateWidget: rodzic przebudowany<br>(nowy widget, ten sam State)
    Gotowy --> reassemble: hot reload
    reassemble --> build
    didUpdateWidget --> build
    Gotowy --> didChangeDependencies: zmiana Theme,<br>MediaQuery, Localizations…
    Gotowy --> dispose: widget znika z drzewa
    dispose --> [*]
```

Kolejność tych wywołań prześledzisz na stoperze. Rodzic (`EkranCykluZycia`) trzyma dwa pola: czy stoper jest widoczny i o ile ma rosnąć jego wskazanie co sekundę. Dziecko (`Stoper`) ma własny zegar (`Timer`), który co sekundę wywołuje podaną funkcję, i wypisuje przez `debugPrint` każde wywołanie metody cyklu życia.

Zacznij od rodzica. Jego `build` decyduje, czy `Stoper` w ogóle jest w drzewie (`if` w liście dzieci), i przekazuje mu parametr `krok`. Przyciski zmieniają oba pola przez `setState`:

```dart nocheck
            if (_widoczny) Stoper(krok: _krok) else Text(l10n.stanCyklUkryty),
            FilledButton(
              onPressed: () => setState(() => _widoczny = !_widoczny),
              child: Text(_widoczny ? l10n.stanCyklUkryj : l10n.stanCyklPokaz),
            ),
            OutlinedButton(
              onPressed: () => setState(() => _krok = _krok == 1 ? 2 : 1),
              child: Text(l10n.stanCyklZmienKrok(_krok)),
            ),
```

Teraz dziecko. Zegar tworzysz w `initState`, bo ma powstać dokładnie raz na życie tego `State`. Pole jest `late final`, ponieważ dostaje wartość tylko raz, ale dopiero w `initState`, a nie przy deklaracji.

Zwróć też uwagę na `widget.krok`. `State` czyta parametry przez getter `widget`, który zawsze wskazuje aktualną konfigurację. Funkcja zegara odczytuje krok przy każdym tyknięciu, więc jego zmiana działa bez restartu zegara. Gdyby `initState` skopiował krok do osobnego pola, stoper zostałby przy starej wartości.

```dart nocheck
  int _sekundy = 0;
  late final Timer _zegar;

  @override
  void initState() {
    super.initState();
    debugPrint('initState');
    _zegar = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _sekundy += widget.krok);
    });
  }
```

`didUpdateWidget` dostaje poprzedni widget, więc możesz porównać stare i nowe parametry. Tutaj tylko je wypisuje. `dispose` zatrzymuje zegar.

Kolejność wywołań `super` ma znaczenie. W `initState` zaczynasz od `super.initState()`, żeby klasa bazowa i ewentualne mixiny były gotowe, zanim z nich skorzystasz. W `dispose` jest odwrotnie: najpierw sprzątasz, a `super.dispose()` kończy życie obiektu. Przy animacjach Flutter pilnuje tego w trybie debug i zgłasza błąd, jeśli w chwili wywołania `super.dispose()` animacja jeszcze działa.

```dart nocheck
  @override
  void didUpdateWidget(Stoper staryWidget) {
    super.didUpdateWidget(staryWidget);
    debugPrint('didUpdateWidget: krok ${staryWidget.krok} -> ${widget.krok}');
  }

  @override
  void dispose() {
    debugPrint('dispose');
    _zegar.cancel();
    super.dispose();
  }
```

<details><summary>Pełny plik: <code>lib/m1_4/cykl_zycia.dart</code> (99 linii)</summary>

```dart
// plik: lib/m1_4/cykl_zycia.dart
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

void main() => runApp(const AplikacjaPrzykladu(ekran: EkranCykluZycia()));

/// Rodzic: decyduje, czy stoper jest w drzewie i z jakim krokiem.
class EkranCykluZycia extends StatefulWidget {
  const EkranCykluZycia({super.key});

  @override
  State<EkranCykluZycia> createState() => _EkranCykluZyciaState();
}

class _EkranCykluZyciaState extends State<EkranCykluZycia> {
  bool _widoczny = true;
  int _krok = 1;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.stanCyklTytul)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            if (_widoczny) Stoper(krok: _krok) else Text(l10n.stanCyklUkryty),
            FilledButton(
              onPressed: () => setState(() => _widoczny = !_widoczny),
              child: Text(_widoczny ? l10n.stanCyklUkryj : l10n.stanCyklPokaz),
            ),
            OutlinedButton(
              onPressed: () => setState(() => _krok = _krok == 1 ? 2 : 1),
              child: Text(l10n.stanCyklZmienKrok(_krok)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dziecko: liczy sekundy własnym zegarem (Timer).
class Stoper extends StatefulWidget {
  const Stoper({super.key, required this.krok});

  /// O ile rośnie licznik co sekundę.
  final int krok;

  @override
  State<Stoper> createState() => _StoperState();
}

class _StoperState extends State<Stoper> {
  int _sekundy = 0;
  late final Timer _zegar;

  @override
  void initState() {
    super.initState();
    debugPrint('initState');
    _zegar = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _sekundy += widget.krok);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    debugPrint('didChangeDependencies');
  }

  @override
  void didUpdateWidget(Stoper staryWidget) {
    super.didUpdateWidget(staryWidget);
    debugPrint('didUpdateWidget: krok ${staryWidget.krok} -> ${widget.krok}');
  }

  @override
  void dispose() {
    debugPrint('dispose');
    _zegar.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    debugPrint('build: $_sekundy');
    return Text(
      context.l10n.stanCyklSekundy(_sekundy),
      style: Theme.of(context).textTheme.displaySmall,
    );
  }
}
```

</details>

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "stanCyklTytul": "Cykl życia State",
  "@stanCyklTytul": {"description": "Tytuł ekranu z cyklem życia (moduł 1.4)"},
  "stanCyklSekundy": "{sekundy} s",
  "@stanCyklSekundy": {
    "description": "Wskazanie stopera w sekundach (moduł 1.4)",
    "placeholders": {"sekundy": {"type": "int"}}
  },
  "stanCyklUkryty": "Stoper jest ukryty",
  "@stanCyklUkryty": {"description": "Tekst w miejscu ukrytego stopera (moduł 1.4)"},
  "stanCyklPokaz": "Pokaż stoper",
  "@stanCyklPokaz": {"description": "Przycisk wstawiający stoper do drzewa (moduł 1.4)"},
  "stanCyklUkryj": "Ukryj stoper",
  "@stanCyklUkryj": {"description": "Przycisk usuwający stoper z drzewa (moduł 1.4)"},
  "stanCyklZmienKrok": "Zmień krok (teraz {krok})",
  "@stanCyklZmienKrok": {
    "description": "Przycisk zmieniający krok stopera (moduł 1.4)",
    "placeholders": {"krok": {"type": "int"}}
  },
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "stanCyklTytul": "State lifecycle",
  "stanCyklSekundy": "{sekundy} s",
  "stanCyklUkryty": "The stopwatch is hidden",
  "stanCyklPokaz": "Show stopwatch",
  "stanCyklUkryj": "Hide stopwatch",
  "stanCyklZmienKrok": "Change step (now {krok})",
```

Uruchom przykład na desktopie, gdzie wyjście `debugPrint` trafia prosto do terminala z `flutter run`:

```console
$ flutter run -d macos -t lib/m1_4/cykl_zycia.dart
```

Odczekaj sekundę i kliknij „Zmień krok (teraz 1)”. Po kolejnej sekundzie kliknij „Ukryj stoper”, a po chwili „Pokaż stoper”. W terminalu zobaczysz poniższe linie. Każda ma przedrostek `flutter: `, pominięty tu dla czytelności, a jeśli poczekasz dłużej, linii `build` będzie więcej:

```text
initState
didChangeDependencies
build: 0
build: 1
didUpdateWidget: krok 1 -> 2
build: 1
build: 3
dispose
initState
didChangeDependencies
build: 0
```

### Jak to działa

- Pierwsze trzy linie to utworzenie `State`: `initState`, `didChangeDependencies`, pierwszy `build`.
- `build: 1` po sekundzie to `setState` z zegara.
- Kliknięcie „Zmień krok” wywołuje `setState` w **rodzicu**. Jego `build` tworzy nowy obiekt `Stoper(krok: 2)`. Flutter widzi w tym samym miejscu widget tego samego typu, więc nie tworzy nowego `State`, tylko podmienia mu `widget` i woła `didUpdateWidget`, a potem `build`. Stan (`_sekundy == 1`) przetrwał, a od tej chwili licznik rośnie o 2 (`build: 3`).
- „Ukryj stoper” usuwa `Stoper` z listy dzieci, więc Flutter wywołuje `dispose` na jego `State`. Zegar jest anulowany i nic więcej się nie wypisuje.
- „Pokaż stoper” wstawia `Stoper` od nowa. Powstaje **nowy** `State`: znowu działa `initState`, a licznik zaczyna od zera. Poprzednie wskazanie przepadło razem ze starym obiektem. Gdyby miało przetrwać ukrycie stopera, musiałby je przechowywać rodzic.

`didChangeDependencies` zobaczysz też wtedy, gdy przełączysz motyw systemu z jasnego na ciemny: `build` stopera używa `Theme.of(context)`, więc zmiana motywu jest zmianą jego zależności.

> **Pułapka:** Zapomniany `_zegar.cancel()` w `dispose` nie zatrzymuje zegara. Po ukryciu stopera zegar tyka dalej i co sekundę woła `setState` na usuniętym obiekcie. W trybie debug każde takie wywołanie kończy się błędem, który dobrze opisuje przyczynę:
>
> ```text
> setState() called after dispose(): _StoperState#d8ade(lifecycle state: defunct, not mounted)
> This error happens if you call setState() on a State object for a widget that no longer appears in the widget tree (...)
> The preferred solution is to cancel the timer or stop listening to the animation in the dispose() callback. Another solution is to check the "mounted" property of this object before calling setState() to ensure the object is still in the tree.
> ```
>
> Ten opis powstaje w asercji, więc w wersji release go nie ma. Zostaje ogólny błąd użycia operatora `!` na wartości `null`, z którego trudniej odczytać przyczynę.
>
> Komunikat proponuje też sprawdzenie `mounted`, czyli tego, czy `State` jest jeszcze w drzewie. To dobre zabezpieczenie po `await`, np. gdy dane z sieci przyjdą po zamknięciu ekranu. Przy zegarze ukryłoby jednak tylko objaw. Bez `cancel()` zegar działa do końca programu i trzyma w pamięci usunięty `State`.

## 4. Gdzie trzymać kontrolery i inne zasoby

`Timer` należy do szerszej grupy obiektów, które **mają własny cykl życia** i trzeba je jawnie zamknąć:

- `TextEditingController` — treść pola tekstowego ([moduł 3.1](../03-formularze/01-formularze.md)),
- `ScrollController` — pozycja przewinięcia,
- `FocusNode` — fokus klawiatury ([moduł 3.2](../03-formularze/02-fokus-klawiatura.md)),
- `AnimationController` — przebieg animacji,
- `StreamSubscription` — nasłuchiwanie strumienia.

Nie można tu polegać na odśmiecaniu pamięci. Dopóki zegar działa albo strumień pamięta słuchacza, obiekt jest w użyciu, choć widgetu już nie ma. Dla wszystkich obowiązuje ten sam wzór co w stoperze:

| Krok | Gdzie | Dlaczego |
|---|---|---|
| Utworzenie | pole `State` + `initState` (albo inicjalizator pola, jeśli nie potrzebuje `widget` ani `context`) | raz na życie `State` |
| Reakcja na nowe parametry | `didUpdateWidget` | `State` przeżywa zmianę widgetu |
| Zwolnienie | `dispose`, przed `super.dispose()` | inaczej wyciek pamięci i wywołania na usuniętym obiekcie |

Zasób zwalnia ten, kto go utworzył. Jeśli kontroler przyszedł od rodzica jako parametr, nie zamykaj go w swoim `dispose`, bo rodzic może go nadal używać.

Częsty błąd to tworzenie kontrolera w `build`. Ta metoda wykonuje się wiele razy (po każdym `setState`, po zmianie motywu lub rozmiaru okna) i za każdym razem powstawałby nowy kontroler. Użytkownik traciłby wpisany tekst albo pozycję przewinięcia, a starych kontrolerów nikt by nie zwalniał. Stąd reguła: **`build` nie tworzy niczego, co trzeba zamknąć**.

## 5. Klucze: kiedy stan trafia do złego elementu

Wyobraź sobie listę zadań z polami wyboru. Zaznaczasz „Zadanie 1”, przenosisz je na koniec listy, a zaznaczone okazuje się „Zadanie 2”. Kolejność jest poprawna, ale stan trafił do niewłaściwego wiersza.

Przyczyną jest sposób, w jaki Flutter rozpoznaje widgety po przebudowie. W stoperze `State` przetrwał zmianę kroku, bo w tym samym miejscu pojawił się widget tego samego typu. Pełny warunek z metody `Widget.canUpdate` uwzględnia jeszcze klucz:

```dart nocheck
oldWidget.runtimeType == newWidget.runtimeType && oldWidget.key == newWidget.key
```

**Klucz** (`key`) to opcjonalny identyfikator widgetu przekazywany w konstruktorze. To dla niego w każdym przykładzie jest `super.key`. Gdy klucza nie ma, po obu stronach porównania stoi `null` i liczą się tylko **typ i pozycja** na liście dzieci.

Zwykle to wystarcza. Problem pojawia się, gdy **zmieniasz kolejność** dzieci, które mają własny stan. Na pozycji 0 było `Zadanie` i nadal jest `Zadanie`, więc Flutter zostawia tam stary `State` i podmienia mu tylko `widget`. Nie ma skąd wiedzieć, że „Zadanie 1” przeszło na pozycję 2. Nazwy się przesuwają, a zaznaczenie zostaje na swojej pozycji.

Przykład pokazuje oba warianty obok siebie. Każde zadanie ma własny stan (`_zrobione`), a obie kolumny dostają tę samą listę numerów. Lewa kolumna tworzy zadania bez klucza:

```dart nocheck
                      for (final numer in _kolejnosc) Zadanie(numer: numer),
```

Prawa nadaje każdemu zadaniu klucz `ValueKey` zbudowany z jego numeru. Dwa klucze `ValueKey` tego samego typu są równe, gdy równe są ich wartości. Dlatego klucz utworzony przy kolejnej przebudowie pasuje do poprzedniego, choć jest nowym obiektem:

```dart nocheck
                      for (final numer in _kolejnosc)
                        Zadanie(key: ValueKey(numer), numer: numer),
```

Przycisk przenosi pierwsze zadanie na koniec. Nowa lista zawiera najpierw wszystkie elementy oprócz pierwszego (`skip(1)`), a po nich pierwszy:

```dart nocheck
  /// Pierwsze zadanie idzie na koniec: [1, 2, 3] -> [2, 3, 1].
  void _przesun() {
    setState(() {
      _kolejnosc = [..._kolejnosc.skip(1), _kolejnosc.first];
    });
  }
```

<details><summary>Pełny plik: <code>lib/m1_4/klucze.dart</code> (91 linii)</summary>

```dart
// plik: lib/m1_4/klucze.dart
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

void main() => runApp(const AplikacjaPrzykladu(ekran: EkranKluczy()));

class EkranKluczy extends StatefulWidget {
  const EkranKluczy({super.key});

  @override
  State<EkranKluczy> createState() => _EkranKluczyState();
}

class _EkranKluczyState extends State<EkranKluczy> {
  List<int> _kolejnosc = [1, 2, 3];

  /// Pierwsze zadanie idzie na koniec: [1, 2, 3] -> [2, 3, 1].
  void _przesun() {
    setState(() {
      _kolejnosc = [..._kolejnosc.skip(1), _kolejnosc.first];
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final naglowek = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.stanKluczeTytul)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Text(l10n.stanKluczeBez, style: naglowek),
                      for (final numer in _kolejnosc) Zadanie(numer: numer),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(l10n.stanKluczeZ, style: naglowek),
                      for (final numer in _kolejnosc)
                        Zadanie(key: ValueKey(numer), numer: numer),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _przesun,
              icon: const Icon(Icons.low_priority),
              label: Text(l10n.stanKluczePrzesun),
            ),
          ],
        ),
      ),
    );
  }
}

/// Zadanie z własnym stanem: czy jest zrobione.
class Zadanie extends StatefulWidget {
  const Zadanie({super.key, required this.numer});

  final int numer;

  @override
  State<Zadanie> createState() => _ZadanieState();
}

class _ZadanieState extends State<Zadanie> {
  bool _zrobione = false;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      title: Text(context.l10n.stanZadanie(widget.numer)),
      value: _zrobione,
      onChanged: (wartosc) => setState(() => _zrobione = wartosc!),
    );
  }
}
```

</details>

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "stanKluczeTytul": "Klucze",
  "@stanKluczeTytul": {"description": "Tytuł ekranu o kluczach (moduł 1.4)"},
  "stanKluczeBez": "Bez kluczy",
  "@stanKluczeBez": {"description": "Nagłówek kolumny zadań bez kluczy (moduł 1.4)"},
  "stanKluczeZ": "Z ValueKey",
  "@stanKluczeZ": {"description": "Nagłówek kolumny zadań z kluczami (moduł 1.4)"},
  "stanKluczePrzesun": "Pierwsze na koniec",
  "@stanKluczePrzesun": {"description": "Przycisk przenoszący pierwsze zadanie na koniec listy (moduł 1.4)"},
  "stanZadanie": "Zadanie {numer}",
  "@stanZadanie": {
    "description": "Nazwa zadania na liście (moduł 1.4)",
    "placeholders": {"numer": {"type": "int"}}
  },
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "stanKluczeTytul": "Keys",
  "stanKluczeBez": "Without keys",
  "stanKluczeZ": "With ValueKey",
  "stanKluczePrzesun": "First to the end",
  "stanZadanie": "Task {numer}",
```

Uruchom przykład i zaznacz „Zadanie 1” w obu kolumnach:

```console
$ flutter run -d chrome -t lib/m1_4/klucze.dart
```

![Przed zmianą kolejności: Zadanie 1 zaznaczone w obu kolumnach](img/m1_4_klucze_przed.png)

Obie kolumny wyglądają tak samo: zaznaczone jest pierwsze zadanie. (Szare tło pod prawym „Zadaniem 1” to tylko podświetlenie wiersza, nad którym stoi kursor myszy.) Teraz kliknij „Pierwsze na koniec”:

![Po zmianie kolejności: w lewej kolumnie zaznaczone jest Zadanie 2, w prawej Zadanie 1](img/m1_4_klucze_po.png)

Obie kolumny pokazują kolejność 2, 3, 1, ale różnią się zaznaczeniem. Po lewej zaznaczone jest **Zadanie 2**, którego nikt nie klikał: stan został na pierwszej pozycji. Po prawej zaznaczone jest **Zadanie 1**, teraz na końcu listy: stan poszedł za zadaniem.

### Jak to działa

Bez kluczy Flutter dopasowuje dzieci po kolei: pozycję 0 do pozycji 0, pozycję 1 do pozycji 1. W prawej kolumnie takie dopasowanie zawodzi już na początku, bo na pozycji 0 był `ValueKey(1)`, a jest `ValueKey(2)`. Flutter wkłada wtedy niedopasowane stare elementy do mapy i szuka ich po kluczach. Element z `ValueKey(1)` odnajduje się na końcu listy i trafia tam razem ze swoim `State`.

Klucz jest potrzebny, gdy spełnione są **oba** warunki:

1. dzieci tego samego typu mogą zmieniać kolejność, być wstawiane w środek albo usuwane z dowolnego miejsca (sortowanie, filtrowanie, usuwanie z listy),
2. dzieci mają własny stan: `StatefulWidget`, pole tekstowe, animację, pozycję przewinięcia.

Usuwanie psuje się tak samo jak zmiana kolejności. Gdy bez kluczy usuniesz zaznaczone „Zadanie 1”, zaznaczone będzie „Zadanie 2”, które zajęło jego pozycję.

Alternatywą jest trzymanie stanu wyżej: rodzic ma np. `Set<int> zrobione` i przekazuje `zrobione: ...` do bezstanowego kafelka. Klucze nie są wtedy potrzebne do poprawności, bo wiersz nie ma własnego stanu. To lepszy wybór także wtedy, gdy zaznaczenia potrzebuje reszta ekranu, np. do policzenia zrobionych zadań.

Dobry klucz spełnia trzy warunki:

- **Pochodzi z danych i jest stały dla danego elementu**, jak identyfikator z bazy, numer albo nazwa pliku. Indeks na liście się nie nadaje: opisuje pozycję, więc daje taki sam efekt jak brak klucza.
- **Jest unikalny wśród rodzeństwa**, czyli dzieci tego samego rodzica.
- **Należy do widgetu, który jest bezpośrednio na liście dzieci.** Jeśli owiniesz `Zadanie` w `Padding`, przenieś klucz na `Padding`. Klucz pozostawiony w środku nie pomoże Flutterowi dopasować wierszy, a po zmianie kolejności zaznaczenie zniknie.

> **Pułapka:** `key: UniqueKey()` wpisany w `build` nie rozwiązuje problemu. `UniqueKey` jest równy tylko samemu sobie, a każda przebudowa tworzy nowy. Flutter za każdym razem uznaje więc widget za nowy i tworzy mu nowy `State`. Zaznaczenie znika po każdym `setState` rodzica.

Oprócz `ValueKey` spotkasz `ObjectKey` (porównuje tożsamość obiektu zamiast `==`) i `GlobalKey` (unikalny w całej aplikacji, pozwala dostać się do `State` z zewnątrz; używa się go np. z `Form` w [module 3.1](../03-formularze/01-formularze.md)). Na tym etapie wystarczy ci `ValueKey` z identyfikatorem danych.

## 6. Hot reload zachowuje stan

W [module 0.2](../00-start/02-narzedzia-i-projekt.md) było widać, że hot reload (`r`) zachowuje stan, a hot restart (`R`) go kasuje. Teraz wiesz, *gdzie* ten stan siedzi: w obiektach `State`. Hot reload wywołuje na każdym `State` metodę `reassemble()` i przebudowuje całe drzewo, ale **nie** tworzy nowych `State` i **nie** wywołuje ponownie `initState`. Na diagramie z sekcji 3 to strzałka „hot reload”.

Stoper pokazuje przy tym jeszcze jeden szczegół. Uruchom go na desktopie, poczekaj kilkanaście sekund, zmień w pliku `int _sekundy = 0;` na `int _sekundy = 100;` i naciśnij `r`. W terminalu:

```text
Performing hot reload...
flutter: didUpdateWidget: krok 1 -> 1
flutter: build: 17
Reloaded 5 of 1056 libraries in 1,155ms (compile: 492 ms, reload: 265 ms, reassemble: 182 ms).
```

Stoper liczy dalej od 17, nie od 100: inicjalizator pola wykonał się raz, przy tworzeniu `State`, i nikt go nie powtarza. Linia `didUpdateWidget: krok 1 -> 1` pojawiła się, bo hot reload przebudował także rodzica. Jego `build` utworzył nowy obiekt `Stoper` z tym samym krokiem, więc `State` stopera dostał nową konfigurację. Dlatego kod w `didUpdateWidget` powinien porównywać stare i nowe wartości, a nie zakładać, że coś się zmieniło. Dopiero hot restart (`R`) tworzy wszystko od nowa:

```text
Performing hot restart...
Restarted application in 1,434ms.
flutter: initState
flutter: didChangeDependencies
flutter: build: 100
```

(Liczby bibliotek i czasy będą u ciebie inne.)

> **Pułapka:** Po zmianie wartości początkowej pola albo kodu w `initState` lub `main()` naciskasz `r` i „nic się nie zmieniło”. Hot reload ponownie wywołuje `build`, ale nie powtarza `main()`, inicjalizatorów pól ani `initState`, bo inaczej skasowałby stan. Takie zmiany wymagają hot restartu (`R`).

## Ćwiczenia

1. Dodaj do licznika przycisk „Wyzeruj” w pasku `AppBar` (`IconButton` z ikoną `Icons.restart_alt` w `actions`). Przycisk ma być wyłączony, gdy licznik wynosi 0. Pamiętaj o nowym kluczu ARB z prefiksem `stan`.

   <details><summary>Rozwiązanie referencyjne</summary>

   Wyłączony przycisk to `onPressed: null` (więcej w [module 1.5](05-interakcja.md)). Nowa metoda w `State`:

   ```dart nocheck
     void _wyzeruj() {
       setState(() => _licznik = 0);
     }
   ```

   i pasek:

   ```dart nocheck
         appBar: AppBar(
           title: Text(l10n.stanLicznikTytul),
           actions: [
             IconButton(
               onPressed: _licznik == 0 ? null : _wyzeruj,
               tooltip: l10n.stanCwiczenieWyzeruj,
               icon: const Icon(Icons.restart_alt),
             ),
           ],
         ),
   ```

   W ARB: `"stanCwiczenieWyzeruj": "Wyzeruj"` (z opisem w `app_pl.arb`) i `"stanCwiczenieWyzeruj": "Reset"` w `app_en.arb`. Warunek `_licznik == 0 ? null : _wyzeruj` jest liczony w `build`, więc przycisk sam staje się aktywny po pierwszym `setState` w `_zwieksz`.

   </details>

2. Ktoś „uprościł” stoper i zamiast `initState` napisał w polu:

   ```dart nocheck
   late final Timer _zegar = Timer.periodic(const Duration(seconds: 1), (_) {
     setState(() => _sekundy += widget.krok);
   });
   ```

   Kod się kompiluje (dzięki `late` inicjalizator może używać `widget` i `setState`). Co zobaczy użytkownik?

   <details><summary>Odpowiedź</summary>

   Stoper stoi na „0 s”. Inicjalizator pola `late` jest **leniwy**: wykonuje się przy pierwszym odczycie pola, a nie przy tworzeniu obiektu. Jedyny odczyt `_zegar` jest w `dispose` (`_zegar.cancel()`), więc zegar powstaje dopiero przy zamykaniu i od razu jest anulowany. Dlatego zasoby, które mają działać od początku, tworzy się jawnie w `initState`.

   </details>

3. W prawej kolumnie przykładu z kluczami zamień `ValueKey(numer)` na `const ValueKey('zadanie')`. Co się stanie?

   <details><summary>Odpowiedź</summary>

   W trybie debug aplikacja nie zbuduje kolumny, a w konsoli pojawi się błąd zaczynający się od:

   ```text
   Duplicate keys found.
   If multiple keyed widgets exist as children of another widget,
   they must have unique keys.
   ```

   Klucz ma identyfikować element wśród rodzeństwa, więc musi być unikalny w obrębie jednego rodzica. W różnych rodzicach (lewa i prawa kolumna) te same klucze mogą się powtarzać.

   </details>

## Ściągawka

| Pojęcie / API | Co to jest | Zapamiętaj |
|---|---|---|
| `StatefulWidget` | niezmienna konfiguracja + `createState()` | parametry od rodzica są `final` |
| `State<T>` | obiekt żyjący przy elemencie w drzewie | tu są zmienne pola i `build` |
| `widget` (w `State`) | aktualna konfiguracja | po `didUpdateWidget` wskazuje na nowy obiekt |
| `setState(fn)` | wywołuje `fn` od razu + `markNeedsBuild()` | przebudowa w następnej klatce, `fn` nie może być `async` |
| `initState` | raz, przed pierwszym `build` | tworzenie zegarów, kontrolerów, subskrypcji |
| `didChangeDependencies` | po `initState` i przy zmianie `Theme`, `MediaQuery`, języka | rzadko potrzebne na początku |
| `didUpdateWidget(stary)` | rodzic dał nowy widget, `State` zostaje | porównaj `stary.x` z `widget.x` |
| `dispose` | widget na stałe znika z drzewa | `cancel()` / `dispose()` zasobów, potem `super.dispose()` |
| `mounted` | czy `State` jest jeszcze w drzewie | sprawdzaj przed `setState` po `await` |
| `Widget.canUpdate` | ten sam `runtimeType` i ten sam `key` | decyduje, czy `State` przechodzi na nowy widget |
| `ValueKey(id)` | klucz z wartości danych | gdy dzieci ze stanem zmieniają kolejność |
| `UniqueKey()` w `build` | nowy klucz przy każdej przebudowie | kasuje stan, prawie zawsze błąd |
| hot reload (`r`) | nowy kod, te same obiekty `State` | inicjalizatory i `initState` się nie powtarzają |
| hot restart (`R`) | aplikacja od nowa | potrzebny po zmianie wartości początkowych |

## Podsumowanie

1. `StatefulWidget` to dwie klasy: niezmienny widget z konfiguracją i `State`, który przeżywa kolejne przebudowy, bo żyje przy elemencie w drzewie.
2. `setState` wywołuje twoją funkcję synchronicznie i oznacza widget do przebudowy w następnej klatce. Zmiana pola bez `setState` nie odświeży ekranu.
3. Cykl życia: `initState` → `didChangeDependencies` → `build`, potem `build` po każdym `setState`, `didUpdateWidget` przy nowej konfiguracji od rodzica, `dispose` na końcu.
4. Zasoby z własnym cyklem życia (zegary, kontrolery, subskrypcje) tworzysz w `initState` i zwalniasz w `dispose`. `build` nie tworzy niczego, co trzeba zamknąć.
5. Bez klucza Flutter dopasowuje dzieci po typie i pozycji. Przy zmianie kolejności dzieci ze stanem stan zostaje na pozycji; `ValueKey` z identyfikatorem danych sprawia, że idzie za elementem.
6. Hot reload zachowuje obiekty `State` i nie powtarza `initState`; po zmianie wartości początkowych potrzebny jest hot restart.

<!-- nawigacja -->

---

**Poprzedni moduł:** [Listy i przewijanie](03-listy.md) · **Następny moduł:** [Interakcja: przyciski, gesty i mysz](05-interakcja.md) · [Spis treści](../../README.md#część-1-flutter-od-podstaw)
