---
id: "1.4"
title: "Mysz i touchpad"
difficulty: "intermediate"
section: "01-okno"
prerequisites:
  - "Skróty klawiszowe"
---

# 1.4 Mysz i touchpad

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Skróty klawiszowe](03-skroty.md)
- **Cele nauki:**
  1. Wiedzieć, jakie zdarzenia wskaźnika wysyłają embeddery macOS i Linuksa dla przycisków myszy, kółka i touchpada
  2. Reagować na najechanie (`MouseRegion`) i ustawiać kursor (`SystemMouseCursors`)
  3. Otwierać menu kontekstowe prawym przyciskiem i Ctrl+klikiem na macOS (`MenuAnchor`, `MenuController.open`)
  4. Pozwolić zaznaczać i kopiować tekst, który nie jest polem tekstowym (`SelectionArea`)
  5. Obsłużyć kółko z modyfikatorem i gest szczypania bez konfliktu z przewijaniem (`PointerSignalResolver`)
  6. Rozumieć pasek przewijania i gęstość interfejsu na desktopie oraz testować mysz w testach widgetów

---

Notatnik z modułu 1.3 obsługuje się klawiaturą, ale myszą tylko tak, jak aplikację na telefon: jedyne, co można zrobić, to kliknąć notatkę, żeby ją wybrać. Użytkownik desktopu oczekuje więcej. Przycisk zamknięcia pojawia się po najechaniu na pozycję listy, prawy przycisk otwiera menu, granicę między listą a edytorem da się przeciągnąć, a tekst powiększa się kółkiem z Ctrl albo gestem szczypania.

Żadnego z tych braków nie zgłosi analizator ani domyślne testy. Testy widgetów udają Androida, więc zielony wynik nie mówi nic o tym, jak aplikacja zachowuje się pod myszą. Widać to dopiero wtedy, gdy ktoś kliknie prawym przyciskiem pozycję na liście i nie dzieje się nic.

W tym module notatnik dostaje wszystkie te zachowania. Po drodze zobaczysz, skąd biorą się zdarzenia myszy i touchpada, dlaczego Ctrl+klik na macOS nie jest prawym kliknięciem, kto dostaje obrót kółka, gdy chcą go dwa widgety, i jak sprawdzić to wszystko w testach bez prawdziwej myszy.

## 1. Skąd Flutter wie o myszy

Flutter nie czyta myszy sam. Embedder (AppKit na macOS, GTK na Linuksie) dostaje zdarzenia systemu, zamienia je na `FlutterPointerEvent` i oddaje silnikowi. W Darcie przychodzą jako podklasy `PointerEvent`:

- `PointerDownEvent`, `PointerMoveEvent`, `PointerUpEvent`: wciśnięcie, ruch z wciśniętym przyciskiem, puszczenie;
- `PointerHoverEvent`, `PointerEnterEvent`, `PointerExitEvent`: ruch bez wciśniętego przycisku i przejścia przez granicę widgetu (tylko mysz, palec nie „wisi” nad ekranem);
- `PointerScrollEvent`: obrót kółka, czyli *sygnał*, a nie ruch wskaźnika;
- `PointerPanZoomStartEvent`, `…UpdateEvent`, `…EndEvent`: gest dwoma palcami na touchpadzie (przesunięcie, szczypanie, obrót).

Każde zdarzenie ma `kind` (`PointerDeviceKind.mouse`, `trackpad`, `touch`…) i `buttons`, maskę bitową wciśniętych przycisków: `kPrimaryButton` (1), `kSecondaryButton` (2), `kMiddleMouseButton` (4). Embedder macOS ustawia te bity w metodach `NSResponder`, np. dla lewego przycisku (`FlutterViewController.mm`):

```objc zrodlo
- (void)mouseDown:(NSEvent*)event {
  _mouseState.buttons |= kFlutterPointerButtonMousePrimary;
```

Prawy przycisk to osobna metoda `rightMouseDown:` z bitem `kFlutterPointerButtonMouseSecondary`. Na Linuksie `fl_pointer_manager.cc` zamienia numer przycisku GDK (`GDK_BUTTON_PRIMARY`, `GDK_BUTTON_SECONDARY`, środkowy, „wstecz” i „dalej”) na te same bity. Różnice między systemami są gdzie indziej:

| Wejście | macOS (`FlutterViewController.mm`) | Linux (`fl_scrolling_manager.cc`) |
|---|---|---|
| kółko myszy | `PointerScrollEvent`, 40 punktów na „linię” przewinięcia | `PointerScrollEvent`, 53 punkty na ząbek kółka |
| przesuwanie dwoma palcami | `PointerPanZoom…` (`kind: trackpad`); bezwładność dolicza Flutter | `PointerPanZoom…` dla urządzenia `GDK_SOURCE_TOUCHPAD` |
| szczypanie | `PointerPanZoomUpdateEvent.scale` (z `magnifyWithEvent:`) | `scale` z gestu `GtkGestureZoom` |
| Shift + kółko | AppKit zamienia osie, embedder odwraca to z powrotem | bez zmian; osie zamienia dopiero `ScrollBehavior` |
| Ctrl + lewy przycisk | lewy przycisk z wciśniętym Ctrl | lewy przycisk z wciśniętym Ctrl |

Ostatni wiersz zaskakuje użytkowników macOS, dla których Ctrl+klik to zwykle to samo co prawy przycisk: otwiera menu kontekstowe. Embedder Fluttera nie robi jednak tej zamiany. Widać to, gdy wyśle się do okna zdarzenie `leftMouseDown` z flagą Control przez `NSApp.sendEvent`, czyli tą samą drogą co prawdziwe kliknięcie: `Listener` w Darcie dostaje `buttons=1` (lewy przycisk), a `HardwareKeyboard.instance.isControlPressed` zwraca `true`. Embedder synchronizuje stan modyfikatorów przed każdym zdarzeniem wskaźnika (`syncModifiersIfNeeded`), więc w chwili kliknięcia Dart wie, że Ctrl jest wciśnięty. Wykorzystasz to w sekcji 3.

## 2. Najechanie i kursor

`MouseRegion` to widget, który dostaje zdarzenia najechania: `onEnter`, gdy wskaźnik wchodzi w jego obszar, `onHover` przy każdym ruchu w środku i `onExit` przy wyjściu. Nie bierze udziału w rozstrzyganiu gestów (nie „zabiera” kliknięć), więc można nim owinąć dowolny widget, także przycisk. Ma też parametr `cursor`: kursor, który system pokaże nad tym obszarem.

W notatniku najechanie na pozycję listy zamienia kropkę niezapisanych zmian na przycisk zamknięcia, jak karty w edytorach kodu. Stan „najechana” dotyczy tylko jednej pozycji, więc zostaje w `State` i zmienia go `setState`:

```dart nocheck
      child: MouseRegion(
        onEnter: (_) => setState(() => _najechana = true),
        onExit: (_) => setState(() => _najechana = false),
```

Pamiętaj, że najechania nie ma bez myszy: na ekranie dotykowym i z klawiatury przycisk zamknięcia się nie pojawi. Dlatego to tylko skrót, a zamknięcie notatki jest też w menu, pod Cmd+W albo Ctrl+W i pod Delete na liście (moduł 1.3).

### Kursory

`SystemMouseCursors` to kursory systemu, wybierane po nazwie. Embedder tłumaczy nazwę na kursor swojego systemu: macOS na `NSCursor` (`FlutterMouseCursorPlugin.mm`), Linux na nazwę kursora GTK (`fl_mouse_cursor_handler.cc`). Kilka przykładów z tych tabel:

| `SystemMouseCursors` | macOS | Linux (GTK) |
|---|---|---|
| `click` | `pointingHandCursor` | `pointer` |
| `text` | `IBeamCursor` | `text` |
| `resizeColumn` | `resizeLeftRightCursor` | `col-resize` |
| `grab`, `grabbing` | `openHandCursor`, `closedHandCursor` | `grab`, `grabbing` |
| `wait`, `help`, `zoomIn`, `move` | brak w tabeli: zwykła strzałka | `wait`, `help`, `zoom-in`, `move` |

> **Pułapka:** tabela macOS jest krótsza niż linuksowa. Kursor spoza niej (`wait`, `progress`, `help`, `zoomIn`, `zoomOut`, `move`, `allScroll`, `cell`, ukośne `resizeUpLeft…`) na macOS po cichu zamienia się w strzałkę: `cursorFromKind` zwraca `[NSCursor arrowCursor]`, gdy nazwy nie ma w słowniku. Jeśli kursor niesie informację (np. „trwa zapis”), pokaż ją też inaczej.

Widgety Material ustawiają kursor same, ale inaczej, niż można by się spodziewać po webie. Przyciski (`TextButton`, `ElevatedButton`, `OutlinedButton`, `IconButton`) i `InkWell` pokazują rączkę tylko na webie, a na desktopie zwykłą strzałkę: domyślny kursor to `kIsWeb ? SystemMouseCursors.click : SystemMouseCursors.basic`. Wyjątkiem jest `ListTile` z `onTap`, który używa `WidgetStateMouseCursor.clickable` i pokazuje rączkę na każdej platformie. W notatniku widać więc rączkę nad pozycją listy i strzałkę nad jej przyciskiem zamknięcia. Pole tekstowe pokazuje kursor tekstowy.

### Uchwyt podziału

Własny kursor przydaje się tam, gdzie widget robi coś, czego użytkownik nie zgadnie z wyglądu. Pionowa kreska między listą a edytorem staje się uchwytem: kursor zmiany szerokości kolumny, przeciąganie zmienia szerokość listy, a dwuklik przywraca domyślną. `GestureDetector` z `onHorizontalDragUpdate` przyjmuje przeciąganie myszą (w przeciwieństwie do list, o czym w sekcji 5):

```dart
// plik: lib/m1_4/podzial.dart
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:material_ui/material_ui.dart';

/// Pionowy uchwyt między listą a edytorem: kursor zmiany szerokości
/// kolumny, przeciąganie zmienia szerokość, dwuklik przywraca domyślną.
class UchwytPodzialu extends StatelessWidget {
  const UchwytPodzialu({
    super.key,
    required this.przesun,
    required this.przywroc,
  });

  final ValueChanged<double> przesun;
  final VoidCallback przywroc;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: GestureDetector(
        // Cały pasek łapie mysz, nie tylko narysowana kreska.
        behavior: HitTestBehavior.opaque,
        // Licz przesunięcie od miejsca wciśnięcia, a nie od chwili, gdy
        // ruch przekroczy próg przeciągania: uchwyt nie zostaje za kursorem.
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragUpdate: (szczegoly) => przesun(szczegoly.delta.dx),
        onDoubleTap: przywroc,
        child: const VerticalDivider(width: 8),
      ),
    );
  }
}
```

`HitTestBehavior.opaque` sprawia, że cały pasek o szerokości 8 punktów reaguje na mysz, a nie tylko jednopunktowa kreska `VerticalDivider`. Ekran trzyma szerokość listy w swoim stanie i ogranicza ją do 160–400 punktów; pokazuje to sekcja 8.

> **Pułapka:** bez `dragStartBehavior: DragStartBehavior.down` uchwyt zostaje za kursorem. Domyślne `DragStartBehavior.start` zaczyna liczyć przesunięcie dopiero wtedy, gdy ruch przekroczy próg przeciągania, a drogę do tego progu pomija (`monodrag.dart`: `_initialPosition = _initialPosition + delta; localUpdateDelta = Offset.zero;`). Test, który przeciąga uchwyt o 100 punktów przez `tester.drag`, dostaje przy domyślnym ustawieniu szerokość `320.0` zamiast `340`. Przy liście, którą przewija palec, to zaleta (drobne drgnięcie nie przesuwa treści), przy uchwycie, który ma iść za kursorem, wada.

## 3. Menu kontekstowe

Flutter ma dwa mechanizmy menu kontekstowego.

**`ContextMenuController`** pokazuje dowolny widget w nakładce głównego `Overlay`. Według dokumentacji „There can only ever be one context menu shown at a given time in the entire app”: pokazanie jednego chowa poprzednie. Tego mechanizmu używają pola tekstowe i `SelectionArea` (sekcja 4). Na desktopie prawy przycisk w polu tekstowym otwiera menu z poleceniami schowka i zaznaczania, a jego zawartość można zmienić parametrem `contextMenuBuilder` pola.

**`MenuAnchor`** to to samo menu, które buduje `MenuBar` z modułu 1.2: pozycje `MenuItemButton`, podmenu, skróty jako etykiety i nawigacja strzałkami (`_kMenuTraversalShortcuts` w `menu_anchor.dart`). `MenuController.open(position: …)` otwiera je w podanym miejscu, liczonym od lewego górnego rogu widgetu, który `MenuAnchor` otacza. Do menu poleceń aplikacji, takiego jak menu notatki na liście, `MenuAnchor` pasuje lepiej: wygląda i działa jak menu z paska.

Pozycja listy otwiera menu w miejscu kliknięcia. `GestureDetector` ma do tego osobne wywołania dla prawego przycisku (`onSecondaryTapDown`, `onSecondaryTapUp`), które nie przeszkadzają zwykłemu `onTap` w `ListTile`:

```dart nocheck
          child: GestureDetector(
            onSecondaryTapUp: (szczegoly) =>
                _otworzMenu(szczegoly.localPosition),
```

`_otworzMenu` najpierw wybiera notatkę, a potem otwiera menu. Dzięki temu „Zapisz” i „Zamknij notatkę” z menu działają na klikniętą notatkę, a nie na tę, która była wybrana wcześniej, i użytkownik widzi, której notatki menu dotyczy:

```dart nocheck
  void _otworzMenu(Offset miejsce) {
    _wybierz();
    _menu.open(position: miejsce);
  }
```

### Ctrl+klik na macOS

Z sekcji 1 wiesz, że Ctrl+klik dociera do Fluttera jako lewy przycisk. Framework też go nie zamienia: w źródłach `packages/flutter/lib` nie ma żadnej obsługi „Ctrl+klik jako prawy przycisk”. Widać to w zwykłym polu tekstowym na macOS: prawy przycisk otwiera menu pola (`AdaptiveTextSelectionToolbar`), a Ctrl+klik nie.

> **Pułapka:** na macOS Ctrl+klik we Flutterze nie otwiera menu kontekstowego, ani w twoich widgetach, ani w polach tekstowych. Jeśli twoje menu ma działać tak jak w innych aplikacjach macOS, obsłuż Ctrl+klik sam.

Pozycja listy robi to w `onTap`: na macOS z wciśniętym Ctrl zamiast wybierać notatkę otwiera menu. `onTap` nie zna jednak miejsca kliknięcia. Zapamiętuje je `Listener`, widget najniższego poziomu, który dostaje surowe zdarzenia wskaźnika i, tak jak `MouseRegion`, nie bierze udziału w rozstrzyganiu gestów, więc widzi każde wciśnięcie:

```dart nocheck
  void _klik() {
    // macOS: Ctrl+klik to lewy przycisk z wciśniętym Ctrl, nie prawy.
    if (defaultTargetPlatform == TargetPlatform.macOS &&
        HardwareKeyboard.instance.isControlPressed) {
      _otworzMenu(_wcisniecie);
    } else {
      _wybierz();
    }
  }
```

Na Linuksie Ctrl+klik zostaje zwykłym kliknięciem.

Menu ma trzy pozycje: „Zapisz” (wyłączone, gdy nie ma czego zapisywać), „Informacje…” (okno z sekcji 4) i, za kreską, „Zamknij notatkę”. Teksty „Zapisz” i „Zamknij notatkę” pochodzą z modułu 1.2, więc menu kontekstowe i menu Plik nazywają polecenia tak samo.

<details><summary>Pełny plik: <code>lib/m1_4/lista_myszy.dart</code> (131 linii)</summary>

```dart
// plik: lib/m1_4/lista_myszy.dart
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/notatnik.dart';
import '../wspolne/aplikacja.dart';
import 'informacje.dart';

/// Lista notatek, które zawierają szukany tekst, z obsługą myszy.
class ListaMyszy extends ConsumerWidget {
  const ListaMyszy({super.key, required this.filtr});

  final String filtr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stan = ref.watch(notatnikProvider);
    final szukany = filtr.toLowerCase();
    return ListView(
      children: [
        for (final (i, notatka) in stan.notatki.indexed)
          if (notatka.tekst.toLowerCase().contains(szukany))
            PozycjaNotatki(
              indeks: i,
              notatka: notatka,
              wybrana: i == stan.wybrana,
            ),
      ],
    );
  }
}

/// Pozycja listy: najechanie myszą pokazuje przycisk zamknięcia, prawy
/// przycisk (na macOS także Ctrl+klik) otwiera menu kontekstowe.
class PozycjaNotatki extends ConsumerStatefulWidget {
  const PozycjaNotatki({
    super.key,
    required this.indeks,
    required this.notatka,
    required this.wybrana,
  });

  final int indeks;
  final Notatka notatka;
  final bool wybrana;

  @override
  ConsumerState<PozycjaNotatki> createState() => _PozycjaNotatkiState();
}

class _PozycjaNotatkiState extends ConsumerState<PozycjaNotatki> {
  final _menu = MenuController();
  var _najechana = false;
  var _wcisniecie = Offset.zero;

  void _wybierz() => ref.read(notatnikProvider.notifier).wybierz(widget.indeks);

  void _otworzMenu(Offset miejsce) {
    _wybierz();
    _menu.open(position: miejsce);
  }

  void _klik() {
    // macOS: Ctrl+klik to lewy przycisk z wciśniętym Ctrl, nie prawy.
    if (defaultTargetPlatform == TargetPlatform.macOS &&
        HardwareKeyboard.instance.isControlPressed) {
      _otworzMenu(_wcisniecie);
    } else {
      _wybierz();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final notatnik = ref.read(notatnikProvider.notifier);
    final notatka = widget.notatka;
    return MenuAnchor(
      controller: _menu,
      menuChildren: [
        MenuItemButton(
          onPressed: notatka.niezapisana ? notatnik.zapisz : null,
          child: Text(l10n.menuZapisz),
        ),
        MenuItemButton(
          onPressed: () => pokazInformacje(context, notatka),
          child: Text(l10n.myszInformacje),
        ),
        const Divider(),
        MenuItemButton(
          onPressed: notatnik.zamknij,
          child: Text(l10n.menuZamknijNotatke),
        ),
      ],
      child: MouseRegion(
        onEnter: (_) => setState(() => _najechana = true),
        onExit: (_) => setState(() => _najechana = false),
        child: Listener(
          // Listener nie bierze udziału w rozstrzyganiu gestów: widzi każde
          // wciśnięcie, także to, które potem wygra ListTile.
          onPointerDown: (zdarzenie) => _wcisniecie = zdarzenie.localPosition,
          child: GestureDetector(
            onSecondaryTapUp: (szczegoly) =>
                _otworzMenu(szczegoly.localPosition),
            child: ListTile(
              title: Text(l10n.menuBezNazwy(notatka.numer)),
              trailing: _najechana
                  ? IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: l10n.menuZamknijNotatke,
                      onPressed: () {
                        _wybierz();
                        notatnik.zamknij();
                      },
                    )
                  : notatka.niezapisana
                  ? const Icon(Icons.circle, size: 10)
                  : null,
              selected: widget.wybrana,
              onTap: _klik,
              onFocusChange: (fokus) {
                if (fokus) _wybierz();
              },
            ),
          ),
        ),
      ),
    );
  }
}
```

</details>

`ListaMyszy` to lista z filtrem z modułu 1.3 (`ListaZFiltrem`), w której zwykły `ListTile` zastąpiła `PozycjaNotatki`. Na zrzucie notatnik na Linuksie po kliknięciu prawym przyciskiem pierwszej notatki; kursor stoi nad „Zapisz”:

![Fragment okna Linuksa „Notatnik”: pasek menu Plik, Edycja, Widok, pole „Szukaj w notatkach”, lista z „Bez nazwy 1” (wybrana) i „Bez nazwy 2”; przy pierwszej pozycji otwarte menu z pozycjami Zapisz (podświetlona), Informacje… i, za kreską, Zamknij notatkę; po prawej edytor z tekstem „Lista zakupow: mleko, chleb, jajka”](img/m1_4_menu_linux.png)

> **Na webie:** przeglądarka ma własne menu kontekstowe i pokazuje je nad aplikacją Fluttera. `BrowserContextMenu.disableContextMenu()` wyłącza je, żeby prawy przycisk trafił do twojego menu. Na desktopie tego problemu nie ma.

## 4. Zaznaczanie i kopiowanie: `SelectionArea`

Tekst w polu tekstowym da się zaznaczyć, ale zwykły `Text` nie. Na telefonie to rzadko przeszkadza, na desktopie użytkownik spróbuje zaznaczyć i skopiować np. treść komunikatu o błędzie albo liczby z okna informacji. `SelectionArea` włącza zaznaczanie dla całego poddrzewa: przeciągnięcie myszą zaznacza tekst wszystkich `Text` w środku, Cmd+C albo Ctrl+C kopiuje, a prawy przycisk otwiera menu „Kopiuj” i „Zaznacz wszystko” (przez `ContextMenuController` z sekcji 3).

Okno „Informacje…” pokazuje liczbę znaków, słów i linii notatki, a jego treść leży w `SelectionArea`. Przycisk „Zamknij” jest poza nią, więc nie da się zaznaczyć jego napisu:

```dart
// plik: lib/m1_4/informacje.dart
import 'package:material_ui/material_ui.dart';

import '../m1_2/notatnik.dart';
import '../wspolne/aplikacja.dart';

/// Okno z liczbą znaków, słów i linii notatki. Treść leży w SelectionArea,
/// więc można ją zaznaczyć myszą i skopiować.
Future<void> pokazInformacje(BuildContext context, Notatka notatka) {
  final l10n = context.l10n;
  final tekst = notatka.tekst;
  final slowa = tekst.split(RegExp(r'\s+')).where((s) => s.isNotEmpty);
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.menuBezNazwy(notatka.numer)),
      content: SelectionArea(
        // Jeden Text, nie trzy: zaznaczenie kilku osobnych Text kopiuje się
        // bez znaków nowej linii między nimi.
        child: Text(
          [
            l10n.myszZnaki(tekst.characters.length),
            l10n.myszSlowa(slowa.length),
            l10n.myszLinie('\n'.allMatches(tekst).length + 1),
          ].join('\n'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.myszZamknij),
        ),
      ],
    ),
  );
}
```

Słowa to fragmenty tekstu rozdzielone białymi znakami. Znaki liczy `characters.length`, czyli znaki widziane przez człowieka, a nie jednostki UTF-16 (`length`): emoji złożone z kilku punktów kodowych liczy się raz.

Teksty okna i menu w `lib/l10n/app_pl.arb`:

```json
  "myszInformacje": "Informacje…",
  "@myszInformacje": {"description": "Pozycja menu kontekstowego notatki: okno z liczbą znaków, słów i linii"},
  "myszZnaki": "Znaki: {liczba}",
  "@myszZnaki": {
    "description": "Okno informacji o notatce: liczba znaków",
    "placeholders": {"liczba": {"type": "int"}}
  },
  "myszSlowa": "Słowa: {liczba}",
  "@myszSlowa": {
    "description": "Okno informacji o notatce: liczba słów",
    "placeholders": {"liczba": {"type": "int"}}
  },
  "myszLinie": "Linie: {liczba}",
  "@myszLinie": {
    "description": "Okno informacji o notatce: liczba linii",
    "placeholders": {"liczba": {"type": "int"}}
  },
  "myszZamknij": "Zamknij",
  "@myszZamknij": {"description": "Przycisk zamykający okno informacji o notatce"}
```

i w `lib/l10n/app_en.arb`:

```json
  "myszInformacje": "Info…",
  "myszZnaki": "Characters: {liczba}",
  "myszSlowa": "Words: {liczba}",
  "myszLinie": "Lines: {liczba}",
  "myszZamknij": "Close"
```

Okno kusi, żeby zbudować z trzech osobnych `Text` w `Column`. Zaznaczenie wszystkiego i wklejenie do notatki daje wtedy `Znaki: 34Słowa: 5Linie: 1`. `SelectionArea` skleja zaznaczony tekst kolejnych widgetów bez żadnego separatora (`MultiSelectableSelectionContainerDelegate.getSelectedContent` w `selectable_region.dart`):

```dart zrodlo
    final buffer = StringBuffer();
    for (final selection in selections) {
      buffer.write(selection.plainText);
    }
```

> **Pułapka:** tekst kilku `Text` zaznaczony razem kopiuje się bez końców linii między nimi. Jeśli wiersze mają się skopiować jako wiersze, złóż je w jeden `Text` ze znakami `\n`, tak jak w `pokazInformacje`.

Jest jeszcze jedno ograniczenie: Cmd+A i Cmd+C (Ctrl na Linuksie) zaraz po otwarciu okna nic nie robią. `SelectionArea` dostaje klawiaturę dopiero wtedy, gdy ma fokus, a fokus dostaje po kliknięciu w jej tekst. Dla użytkownika to naturalne (najpierw klika w okno, potem naciska skrót), w teście trzeba o tym pamiętać.

Na zrzucie okno informacji na Linuksie po kliknięciu w tekst, Ctrl+A i kliknięciu prawym przyciskiem w zaznaczenie:

![Okno dialogowe „Bez nazwy 1” na przyciemnionym tle notatnika; zaznaczone na niebiesko trzy linie „Znaki: 34”, „Słowa: 5”, „Linie: 1”, nad nimi menu z pozycjami Kopiuj i Zaznacz wszystko, niżej przycisk Zamknij](img/m1_4_zaznaczanie_linux.png)

Menu zaznaczenia wygląda inaczej niż menu notatki z sekcji 3: to pasek narzędzi zaznaczenia z `ContextMenuController`, a nie `MenuAnchor`. Jego polskie teksty pochodzą z tłumaczeń wbudowanych w material_ui, a nie z twoich plików ARB.

## 5. Kółko i touchpad

`Scrollable` (wnętrze `ListView`, `SingleChildScrollView` i przewijanego pola tekstowego) obsługuje oba rodzaje przewijania sam:

- **kółko** daje `PointerScrollEvent` z przesunięciem `scrollDelta`; lista przesuwa się od razu o tyle punktów, bez animacji;
- **dwa palce na touchpadzie** dają `PointerPanZoom…`, a `Scrollable` traktuje je jak przeciąganie palcem, z bezwładnością po puszczeniu.

Przeciąganie *myszą* listy nie przewija. Decyduje o tym `ScrollBehavior.dragDevices`, zbiór urządzeń, które mogą przewijać przeciąganiem: dotyk, rysik, touchpad i urządzenie nieznane, bez myszy (`_kTouchLikeDeviceTypes` w `scroll_configuration.dart`). Myszą przewija się kółkiem albo paskiem przewijania (sekcja 6), a przeciąganie myszą zostaje dla zaznaczania i, w module 1.5, przeciągania notatek.

### Kto dostaje obrót kółka

`PointerScrollEvent` to sygnał: nie ma wciśnięcia ani gestu, o który widgety mogłyby rywalizować. Gdy dwa widgety chcą tego samego obrotu kółka (lista w liście albo, jak za chwilę, pole tekstowe i powiększanie), rozstrzyga `GestureBinding.instance.pointerSignalResolver`. Każdy chętny rejestruje w nim funkcję, a po przejściu zdarzenia przez całe drzewo resolver wywołuje tylko pierwszą zarejestrowaną:

```mermaid
flowchart TD
    E["Obrót kółka: PointerScrollEvent"] --> H["Hit test: lista widgetów pod kursorem,<br/>od najgłębszego do korzenia"]
    H --> S["Scrollable (np. w polu tekstowym)<br/>rejestruje się, jeśli może się przewinąć"]
    S --> L["Listener przodka<br/>rejestruje się w onPointerSignal"]
    L --> R{"pointerSignalResolver.resolve:<br/>kto zarejestrował się pierwszy?"}
    R -- "Scrollable" --> P["Pole się przewija,<br/>przodek nie dostaje nic"]
    R -- "nikt poza przodkiem" --> Z["Wywołanie przodka"]
```

Zdarzenie przechodzi przez widgety od najgłębszego, więc **najgłębszy chętny wygrywa**. `Scrollable` zgłasza się jednak tylko wtedy, gdy rzeczywiście by się przewinął (`scrollable.dart`):

```dart zrodlo
      // Only express interest in the event if it would actually result in a scroll.
      if (delta != 0.0 && targetScrollOffset != position.pixels) {
        GestureBinding.instance.pointerSignalResolver.register(event, _handlePointerScroll);
```

W tym fragmencie testu `Listener` nad listą rejestruje się przy każdym obrocie, ale zdarzenie dostaje dopiero wtedy, gdy lista jest na samej górze i kręcisz w górę:

```dart nocheck
    await tester.sendEventToBinding(wskaznik.scroll(const Offset(0, 100)));
    expect(pozycja.position.pixels, 100); // przewinęła się lista
    expect(przodek, 0);
```

### Powiększanie kółkiem i szczypaniem

Notatnik dostaje powiększanie tekstu w edytorze: kółko z Cmd na macOS albo z Ctrl na Linuksie (ten sam modyfikator co w skrótach z modułu 1.3) i gest szczypania. Robi to widget `PowiekszanieMysza`, który owija edytor i skaluje tekst przez `MediaQuery` (jak `ZPowiekszeniem` z ćwiczenia 2 w module 1.3, ale mnożąc skalę systemu, którą Linux czyta z ustawień dostępności).

Kółko obsługuje `Listener.onPointerSignal`. Funkcja reaguje tylko z wciśniętym modyfikatorem i nie zmienia skali od razu, tylko rejestruje się w resolverze:

```dart nocheck
  void _kolko(PointerSignalEvent zdarzenie) {
    if (zdarzenie is! PointerScrollEvent || !_modyfikator) return;
    // Zdarzenie dostaje tylko pierwszy zarejestrowany: przewijanie
    // i powiększanie nie wykonają się naraz.
    GestureBinding.instance.pointerSignalResolver.register(zdarzenie, (_) {
      // Przewijanie w górę (ujemne dy) powiększa, w dół pomniejsza.
      _ustaw(_skala * (zdarzenie.scrollDelta.dy < 0 ? 1.1 : 1 / 1.1));
    });
  }
```

Szczypanie obsługują `onPointerPanZoomStart` i `onPointerPanZoomUpdate`. `scale` w zdarzeniu to skala od początku gestu, więc widget zapamiętuje skalę sprzed gestu i mnoży ją. Przesuwanie dwoma palcami bez szczypania ma skalę równą 1 (macOS liczy ją jako `pow(2.0, …)` z sumy powiększeń, Linux wysyła 1 dla zwykłego przewijania), więc nie zmienia powiększenia.

> **Pułapka:** z samym resolverem powiększanie działa tylko w krótkich notatkach. W długiej Ctrl+kółko w górę przewija pole, a powiększenie się nie zmienia. Pole tekstowe jest głębiej niż `PowiekszanieMysza`, więc rejestruje się pierwsze i wygrywa. Resolver nie pozwala przodkowi wyprzedzić potomka.

Rozwiązanie: gdy modyfikator jest wciśnięty, pole pod spodem ma się nie przewijać. `ScrollConfiguration` ustawia zachowanie przewijania dla całego poddrzewa, a `copyWith(physics: NeverScrollableScrollPhysics())` wyłącza przewijanie przez użytkownika. Wyłączony `Scrollable` się nie rejestruje (`shouldAcceptUserOffset` zwraca `false`), więc kółko trafia do powiększania:

```dart nocheck
      child: ScrollConfiguration(
        // Z wciśniętym modyfikatorem pole pod spodem nie przewija się,
        // więc kółko należy tylko do powiększania.
        behavior: zachowanie.copyWith(
          physics: _modyfikator ? const NeverScrollableScrollPhysics() : null,
        ),
```

Fizykę trzeba zmienić, zanim przyjdzie obrót kółka, czyli w chwili naciśnięcia klawisza. `HardwareKeyboard.instance.addHandler` dodaje funkcję wywoływaną przy każdym zdarzeniu klawiatury w aplikacji. Zwraca `false`, więc niczego nie obsługuje, tylko obserwuje, a `setState` przebudowuje `ScrollConfiguration` z nową fizyką. Po puszczeniu klawisza fizyka wraca, a `Scrollable` tworzy pozycję przewijania od nowa (z tym samym przesunięciem), więc touchpad i przeciąganie znów działają.

<details><summary>Pełny plik: <code>lib/m1_4/powiekszenie.dart</code> (84 linie)</summary>

```dart
// plik: lib/m1_4/powiekszenie.dart
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Czy wciśnięty jest modyfikator powiększania: Cmd na macOS, Ctrl na
/// pozostałych systemach (jak w skrótach z modułu 1.3).
bool modyfikatorPowiekszania() => defaultTargetPlatform == TargetPlatform.macOS
    ? HardwareKeyboard.instance.isMetaPressed
    : HardwareKeyboard.instance.isControlPressed;

/// Powiększa tekst poddrzewa (50–300%): kółkiem myszy z Cmd albo Ctrl
/// i gestem szczypania na touchpadzie.
class PowiekszanieMysza extends StatefulWidget {
  const PowiekszanieMysza({super.key, required this.child});

  final Widget child;

  @override
  State<PowiekszanieMysza> createState() => _PowiekszanieMyszaState();
}

class _PowiekszanieMyszaState extends State<PowiekszanieMysza> {
  var _skala = 1.0;
  var _skalaPrzedGestem = 1.0;
  var _modyfikator = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_klawisz);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_klawisz);
    super.dispose();
  }

  /// Tylko obserwuje klawiaturę: false oddaje zdarzenie dalej.
  bool _klawisz(KeyEvent zdarzenie) {
    final wcisniety = modyfikatorPowiekszania();
    if (wcisniety != _modyfikator) setState(() => _modyfikator = wcisniety);
    return false;
  }

  void _ustaw(double skala) => setState(() => _skala = skala.clamp(0.5, 3.0));

  void _kolko(PointerSignalEvent zdarzenie) {
    if (zdarzenie is! PointerScrollEvent || !_modyfikator) return;
    // Zdarzenie dostaje tylko pierwszy zarejestrowany: przewijanie
    // i powiększanie nie wykonają się naraz.
    GestureBinding.instance.pointerSignalResolver.register(zdarzenie, (_) {
      // Przewijanie w górę (ujemne dy) powiększa, w dół pomniejsza.
      _ustaw(_skala * (zdarzenie.scrollDelta.dy < 0 ? 1.1 : 1 / 1.1));
    });
  }

  @override
  Widget build(BuildContext context) {
    final zachowanie = ScrollConfiguration.of(context);
    final systemowa = MediaQuery.textScalerOf(context).scale(1);
    return Listener(
      onPointerSignal: _kolko,
      onPointerPanZoomStart: (_) => _skalaPrzedGestem = _skala,
      onPointerPanZoomUpdate: (zdarzenie) {
        // Przesuwanie dwoma palcami bez szczypania ma skalę 1.
        if (zdarzenie.scale != 1) _ustaw(_skalaPrzedGestem * zdarzenie.scale);
      },
      child: ScrollConfiguration(
        // Z wciśniętym modyfikatorem pole pod spodem nie przewija się,
        // więc kółko należy tylko do powiększania.
        behavior: zachowanie.copyWith(
          physics: _modyfikator ? const NeverScrollableScrollPhysics() : null,
        ),
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(systemowa * _skala)),
          child: widget.child,
        ),
      ),
    );
  }
}
```

</details>

Na Linuksie obroty kółka w górę z wciśniętym Ctrl (z terminala: `xdotool keydown ctrl click 4 keyup ctrl`) powiększają tekst edytora, a lista obok się nie zmienia: `PowiekszanieMysza` owija tylko edytor.

## 6. Pasek przewijania

Na desktopie każda pionowa lista ma pasek przewijania, choć nikt go nie dodał. Buduje go `MaterialScrollBehavior.buildScrollbar`: dla `TargetPlatform.linux`, `macOS` i `windows` owija przewijaną treść w `Scrollbar`, dla Androida nie. Pasek jest ukryty, pojawia się przy przewijaniu i po najechaniu myszą na prawą krawędź listy, a jego kciuk można przeciągać. Przesunięcie kciuka przelicza się na przesunięcie listy w proporcji długości: lista 50 pozycji po 48 punktów w oknie 600 punktów przewinęła się o 400 punktów, gdy kciuk przesunął się o 100.

Ukryty pasek nie reaguje na wciśnięcie. Dla użytkownika to bez znaczenia, bo kursor i tak najpierw najeżdża na krawędź, ale test musi wysłać najechanie (`PointerHoverEvent`) przed wciśnięciem.

Własny `Scrollbar` dodaje się wtedy, gdy pasek ma być widoczny cały czas (`thumbVisibility: true`) albo mieć inny wygląd. Aplikacje przenoszone z telefonu na desktop często mają wtedy taki błąd:

> **Pułapka:** `Scrollbar(thumbVisibility: true, child: ListView(…))` bez kontrolera działa na Androidzie, a na desktopie kończy się wyjątkiem `The Scrollbar's ScrollController has no ScrollPosition attached.` Bez podanego kontrolera pasek używa `PrimaryScrollController`, a lista dołącza do niego automatycznie tylko na platformach mobilnych (`_kMobilePlatforms` w `primary_scroll_controller.dart`: android, iOS, fuchsia). Na desktopie utwórz własny `ScrollController` i podaj go *i* paskowi, *i* liście.

Gdy dodajesz własny pasek, wyłącz ten automatyczny, żeby nie było dwóch: `ScrollConfiguration.of(context).copyWith(scrollbars: false)` w `ScrollConfiguration` nad listą.

## 7. Gęstość desktopowa

Na desktopie Material rysuje elementy ciaśniej niż na telefonie. `ThemeData` bez podanej gęstości bierze `VisualDensity.defaultDensityForPlatform`, która dla macOS, Linuksa i Windows zwraca `VisualDensity.compact`, a dla Androida i iOS `standard`. Do tego `materialTapTargetSize` na desktopie to `shrinkWrap` (na telefonie `padded`, czyli najmniej 48 × 48 punktów na dotknięcie). Mysz jest precyzyjniejsza od palca, więc mniejsze cele kliknięcia są w porządku.

Skutek widać w każdej liście: jednowierszowy `ListTile` ma na desktopie 48 punktów wysokości, a na Androidzie 56. Notatnik nie musi nic ustawiać.

> **Pułapka:** testy widgetów domyślnie udają Androida, więc mają gęstość `standard`. Test, który mierzy wysokość pozycji albo liczy, ile pozycji mieści się w oknie, bez `TargetPlatformVariant` sprawdza układ telefonu, a nie desktopu.

Jeśli aplikacja ma działać także na laptopach z ekranem dotykowym, możesz wymusić `visualDensity: VisualDensity.standard` w motywie. To decyzja projektowa, a nie wymóg platformy.

## 8. Notatnik z myszą

Ekran tego modułu to kopia ekranu z modułu 1.3 (`lib/m1_3/notatnik_ze_skrotami.dart`) zapisana jako `lib/m1_4/notatnik_z_mysza.dart`. Zmiany w kopii: nowa nazwa ekranu, lista `ListaMyszy` zamiast `ListaZFiltrem` (samą klasę `ListaZFiltrem` usuń z kopii), szerokość listy w stanie ekranu, uchwyt zamiast kreski i edytor owinięty w `PowiekszanieMysza`:

```diff
 import '../m1_2/notatnik_z_menu.dart';
 import '../m1_2/ustawienia.dart';
 import '../wspolne/aplikacja.dart';
-import 'skroty.dart';
+import '../m1_3/skroty.dart';
+import 'lista_myszy.dart';
+import 'podzial.dart';
+import 'powiekszenie.dart';
 
 void main() {
-  runApp(const ProviderScope(child: AplikacjaNotatnika(ekran: EkranSkrotow())));
+  runApp(const ProviderScope(child: AplikacjaNotatnika(ekran: EkranMyszy())));
 }
 
-class EkranSkrotow extends ConsumerStatefulWidget {
-  const EkranSkrotow({super.key});
+class EkranMyszy extends ConsumerStatefulWidget {
+  const EkranMyszy({super.key});
 
   @override
-  ConsumerState<EkranSkrotow> createState() => _EkranSkrotowState();
+  ConsumerState<EkranMyszy> createState() => _EkranMyszyState();
 }
 
-class _EkranSkrotowState extends ConsumerState<EkranSkrotow> {
+class _EkranMyszyState extends ConsumerState<EkranMyszy> {
+  static const _domyslnaSzerokosc = 240.0;
   final _szukaj = TextEditingController();
   final _fokusSzukania = FocusNode(debugLabel: 'szukaj');
   final _fokusEdytora = FocusScopeNode(debugLabel: 'edytor');
+  var _szerokoscListy = _domyslnaSzerokosc;
 
   @override
   void didChangeDependencies() {
 …
       extentOffset: _szukaj.text.length,
     );
   }
+
+  /// Przeciąganie uchwytu: lista od 160 do 400 punktów szerokości.
+  void _przesunPodzial(double dx) =>
+      setState(() => _szerokoscListy = (_szerokoscListy + dx).clamp(160, 400));
 
   void _wrocDoEdytora() {
     _szukaj.clear();
 …
                 children: [
                   if (ref.watch(pokazListeProvider)) ...[
                     SizedBox(
-                      width: 240,
+                      width: _szerokoscListy,
                       child: FocusTraversalGroup(
                         child: Column(
                           children: [
 …
                             Expanded(
                               child: Shortcuts(
                                 shortcuts: skrotyListy,
-                                child: ListaZFiltrem(filtr: _szukaj.text),
+                                child: ListaMyszy(filtr: _szukaj.text),
                               ),
                             ),
                           ],
                         ),
                       ),
                     ),
-                    const VerticalDivider(width: 1),
+                    UchwytPodzialu(
+                      przesun: _przesunPodzial,
+                      przywroc: () =>
+                          setState(() => _szerokoscListy = _domyslnaSzerokosc),
+                    ),
                   ],
                   Expanded(
                     child: FocusScope(
                       node: _fokusEdytora,
                       child: biezaca == null
                           ? Center(child: Text(context.l10n.menuPusto))
-                          : EdytorNotatki(
-                              key: ValueKey(biezaca.numer),
-                              notatka: biezaca,
+                          : PowiekszanieMysza(
+                              child: EdytorNotatki(
+                                key: ValueKey(biezaca.numer),
+                                notatka: biezaca,
+                              ),
                             ),
                     ),
                   ),
 …
     );
   }
 }
-
-/// Lista notatek, które zawierają szukany tekst. Fokus na pozycji
-/// wybiera notatkę, więc po liście można chodzić klawiaturą.
-class ListaZFiltrem extends ConsumerWidget {
-  const ListaZFiltrem({super.key, required this.filtr});
-
-  final String filtr;
-
-  @override
-  Widget build(BuildContext context, WidgetRef ref) {
-    final stan = ref.watch(notatnikProvider);
-    final szukany = filtr.toLowerCase();
-    return ListView(
-      children: [
-        for (final (i, notatka) in stan.notatki.indexed)
-          if (notatka.tekst.toLowerCase().contains(szukany))
-            ListTile(
-              title: Text(context.l10n.menuBezNazwy(notatka.numer)),
-              trailing: notatka.niezapisana
-                  ? const Icon(Icons.circle, size: 10)
-                  : null,
-              selected: i == stan.wybrana,
-              onTap: () => ref.read(notatnikProvider.notifier).wybierz(i),
-              onFocusChange: (fokus) {
-                if (fokus) ref.read(notatnikProvider.notifier).wybierz(i);
-              },
-            ),
-      ],
-    );
-  }
-}
```

<details><summary>Pełny plik: <code>lib/m1_4/notatnik_z_mysza.dart</code> (168 linii)</summary>

```dart
// plik: lib/m1_4/notatnik_z_mysza.dart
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
import '../m1_3/skroty.dart';
import 'lista_myszy.dart';
import 'podzial.dart';
import 'powiekszenie.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaNotatnika(ekran: EkranMyszy())));
}

class EkranMyszy extends ConsumerStatefulWidget {
  const EkranMyszy({super.key});

  @override
  ConsumerState<EkranMyszy> createState() => _EkranMyszyState();
}

class _EkranMyszyState extends ConsumerState<EkranMyszy> {
  static const _domyslnaSzerokosc = 240.0;
  final _szukaj = TextEditingController();
  final _fokusSzukania = FocusNode(debugLabel: 'szukaj');
  final _fokusEdytora = FocusScopeNode(debugLabel: 'edytor');
  var _szerokoscListy = _domyslnaSzerokosc;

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

  /// Przeciąganie uchwytu: lista od 160 do 400 punktów szerokości.
  void _przesunPodzial(double dx) =>
      setState(() => _szerokoscListy = (_szerokoscListy + dx).clamp(160, 400));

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
                      width: _szerokoscListy,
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
                                child: ListaMyszy(filtr: _szukaj.text),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    UchwytPodzialu(
                      przesun: _przesunPodzial,
                      przywroc: () =>
                          setState(() => _szerokoscListy = _domyslnaSzerokosc),
                    ),
                  ],
                  Expanded(
                    child: FocusScope(
                      node: _fokusEdytora,
                      child: biezaca == null
                          ? Center(child: Text(context.l10n.menuPusto))
                          : PowiekszanieMysza(
                              child: EdytorNotatki(
                                key: ValueKey(biezaca.numer),
                                notatka: biezaca,
                              ),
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
```

</details>

Uruchom przykład:

```console
$ flutter run -d macos -t lib/m1_4/notatnik_z_mysza.dart
```

Na Linuksie zamiast `-d macos` podaj `-d linux`. Wypróbuj po kolei wszystko z tego modułu: przycisk zamknięcia po najechaniu, menu pod prawym przyciskiem, okno informacji, zaznaczanie jego treści przeciągnięciem i przez Ctrl+A, kopiowanie i wklejanie do notatki (z końcami linii), powiększanie Ctrl+kółkiem i przeciąganie uchwytu.

## 9. Testy myszy

W testach widgetów mysz to `TestGesture` albo `TestPointer` z `kind: PointerDeviceKind.mouse`. Narzędzia z tego modułu:

| Co | Jak |
|---|---|
| najechanie | `createGesture(kind: PointerDeviceKind.mouse)`, potem `addPointer(location: …)` albo `moveTo(…)` |
| klik lewym i prawym | `tester.tap(finder, kind: PointerDeviceKind.mouse)`, dla prawego `buttons: kSecondaryMouseButton` |
| kółko | `TestPointer(1, PointerDeviceKind.mouse)`, `sendEventToBinding(wskaznik.hover(…))`, potem `wskaznik.scroll(Offset(0, dy))` |
| touchpad | `createGesture(kind: PointerDeviceKind.trackpad)`, `panZoomStart`, `panZoomUpdate(…, scale: …)`, `panZoomEnd` |
| kursor | `RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1)` |
| modyfikator | `sendKeyDownEvent(LogicalKeyboardKey.controlLeft)` przed kliknięciem, `sendKeyUpEvent` po nim |

Testy ekranu uruchamiaj dla macOS i Linuksa (`TargetPlatformVariant`). Prawy przycisk to zwykłe `tap` z maską przycisków myszy:

```dart nocheck
    await tester.tap(
      find.text('Untitled 1'),
      buttons: kSecondaryMouseButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(find.text('Save'), findsOneWidget);
```

Kółko wymaga wskaźnika, który najpierw „wisi” nad polem (`hover`), bo `PointerScrollEvent` trafia tam, gdzie jest kursor. Test powiększania sprawdza oba przypadki z sekcji 5: bez modyfikatora pole się przewija, z modyfikatorem stoi, a skala tekstu rośnie. `modyfikator()` to Cmd na macOS i Ctrl na Linuksie, jak `skrot` w testach modułu 1.3:

```dart nocheck
    // Bez modyfikatora kółko przewija pole.
    await tester.sendEventToBinding(wskaznik.scroll(const Offset(0, 120)));
    await tester.pump();
    expect(przewijanie.position.pixels, 120);
    expect(skala(), 1);

    // Z modyfikatorem kółko w górę powiększa, a pole stoi.
    await tester.sendKeyDownEvent(modyfikator());
    await tester.pump();
    await tester.sendEventToBinding(wskaznik.scroll(const Offset(0, -120)));
    await tester.pump();
    await tester.sendKeyUpEvent(modyfikator());
    await tester.pump();
    expect(przewijanie.position.pixels, 120);
    expect(skala(), closeTo(1.1, 1e-9));
```

`pump()` po naciśnięciu modyfikatora jest potrzebny: dopiero przebudowa po `setState` w `PowiekszanieMysza` wyłącza przewijanie pola. Szczypanie to gest touchpada, który zaczyna się od `panZoomStart` zamiast od wciśnięcia:

```dart nocheck
    final palce = await tester.createGesture(kind: PointerDeviceKind.trackpad);
    await palce.panZoomStart(srodek);
    await palce.panZoomUpdate(srodek, scale: 1.5);
    await palce.panZoomEnd();
```

O dwóch rzeczach łatwo zapomnieć. Mysz dodana przez `addPointer` zostaje do końca testu, więc usuń ją w `addTearDown`; kolejne `addPointer` dla tego samego urządzenia (także po `tester.drag(…, kind: PointerDeviceKind.mouse)`, który dodaje mysz i jej nie usuwa) kończy się asercją `(event is PointerAddedEvent) == (lastEvent is PointerRemovedEvent)`. Schowka w teście nie ma: `setMockMethodCallHandler` na kanale `SystemChannels.platform` przechwytuje wywołanie `Clipboard.setData` i zapamiętuje tekst.

W ten sam sposób możesz sprawdzić zachowania samego Fluttera, na których opiera się moduł, np. Ctrl+klik w polu na macOS albo sklejanie zaznaczenia. Przydają się przy aktualizacji Fluttera: pokażą, że coś się zmieniło.

## Ćwiczenia

### Ćwiczenie 1: Menu kontekstowe dla każdego (Zadanie)

Menu z `PozycjaNotatki` jest związane z notatkami. Napisz w `lib/m1_4/cwiczenie_menu.dart` ogólny widget `ZMenuKontekstowym(menuChildren: …, child: …)`, który otwiera menu prawym przyciskiem, Ctrl+klikiem na macOS i z klawiatury: Shift+F10 albo klawiszem Menu (`LogicalKeyboardKey.contextMenu`), gdy fokus jest w jego poddrzewie. Napisz testy dla macOS i Linuksa.

<details>
<summary>Rozwiązanie referencyjne</summary>

Klawisze obsługuje `CallbackShortcuts` z modułu 1.3, a mysz jeden `Listener`. Przy wciśnięciu `Listener` widzi przyciski (`buttons`), więc nie potrzeba osobnego `GestureDetector` ani zapamiętywania miejsca: menu otwiera się od razu, przy wciśnięciu przycisku. Z klawiatury nie ma miejsca kliknięcia, więc menu otwiera się przy lewym górnym rogu poddrzewa.

```dart
// plik: lib/m1_4/cwiczenie_menu.dart
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart' show kPrimaryButton, kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Menu kontekstowe poddrzewa: prawy przycisk, Ctrl+klik na macOS
/// oraz z klawiatury Shift+F10 albo klawisz Menu, gdy fokus jest w środku.
class ZMenuKontekstowym extends StatefulWidget {
  const ZMenuKontekstowym({
    super.key,
    required this.menuChildren,
    required this.child,
  });

  final List<Widget> menuChildren;
  final Widget child;

  @override
  State<ZMenuKontekstowym> createState() => _ZMenuKontekstowymState();
}

class _ZMenuKontekstowymState extends State<ZMenuKontekstowym> {
  final _menu = MenuController();

  void _otworz(Offset miejsce) => _menu.open(position: miejsce);

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      controller: _menu,
      menuChildren: widget.menuChildren,
      child: CallbackShortcuts(
        bindings: {
          // Z klawiatury nie ma miejsca kliknięcia: menu przy lewym górnym
          // rogu poddrzewa.
          const SingleActivator(LogicalKeyboardKey.f10, shift: true): () =>
              _otworz(const Offset(16, 16)),
          const SingleActivator(LogicalKeyboardKey.contextMenu): () =>
              _otworz(const Offset(16, 16)),
        },
        child: Listener(
          onPointerDown: (zdarzenie) {
            final macCtrl =
                defaultTargetPlatform == TargetPlatform.macOS &&
                zdarzenie.buttons == kPrimaryButton &&
                HardwareKeyboard.instance.isControlPressed;
            if (zdarzenie.buttons == kSecondaryButton || macCtrl) {
              _otworz(zdarzenie.localPosition);
            }
          },
          child: widget.child,
        ),
      ),
    );
  }
}
```

Tu też potrzebny jest import spoza `material_ui`: `kPrimaryButton` i `kSecondaryButton` są w `package:flutter/gestures.dart`, a bez importu kompilator zgłasza `The getter 'kPrimaryButton' isn't defined for the type '_ZMenuKontekstowymState'.`

W testach kliknij prawym przyciskiem, zamknij menu kliknięciem obok, sprawdź Ctrl+klik na obu systemach, a potem daj fokus pozycji (`Focus.of(…).requestFocus()`) i wyślij Shift+F10, Escape i klawisz Menu.

</details>

### Ćwiczenie 2: Powiększanie bez `ScrollConfiguration` (Przewidź wynik)

Usuń z `PowiekszanieMysza` widget `ScrollConfiguration` (zostaw tylko `MediaQuery`). Notatka ma 80 linii i jest przewinięta do połowy. Co się stanie po Ctrl+kółko w górę (Cmd na macOS)? A co, gdy notatka ma jedną linię?

<details>
<summary>Odpowiedź</summary>

Przy długiej notatce pole się przewinie w górę, a tekst się nie powiększy: `Scrollable` pola jest głębiej, rejestruje się w resolverze pierwszy i wygrywa. Powiększenie zadziała dopiero, gdy pole dojedzie do samej góry, bo wtedy `Scrollable` przestaje się zgłaszać (przewinięcie nic by nie zmieniło). Przy jednej linii pole nie ma czego przewijać, więc powiększanie działa od razu. Takie „czasem działa” to typowy objaw kolizji w `pointerSignalResolver`.

</details>

### Ćwiczenie 3: `ContextMenuController` zamiast `MenuAnchor` (Pytanie)

Pole tekstowe i `SelectionArea` pokazują menu przez `ContextMenuController`. Dlaczego menu notatki na liście używa `MenuAnchor`? Co by się zmieniło po przejściu na `ContextMenuController`?

<details>
<summary>Odpowiedź</summary>

`ContextMenuController` tylko wstawia twój widget do nakładki i pilnuje, żeby w całej aplikacji było naraz jedno menu kontekstowe. Treść i zachowanie budujesz sam: pozycje, zamykanie po wyborze, kliknięcie obok, nawigację klawiaturą. `MenuAnchor` daje to wszystko gotowe (`MenuItemButton`, podmenu, strzałki z `_kMenuTraversalShortcuts`, zamykanie po kliknięciu obok) i wygląda jak menu z paska w oknie z modułu 1.2. Przejście na `ContextMenuController` dałoby jedno: otwarcie menu notatki zamykałoby otwarte menu pola tekstowego. Z `MenuAnchor` ta gwarancja nie obowiązuje, bo `MenuAnchor` nie korzysta z `ContextMenuController`.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Kiedy / uwagi |
|---|---|---|
| `PointerEvent.kind`, `buttons` | rodzaj urządzenia i maska przycisków | `kPrimaryButton`, `kSecondaryButton` z `package:flutter/gestures.dart` |
| `MouseRegion(onEnter:, onExit:, cursor:)` | najechanie i kursor | nie zabiera kliknięć; bez myszy nie działa |
| `SystemMouseCursors.resizeColumn`, `click`, `text` | kursory systemu | macOS nie zna m.in. `wait`, `help`, `zoomIn`: strzałka |
| `GestureDetector(onSecondaryTapUp:)` | prawy przycisk | miejsce w `localPosition` |
| `DragStartBehavior.down` | przeciąganie liczone od wciśnięcia | uchwyty idące za kursorem |
| `MenuAnchor`, `MenuController.open(position:)` | menu w miejscu kliknięcia | polecenia aplikacji; nawigacja strzałkami |
| `ContextMenuController` | jedno menu kontekstowe w całej aplikacji | pola tekstowe, `SelectionArea` |
| `HardwareKeyboard.instance.isControlPressed` | stan modyfikatora w chwili kliknięcia | macOS: Ctrl+klik to lewy przycisk |
| `SelectionArea` | zaznaczanie i kopiowanie zwykłego tekstu | osobne `Text` sklejane bez `\n`; klawiatura po kliknięciu |
| `Listener(onPointerSignal:)`, `PointerScrollEvent` | kółko | `pointerSignalResolver.register`: wygrywa pierwszy, czyli najgłębszy |
| `onPointerPanZoomUpdate`, `scale` | gesty touchpada | `scale` od początku gestu; 1 przy samym przesuwaniu |
| `ScrollConfiguration`, `copyWith(physics:, scrollbars:)` | zachowanie przewijania poddrzewa | wyłączenie przewijania, własny pasek |
| `ScrollBehavior.dragDevices` | kto przewija przeciąganiem | domyślnie bez myszy |
| `Scrollbar(controller:)` | własny pasek | na desktopie zawsze z własnym `ScrollController` |
| `VisualDensity.compact` | gęstość desktopu | domyślna na macOS i Linuksie; testy bez wariantu to Android |
| `TestGesture`, `TestPointer` | mysz i touchpad w testach | `kind:`, `buttons:`, `scroll`, `panZoomUpdate` |

## Podsumowanie

1. Embedder zamienia zdarzenia AppKit i GTK na zdarzenia wskaźnika Fluttera: przyciski to bity w `buttons`, kółko to `PointerScrollEvent`, gesty touchpada to `PointerPanZoom…`. Ctrl+klik na macOS dociera jako lewy przycisk z wciśniętym Ctrl, więc menu kontekstowe musi go obsłużyć samo.
2. `MouseRegion` daje najechanie i kursor. Kursory systemowe mapuje embedder; macOS nie zna części z nich i pokazuje strzałkę.
3. Menu poleceń w miejscu kliknięcia buduje `MenuAnchor` z `MenuController.open(position:)`. Pola tekstowe i `SelectionArea` mają własne menu przez `ContextMenuController`.
4. `SelectionArea` pozwala zaznaczać i kopiować zwykły tekst. Osobne `Text` kopiują się sklejone, bez końców linii.
5. Obrót kółka dostaje pierwszy zarejestrowany w `pointerSignalResolver`, czyli najgłębszy chętny widget. Żeby przodek wygrał z przewijanym polem, wyłącz przewijanie pola na czas wciśnięcia modyfikatora (`ScrollConfiguration`).
6. Na desktopie listy mają automatyczny pasek przewijania, nie przewijają się przeciąganiem myszą i są gęstsze (`VisualDensity.compact`). Testy widgetów domyślnie udają Androida, więc zachowania desktopowe testuj z `TargetPlatformVariant`.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.3 Skróty klawiszowe](03-skroty.md) · **Następny moduł:** [1.5 Przeciągnij i upuść](05-przeciagnij.md) · [Spis treści](../../README.md#część-4-flutter-na-desktopie-macos-i-linux)
