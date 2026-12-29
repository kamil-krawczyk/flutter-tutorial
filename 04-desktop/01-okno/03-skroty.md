---
id: "1.3"
title: "Skróty klawiszowe"
difficulty: "intermediate"
section: "01-okno"
prerequisites:
  - "Menu"
---

# 1.3 Skróty klawiszowe

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Menu](02-menu.md)
- **Cele nauki:**
  1. Wiedzieć, jak zdarzenie klawisza wędruje od widgetu z fokusem w górę drzewa i kiedy trafia do natywnego menu macOS
  2. Rozdzielić polecenie na intencję (`Intent`), skrót (`Shortcuts`) i akcję (`Actions`) i obsłużyć Cmd na macOS oraz Ctrl na Linuksie jednym kodem
  3. Unikać konfliktów ze skrótami pól tekstowych (`DefaultTextEditingShortcuts`)
  4. Panować nad fokusem: `FocusNode`, `FocusScope`, `FocusTraversalGroup` i fokus po kliknięciu obok pola
  5. Testować skróty przez `sendKeyDownEvent` i `sendKeyEvent` na obu platformach

---

Po module 1.2 notatnik ma menu, ale skróty działają tylko na jednej platformie. Na macOS ⌘S zapisuje notatkę, bo skrót obsługuje AppKit przez natywne menu. Na Linuksie menu w oknie pokazuje „Ctrl+S”, a naciśnięcie Ctrl+S nic nie robi: etykieta przy `MenuItemButton` to tylko tekst.

Odruchowe rozwiązanie to przechwycić klawisze w jednym miejscu dla całej aplikacji. Taki kod nie pyta, gdzie jest fokus, więc klawisz Delete, który miał zamykać notatkę zaznaczoną na liście, zamyka ją także wtedy, gdy użytkownik poprawia literówkę w edytorze. Flutter wiąże skróty z miejscem w drzewie widgetów, a o tym, który zadziała, decyduje fokus.

W tym module skróty obsłuży sam Flutter, tak samo na obu systemach: nowa notatka, zapis, zamknięcie, zakończenie i szukanie. Notatnik dostaje pole wyszukiwania nad listą (Cmd+F albo Ctrl+F, Escape wraca do edytora) i zamykanie notatki klawiszem Delete na liście. Po drodze trafisz na dwa problemy, które w aplikacjach desktopowych zdarzają się najczęściej: skrót, który zabiera klawisz polu tekstowemu, i skróty, które przestają działać po kliknięciu w puste miejsce okna.

## 1. Droga klawisza

Zdarzenie klawisza nie trafia do widgetu pod kursorem myszy, tylko do widgetu z **fokusem**. Fokus ma zawsze co najwyżej jeden węzeł, `FocusManager.instance.primaryFocus`, np. pole tekstowe, w którym miga kursor. Flutter oddaje zdarzenie najpierw temu węzłowi, a potem kolejno jego przodkom w drzewie fokusu, aż któryś odpowie, że zdarzenie obsłużył. Widget `Shortcuts` jest takim przodkiem: sprawdza, czy naciśnięta kombinacja jest w jego mapie, a jeśli tak, wykonuje przypisane polecenie i kończy wędrówkę.

Na macOS jest jeszcze jeden etap. Embedder najpierw oddaje skrót z Cmd Flutterowi (`performKeyEquivalent` w `FlutterViewController.mm`), a dopiero gdy Flutter go nie obsłuży, AppKit szuka pozycji natywnego menu z tym skrótem:

```mermaid
flowchart TD
    K["Naciśnięty klawisz, np. ⌘S albo Ctrl+S"] --> P["FocusManager.primaryFocus<br/>(węzeł z fokusem, np. pole tekstowe)"]
    P --> O{"Czy ten węzeł albo któryś<br/>z jego przodków obsłużył klawisz?<br/>(Shortcuts, CallbackShortcuts, Focus.onKeyEvent)"}
    O -- "tak" --> T["Koniec: menu go nie dostanie"]
    O -- "nie, macOS" --> M["AppKit: skrót z natywnego menu<br/>→ PlatformMenuItem.onSelected"]
    O -- "nie, Linux" --> L["Koniec: nic się nie dzieje"]
```

Z tego schematu wynikają trzy rzeczy, które wrócą w module:

- **Liczy się miejsce fokusu.** `Shortcuts` dostaje klawisz wyłącznie wtedy, gdy fokus jest gdzieś w jego poddrzewie. Skróty ekranu notatnika nie zadziałają, gdy fokus jest w dialogu albo nie ma go nigdzie.
- **Bliższy wygrywa.** `WidgetsApp` (a więc i `MaterialApp`) ma własne skróty na samej górze drzewa: Escape to `DismissIntent`, Tab to przejście do następnego elementu, a `DefaultTextEditingShortcuts` mapuje klawisze edycji tekstu (strzałki, Backspace, skróty zaznaczania) na intencje pól tekstowych. Twoje `Shortcuts` leżą niżej, bliżej fokusu, więc dostają klawisz wcześniej i mogą go tym widgetom zabrać.
- **Na macOS nie ma podwójnego wykonania.** Gdy ⌘N obsłużą `Shortcuts`, natywne menu go nie dostanie. W notatniku z menu i skrótami ⌘N tworzy więc jedną notatkę, nie dwie.

## 2. Intencja, skrót, akcja

Flutter dzieli polecenie klawiaturowe na trzy części:

- **`Intent`**: *co* użytkownik chce zrobić, np. „zapisz”. To zwykła klasa bez logiki, najczęściej z konstruktorem `const`.
- **`Shortcuts`**: *jakim klawiszem*. Mapa z aktywatora (`ShortcutActivator`, np. `SingleActivator(LogicalKeyboardKey.keyS, meta: true)`) na intencję.
- **`Actions`**: *kto i jak* to wykona. Mapa z typu intencji na akcję (`Action`), najprościej `CallbackAction` z funkcją `onInvoke`.

Można by od razu przypisać klawiszowi funkcję, ale każda z tych części zmienia się z innego powodu. Ten sam klawisz może znaczyć różne rzeczy w różnych miejscach (Delete na liście zamyka notatkę, w edytorze usuwa znak), a ta sama intencja może przyjść z klawiatury, z menu albo z przycisku. Akcje leżą tam, gdzie są dane: w notatniku to ekran, który ma dostęp do providera notatek.

Intencje i mapy skrótów notatnika mieszkają w osobnym pliku. Skróty z Cmd albo Ctrl tworzy funkcja `skrot` z modułu 1.2, ta sama, której używa menu, więc menu i klawiatura zawsze pokazują ten sam skrót:

```dart
// plik: lib/m1_3/skroty.dart
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/menu.dart' show skrot;

/// Polecenia notatnika jako intencje: co użytkownik chce zrobić,
/// bez tego, jak (klawisz, menu) i kto to wykona.
class NowaNotatkaIntent extends Intent {
  const NowaNotatkaIntent();
}

class ZapiszIntent extends Intent {
  const ZapiszIntent();
}

class ZamknijNotatkeIntent extends Intent {
  const ZamknijNotatkeIntent();
}

class ZakonczIntent extends Intent {
  const ZakonczIntent();
}

class SzukajIntent extends Intent {
  const SzukajIntent();
}

/// Skróty całego ekranu: zawsze z Cmd (macOS) albo Ctrl (Linux).
Map<ShortcutActivator, Intent> skrotyNotatnika() => {
  skrot(LogicalKeyboardKey.keyN): const NowaNotatkaIntent(),
  skrot(LogicalKeyboardKey.keyS): const ZapiszIntent(),
  skrot(LogicalKeyboardKey.keyW): const ZamknijNotatkeIntent(),
  skrot(LogicalKeyboardKey.keyF): const SzukajIntent(),
  skrot(LogicalKeyboardKey.keyQ): const ZakonczIntent(),
};

/// Skróty listy notatek: bez modyfikatora, więc tylko tam, gdzie nie
/// ma pola tekstowego.
const skrotyListy = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.delete): ZamknijNotatkeIntent(),
  SingleActivator(LogicalKeyboardKey.backspace): ZamknijNotatkeIntent(),
};
```

`skrotyNotatnika` to funkcja, a nie stała, bo `skrot` sprawdza `defaultTargetPlatform`, a testy zmieniają platformę między wariantami. `skrotyListy` nie zależy od platformy, więc jest `const`.

`SingleActivator` pasuje do jednego klawisza logicznego i tylko podanych modyfikatorów: `SingleActivator(keyS, meta: true)` nie zadziała dla Cmd+Shift+S. Do skrótów, w których liczy się znak, a nie położenie klawisza (np. „+”), służy `CharacterActivator`; wróci w ćwiczeniu 2.

Gdy intencje nie są potrzebne, np. dla jednego klawisza w jednym widgecie, możesz użyć `CallbackShortcuts`: mapy z aktywatora na funkcję. Notatnik użyje go dla Escape w polu wyszukiwania.

## 3. Ekran ze skrótami

Nowy ekran to ekran z modułu 1.2 z trzema zmianami: skróty i akcje wokół całej treści, pole wyszukiwania nad listą i osobny zakres fokusu dla edytora. Skróty i akcje obejmują całą treść `Scaffold`:

```dart nocheck
      body: Shortcuts(
        shortcuts: skrotyNotatnika(),
        child: Actions(
          actions: {
            NowaNotatkaIntent: CallbackAction<NowaNotatkaIntent>(
              onInvoke: (_) => notatnik.nowa(),
            ),
```

Pozostałe akcje wyglądają tak samo. „Zakończ” wywołuje `ServicesBinding.instance.exitApplication(AppExitType.cancelable)`, czyli tę samą drogę co pozycja menu z modułu 1.2.

Szukanie potrzebuje dwóch rzeczy: przenieść fokus do pola i umieć wrócić. Pole dostaje własny `FocusNode` (z etykietą `szukaj`, przydatną w testach i w drzewie fokusu w DevTools), a edytor `FocusScopeNode`:

```dart nocheck
  void _szukajNotatek() {
    ref.read(pokazListeProvider.notifier).ustaw(true);
    _fokusSzukania.requestFocus();
    _szukaj.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _szukaj.text.length,
    );
  }

  void _wrocDoEdytora() {
    _szukaj.clear();
    setState(() {});
    _fokusEdytora.requestFocus();
  }
```

Szukanie najpierw pokazuje listę (gdy była ukryta w menu Widok, pola nie byłoby w drzewie) i zaznacza poprzednie zapytanie, żeby nowe mogło je od razu zastąpić. Powrót czyści pole i oddaje fokus edytorowi. Edytor to `TextField` tworzony od nowa dla każdej notatki (`ValueKey(numer)`), więc trzymanie jednego `FocusNode` w ekranie oznaczałoby przekazywanie go kolejnym polom. Zamiast tego edytor siedzi w `FocusScope`: zakres pamięta, który z jego potomków miał fokus ostatnio, a `requestFocus` na zakresie oddaje fokus właśnie temu potomkowi.

```dart nocheck
                  Expanded(
                    child: FocusScope(
                      node: _fokusEdytora,
                      child: biezaca == null
                          ? Center(child: Text(context.l10n.menuPusto))
                          : EdytorNotatki(
                              key: ValueKey(biezaca.numer),
                              notatka: biezaca,
                            ),
                    ),
                  ),
```

Escape w polu wyszukiwania obsługuje `CallbackShortcuts` tuż nad polem. Jest bliżej fokusu niż `DismissIntent` z `WidgetsApp`, więc wygrywa:

```dart nocheck
                              child: CallbackShortcuts(
                                bindings: {
                                  const SingleActivator(
                                    LogicalKeyboardKey.escape,
                                  ): _wrocDoEdytora,
                                },
```

Lista notatek filtruje pozycje po tekście z pola i dostaje własne skróty bez modyfikatora: Delete i Backspace zamykają notatkę. Dlaczego tylko lista, a nie cały ekran, wyjaśnia sekcja 4. Pozycja listy wybiera notatkę także wtedy, gdy dostanie fokus z klawiatury (`onFocusChange`), więc po liście da się chodzić Tabem. Cały panel z polem i listą otacza `FocusTraversalGroup`, który według dokumentacji sprawia, że grupa jest „treated as one entity when sorted by the traversal algorithm”: Tab przechodzi przez pole i pozycje listy, zanim przejdzie do edytora.

<details><summary>Pełny plik: <code>lib/m1_3/notatnik_ze_skrotami.dart</code> (184 linie)</summary>

```dart
// plik: lib/m1_3/notatnik_ze_skrotami.dart
import 'dart:ui' show AppExitType;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_1/okno.dart' show oknoProvider;
import '../m1_2/menu.dart';
import '../m1_2/notatnik.dart';
import '../m1_2/notatnik_z_menu.dart';
import '../m1_2/ustawienia.dart';
import '../wspolne/aplikacja.dart';
import 'skroty.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaNotatnika(ekran: EkranSkrotow())));
}

class EkranSkrotow extends ConsumerStatefulWidget {
  const EkranSkrotow({super.key});

  @override
  ConsumerState<EkranSkrotow> createState() => _EkranSkrotowState();
}

class _EkranSkrotowState extends ConsumerState<EkranSkrotow> {
  final _szukaj = TextEditingController();
  final _fokusSzukania = FocusNode(debugLabel: 'szukaj');
  final _fokusEdytora = FocusScopeNode(debugLabel: 'edytor');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    ref.read(oknoProvider)?.title = context.l10n.tytulAplikacji;
  }

  @override
  void dispose() {
    _szukaj.dispose();
    _fokusSzukania.dispose();
    _fokusEdytora.dispose();
    super.dispose();
  }

  void _szukajNotatek() {
    ref.read(pokazListeProvider.notifier).ustaw(true);
    _fokusSzukania.requestFocus();
    _szukaj.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _szukaj.text.length,
    );
  }

  void _wrocDoEdytora() {
    _szukaj.clear();
    setState(() {});
    _fokusEdytora.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final notatnik = ref.read(notatnikProvider.notifier);
    final stan = ref.watch(notatnikProvider);
    final biezaca = stan.biezaca;
    return Scaffold(
      body: Shortcuts(
        shortcuts: skrotyNotatnika(),
        child: Actions(
          actions: {
            NowaNotatkaIntent: CallbackAction<NowaNotatkaIntent>(
              onInvoke: (_) => notatnik.nowa(),
            ),
            ZapiszIntent: CallbackAction<ZapiszIntent>(
              onInvoke: (_) => notatnik.zapisz(),
            ),
            ZamknijNotatkeIntent: CallbackAction<ZamknijNotatkeIntent>(
              onInvoke: (_) => notatnik.zamknij(),
            ),
            ZakonczIntent: CallbackAction<ZakonczIntent>(
              onInvoke: (_) => ServicesBinding.instance.exitApplication(
                AppExitType.cancelable,
              ),
            ),
            SzukajIntent: CallbackAction<SzukajIntent>(
              onInvoke: (_) => _szukajNotatek(),
            ),
          },
          // Pole tekstowe, które traci fokus, oddaje go najbliższemu
          // FocusScope. Ten leży pod Shortcuts, więc skróty dalej działają.
          child: FocusScope(
            autofocus: true,
            child: MenuNotatnika(
              szukaj: _szukajNotatek,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (ref.watch(pokazListeProvider)) ...[
                    SizedBox(
                      width: 240,
                      child: FocusTraversalGroup(
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: CallbackShortcuts(
                                bindings: {
                                  const SingleActivator(
                                    LogicalKeyboardKey.escape,
                                  ): _wrocDoEdytora,
                                },
                                child: TextField(
                                  controller: _szukaj,
                                  focusNode: _fokusSzukania,
                                  decoration: InputDecoration(
                                    prefixIcon: const Icon(Icons.search),
                                    hintText: context.l10n.skrotySzukaj,
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Shortcuts(
                                shortcuts: skrotyListy,
                                child: ListaZFiltrem(filtr: _szukaj.text),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const VerticalDivider(width: 1),
                  ],
                  Expanded(
                    child: FocusScope(
                      node: _fokusEdytora,
                      child: biezaca == null
                          ? Center(child: Text(context.l10n.menuPusto))
                          : EdytorNotatki(
                              key: ValueKey(biezaca.numer),
                              notatka: biezaca,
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

/// Lista notatek, które zawierają szukany tekst. Fokus na pozycji
/// wybiera notatkę, więc po liście można chodzić klawiaturą.
class ListaZFiltrem extends ConsumerWidget {
  const ListaZFiltrem({super.key, required this.filtr});

  final String filtr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stan = ref.watch(notatnikProvider);
    final szukany = filtr.toLowerCase();
    return ListView(
      children: [
        for (final (i, notatka) in stan.notatki.indexed)
          if (notatka.tekst.toLowerCase().contains(szukany))
            ListTile(
              title: Text(context.l10n.menuBezNazwy(notatka.numer)),
              trailing: notatka.niezapisana
                  ? const Icon(Icons.circle, size: 10)
                  : null,
              selected: i == stan.wybrana,
              onTap: () => ref.read(notatnikProvider.notifier).wybierz(i),
              onFocusChange: (fokus) {
                if (fokus) ref.read(notatnikProvider.notifier).wybierz(i);
              },
            ),
      ],
    );
  }
}
```

</details>

Ekran korzysta z `AplikacjaNotatnika`, `EdytorNotatki` i `MenuNotatnika` z modułu 1.2. Menu dostaje nowy, opcjonalny parametr `szukaj`: jeśli jest podany, w menu pojawia się „Edycja” z „Znajdź…” i skrótem Cmd+F albo Ctrl+F. Przykład z modułu 1.2 parametru nie podaje, więc jego menu się nie zmienia:

```diff
 
 /// Menu notatnika: na pasku menu macOS albo jako pasek w oknie.
 class MenuNotatnika extends ConsumerWidget {
-  const MenuNotatnika({super.key, required this.child});
+  const MenuNotatnika({super.key, this.szukaj, required this.child});
 
   final Widget child;
+
+  /// Edycja > Znajdź (moduł 1.3); bez tego polecenia menu Edycja nie ma.
+  final VoidCallback? szukaj;
 
   @override
   Widget build(BuildContext context, WidgetRef ref) {
 …
               ),
             ],
           ),
+          if (szukaj case final szukaj?)
+            PlatformMenu(
+              label: l10n.skrotyEdycja,
+              menus: [
+                PlatformMenuItem(
+                  label: l10n.skrotyZnajdz,
+                  shortcut: skrot(LogicalKeyboardKey.keyF),
+                  onSelected: szukaj,
+                ),
+              ],
+            ),
           PlatformMenu(
             label: l10n.menuWidok,
             menus: [
 …
               ],
               child: Text(l10n.menuPlik),
             ),
+            if (szukaj case final szukaj?)
+              SubmenuButton(
+                menuChildren: [
+                  MenuItemButton(
+                    shortcut: skrot(LogicalKeyboardKey.keyF),
+                    onPressed: szukaj,
+                    child: Text(l10n.skrotyZnajdz),
+                  ),
+                ],
+                child: Text(l10n.skrotyEdycja),
+              ),
             SubmenuButton(
               menuChildren: [
                 CheckboxMenuButton(
```

<details><summary>Pełny plik po zmianach: <code>lib/m1_2/menu.dart</code> (250 linii)</summary>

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
  const MenuNotatnika({super.key, this.szukaj, required this.child});

  final Widget child;

  /// Edycja > Znajdź (moduł 1.3); bez tego polecenia menu Edycja nie ma.
  final VoidCallback? szukaj;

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
          if (szukaj case final szukaj?)
            PlatformMenu(
              label: l10n.skrotyEdycja,
              menus: [
                PlatformMenuItem(
                  label: l10n.skrotyZnajdz,
                  shortcut: skrot(LogicalKeyboardKey.keyF),
                  onSelected: szukaj,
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
            if (szukaj case final szukaj?)
              SubmenuButton(
                menuChildren: [
                  MenuItemButton(
                    shortcut: skrot(LogicalKeyboardKey.keyF),
                    onPressed: szukaj,
                    child: Text(l10n.skrotyZnajdz),
                  ),
                ],
                child: Text(l10n.skrotyEdycja),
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

Nowe teksty w `lib/l10n/app_pl.arb`:

```json
  "skrotyEdycja": "Edycja",
  "@skrotyEdycja": {"description": "Menu na pasku menu: wyszukiwanie"},
  "skrotyZnajdz": "Znajdź…",
  "@skrotyZnajdz": {"description": "Pozycja menu Edycja: przechodzi do pola wyszukiwania notatek"},
  "skrotySzukaj": "Szukaj w notatkach",
  "@skrotySzukaj": {"description": "Podpowiedź w polu wyszukiwania nad listą notatek"}
```

i w `lib/l10n/app_en.arb`:

```json
  "skrotyEdycja": "Edit",
  "skrotyZnajdz": "Find…",
  "skrotySzukaj": "Search notes"
```

Na macOS menu „Edit” w wersji angielskiej dostaje od AppKit trzy pozycje, których Dart nie wysłał: „AutoFill”, „Start Dictation…” i „Emoji & Symbols”. Tak samo jak przy „Show Tab Bar” w menu „View” z modułu 1.2, polskie „Edycja” ich nie dostaje.

Uruchom przykład:

```console
$ flutter run -d macos -t lib/m1_3/notatnik_ze_skrotami.dart
```

Na Linuksie zamiast `-d macos` podaj `-d linux`. Na zrzucie notatnik po ⌘F i wpisaniu „ab”: lista pokazuje tylko notatkę z tym tekstem. Filtr nie zmienia bieżącej notatki, więc edytor dalej pokazuje drugą notatkę („xy”), choć jej na liście nie widać:

![Okno macOS „Notatnik” w ciemnym motywie; w polu wyszukiwania nad listą tekst „ab” z kursorem, na liście tylko „Bez nazwy 1” z kropką niezapisanych zmian, w edytorze po prawej tekst „xy”](img/m1_3_szukanie_macos.png)

Na Linuksie, z menu w oknie, każdy skrót działa tak jak na macOS; możesz to sprawdzić także z terminala (`xdotool key ctrl+n`, `ctrl+s`, `ctrl+w`, `ctrl+f`, `Escape`, `ctrl+q`). Etykieta „Ctrl+S” przy pozycji „Zapisz” jest więc prawdziwa: kropka niezapisanych zmian z pierwszego zrzutu modułu 1.2 znika po Ctrl+S.

## 4. Skróty a pola tekstowe

Pole tekstowe nie obsługuje klawiszy edycji samo. Backspace, strzałki czy Shift+strzałkę zamienia na intencje (`DeleteCharacterIntent`, `ExtendSelectionByCharacterIntent`…) widget `DefaultTextEditingShortcuts` na górze aplikacji, a pole dostarcza tylko akcje. Skoro bliższe `Shortcuts` wygrywają, skrót ekranu z tym samym klawiszem zabiera go polu. Pokazuje to test faktów (`test/m1_3/fakty_test.dart`, pełny plik w sekcji 7): Backspace przypisany na całym ekranie wykonuje polecenie, a znak w polu zostaje.

> **Pułapka:** skrót bez modyfikatora (Delete, Backspace, litera, spacja) w `Shortcuts` nad polem tekstowym działa także wtedy, gdy użytkownik pisze. Delete przypięty do całego ekranu zamknąłby notatkę przy próbie usunięcia znaku, i to bez żadnego komunikatu. Takie skróty przypinaj tylko do poddrzewa, w którym nie ma pól tekstowych. W notatniku `skrotyListy` otacza samą listę, a nie pole wyszukiwania nad nią: test `Delete w edytorze usuwa znak, na liście zamyka notatkę` sprawdza oba przypadki.

Skróty z Cmd albo Ctrl zwykle nie kolidują, ale jest wyjątek. Na macOS `DefaultTextEditingShortcuts` obsługuje skróty w stylu Emacsa, takie jak w polach tekstowych AppKit: Ctrl+F przesuwa kursor o znak w prawo, Ctrl+B w lewo, Ctrl+A i Ctrl+E na początek i koniec linii, Ctrl+N i Ctrl+P o linię w dół i w górę. Notatnik na macOS używa Cmd, więc ich nie zabiera. Gdyby skróty miały `control: true` na obu platformach, Ctrl+F na macOS otwierałby szukanie zamiast przesunąć kursor; sprawdza to trzeci test faktów.

Nie każdy skrót ekranu musi wygrywać z polem. Jeśli akcja zgłasza, że jest wyłączona (`isEnabled` zwraca `false`), `Shortcuts` nie obsłuży zdarzenia i pójdzie ono dalej w górę, do pola i do natywnego menu. Tak kończy się `ShortcutManager.handleKeypress`:

```dart zrodlo
    return modal ? KeyEventResult.skipRemainingHandlers : KeyEventResult.ignored;
```

## 5. Fokus

Skróty działają tylko wtedy, gdy `Shortcuts` leży nad węzłem z fokusem, więc trzeba wiedzieć, gdzie fokus jest i gdzie trafi, gdy zniknie jego właściciel. Klasy, z których korzysta notatnik:

| Klasa | Co robi | W notatniku |
|---|---|---|
| `FocusNode` | węzeł drzewa fokusu; `requestFocus()`, `hasFocus`, `debugLabel` | pole wyszukiwania (`_fokusSzukania`) |
| `Focus` | widget, który tworzy węzeł (albo używa podanego) i może obsłużyć klawisz w `onKeyEvent` | wewnątrz `TextField` i `ListTile` |
| `FocusScopeNode`, `FocusScope` | zakres: pamięta ostatnio skupionego potomka | edytor (`_fokusEdytora`) i cała treść ekranu |
| `FocusTraversalGroup` | grupa dla przechodzenia Tabem | panel z polem i listą |

Fokus można zgubić zwykłym kliknięciem w puste miejsce pod listą, gdy kursor jest w polu wyszukiwania. Na desktopie kliknięcie poza polem tekstowym zdejmuje z niego fokus (`EditableText` woła wtedy `unfocus()`), a fokus przechodzi do najbliższego zakresu, `FocusScope`, nad polem. Bez własnego zakresu najbliższy jest zakres trasy Navigatora, który leży **nad** `Shortcuts` ekranu, więc żaden skrót już nie działa. Ten sam efekt daje zamknięcie ostatniej notatki, bo edytor z fokusem znika.

> **Pułapka:** po kliknięciu obok pola tekstowego albo po usunięciu widgetu z fokusem skróty ekranu przestają działać, a `FocusManager.instance.primaryFocus` to `FocusScopeNode` zakresu trasy, nad `Shortcuts`. Nic nie zgłasza błędu, tylko klawisze przestają docierać do `Shortcuts`. Rozwiązanie to własny `FocusScope(autofocus: true)` **pod** `Shortcuts`. Fokus zdjęty z pola zostaje wtedy w nim, a więc dalej pod skrótami. Test faktów `bez fokusu pod Shortcuts skrót nie działa` pokazuje oba stany, a test ekranu `kliknięcie obok pola szukania nie wyłącza skrótów` bez tego zakresu nie przechodzi.

```dart nocheck
          // Pole tekstowe, które traci fokus, oddaje go najbliższemu
          // FocusScope. Ten leży pod Shortcuts, więc skróty dalej działają.
          child: FocusScope(
            autofocus: true,
            child: MenuNotatnika(
              szukaj: _szukajNotatek,
```

Zwykły `Focus(autofocus: true)` w tym miejscu nie pomaga. Węzeł dostaje fokus przy starcie, ale `unfocus()` przenosi fokus do najbliższego *zakresu*, a nie do najbliższego węzła.

Dialog to odwrotny przypadek: tam fokus jest poprawnie, tylko gdzie indziej. `showDialog` wstawia nową trasę z własnym zakresem fokusu, a ta nie leży pod `Shortcuts` ekranu notatnika. Test `pod dialogiem skróty ekranu nie działają` sprawdza, że Cmd+W albo Ctrl+W przy otwartym „O programie” nie zamyka notatki. Na macOS natywne menu o dialogu jednak nie wie. Flutter klawisza nie obsłuży, więc ⌘W trafi do pozycji „Zamknij notatkę” na pasku menu i notatka zniknie. Dwa razy ⌘W przy otwartym dialogu zamyka więc obie notatki. Jeśli polecenie nie powinno działać pod dialogiem, sprawdź to w samym poleceniu, a nie w skrócie.

Fokus musi też być widoczny dla kogoś, kto pracuje klawiaturą. Jak sprawić, żeby przyciski Material pokazywały go wyraźnie, opisuje [moduł o dostępności w części 3](../../03-jezyki-i-motywy/02-motywy/06-dostepnosc.md#6-cele-kliknięcia-i-fokus). Pozycje listy (`ListTile`) pokazują fokus podświetleniem z motywu.

## 6. Menu i skróty razem

Notatnik ma teraz każde polecenie w dwóch miejscach: w menu i w `Shortcuts`. Na Linuksie to konieczność, bo menu w oknie skrótów nie obsługuje. Na macOS natywne menu obsłużyłoby je samo, ale skróty we Flutterze dają jedno zachowanie na obu systemach, działają w testach i nie zależą od tego, czy menu natywne jest w ogóle włączone (`--dart-define=MENU_W_OKNIE=true` z modułu 1.2).

`PlatformMenuItem` ma też parametr `onSelectedIntent`: zamiast funkcji pozycja dostaje intencję, a menu wywołuje dla niej akcję z drzewa widgetów. Brzmi jak sposób na jedno źródło poleceń, ale zobacz, skąd delegat bierze kontekst (`widgets/platform_menu_bar.dart`):

```dart zrodlo
        Actions.maybeInvoke(FocusManager.instance.primaryFocus!.context!, item.onSelectedIntent!);
```

Akcja jest szukana nad *fokusem*, tak jak przy skrótach. Pod dialogiem pozycja menu wyglądałaby na włączoną, a kliknięcie nie robiłoby nic (`maybeInvoke` bez akcji zwraca `null`). Bez węzła z kontekstem `!` zakończyłby się wyjątkiem. Notatnik zostaje więc przy `onSelected` z funkcjami z providera: menu działa niezależnie od fokusu, a skróty i menu łączy wspólna funkcja `skrot` i wspólne polecenia `Notatnik`.

## 7. Testy skrótów

`WidgetTester` ma trzy metody klawiatury: `sendKeyDownEvent` (naciśnięcie), `sendKeyUpEvent` (puszczenie) i `sendKeyEvent` (jedno i drugie). Skrót z modyfikatorem to więc naciśnięcie modyfikatora, pełne naciśnięcie klawisza i puszczenie modyfikatora. Zdarzenia trafiają tam, gdzie trafiłyby z klawiatury, czyli do węzła z fokusem: test, w którym nic nie ma fokusu, nie wykryje żadnego skrótu.

Testy ekranu wykonują się dla macOS i Linuksa (`TargetPlatformVariant`), a funkcja `skrot` w teście wybiera Cmd albo Ctrl tak samo jak `skrot` w aplikacji. Testy widgetów działają po angielsku, stąd „Untitled 2”. Funkcja `poleZFokusem` sprawdza, które pole ma fokus, po `debugLabel` węzła:

<details><summary>Pełny plik: <code>test/m1_3/skroty_test.dart</code> (135 linii)</summary>

```dart
// plik: test/m1_3/skroty_test.dart
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_1/okno.dart';
import 'package:pulpit/m1_2/notatnik_z_menu.dart';
import 'package:pulpit/m1_3/notatnik_ze_skrotami.dart';

Future<void> pokazNotatnik(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [oknoProvider.overrideWithValue(null)],
      child: const AplikacjaNotatnika(ekran: EkranSkrotow()),
    ),
  );
  await tester.pump();
}

/// Cmd+klawisz na macOS, Ctrl+klawisz na pozostałych systemach.
Future<void> skrot(WidgetTester tester, LogicalKeyboardKey klawisz) async {
  final modyfikator = defaultTargetPlatform == TargetPlatform.macOS
      ? LogicalKeyboardKey.metaLeft
      : LogicalKeyboardKey.controlLeft;
  await tester.sendKeyDownEvent(modyfikator);
  await tester.sendKeyEvent(klawisz);
  await tester.sendKeyUpEvent(modyfikator);
  await tester.pump();
}

/// Pole tekstowe, które ma teraz fokus (albo null).
EditableText? poleZFokusem(WidgetTester tester) {
  for (final pole in tester.widgetList<EditableText>(
    find.byType(EditableText),
  )) {
    if (pole.focusNode.hasFocus) return pole;
  }
  return null;
}

void main() {
  const obie = TargetPlatformVariant({
    TargetPlatform.macOS,
    TargetPlatform.linux,
  });

  testWidgets('nowa notatka, zapis i zamknięcie z klawiatury', (tester) async {
    await pokazNotatnik(tester);
    await skrot(tester, LogicalKeyboardKey.keyN);
    expect(find.text('Untitled 2'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'Lista zakupów');
    await tester.pump();
    expect(find.byIcon(Icons.circle), findsOneWidget);
    await skrot(tester, LogicalKeyboardKey.keyS);
    expect(find.byIcon(Icons.circle), findsNothing);

    await skrot(tester, LogicalKeyboardKey.keyW);
    expect(find.text('Untitled 2'), findsNothing);
    await tester.pump();
    // Po zamknięciu można od razu pisać w sąsiedniej notatce.
    expect(poleZFokusem(tester)?.controller.text, isEmpty);
    expect(poleZFokusem(tester)?.focusNode.debugLabel, isNot('szukaj'));
  }, variant: obie);

  testWidgets('po zamknięciu ostatniej notatki skróty dalej działają', (
    tester,
  ) async {
    await pokazNotatnik(tester);
    await skrot(tester, LogicalKeyboardKey.keyW);
    expect(
      find.text('No open notes. Create one from the File menu.'),
      findsOneWidget,
    );
    await skrot(tester, LogicalKeyboardKey.keyN);
    expect(find.text('Untitled 1'), findsOneWidget);
  }, variant: obie);

  testWidgets('szukanie: skrót przenosi fokus, Escape wraca do edytora', (
    tester,
  ) async {
    await pokazNotatnik(tester);
    await skrot(tester, LogicalKeyboardKey.keyF);
    expect(poleZFokusem(tester)?.focusNode.debugLabel, 'szukaj');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(poleZFokusem(tester)?.controller.text, '');
    // Fokus w edytorze: jedyne inne pole tekstowe na ekranie.
    expect(poleZFokusem(tester), isNotNull);
    expect(poleZFokusem(tester)!.focusNode.debugLabel, isNot('szukaj'));
  }, variant: obie);

  testWidgets('Delete w edytorze usuwa znak, na liście zamyka notatkę', (
    tester,
  ) async {
    await pokazNotatnik(tester);
    await tester.enterText(find.byType(TextField).last, 'abc');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(find.text('ab'), findsOneWidget);
    expect(find.text('Untitled 1'), findsOneWidget);

    // Fokus na pozycji listy: ten sam klawisz zamyka notatkę.
    Focus.of(tester.element(find.text('Untitled 1'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(find.text('Untitled 1'), findsNothing);
  }, variant: obie);

  testWidgets('kliknięcie obok pola szukania nie wyłącza skrótów', (
    tester,
  ) async {
    await pokazNotatnik(tester);
    await skrot(tester, LogicalKeyboardKey.keyF);
    // Na desktopie kliknięcie poza polem tekstowym zdejmuje z niego fokus.
    await tester.tapAt(const Offset(120, 500));
    await tester.pump();
    expect(poleZFokusem(tester), isNull);

    await skrot(tester, LogicalKeyboardKey.keyN);
    expect(find.text('Untitled 2'), findsOneWidget);
  }, variant: obie);

  testWidgets('pod dialogiem skróty ekranu nie działają', (tester) async {
    await pokazNotatnik(tester);
    showAboutDialog(context: tester.element(find.byType(EkranSkrotow)));
    await tester.pumpAndSettle();
    // Fokus jest w dialogu, a Shortcuts ekranu nie leżą nad nim.
    await skrot(tester, LogicalKeyboardKey.keyW);
    expect(find.text('Untitled 1'), findsOneWidget);
  }, variant: obie);
}
```

</details>

Test faktów sprawdza na minimalnym ekranie trzy zachowania Fluttera, na których opiera się ten moduł: skrót bez modyfikatora zabiera klawisz polu tekstowemu, fokus bez własnego zakresu wypada spod `Shortcuts`, a Ctrl+F na macOS wygrywa ze skrótem Emacsa w polu:

<details><summary>Pełny plik: <code>test/m1_3/fakty_test.dart</code> (118 linii)</summary>

```dart
// plik: test/m1_3/fakty_test.dart
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class LiczIntent extends Intent {
  const LiczIntent();
}

/// Ekran testowy: skrót na całym ekranie i (opcjonalnie) pole tekstowe.
Widget ekran({
  required ShortcutActivator aktywator,
  required VoidCallback licz,
  required bool zPolem,
  bool zZakresem = false,
}) {
  Widget tresc = Column(
    children: [
      if (zPolem) const TextField(autofocus: true),
      const Text('ekran'),
    ],
  );
  if (zZakresem) tresc = FocusScope(autofocus: true, child: tresc);
  return MaterialApp(
    home: Scaffold(
      body: Shortcuts(
        shortcuts: {aktywator: const LiczIntent()},
        child: Actions(
          actions: {
            LiczIntent: CallbackAction<LiczIntent>(onInvoke: (_) => licz()),
          },
          child: tresc,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('skrót bez modyfikatora zabiera klawisz polu tekstowemu', (
    tester,
  ) async {
    var ile = 0;
    await tester.pumpWidget(
      ekran(
        aktywator: const SingleActivator(LogicalKeyboardKey.backspace),
        licz: () => ile++,
        zPolem: true,
      ),
    );
    await tester.enterText(find.byType(TextField), 'abc');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(ile, 1);
    expect(find.text('abc'), findsOneWidget); // znak nie zniknął
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('bez fokusu pod Shortcuts skrót nie działa', (tester) async {
    var ile = 0;
    Future<void> pokaz({required bool zPolem, bool zZakresem = false}) =>
        tester.pumpWidget(
          ekran(
            aktywator: const SingleActivator(
              LogicalKeyboardKey.keyN,
              control: true,
            ),
            licz: () => ile++,
            zPolem: zPolem,
            zZakresem: zZakresem,
          ),
        );
    Future<void> ctrlN() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    }

    await pokaz(zPolem: true);
    await tester.pump();
    await ctrlN();
    expect(ile, 1); // fokus w polu, pole jest pod Shortcuts

    await pokaz(zPolem: false); // pole znika razem z fokusem
    await tester.pump();
    await ctrlN();
    expect(ile, 1); // skrót nie zadziałał
    expect(FocusManager.instance.primaryFocus, isA<FocusScopeNode>());

    await pokaz(zPolem: false, zZakresem: true);
    await tester.pump();
    await ctrlN();
    expect(ile, 2); // własny FocusScope pod Shortcuts trzyma fokus
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('Ctrl+F na macOS: skrót wygrywa z przesuwaniem kursora', (
    tester,
  ) async {
    var ile = 0;
    await tester.pumpWidget(
      ekran(
        aktywator: const SingleActivator(
          LogicalKeyboardKey.keyF,
          control: true,
        ),
        licz: () => ile++,
        zPolem: true,
      ),
    );
    await tester.enterText(find.byType(TextField), 'abc');
    final pole = tester.widget<EditableText>(find.byType(EditableText));
    pole.controller.selection = const TextSelection.collapsed(offset: 0);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(ile, 1);
    expect(pole.controller.selection.baseOffset, 0); // kursor nie ruszył
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
```

</details>

W drugim teście trzecie `pumpWidget` buduje ten sam ekran z zakresem. Wcześniejsze `ctrlN()` nie zadziałało, a po dodaniu `FocusScope(autofocus: true)` pod `Shortcuts` licznik rośnie.

## Ćwiczenia

### Ćwiczenie 1: Ctrl zamiast Cmd (Przewidź wynik)

Kolega upraszcza `skrot`: zamiast wybierać modyfikator według platformy, zawsze podaje `control: true`. Menu i skróty notatnika używają tej samej funkcji. Co się stanie na macOS, gdy użytkownik w edytorze naciśnie Ctrl+F, a co, gdy naciśnie ⌘F?

<details>
<summary>Odpowiedź</summary>

Ctrl+F otworzy szukanie zamiast przesunąć kursor o znak w prawo: `Shortcuts` ekranu leżą bliżej pola niż `DefaultTextEditingShortcuts`, więc zabierają mu skrót Emacsa (sprawdza to trzeci test faktów). Użytkownik macOS, który przesuwa kursor Ctrl+F, Ctrl+B, straci tę możliwość w całej aplikacji. ⌘F nie otworzy szukania, bo żaden skrót Fluttera ani pozycja menu nie mają już Cmd. Na Linuksie nic się nie zmieni.

</details>

### Ćwiczenie 2: Powiększanie tekstu (Zadanie)

Dodaj powiększanie tekstu skrótami Cmd/Ctrl z „+” i Cmd/Ctrl z „-”, od 50% do 300% w krokach co 10%. Napisz w `lib/m1_3/cwiczenie_powieksz.dart` intencję `PowiekszIntent` z polem `krok` (1 albo −1) i widget `ZPowiekszeniem`, który skaluje tekst poddrzewa (`MediaQuery` z `textScaler`). Na wielu układach klawiatury „+” to Shift z klawiszem „=”, a na innych osobny klawisz: którego aktywatora użyjesz? Napisz test dla macOS i Linuksa.

<details>
<summary>Rozwiązanie referencyjne</summary>

Skrót zależy od znaku, a nie od klawisza, więc `CharacterActivator`. Dopasowuje znak, który wytworzyło naciśnięcie, niezależnie od tego, czy do jego uzyskania potrzebny był Shift. `SingleActivator(LogicalKeyboardKey.add)` pasowałby tylko do klawisza „+” na klawiaturze numerycznej i do układów, w których „+” ma własny klawisz.

```dart
// plik: lib/m1_3/cwiczenie_powieksz.dart
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';

/// Powiększa (krok 1) albo pomniejsza (krok -1) tekst.
class PowiekszIntent extends Intent {
  const PowiekszIntent(this.krok);

  final int krok;
}

/// Cmd/Ctrl z „+” i „-”: liczy się znak, nie klawisz, bo „+” leży
/// w różnych miejscach różnych układów klawiatury.
Map<ShortcutActivator, Intent> skrotyPowiekszenia() {
  final mac = defaultTargetPlatform == TargetPlatform.macOS;
  return {
    CharacterActivator('+', meta: mac, control: !mac): const PowiekszIntent(1),
    CharacterActivator('-', meta: mac, control: !mac): const PowiekszIntent(-1),
  };
}

/// Skaluje tekst poddrzewa od 50% do 300% w krokach co 10%.
class ZPowiekszeniem extends StatefulWidget {
  const ZPowiekszeniem({super.key, required this.child});

  final Widget child;

  @override
  State<ZPowiekszeniem> createState() => _ZPowiekszeniemState();
}

class _ZPowiekszeniemState extends State<ZPowiekszeniem> {
  var _procent = 100;

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: skrotyPowiekszenia(),
      child: Actions(
        actions: {
          PowiekszIntent: CallbackAction<PowiekszIntent>(
            onInvoke: (intencja) => setState(
              () => _procent = (_procent + 10 * intencja.krok).clamp(50, 300),
            ),
          ),
        },
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(_procent / 100)),
          child: widget.child,
        ),
      ),
    );
  }
}
```

W teście parametr `character` w `sendKeyEvent` podaje znak, który wytworzyłby klawisz. Shift trzymany przy „+” nie przeszkadza, bo `CharacterActivator` patrzy na znak:

```dart
// plik: test/m1_3/cwiczenia_test.dart
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_3/cwiczenie_powieksz.dart';

void main() {
  testWidgets(
    'Cmd/Ctrl z „+” i „-” zmienia skalę tekstu',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ZPowiekszeniem(child: TextField(autofocus: true)),
          ),
        ),
      );
      await tester.pump();
      double skala() =>
          MediaQuery.textScalerOf(tester.element(find.byType(TextField)))
              .scale(1);
      final modyfikator = defaultTargetPlatform == TargetPlatform.macOS
          ? LogicalKeyboardKey.metaLeft
          : LogicalKeyboardKey.controlLeft;

      // „+” to na wielu układach Shift z klawiszem „=”: liczy się znak.
      await tester.sendKeyDownEvent(modyfikator);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.equal, character: '+');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(modyfikator);
      await tester.pump();
      expect(skala(), closeTo(1.1, 1e-9));

      await tester.sendKeyDownEvent(modyfikator);
      await tester.sendKeyEvent(LogicalKeyboardKey.minus, character: '-');
      await tester.sendKeyEvent(LogicalKeyboardKey.minus, character: '-');
      await tester.sendKeyUpEvent(modyfikator);
      await tester.pump();
      expect(skala(), closeTo(0.9, 1e-9));
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.linux,
    }),
  );
}
```

Żeby użyć powiększania w notatniku, wstaw `ZPowiekszeniem` w `MaterialApp.builder` albo owiń nim treść ekranu. Pamiętaj o zasadzie z sekcji 1: skróty zadziałają tylko wtedy, gdy fokus jest w poddrzewie `ZPowiekszeniem`.

</details>

### Ćwiczenie 3: Jedno `Shortcuts` dla wszystkiego (Pytanie)

Ktoś proponuje przenieść `skrotyListy` do mapy `skrotyNotatnika`, żeby wszystkie skróty były w jednym miejscu, a w akcji zamykania sprawdzać, czy fokus jest w polu tekstowym, i wtedy nic nie robić. Czy Delete w edytorze dalej będzie usuwał znak?

<details>
<summary>Odpowiedź</summary>

Nie, jeśli akcja tylko „nic nie robi” w `onInvoke`. `Shortcuts` uzna zdarzenie za obsłużone, gdy znajdzie włączoną akcję, więc pole klawisza nie dostanie. Zadziałałoby to dopiero, gdyby akcja zgłaszała się jako wyłączona (`isEnabled` zwraca `false`, gdy fokus jest w polu): wtedy `handleKeypress` zwraca `KeyEventResult.ignored` i klawisz idzie dalej. To jednak więcej kodu i łatwo o pomyłkę przy kolejnym polu. Przypięcie skrótów do poddrzewa listy wyraża to samo samą strukturą: Delete zamyka notatkę tylko tam, gdzie fokus może być na liście.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Kiedy / uwagi |
|---|---|---|
| `Intent` | opis polecenia bez logiki | klasa z konstruktorem `const` |
| `Shortcuts(shortcuts: {aktywator: intencja})` | zamienia klawisz na intencję | działa tylko, gdy fokus jest pod nim; bliższy wygrywa |
| `Actions(actions: {Typ: akcja})` | wykonuje intencję | `CallbackAction<T>(onInvoke: …)` |
| `CallbackShortcuts(bindings: {aktywator: funkcja})` | klawisz od razu na funkcję | proste, lokalne skróty (Escape w polu) |
| `SingleActivator(klawisz, meta:, control:, shift:)` | konkretny klawisz z dokładnie tymi modyfikatorami | `skrot()`: Cmd na macOS, Ctrl gdzie indziej |
| `CharacterActivator('+', meta:, control:)` | znak, niezależnie od układu klawiatury | Shift nie przeszkadza |
| `DefaultTextEditingShortcuts` | klawisze edycji tekstu na intencje pól | skrót bez modyfikatora nad polem go zabiera; macOS: Ctrl+F/B/A/E/N/P jak w Emacsie |
| `FocusNode`, `requestFocus()`, `debugLabel` | węzeł fokusu | przeniesienie fokusu do pola |
| `FocusScope(autofocus: true)` pod `Shortcuts` | trzyma fokus pod skrótami | po kliknięciu obok pola i po usunięciu widgetu z fokusem |
| `FocusScope(node: …)` | zakres pamiętający ostatniego potomka | powrót do edytora tworzonego od nowa |
| `FocusTraversalGroup` | grupa przy przechodzeniu Tabem | panel z polem i listą |
| `tester.sendKeyDownEvent` / `sendKeyEvent` / `sendKeyUpEvent` | zdarzenia klawiszy w teście | trafiają do węzła z fokusem; `character:` dla `CharacterActivator` |

## Podsumowanie

1. Klawisz trafia do węzła z fokusem i wędruje w górę drzewa, aż ktoś go obsłuży. Na macOS nieobsłużony skrót z Cmd trafia potem do natywnego menu, więc menu i `Shortcuts` nie wykonują polecenia dwa razy.
2. `Intent` mówi, co zrobić, `Shortcuts` jakim klawiszem, a `Actions` jak. Jedna funkcja `skrot` daje Cmd na macOS i Ctrl na Linuksie dla menu i skrótów naraz.
3. Bliższe `Shortcuts` wygrywają z `DefaultTextEditingShortcuts`. Skróty bez modyfikatora przypinaj do poddrzewa bez pól tekstowych, a na macOS nie zabieraj polom Ctrl z literą.
4. Fokus zdjęty z pola albo osierocony przez usunięty widget przechodzi do najbliższego `FocusScope`. Własny `FocusScope(autofocus: true)` pod `Shortcuts` sprawia, że skróty działają dalej. Pod dialogiem skróty ekranu nie działają, ale natywne menu macOS tak.
5. Testy skrótów wysyłają zdarzenia przez `sendKeyDownEvent` i `sendKeyEvent` dla obu platform (`TargetPlatformVariant`) i sprawdzają także fokus, nie tylko wynik polecenia.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.2 Menu](02-menu.md) · **Następny moduł:** [1.4 Mysz i touchpad](04-mysz.md) · [Spis treści](../../README.md#część-4-flutter-na-desktopie-macos-i-linux)
