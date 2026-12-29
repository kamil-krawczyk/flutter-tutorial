---
id: "1.2"
title: "Menu"
difficulty: "intermediate"
section: "01-okno"
prerequisites:
  - "Okno"
---

# 1.2 Menu

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Okno](01-okno.md); z części 3 [Przełączanie języka w trakcie działania](../../03-jezyki-i-motywy/01-jezyki/04-przelaczanie.md) (nazwy języków zapisane w nich samych)
- **Cele nauki:**
  1. Wiedzieć, jak `PlatformMenuBar` trafia na pasek menu macOS i dlaczego na Linuksie nie robi nic
  2. Zbudować menu aplikacji z pozycjami własnymi i dostarczanymi przez macOS (`PlatformProvidedMenuItem`) i znać ograniczenia tych drugich
  3. Zbudować to samo menu w oknie (`MenuBar`, `SubmenuButton`, `MenuItemButton`) dla Linuksa
  4. Pokazywać w menu skróty, pozycje wyłączone i zaznaczone, a w menu natywnym obejść brak zaznaczenia
  5. Tłumaczyć menu i wiedzieć, co dzieje się z nim po zmianie języka

---

Aplikacja z modułu 1.1 ma na macOS menu z szablonu `flutter create`: „pulpit”, „Edit”, „View”, „Window”, „Help”, po angielsku w każdym języku i bez żadnego polecenia notatnika. Na Linuksie menu nie ma wcale. W aplikacji desktopowej menu to spis wszystkiego, co aplikacja potrafi, razem ze skrótami klawiszowymi: użytkownik macOS szuka tam „Nowej notatki” i „Zakończ”, a użytkownik Linuksa spodziewa się menu „Plik” u góry okna.

Kto opisze menu przez `PlatformMenuBar` i sprawdzi je tylko na Macu, wyda na Linuksa aplikację bez żadnego menu, a nic go o tym nie ostrzeże: embedder Linuksa nie obsługuje kanału, którym opis menu jest wysyłany, i brak odbiorcy nie kończy się wyjątkiem.

W tym module notatnik dostaje listę otwartych notatek i menu Plik, Widok i Okno. Na macOS menu trafi na systemowy pasek menu przez `PlatformMenuBar`, a na Linuksie będzie paskiem w oknie, zbudowanym z widgetów Material. Oba warianty powstaną z tych samych tekstów i tych samych funkcji, zmienią język razem z aplikacją i pokażą, które polecenia są teraz dostępne. Po drodze zobaczysz, czego kanał menu Fluttera nie przenosi i które pozycje macOS zostają po angielsku.

## 1. Gdzie mieszka menu

Na macOS menu należy do aplikacji, nie do okna: jest na pasku u góry ekranu, a pierwsze menu nosi pogrubioną nazwę aplikacji. Skąd bierze się menu z szablonu, opisał [moduł 0.1](../00-start/01-w-pigulce.md#macos): AppKit wczytuje je przy starcie z `macos/Runner/Base.lproj/MainMenu.xib`. Na Linuksie (GTK) menu jest częścią okna, a w aplikacjach GNOME często schowane za przyciskiem na pasku tytułu. Runner z `flutter create` nie tworzy żadnego.

Flutter ma do tego dwa niezależne narzędzia:

| | `PlatformMenuBar` | `MenuBar` |
|---|---|---|
| skąd | `package:flutter/widgets.dart` (eksportuje go też `material_ui`) | `package:material_ui/material_ui.dart` |
| kto rysuje | system: Dart opisuje menu, embedder buduje natywne menu | Flutter, jak każdy widget w oknie |
| macOS | pasek menu systemu | pasek w oknie |
| Linux | nic | pasek w oknie |
| skróty przy pozycjach | działają (obsługuje je AppKit) | tylko etykieta, obsługę trzeba dopisać ([moduł 1.3](03-skroty.md)) |
| zaznaczenie pozycji | brak | `CheckboxMenuButton`, `RadioMenuButton` |

Wiersz „Linux: nic” wymaga wyjaśnienia, bo nic tu nie zgłasza błędu. `PlatformMenuBar` wysyła opis menu kanałem platformowym `flutter/menu`. W embedderze macOS odbiera go `FlutterMenuPlugin`, rejestrowany przy starcie silnika (`FlutterEngine.mm`). W embedderze Linuksa nie ma żadnego pliku, który obsługuje ten kanał, a wiadomość bez odbiorcy dostaje pustą odpowiedź (`fl_engine_platform_message_cb` w `fl_engine.cc`). Normalnie Dart zamieniłby taką odpowiedź na `MissingPluginException`, ale kanał menu jest zadeklarowany jako opcjonalny:

```dart zrodlo
  static const MethodChannel menu = OptionalMethodChannel('flutter/menu');
```

`OptionalMethodChannel` zwraca w takim przypadku `null` zamiast wyjątku. Aplikacja z `PlatformMenuBar` zbudowana na Linuksie działa więc bez menu i bez śladu w logu: wywołanie `Menu.setMenus` kończy się tam pozornym sukcesem. Według dokumentacji widgetu Flutter obsługuje go tylko na macOS, a inne platformy mogą dostać obsługę od pakietów, które podmienią `WidgetsBinding.platformMenuDelegate`.

Wniosek dla notatnika: na macOS `PlatformMenuBar`, na Linuksie `MenuBar` w oknie. Obie wersje zbuduje jeden widget, `MenuNotatnika`.

## 2. Notatnik z listą notatek

Menu potrzebuje poleceń, a polecenia potrzebują stanu. Notatnik ma teraz listę otwartych notatek i jedną wybraną. Prawdziwe pliki dojdą w [module 2.1](../02-dane/01-pliki.md), więc na razie notatka ma numer („Bez nazwy 1”), tekst i tekst ostatnio „zapisany”; niezapisane zmiany to różnica między nimi:

```dart nocheck
  bool get niezapisana => tekst != zapisany;
```

Provider `Notatnik` przechowuje niezmienny `StanNotatnika` i ma po jednej metodzie na każde polecenie menu Plik: `nowa`, `zapisz`, `zamknij` (wybraną notatkę), a do tego `wybierz` i `zmienTekst` dla listy i edytora. Zamknięcie ostatniej notatki zostawia `wybrana == null`, a to wyłączy w menu „Zapisz” i „Zamknij notatkę”. Utwórz `lib/m1_2/notatnik.dart`:

<details><summary>Pełny plik: <code>lib/m1_2/notatnik.dart</code> (84 linie)</summary>

```dart
// plik: lib/m1_2/notatnik.dart
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'notatnik.g.dart';

/// Jedna otwarta notatka. Do czasu zapisu do pliku (moduł 2.1) notatka
/// nazywa się „Bez nazwy N”, a „zapis” zapamiętuje tekst w pamięci.
@immutable
class Notatka {
  const Notatka({required this.numer, this.tekst = '', this.zapisany = ''});

  final int numer;
  final String tekst;
  final String zapisany;

  bool get niezapisana => tekst != zapisany;
}

/// Otwarte notatki i indeks wybranej (null, gdy nic nie jest otwarte).
@immutable
class StanNotatnika {
  const StanNotatnika({required this.notatki, required this.wybrana});

  final List<Notatka> notatki;
  final int? wybrana;

  Notatka? get biezaca => wybrana == null ? null : notatki[wybrana!];
}

@riverpod
class Notatnik extends _$Notatnik {
  @override
  StanNotatnika build() =>
      const StanNotatnika(notatki: [Notatka(numer: 1)], wybrana: 0);

  void nowa() {
    final numer = state.notatki.fold(0, (n, notatka) => max(n, notatka.numer));
    final notatki = [...state.notatki, Notatka(numer: numer + 1)];
    state = StanNotatnika(notatki: notatki, wybrana: notatki.length - 1);
  }

  void wybierz(int indeks) =>
      state = StanNotatnika(notatki: state.notatki, wybrana: indeks);

  void zmienTekst(String tekst) => _zmienBiezaca(
    (notatka) =>
        Notatka(numer: notatka.numer, tekst: tekst, zapisany: notatka.zapisany),
  );

  void zapisz() => _zmienBiezaca(
    (notatka) => Notatka(
      numer: notatka.numer,
      tekst: notatka.tekst,
      zapisany: notatka.tekst,
    ),
  );

  /// Zamyka wybraną notatkę i wybiera sąsiednią (albo nic).
  void zamknij() {
    final wybrana = state.wybrana;
    if (wybrana == null) return;
    final notatki = [...state.notatki]..removeAt(wybrana);
    state = StanNotatnika(
      notatki: notatki,
      wybrana: notatki.isEmpty
          ? null
          : wybrana.clamp(0, notatki.length - 1).toInt(),
    );
  }

  void _zmienBiezaca(Notatka Function(Notatka) zmiana) {
    final wybrana = state.wybrana;
    if (wybrana == null) return;
    state = StanNotatnika(
      notatki: [
        for (final (i, notatka) in state.notatki.indexed)
          i == wybrana ? zmiana(notatka) : notatka,
      ],
      wybrana: wybrana,
    );
  }
}
```

</details>

Dwa ustawienia widoku też są providerami, bo zmienia je menu, a czyta reszta ekranu: czy widać listę notatek i jaki jest język aplikacji. Wybór języka tylko w pamięci wystarczy do pokazania przebudowy menu; zapis między uruchomieniami i opcję „jak w systemie” pokazał [moduł 1.4 części 3](../../03-jezyki-i-motywy/01-jezyki/04-przelaczanie.md). Utwórz `lib/m1_2/ustawienia.dart`:

```dart
// plik: lib/m1_2/ustawienia.dart
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../wspolne/aplikacja.dart';

part 'ustawienia.g.dart';

/// Czy obok edytora widać listę otwartych notatek (menu Widok).
@riverpod
class PokazListe extends _$PokazListe {
  @override
  bool build() => true;

  void ustaw(bool wartosc) => state = wartosc;
}

/// Język wybrany w menu Widok; null: jak w systemie. Bez zapisu między
/// uruchomieniami (zapis pokazuje i18n 1.4).
@riverpod
class JezykAplikacji extends _$JezykAplikacji {
  @override
  Locale? build() => jezykUruchomienia();

  void ustaw(Locale jezyk) => state = jezyk;
}
```

Uruchom generator providerów (`dart run build_runner build`).

Teksty menu i ekranu mają przedrostek `menu`. Pozycje menu macOS mają swoje konwencje, które trzeba zachować w tłumaczeniu: „O programie Notatnik” i „Zakończ Notatnik” z nazwą aplikacji (po angielsku „About Notepad”, „Quit Notepad”), stąd parametr `aplikacja`. `menuNazwaJezyka` to nazwa języka pliku zapisana w nim samym, jak `przelaczNazwaJezyka` w części 3. Dopisz do `lib/l10n/app_pl.arb`:

```json
  "menuPlik": "Plik",
  "@menuPlik": {"description": "Menu na pasku menu: operacje na notatkach"},
  "menuNowa": "Nowa notatka",
  "@menuNowa": {"description": "Pozycja menu Plik: otwiera nową, pustą notatkę"},
  "menuZapisz": "Zapisz",
  "@menuZapisz": {"description": "Pozycja menu Plik: zapisuje bieżącą notatkę"},
  "menuZamknijNotatke": "Zamknij notatkę",
  "@menuZamknijNotatke": {"description": "Pozycja menu Plik: zamyka bieżącą notatkę (nie aplikację)"},
  "menuZakoncz": "Zakończ {aplikacja}",
  "@menuZakoncz": {
    "description": "Pozycja menu: kończy działanie aplikacji",
    "placeholders": {"aplikacja": {"type": "String", "example": "Notatnik"}}
  },
  "menuOProgramie": "O programie {aplikacja}",
  "@menuOProgramie": {
    "description": "Pierwsza pozycja menu aplikacji macOS: okno z nazwą i licencjami",
    "placeholders": {"aplikacja": {"type": "String", "example": "Notatnik"}}
  },
  "menuWidok": "Widok",
  "@menuWidok": {"description": "Menu na pasku menu: wygląd okna i język"},
  "menuPokazListe": "Pokaż listę notatek",
  "@menuPokazListe": {"description": "Pozycja menu Widok: pokazuje panel z listą otwartych notatek"},
  "menuUkryjListe": "Ukryj listę notatek",
  "@menuUkryjListe": {"description": "Pozycja menu Widok, gdy lista jest widoczna: ukrywa panel z listą"},
  "menuNazwaJezyka": "Polski",
  "@menuNazwaJezyka": {"description": "Nazwa TEGO języka zapisana w nim samym (nie tłumacz na inny język)"},
  "menuOkno": "Okno",
  "@menuOkno": {"description": "Menu Okno na pasku menu macOS (minimalizacja, powiększenie)"},
  "menuBezNazwy": "Bez nazwy {numer}",
  "@menuBezNazwy": {
    "description": "Nazwa notatki, która nie ma jeszcze pliku",
    "placeholders": {"numer": {"type": "int"}}
  },
  "menuPodpowiedz": "Pisz tutaj",
  "@menuPodpowiedz": {"description": "Podpowiedź w pustym polu notatki"},
  "menuPusto": "Brak otwartych notatek. Utwórz nową w menu Plik.",
  "@menuPusto": {"description": "Tekst w miejscu edytora, gdy wszystkie notatki są zamknięte"},
  "menuNotatki": "Notatki",
  "@menuNotatki": {"description": "Menu z listą otwartych notatek (ćwiczenie 1.2)"}
```

i do `lib/l10n/app_en.arb`:

```json
  "menuPlik": "File",
  "menuNowa": "New note",
  "menuZapisz": "Save",
  "menuZamknijNotatke": "Close note",
  "menuZakoncz": "Quit {aplikacja}",
  "menuOProgramie": "About {aplikacja}",
  "menuWidok": "View",
  "menuPokazListe": "Show notes list",
  "menuUkryjListe": "Hide notes list",
  "menuNazwaJezyka": "English",
  "menuOkno": "Window",
  "menuBezNazwy": "Untitled {numer}",
  "menuPodpowiedz": "Type here",
  "menuPusto": "No open notes. Create one from the File menu.",
  "menuNotatki": "Notes"
```

`menuNotatki` przyda się w ćwiczeniu 2. Po zmianie ARB uruchom `flutter gen-l10n`.

## 3. `PlatformMenuBar`: menu na pasku macOS

`PlatformMenuBar` to widget, który niczego nie rysuje: zwraca swoje dziecko, a parametr `menus` przekazuje embedderowi. Menu opisują trzy klasy, które nie są widgetami:

- **`PlatformMenu`**: menu z etykietą i listą pozycji (na pasku albo jako podmenu),
- **`PlatformMenuItem`**: pozycja z etykietą, opcjonalnym skrótem i funkcją `onSelected`,
- **`PlatformMenuItemGroup`**: grupa pozycji; między grupami embedder wstawia kreskę.

Do tego **`PlatformProvidedMenuItem`**: pozycja, której nie opisujesz, tylko wskazujesz jej typ (np. `hide`, „Ukryj aplikację”), a embedder bierze gotową pozycję AppKit.

### Jak to działa

```mermaid
sequenceDiagram
    participant W as PlatformMenuBar (Dart)
    participant E as FlutterMenuPlugin (embedder macOS)
    participant A as AppKit (NSApp.mainMenu)
    actor U as Użytkownik
    W->>E: Menu.setMenus {"0": [menu, pozycje, id]}
    E->>A: nowe NSMenu zamiast całego paska
    U->>A: wybiera „Zapisz” albo naciska ⌘S
    A->>E: flutterMenuItemSelected: (tag = id)
    E->>W: Menu.selectedCallback(id)
    W->>W: onSelected() pozycji o tym id
```

`DefaultPlatformMenuDelegate` (`widgets/platform_menu_bar.dart`) zamienia drzewo menu na listę map i nadaje każdej pozycji kolejny numer. Mapa pozycji ma tylko kilka kluczy: `id`, `label`, `enabled`, opcjonalnie `tooltip` i skrót. Pozycja jest włączona, gdy ma funkcję:

```dart zrodlo
      _kEnabledKey: item.onSelected != null || item.onSelectedIntent != null,
```

`FlutterMenuPlugin.mm` buduje z tych map `NSMenuItem` (numer trafia do `tag`), a na końcu podmienia **cały** pasek menu aplikacji:

```objc zrodlo
  NSApp.mainMenu = newMenu;
```

Menu z `MainMenu.xib` znika więc w całości. Plugin zapamiętał je jednak przy starcie i z tej kopii bierze pozycje dla `PlatformProvidedMenuItem`. Kliknięcie pozycji wraca tą samą drogą jako `Menu.selectedCallback` z numerem, a delegat w Darcie wywołuje `onSelected` pozycji o tym numerze.

Dwie rzeczy z tego wynikają od razu. Po pierwsze, w mapie pozycji nie ma klucza na zaznaczenie (ptaszek przy pozycji): kanał go nie przenosi, choć `NSMenuItem` potrafi go pokazać. Po drugie, `_PlatformMenuBarState.didUpdateWidget` porównuje stare i nowe pozycje funkcją `listEquals`, a klasy pozycji nie definiują równości. Każda przebudowa widgetu, który tworzy menu w `build`, wysyła więc do embeddera całe menu od nowa. W notatniku to każda zmiana tekstu notatki, bo od niej zależy, czy „Zapisz” jest włączone. Dla kilkunastu pozycji to tanie, ale nie buduj menu w widgecie, który przebudowuje się co klatkę (np. w animacji).

### Skrót Cmd na macOS, Ctrl na Linuksie

Skróty w menu to te same obiekty co w [module 1.3](03-skroty.md): `SingleActivator` z klawiszem i modyfikatorami. Na macOS skróty poleceń używają klawisza Cmd (w Flutterze `meta`), na Linuksie Ctrl. Jedna funkcja wybiera modyfikator według platformy, więc menu i (w następnym module) skróty piszesz raz:

```dart nocheck
SingleActivator skrot(LogicalKeyboardKey klawisz, {bool shift = false}) {
  final mac = defaultTargetPlatform == TargetPlatform.macOS;
  return SingleActivator(klawisz, meta: mac, control: !mac, shift: shift);
}
```

`defaultTargetPlatform`, a nie `Platform.isMacOS` z `dart:io`, bo testy widgetów mogą go podmienić (`TargetPlatformVariant`, sekcja 6), a `dart:io` zawsze mówi o komputerze, na którym działa test.

> **Pułapka:** `defaultTargetPlatform` nie przychodzi z `package:material_ui/material_ui.dart`, choć `TargetPlatform` tak. Bez osobnego importu analizator zgłasza `Undefined name 'defaultTargetPlatform'. Try correcting the name to one that is defined, or defining the name`. Dlatego `menu.dart` ma `import 'package:flutter/foundation.dart' show defaultTargetPlatform;`.

Wybór wariantu menu to druga mała funkcja. Opcja `--dart-define=MENU_W_OKNIE=true` pozwala obejrzeć menu w oknie także na macOS:

```dart nocheck
bool menuNatywne() =>
    defaultTargetPlatform == TargetPlatform.macOS &&
    !const bool.fromEnvironment('MENU_W_OKNIE');
```

### Polecenia wspólne dla obu wariantów

`MenuNotatnika` jest `ConsumerWidget`. Na początku `build` przygotowuje wszystko, czego potrzebują oba warianty menu: teksty, stan i funkcje. Funkcja `null` oznacza polecenie niedostępne, i to w obu wariantach: `PlatformMenuItem` z `onSelected: null` jest wyłączony, `MenuItemButton` z `onPressed: null` też.

```dart nocheck
    // Wspólne dla obu wersji menu: null wyłącza pozycję.
    final zapisz = stan.biezaca?.niezapisana ?? false ? notatnik.zapisz : null;
    final zamknij = stan.biezaca == null ? null : notatnik.zamknij;
    void przelaczListe() =>
        ref.read(pokazListeProvider.notifier).ustaw(!pokazListe);
    void zakoncz() =>
        ServicesBinding.instance.exitApplication(AppExitType.cancelable);
```

„Zakończ” prosi embedder o zamknięcie z możliwością odmowy, jak przycisk z ćwiczenia 1 [modułu 1.1](01-okno.md#ćwiczenia), więc przeszedłby przez `AppLifecycleListener.onExitRequested`, gdyby ekran go miał. Nazwy języków pochodzą z ARB każdego języka (`lookupAppLocalizations`), a wybrany język to język, którego aplikacja właśnie używa:

```dart nocheck
    final jezyki = [
      for (final locale in AppLocalizations.supportedLocales)
        (
          kod: locale.languageCode,
          nazwa: lookupAppLocalizations(locale).menuNazwaJezyka,
        ),
    ];
```

### Menu aplikacji: własne pozycje i pozycje systemu

Pierwsze menu na pasku macOS to menu aplikacji. Według wytycznych Apple ma „O programie”, „Usługi”, trzy pozycje ukrywania i „Zakończ”. Dwie z nich da się zrobić w Darcie, i notatnik robi je sam, z tekstami z ARB: „O programie” otwiera `showAboutDialog` Fluttera (z nazwą aplikacji i przyciskiem licencji), a „Zakończ” woła `zakoncz`. Usługi i ukrywanie aplikacji to funkcje AppKit, do których Dart nie ma dostępu, więc tu wchodzą `PlatformProvidedMenuItem`:

```dart nocheck
              const PlatformMenuItemGroup(
                members: [
                  PlatformProvidedMenuItem(
                    type: PlatformProvidedMenuItemType.hide,
                  ),
                  PlatformProvidedMenuItem(
                    type: PlatformProvidedMenuItemType.hideOtherApplications,
                  ),
                  PlatformProvidedMenuItem(
                    type: PlatformProvidedMenuItemType.showAllApplications,
                  ),
                ],
              ),
```

Tę samą rolę mają pozycje „Pełny ekran” w menu Widok i trzy pozycje menu Okno (minimalizacja, powiększenie, „wszystkie na wierzch”).

> **Pułapka:** pozycje dostarczane przez platformę mają teksty z `MainMenu.xib`, a ten plik jest tylko po angielsku. Konstruktor `PlatformProvidedMenuItem` ustawia pustą etykietę („The label is ignored for platform provided menus”), a `FlutterMenuPlugin` kopiuje gotową pozycję z menu wczytanego przy starcie. W notatniku z polskim interfejsem przy pozycjach „Zakończ Notatnik” i „Nowa notatka” stoją więc „Hide pulpit”, „Services” i „Minimize”. Przetłumaczyć je można tylko po stronie natywnej, lokalizując `MainMenu.xib` w Xcode, czyli tekstami spoza ARB. Dlatego notatnik używa ich tylko tam, gdzie Dart nie ma zamiennika.

Tak wygląda menu notatnika uruchomionego po polsku na macOS:

| Menu | Pozycje (szare: wyłączone) |
|---|---|
| **pulpit** | O programie Notatnik · Services ▸ · Hide pulpit ⌘H · Hide Others ⌥⌘H · Show All · Zakończ Notatnik ⌘Q |
| Plik | Nowa notatka ⌘N · Zapisz ⌘S (szare, dopóki nic się nie zmieni) · Zamknij notatkę ⌘W |
| Widok | Ukryj listę notatek · English · Polski (szare) · Enter Full Screen |
| Okno | Minimize ⌘M · Zoom · Bring All to Front |

Kilka rzeczy z tej tabeli nie wynika z kodu:

- Pierwsze menu nazywa się „pulpit”, choć jego `label` to „Notatnik”. Tytuł menu aplikacji macOS bierze z nazwy procesu (`CFBundleName`), a etykieta pierwszego `PlatformMenu` nie ma znaczenia. Zmienić go może tylko zmiana nazwy produktu ([moduł 4.1](../04-dystrybucja/01-macos.md)).
- W wersji angielskiej AppKit sam dopisał na początku menu „View” dwie pozycje kart okien: „Show Tab Bar” i „Show All Tabs”. W wersji polskiej, z menu „Widok”, tego nie zrobił: rozpoznaje swoje menu po angielskim tytule.
- Menu „Okno” po polsku nie zmieniło zawartości: pozycje dostarczane przez platformę są po angielsku niezależnie od tego, gdzie stoją.

### Plik i Widok

Menu Plik to trzy zwykłe pozycje. Wszystkie mają skrót, a dwie mogą być wyłączone, bo dostają funkcję albo `null`:

```dart nocheck
              PlatformMenuItem(
                label: l10n.menuZapisz,
                shortcut: skrot(LogicalKeyboardKey.keyS),
                onSelected: zapisz,
              ),
```

Skrót w natywnym menu obsługuje AppKit: ⌘S wybiera pozycję tak samo jak kliknięcie, również wtedy, gdy fokus jest w polu tekstowym notatki. Embedder najpierw daje zdarzenie Flutterowi, a dopiero gdy Flutter go nie obsłuży, oddaje je dalej, aż do menu. Mówi o tym komentarz w `FlutterViewController.mm`:

```objc zrodlo
  // Also do not intercept the event if key equivalent is a product of an event being
  // redispatched by the TextInputPlugin, in which case it needs to bubble up so that menus
  // can handle key equivalents.
```

Z tego wynika kolejność, która wróci w module 1.3: jeśli Flutter sam obsłuży ⌘S (przez `Shortcuts`), menu tego zdarzenia już nie dostanie.

W menu Widok przydałyby się pozycje zaznaczane: „Lista notatek ✓” i zaznaczony bieżący język. Kanał tego nie przenosi, więc notatnik pokazuje stan inaczej. Przełącznik listy zmienia etykietę na polecenie, które wykona, a bieżący język jest wyłączony, bo wybranie go nic by nie zmieniło:

```dart nocheck
              PlatformMenuItem(
                // Kanał menu nie przenosi zaznaczenia: stan w etykiecie.
                label: pokazListe ? l10n.menuUkryjListe : l10n.menuPokazListe,
                onSelected: przelaczListe,
              ),
```

> **Pułapka:** natywne menu nie wie nic o oknach dialogowych Fluttera. Dialog „O programie” blokuje kliknięcia w oknie, ale pasek menu dalej działa: przy otwartym dialogu „Zamknij notatkę” wybrana z menu dalej zamyka notatki pod spodem. Jeśli polecenie nie ma sensu przy otwartym dialogu, wyłącz je w stanie (np. provider „dialog otwarty”) albo sprawdź warunek w samym poleceniu.

## 4. `MenuBar`: menu w oknie

Na Linuksie (i na macOS z `MENU_W_OKNIE=true`) `MenuNotatnika` zwraca kolumnę z paskiem menu nad treścią. Pasek to zwykłe widgety Material:

- **`MenuBar`**: poziomy pasek,
- **`SubmenuButton`**: przycisk na pasku, który rozwija listę `menuChildren`,
- **`MenuItemButton`**: pozycja; `onPressed: null` ją wyłącza, `shortcut` pokazuje skrót po prawej,
- **`CheckboxMenuButton`** i **`RadioMenuButton`**: pozycje z prawdziwym zaznaczeniem,
- **`Divider`** między pozycjami zamiast grup.

Menu Plik w oknie ma te same polecenia co natywne, a do tego „Zakończ”, które na macOS mieszka w menu aplikacji. Linux nie ma menu aplikacji, więc „Zakończ” (Ctrl+Q) stoi na końcu menu Plik, jak w aplikacjach GNOME. Pozycji dostarczanych przez platformę tu nie ma: `PlatformProvidedMenuItem.hasMenu` zwraca na Linuksie `false` dla każdego typu, a w trybie debug taka pozycja kończy się `ArgumentError` („Platform linux has no platform provided menu for …”).

```dart nocheck
                MenuItemButton(
                  shortcut: skrot(LogicalKeyboardKey.keyS),
                  onPressed: zapisz,
                  child: Text(l10n.menuZapisz),
                ),
```

Menu Widok może tu pokazać prawdziwe zaznaczenie: przełącznik listy z ptaszkiem i języki jako pozycje „jedna z wielu”:

```dart nocheck
                CheckboxMenuButton(
                  value: pokazListe,
                  onChanged: (_) => przelaczListe(),
                  child: Text(l10n.menuPokazListe),
                ),
                const Divider(),
                for (final (:kod, :nazwa) in jezyki)
                  RadioMenuButton(
                    value: kod,
                    groupValue: jezyk,
                    onChanged: (_) => ustawJezyk(kod),
                    child: Text(nazwa),
                  ),
```

Tak wygląda menu Plik na Linuksie po polsku, po wpisaniu tekstu do notatki, i menu Widok po angielsku w ciemnym motywie:

![Okno Linuksa „Notatnik” z paskiem menu Plik i Widok; rozwinięte menu Plik: Nowa notatka Ctrl+N, Zapisz Ctrl+S, Zamknij notatkę Ctrl+W, kreska, Zakończ Notatnik Ctrl+Q; w notatce tekst „abc”](img/m1_2_menu_plik_linux.png)

![Okno Linuksa „Notepad” w ciemnym motywie; rozwinięte menu View z zaznaczonym „Show notes list” i wybranym „English” spośród English i Polski](img/m1_2_menu_widok_linux.png)

Skróty mają tu postać „Ctrl+S”: `MenuItemButton` buduje etykietę z tłumaczeń Material (`keyboardKeyControl` to po polsku i angielsku „Ctrl”) i łączy klawisze plusem. Na macOS te same widgety pokazałyby symbole „⌘ S” (`_LocalizedShortcutLabeler` w `menu_anchor.dart` pakietu `material_ui`).

Na pierwszym zrzucie po wpisaniu tekstu „abc” naciśnięto Ctrl+S, a kropka przy notatce dalej oznacza niezapisane zmiany. Takie zachowanie zapowiadała tabela z sekcji 1:

> **Pułapka:** skrót przy `MenuItemButton` to wyłącznie etykieta. Dokumentacja ostrzega: „Even though the shortcut labels are displayed in the menu, shortcuts are not automatically handled.” Na Linuksie Ctrl+S i Ctrl+Q z menu w oknie nic nie robią, dopóki skrótów nie obsłużysz sam, przez `Shortcuts` i `Actions`. To zadanie [modułu 1.3](03-skroty.md). Na macOS problem nie występuje, bo skróty natywnego menu obsługuje AppKit.

`MenuNotatnika` w całości:

<details><summary>Pełny plik: <code>lib/m1_2/menu.dart</code> (225 linii)</summary>

```dart
// plik: lib/m1_2/menu.dart
import 'dart:ui' show AppExitType;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';
import 'notatnik.dart';
import 'ustawienia.dart';

/// Skrót z klawiszem Cmd na macOS i Ctrl na pozostałych systemach.
SingleActivator skrot(LogicalKeyboardKey klawisz, {bool shift = false}) {
  final mac = defaultTargetPlatform == TargetPlatform.macOS;
  return SingleActivator(klawisz, meta: mac, control: !mac, shift: shift);
}

/// Czy menu ma trafić na pasek menu systemu. Flutter ma do tego obsługę
/// tylko na macOS; --dart-define=MENU_W_OKNIE=true wymusza menu w oknie.
bool menuNatywne() =>
    defaultTargetPlatform == TargetPlatform.macOS &&
    !const bool.fromEnvironment('MENU_W_OKNIE');

/// Menu notatnika: na pasku menu macOS albo jako pasek w oknie.
class MenuNotatnika extends ConsumerWidget {
  const MenuNotatnika({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final stan = ref.watch(notatnikProvider);
    final notatnik = ref.read(notatnikProvider.notifier);
    final pokazListe = ref.watch(pokazListeProvider);
    final jezyk = Localizations.localeOf(context).languageCode;

    // Wspólne dla obu wersji menu: null wyłącza pozycję.
    final zapisz = stan.biezaca?.niezapisana ?? false ? notatnik.zapisz : null;
    final zamknij = stan.biezaca == null ? null : notatnik.zamknij;
    void przelaczListe() =>
        ref.read(pokazListeProvider.notifier).ustaw(!pokazListe);
    void zakoncz() =>
        ServicesBinding.instance.exitApplication(AppExitType.cancelable);
    final jezyki = [
      for (final locale in AppLocalizations.supportedLocales)
        (
          kod: locale.languageCode,
          nazwa: lookupAppLocalizations(locale).menuNazwaJezyka,
        ),
    ];
    void ustawJezyk(String kod) =>
        ref.read(jezykAplikacjiProvider.notifier).ustaw(Locale(kod));

    if (menuNatywne()) {
      return PlatformMenuBar(
        menus: [
          PlatformMenu(
            label: l10n.tytulAplikacji,
            menus: [
              PlatformMenuItem(
                label: l10n.menuOProgramie(l10n.tytulAplikacji),
                onSelected: () => showAboutDialog(
                  context: context,
                  applicationName: l10n.tytulAplikacji,
                ),
              ),
              const PlatformMenuItemGroup(
                members: [
                  PlatformProvidedMenuItem(
                    type: PlatformProvidedMenuItemType.servicesSubmenu,
                  ),
                ],
              ),
              const PlatformMenuItemGroup(
                members: [
                  PlatformProvidedMenuItem(
                    type: PlatformProvidedMenuItemType.hide,
                  ),
                  PlatformProvidedMenuItem(
                    type: PlatformProvidedMenuItemType.hideOtherApplications,
                  ),
                  PlatformProvidedMenuItem(
                    type: PlatformProvidedMenuItemType.showAllApplications,
                  ),
                ],
              ),
              PlatformMenuItemGroup(
                members: [
                  PlatformMenuItem(
                    label: l10n.menuZakoncz(l10n.tytulAplikacji),
                    shortcut: skrot(LogicalKeyboardKey.keyQ),
                    onSelected: zakoncz,
                  ),
                ],
              ),
            ],
          ),
          PlatformMenu(
            label: l10n.menuPlik,
            menus: [
              PlatformMenuItem(
                label: l10n.menuNowa,
                shortcut: skrot(LogicalKeyboardKey.keyN),
                onSelected: notatnik.nowa,
              ),
              PlatformMenuItem(
                label: l10n.menuZapisz,
                shortcut: skrot(LogicalKeyboardKey.keyS),
                onSelected: zapisz,
              ),
              PlatformMenuItem(
                label: l10n.menuZamknijNotatke,
                shortcut: skrot(LogicalKeyboardKey.keyW),
                onSelected: zamknij,
              ),
            ],
          ),
          PlatformMenu(
            label: l10n.menuWidok,
            menus: [
              PlatformMenuItem(
                // Kanał menu nie przenosi zaznaczenia: stan w etykiecie.
                label: pokazListe ? l10n.menuUkryjListe : l10n.menuPokazListe,
                onSelected: przelaczListe,
              ),
              PlatformMenuItemGroup(
                members: [
                  for (final (:kod, :nazwa) in jezyki)
                    PlatformMenuItem(
                      label: nazwa,
                      // Wybrany język: pozycja wyłączona.
                      onSelected: kod == jezyk ? null : () => ustawJezyk(kod),
                    ),
                ],
              ),
              const PlatformMenuItemGroup(
                members: [
                  PlatformProvidedMenuItem(
                    type: PlatformProvidedMenuItemType.toggleFullScreen,
                  ),
                ],
              ),
            ],
          ),
          PlatformMenu(
            label: l10n.menuOkno,
            menus: const [
              PlatformProvidedMenuItem(
                type: PlatformProvidedMenuItemType.minimizeWindow,
              ),
              PlatformProvidedMenuItem(
                type: PlatformProvidedMenuItemType.zoomWindow,
              ),
              PlatformMenuItemGroup(
                members: [
                  PlatformProvidedMenuItem(
                    type: PlatformProvidedMenuItemType.arrangeWindowsInFront,
                  ),
                ],
              ),
            ],
          ),
        ],
        child: child,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuBar(
          children: [
            SubmenuButton(
              menuChildren: [
                MenuItemButton(
                  shortcut: skrot(LogicalKeyboardKey.keyN),
                  onPressed: notatnik.nowa,
                  child: Text(l10n.menuNowa),
                ),
                MenuItemButton(
                  shortcut: skrot(LogicalKeyboardKey.keyS),
                  onPressed: zapisz,
                  child: Text(l10n.menuZapisz),
                ),
                MenuItemButton(
                  shortcut: skrot(LogicalKeyboardKey.keyW),
                  onPressed: zamknij,
                  child: Text(l10n.menuZamknijNotatke),
                ),
                const Divider(),
                MenuItemButton(
                  shortcut: skrot(LogicalKeyboardKey.keyQ),
                  onPressed: zakoncz,
                  child: Text(l10n.menuZakoncz(l10n.tytulAplikacji)),
                ),
              ],
              child: Text(l10n.menuPlik),
            ),
            SubmenuButton(
              menuChildren: [
                CheckboxMenuButton(
                  value: pokazListe,
                  onChanged: (_) => przelaczListe(),
                  child: Text(l10n.menuPokazListe),
                ),
                const Divider(),
                for (final (:kod, :nazwa) in jezyki)
                  RadioMenuButton(
                    value: kod,
                    groupValue: jezyk,
                    onChanged: (_) => ustawJezyk(kod),
                    child: Text(nazwa),
                  ),
              ],
              child: Text(l10n.menuWidok),
            ),
          ],
        ),
        Expanded(child: child),
      ],
    );
  }
}
```

</details>

## 5. Ekran i tłumaczenie menu

Ekran notatnika ma listę notatek po lewej (z kropką przy niezapisanych), edytor po prawej i `MenuNotatnika` wokół obu. Edytor dostaje klucz z numerem notatki, więc wybranie innej notatki tworzy nowe pole tekstowe z jej tekstem. Tytuł okna ustawia `didChangeDependencies` przez `oknoProvider` z modułu 1.1.

Przykład ma własną ramę, `AplikacjaNotatnika`. Różni się od `AplikacjaPrzykladu` jedną linią, `locale` z providera, bo język zmienia menu:

```dart nocheck
      locale: ref.watch(jezykAplikacjiProvider),
```

Dlaczego menu zmienia język bez żadnego dodatkowego kodu? `MenuNotatnika` czyta etykiety przez `context.l10n` i `Localizations.localeOf` w `build`. Zmiana języka przebudowuje każdy widget zależny od `Localizations` ([i18n 1.4, sekcja 1](../../03-jezyki-i-motywy/01-jezyki/04-przelaczanie.md#1-co-się-dzieje-po-zmianie-języka)), więc `MenuNotatnika` buduje nowe pozycje, `PlatformMenuBar.didUpdateWidget` widzi inne obiekty i wysyła embedderowi całe menu po polsku. Menu w oknie to zwykłe widgety z `Text`, więc przebudowują się same. Gdyby menu powstało raz i leżało w polu `State`, zostałoby w starym języku (ćwiczenie 3).

<details><summary>Pełny plik: <code>lib/m1_2/notatnik_z_menu.dart</code> (146 linii)</summary>

```dart
// plik: lib/m1_2/notatnik_z_menu.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../m1_1/okno.dart' show oknoProvider;
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/wybor_jezyka.dart';
import 'menu.dart';
import 'notatnik.dart';
import 'ustawienia.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaNotatnika(ekran: EkranNotatnika())),
  );
}

/// Rama przykładów z językiem z providera (menu Widok go zmienia).
class AplikacjaNotatnika extends ConsumerWidget {
  const AplikacjaNotatnika({super.key, required this.ekran});

  final Widget ekran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.tytulAplikacji,
      theme: motyw(Brightness.light),
      darkTheme: motyw(Brightness.dark),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: ref.watch(jezykAplikacjiProvider),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
      home: ekran,
    );
  }
}

class EkranNotatnika extends ConsumerStatefulWidget {
  const EkranNotatnika({super.key});

  @override
  ConsumerState<EkranNotatnika> createState() => _EkranNotatnikaState();
}

class _EkranNotatnikaState extends ConsumerState<EkranNotatnika> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Tytuł okna z tłumaczeń, jak w module 1.1.
    ref.read(oknoProvider)?.title = context.l10n.tytulAplikacji;
  }

  @override
  Widget build(BuildContext context) {
    final stan = ref.watch(notatnikProvider);
    final biezaca = stan.biezaca;
    return Scaffold(
      body: MenuNotatnika(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (ref.watch(pokazListeProvider)) ...[
              const SizedBox(width: 240, child: ListaNotatek()),
              const VerticalDivider(width: 1),
            ],
            Expanded(
              child: biezaca == null
                  ? Center(child: Text(context.l10n.menuPusto))
                  : EdytorNotatki(
                      // Inna notatka: nowy edytor z jej tekstem.
                      key: ValueKey(biezaca.numer),
                      notatka: biezaca,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lista otwartych notatek; kropka oznacza niezapisane zmiany.
class ListaNotatek extends ConsumerWidget {
  const ListaNotatek({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stan = ref.watch(notatnikProvider);
    return ListView(
      children: [
        for (final (i, notatka) in stan.notatki.indexed)
          ListTile(
            title: Text(context.l10n.menuBezNazwy(notatka.numer)),
            trailing: notatka.niezapisana
                ? const Icon(Icons.circle, size: 10)
                : null,
            selected: i == stan.wybrana,
            onTap: () => ref.read(notatnikProvider.notifier).wybierz(i),
          ),
      ],
    );
  }
}

/// Pole tekstowe jednej notatki.
class EdytorNotatki extends ConsumerStatefulWidget {
  const EdytorNotatki({super.key, required this.notatka});

  final Notatka notatka;

  @override
  ConsumerState<EdytorNotatki> createState() => _EdytorNotatkiState();
}

class _EdytorNotatkiState extends ConsumerState<EdytorNotatki> {
  late final _tekst = TextEditingController(text: widget.notatka.tekst);

  @override
  void dispose() {
    _tekst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: TextField(
        controller: _tekst,
        autofocus: true,
        expands: true,
        maxLines: null,
        textAlignVertical: TextAlignVertical.top,
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          hintText: context.l10n.menuPodpowiedz,
        ),
        onChanged: ref.read(notatnikProvider.notifier).zmienTekst,
      ),
    );
  }
}
```

</details>

Uruchom przykład. Na macOS sprawdź pasek menu i skróty ⌘N, ⌘S, ⌘W, potem przełącz język w menu Widok. Drugie polecenie pokazuje na macOS wariant w oknie:

```console
$ flutter run -d macos -t lib/m1_2/notatnik_z_menu.dart
$ flutter run -d macos -t lib/m1_2/notatnik_z_menu.dart --dart-define=MENU_W_OKNIE=true
```

## 6. Testy menu

Testy widgetów domyślnie udają Androida, więc `MenuNotatnika` zbudowałby w nich menu w oknie. Platformę zmienia parametr `variant: TargetPlatformVariant({...})`: test wykonuje się raz dla każdej podanej platformy z podmienionym `defaultTargetPlatform`, a po teście przywraca wartość domyślną. Testy menu w oknie używają wariantu Linuksa i klikają w menu jak użytkownik. Sprawdź w nich m.in., że „Save” jest wyłączone do pierwszej zmiany i że etykieta skrótu to „Ctrl+S”.

Natywnego menu w teście nie ma, ale da się sprawdzić, co dostałby embedder. Test podstawia odbiorcę kanału `flutter/menu` (`setMockMethodCallHandler`, jak kanału platformy w module 1.1) i zbiera wysłane menu. Drugi test udaje kliknięcie: wysyła do Darta `Menu.selectedCallback` z numerem pozycji „Polski”, tak jak zrobiłby to `FlutterMenuPlugin`, i sprawdza, że następne menu przyszło po polsku:

<details><summary>Pełny plik: <code>test/m1_2/fakty_test.dart</code> (100 linii)</summary>

```dart
// plik: test/m1_2/fakty_test.dart
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_1/okno.dart';
import 'package:pulpit/m1_2/notatnik_z_menu.dart';

/// Przechwytuje wiadomości Menu.setMenus, które na macOS dostaje embedder.
List<List<Object?>> przechwycMenu(WidgetTester tester) {
  final wyslane = <List<Object?>>[];
  final komunikator = tester.binding.defaultBinaryMessenger;
  komunikator.setMockMethodCallHandler(SystemChannels.menu, (wywolanie) async {
    if (wywolanie.method == 'Menu.setMenus') {
      final okna = wywolanie.arguments as Map<Object?, Object?>;
      wyslane.add(okna['0'] as List<Object?>);
    }
    return null;
  });
  addTearDown(
    () => komunikator.setMockMethodCallHandler(SystemChannels.menu, null),
  );
  return wyslane;
}

/// Wszystkie pozycje menu, łącznie z podmenu, jedna po drugiej.
Iterable<Map<Object?, Object?>> pozycje(List<Object?> menu) sync* {
  for (final pozycja in menu.cast<Map<Object?, Object?>>()) {
    yield pozycja;
    yield* pozycje(pozycja['children'] as List? ?? const []);
  }
}

/// Pozycja menu o podanej etykiecie.
Map<Object?, Object?> znajdz(List<Object?> menu, String etykieta) =>
    pozycje(menu).singleWhere((pozycja) => pozycja['label'] == etykieta);

void main() {
  const macos = TargetPlatformVariant({TargetPlatform.macOS});

  testWidgets('PlatformMenuBar wysyła menu kanałem flutter/menu', (
    tester,
  ) async {
    final wyslane = przechwycMenu(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [oknoProvider.overrideWithValue(null)],
        child: const AplikacjaNotatnika(ekran: EkranNotatnika()),
      ),
    );

    final menu = wyslane.last;
    expect(
      [for (final m in menu) (m as Map)['label']],
      ['Notepad', 'File', 'View', 'Window'],
    );
    // Wyłączona pozycja i skrót: klawisz S (id 0x73) z Cmd (maska 1).
    expect(znajdz(menu, 'Save'), containsPair('enabled', false));
    expect(znajdz(menu, 'Save'), containsPair('shortcutTrigger', 0x73));
    expect(znajdz(menu, 'Save'), containsPair('shortcutModifiers', 1));
    // Zaznaczenia kanał nie przenosi: klucze pozycji to tylko te.
    expect(znajdz(menu, 'Hide notes list').keys.toSet(), {
      'id',
      'label',
      'enabled',
    });

    // Każda przebudowa menu to nowa wiadomość z całym drzewem.
    final przed = wyslane.length;
    await tester.enterText(find.byType(TextField), 'a');
    await tester.pump();
    expect(wyslane.length, przed + 1);
    expect(znajdz(wyslane.last, 'Save'), containsPair('enabled', true));
  }, variant: macos);

  testWidgets('po zmianie języka menu przychodzi po polsku', (tester) async {
    final wyslane = przechwycMenu(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [oknoProvider.overrideWithValue(null)],
        child: const AplikacjaNotatnika(ekran: EkranNotatnika()),
      ),
    );
    // Wybór „Polski” tak, jak zrobiłby to embedder po kliknięciu.
    final polski = znajdz(wyslane.last, 'Polski')['id']! as int;
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.menu.name,
      SystemChannels.menu.codec.encodeMethodCall(
        MethodCall('Menu.selectedCallback', polski),
      ),
      (_) {},
    );
    await tester.pump();

    expect(
      [for (final m in wyslane.last) (m as Map)['label']],
      ['Notatnik', 'Plik', 'Widok', 'Okno'],
    );
    expect(znajdz(wyslane.last, 'Polski'), containsPair('enabled', false));
  }, variant: macos);
}
```

</details>

Klucz `shortcutTrigger` to identyfikator klawisza logicznego (`LogicalKeyboardKey.keyS.keyId`, czyli kod znaku „s”), a `shortcutModifiers` to maska bitowa, w której Cmd ma wartość 1 (`_shortcutModifierMeta = 1 << 0` w `platform_menu_bar.dart`). Ostatnia asercja pierwszego testu to zmierzony koszt z sekcji 3: jedna zmiana tekstu, jedna nowa wiadomość z całym menu.

## Ćwiczenia

### Ćwiczenie 1: Menu pod dialogiem (Przewidź wynik)

Na macOS w notatniku są otwarte dwie notatki. Użytkownik wybiera z paska menu „O programie Notatnik”, a gdy dialog jest otwarty, naciska ⌘W dwa razy. Co zobaczy po zamknięciu dialogu? Czy na Linuksie, z menu w oknie, byłoby tak samo?

<details>
<summary>Odpowiedź</summary>

Na macOS: pustą listę i tekst „Brak otwartych notatek”, a w menu Plik wyłączone „Zapisz” i „Zamknij notatkę”. Dialog Fluttera blokuje tylko zdarzenia w oknie, a ⌘W obsługuje AppKit przez natywne menu, które o dialogu nie wie. Na Linuksie menu w oknie jest pod barierą dialogu, więc nie da się go kliknąć, a skrót Ctrl+W w tym module i tak nic nie robi. W module 1.3 skróty obsłuży Flutter, ale przy otwartym dialogu ekran notatnika ich nie dostanie: klawisz trafia tylko do węzła z fokusem i jego przodków, a fokus jest w dialogu. Na Linuksie Ctrl+W nic wtedy nie zrobi, a na macOS klawisz trafi dalej do natywnego menu i notatki znikną jak tutaj.

</details>

### Ćwiczenie 2: Menu „Notatki” (Zadanie)

Dodaj menu „Notatki” (klucz `menuNotatki`) z listą otwartych notatek; wybranie pozycji wybiera notatkę. Napisz dwie funkcje w `lib/m1_2/cwiczenie_notatki.dart`: `notatkiNatywnie` zwracającą `PlatformMenu` i `notatkiWOknie` zwracającą `SubmenuButton`, obie z parametrami `AppLocalizations l10n, StanNotatnika stan, void Function(int) wybierz`. Bieżąca notatka ma być widocznie wyróżniona w obu wariantach. Co się stanie z menu natywnym, gdy wszystkie notatki zostaną zamknięte? Napisz test.

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: lib/m1_2/cwiczenie_notatki.dart
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'notatnik.dart';

/// Menu „Notatki” na pasku menu macOS. Kanał menu nie przenosi
/// zaznaczenia, więc wybrana notatka jest wyłączona.
PlatformMenu notatkiNatywnie(
  AppLocalizations l10n,
  StanNotatnika stan,
  void Function(int) wybierz,
) {
  return PlatformMenu(
    label: l10n.menuNotatki,
    menus: [
      for (final (i, notatka) in stan.notatki.indexed)
        PlatformMenuItem(
          label: l10n.menuBezNazwy(notatka.numer),
          onSelected: i == stan.wybrana ? null : () => wybierz(i),
        ),
    ],
  );
}

/// To samo menu na pasku w oknie: wybrana notatka zaznaczona.
SubmenuButton notatkiWOknie(
  AppLocalizations l10n,
  StanNotatnika stan,
  void Function(int) wybierz,
) {
  return SubmenuButton(
    menuChildren: [
      for (final (i, notatka) in stan.notatki.indexed)
        RadioMenuButton(
          value: i,
          groupValue: stan.wybrana,
          onChanged: (_) => wybierz(i),
          child: Text(l10n.menuBezNazwy(notatka.numer)),
        ),
    ],
    child: Text(l10n.menuNotatki),
  );
}
```

W menu natywnym wyróżnieniem jest wyłączenie bieżącej notatki (zaznaczenia kanał nie przenosi), w oknie `RadioMenuButton` z `groupValue: stan.wybrana`. Bez otwartych notatek `PlatformMenu` ma pustą listę, a serializacja ustawia wtedy `enabled: item.menus.isNotEmpty`, więc całe menu „Notatki” na pasku robi się szare bez dodatkowego kodu. Żeby menu się pojawiło, dopisz `notatkiNatywnie(l10n, stan, notatnik.wybierz)` do listy `menus` w `PlatformMenuBar` (np. przed menu Okno) i `notatkiWOknie(…)` do `children` paska `MenuBar`.

```dart
// plik: test/m1_2/cwiczenia_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/l10n/app_localizations.dart';
import 'package:pulpit/m1_2/cwiczenie_notatki.dart';
import 'package:pulpit/m1_2/notatnik.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('pl'));
  const dwie = StanNotatnika(
    notatki: [Notatka(numer: 1), Notatka(numer: 2)],
    wybrana: 0,
  );

  test('natywnie: wybrana notatka wyłączona, puste menu bez pozycji', () {
    final menu = notatkiNatywnie(l10n, dwie, (_) {});
    expect(menu.label, 'Notatki');
    expect(
      [for (final p in menu.menus) p.label],
      ['Bez nazwy 1', 'Bez nazwy 2'],
    );
    expect(menu.menus[0].onSelected, isNull);
    expect(menu.menus[1].onSelected, isNotNull);

    const pusto = StanNotatnika(notatki: [], wybrana: null);
    expect(notatkiNatywnie(l10n, pusto, (_) {}).menus, isEmpty);
  });

  testWidgets('w oknie: wybór notatki z menu', (tester) async {
    int? wybrana;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MenuBar(
            children: [notatkiWOknie(l10n, dwie, (i) => wybrana = i)],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Notatki'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bez nazwy 2'));
    await tester.pumpAndSettle();
    expect(wybrana, 1);
  });
}
```

</details>

### Ćwiczenie 3: Menu zbudowane raz (Pytanie)

Kolega proponuje „optymalizację”: zbudować listę `PlatformMenuItem` raz, w `initState`, trzymać ją w polu `State` i podawać do `PlatformMenuBar`, żeby menu nie było wysyłane przy każdej zmianie tekstu. Co odpowiesz?

<details>
<summary>Odpowiedź</summary>

Że menu przestanie się zmieniać. Etykiety pochodzą z `context.l10n`, a w `initState` nie wolno jeszcze sięgać do `InheritedWidget` przez `context` (Flutter zgłosi błąd „dependOnInheritedWidgetOfExactType<…>() or dependOnInheritedElement() was called before ….initState() completed.”). Nawet przeniesione do `didChangeDependencies`, menu policzone raz miałoby zamrożony stan: „Zapisz” zostałoby wyłączone albo włączone na zawsze, bo `onSelected` jest wtedy stałą. A ta sama lista przy każdej przebudowie to dla `didUpdateWidget` brak zmian (`listEquals` na tych samych obiektach), więc po zmianie języka embedder nie dostałby nowego menu. Wysyłanie menu przy zmianie stanu jest ceną za to, że menu zawsze pokazuje prawdę; przy kilkunastu pozycjach jest pomijalna.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Kiedy / uwagi |
|---|---|---|
| `PlatformMenuBar(menus:, child:)` | menu na pasku menu systemu | tylko macOS; na Linuksie po cichu nic (`OptionalMethodChannel`) |
| `PlatformMenu`, `PlatformMenuItem`, `PlatformMenuItemGroup` | menu, pozycja, grupa z kreskami | `onSelected: null` wyłącza pozycję |
| `PlatformProvidedMenuItem(type:)` | gotowa pozycja AppKit (Usługi, Ukryj, Okno…) | teksty z `MainMenu.xib`, po angielsku; `hasMenu` sprawdza platformę |
| kanał `flutter/menu` | `Menu.setMenus` do embeddera, `Menu.selectedCallback` z powrotem | całe menu przy każdej zmianie; bez zaznaczenia |
| `MenuBar`, `SubmenuButton`, `MenuItemButton` | menu w oknie z widgetów | Linux albo wspólne rozwiązanie |
| `CheckboxMenuButton`, `RadioMenuButton` | pozycje z zaznaczeniem | tylko w menu w oknie |
| `shortcut:` przy pozycji | etykieta skrótu; w natywnym menu działa | w `MenuItemButton` tylko etykieta: obsługa w [1.3](03-skroty.md) |
| `skrot(klawisz)` | `SingleActivator` z Cmd (macOS) albo Ctrl | `defaultTargetPlatform` z `package:flutter/foundation.dart` |
| `ServicesBinding.instance.exitApplication(AppExitType.cancelable)` | „Zakończ” z pytaniem | ta sama droga co ⌘Q |
| `TargetPlatformVariant({TargetPlatform.macOS})` | test z podmienioną platformą | przywraca platformę po teście |
| `setMockMethodCallHandler(SystemChannels.menu, …)` | podgląd menu wysłanego do embeddera | w teście |

## Podsumowanie

1. `PlatformMenuBar` opisuje menu w Darcie, a embedder macOS (`FlutterMenuPlugin`) buduje z niego natywny pasek menu, podmieniając całe menu z `MainMenu.xib`. Embedder Linuksa nie obsługuje kanału `flutter/menu`, a kanał jest opcjonalny, więc na Linuksie widget po cichu nic nie robi.
2. Na Linuksie (albo wszędzie, jeśli wolisz jeden wygląd) menu buduje się w oknie z `MenuBar`, `SubmenuButton` i `MenuItemButton`. Wspólne teksty i funkcje pozwalają opisać oba warianty w jednym widgecie; funkcja `null` wyłącza pozycję w obu.
3. Natywne menu nie ma zaznaczenia (kanał go nie przenosi), więc stan pokazuje etykieta albo wyłączona pozycja. Pozycje dostarczane przez platformę mają angielskie teksty z `MainMenu.xib`; używaj ich tylko tam, gdzie Dart nie ma zamiennika.
4. Skróty w natywnym menu obsługuje AppKit, po tym jak Flutter odmówi obsługi zdarzenia. Skrót przy `MenuItemButton` to tylko etykieta; obsługę dopisze moduł 1.3.
5. Menu budowane w `build` z `context.l10n` zmienia język razem z aplikacją, bo przebudowa wysyła embedderowi nowe menu. Menu zapamiętane raz zostałoby w starym języku i ze starym stanem.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.1 Okno](01-okno.md) · **Następny moduł:** [1.3 Skróty klawiszowe](03-skroty.md) · [Spis treści](../../README.md#część-4-flutter-na-desktopie-macos-i-linux)
