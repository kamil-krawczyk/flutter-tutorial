---
id: "1.5"
title: "Przeciągnij i upuść"
difficulty: "intermediate"
section: "01-okno"
prerequisites:
  - "Mysz i touchpad"
---

# 1.5 Przeciągnij i upuść

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Mysz i touchpad](04-mysz.md)
- **Cele nauki:**
  1. Odróżniać przeciąganie wewnątrz aplikacji od przeciągania między aplikacjami i wiedzieć, co z tego ma sam Flutter
  2. Zmieniać kolejność elementów przeciąganiem (`Draggable`, `DragTarget`) i wiedzieć, czym różni się chwytanie myszą od chwytania palcem
  3. Przyjmować pliki z Findera i menedżera plików pakietem `desktop_drop` i czytać je po upuszczeniu
  4. Oceniać pakiety natywne: platformy, sposób budowania, sandbox macOS i zgodność zależności z innymi pakietami
  5. Testować przeciąganie i upuszczanie w testach widgetów, także gdy pakiet potrzebuje kodu natywnego

---

Na desktopie przeciąganie to zwykły sposób pracy. Karty i pozycje list przestawia się, chwytając je myszą, a pliki otwiera się, upuszczając je z Findera albo menedżera plików na okno. W tym module notatnik nauczy się obu rzeczy: kolejność notatek na liście zmienisz przeciąganiem, a plik `.txt` albo `.md` upuszczony na okno otworzy się jako nowa notatka.

Dla użytkownika to podobne gesty, ale w kodzie to dwa osobne problemy. Pierwszy zostaje w całości wewnątrz aplikacji i Flutter ma do niego gotowe widgety. Drugi wymaga rozmowy z systemem, którą każdy system prowadzi inaczej, a Flutter jej nie obsługuje. Zobaczysz, jak to sprawdzić w źródłach, jak wybrać pakiet i jak przetestować kod, który bez kodu natywnego pakietu w ogóle się nie uruchamia.

Pomylenie tych dwóch przypadków kosztuje czas. `DragTarget` przyjmuje tylko to, co wystartowało z `Draggable` w tej samej aplikacji, więc plik upuszczony na niego z Findera nie wywoła żadnej funkcji zwrotnej, a kod nie zgłosi ani błędu, ani ostrzeżenia.

## 1. Trzy rodzaje przeciągania

| Skąd i dokąd | Co przenosi | Co daje Flutter |
|---|---|---|
| wewnątrz aplikacji | dowolny obiekt Darta (indeks, notatkę) | `Draggable`, `LongPressDraggable`, `DragTarget`, `ReorderableListView` |
| z systemu do aplikacji | pliki, tekst, adresy, obrazy | nic; potrzebny pakiet z kodem natywnym |
| z aplikacji do systemu | to samo w drugą stronę | nic; potrzebny pakiet z kodem natywnym |

Że Flutter nie przyjmuje przeciągania z systemu, można sprawdzić w źródłach. Okno na macOS przyjmuje przeciąganie tylko wtedy, gdy widok wywoła `registerForDraggedTypes` i obsłuży protokół `NSDraggingDestination`. W GTK okno musi wywołać `gtk_drag_dest_set` i obsłużyć sygnały `drag-motion`, `drag-drop` i `drag-data-received`. Żadnej z tych nazw nie ma w embedderach (`engine/src/flutter/shell/platform/darwin/macos` i `…/linux`) ani we frameworku (`packages/flutter/lib`). `Draggable` i `DragTarget` to czysty Dart: podgląd przeciąganego elementu jest wpisem w `Overlay` aplikacji (`overlayState.insert` w `drag_target.dart`), więc kończy się na krawędzi okna.

## 2. Zmiana kolejności przeciąganiem

`Draggable<T>` to widget, który można chwycić. Ma dane (`data`) typu `T`, podgląd, który jedzie za kursorem (`feedback`), i opcjonalnie wygląd oryginału na czas przeciągania (`childWhenDragging`). `DragTarget<T>` to miejsce, na które można upuścić. Gdy nad nim jest przeciągany element, pyta `onWillAcceptWithDetails`, czy go przyjąć, przebudowuje się z listą kandydatów i przy upuszczeniu woła `onAcceptWithDetails`. Oba widgety porozumiewają się tylko danymi: cel nie wie, który widget je niesie.

### Nowe metody notatnika

Najpierw model. `Notatnik` z modułu 1.2 nie umie zmieniać kolejności notatek, więc dostaje metodę `przenies(z, na)`. Przy okazji dochodzi też `otworz(tekst)`, której użyjesz przy upuszczaniu plików (sekcja 4): otwiera tekst jako nową notatkę, od razu „zapisaną”, bo jej treść jest taka sama jak treść pliku.

Wybrana notatka musi zostać wybrana także po przeniesieniu, choć zmienia się jej indeks. Dlatego `przenies` zapamiętuje obiekt bieżącej notatki i szuka go po przeniesieniu (`indexOf`). `Notatka` nie nadpisuje `==`, więc `indexOf` porównuje tożsamość obiektów, a ta się nie zmienia, bo lista dostaje te same obiekty w innej kolejności.

```diff
     state = StanNotatnika(notatki: notatki, wybrana: notatki.length - 1);
   }
 
+  /// Otwiera tekst (np. z upuszczonego pliku) jako nową, niezmienioną notatkę.
+  void otworz(String tekst) {
+    nowa();
+    _zmienBiezaca(
+      (notatka) => Notatka(numer: notatka.numer, tekst: tekst, zapisany: tekst),
+    );
+  }
+
+  /// Przenosi notatkę z pozycji [z] na pozycję [na]. Wybrana zostaje wybrana.
+  void przenies(int z, int na) {
+    final biezaca = state.biezaca;
+    final notatki = [...state.notatki];
+    notatki.insert(na, notatki.removeAt(z));
+    state = StanNotatnika(
+      notatki: notatki,
+      wybrana: biezaca == null ? null : notatki.indexOf(biezaca),
+    );
+  }
+
   void wybierz(int indeks) =>
       state = StanNotatnika(notatki: state.notatki, wybrana: indeks);
 
```

<details><summary>Pełny plik po zmianach: <code>lib/m1_2/notatnik.dart</code> (103 linie)</summary>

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

  /// Otwiera tekst (np. z upuszczonego pliku) jako nową, niezmienioną notatkę.
  void otworz(String tekst) {
    nowa();
    _zmienBiezaca(
      (notatka) => Notatka(numer: notatka.numer, tekst: tekst, zapisany: tekst),
    );
  }

  /// Przenosi notatkę z pozycji [z] na pozycję [na]. Wybrana zostaje wybrana.
  void przenies(int z, int na) {
    final biezaca = state.biezaca;
    final notatki = [...state.notatki];
    notatki.insert(na, notatki.removeAt(z));
    state = StanNotatnika(
      notatki: notatki,
      wybrana: biezaca == null ? null : notatki.indexOf(biezaca),
    );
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

### Lista z przeciąganiem

`ListaPrzeciagana` to `ListaMyszy` z modułu 1.4, w której każda pozycja jest jednocześnie celem i źródłem przeciągania. Dane przeciągania to indeks notatki. `DragTarget<int>` przyjmuje każdy indeks poza własnym i wtedy woła `przenies(z, indeks)`.

Cel pokazuje, gdzie notatka wyląduje. `przenies` wyjmuje notatkę z miejsca `z` i wstawia na miejsce `na`, więc notatka idąca w dół listy ląduje pod celem, a idąca w górę nad nim. Kreska w `DecoratedBox` jest więc pod pozycją, gdy `z < indeks`, i nad nią, gdy `z > indeks`. Listę kandydatów `builder` dostaje jako `List<int?>`, a pierwszy kandydat (`firstOrNull`) to przeciągany indeks.

Podgląd jedzie w `Overlay`, poza `Scaffold`, więc owija go `Material`. Bez niego `Text` dostaje zapasowy styl z `MaterialApp`: duży czerwony tekst z podwójnym żółtym podkreśleniem (`_errorTextStyle` w `app.dart`), sygnał, że brakuje `Material`. `dragAnchorStrategy: pointerDragAnchorStrategy` przykleja lewy górny róg podglądu do kursora. Domyślny `childDragAnchorStrategy` zostawia podgląd tam, gdzie leżał oryginał, i przesuwa go razem z kursorem.

```dart
// plik: lib/m1_5/lista_przeciagana.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/notatnik.dart';
import '../m1_4/lista_myszy.dart';
import '../wspolne/aplikacja.dart';

/// Lista notatek z filtrem, której kolejność zmienia się przeciąganiem.
class ListaPrzeciagana extends ConsumerWidget {
  const ListaPrzeciagana({super.key, required this.filtr});

  final String filtr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stan = ref.watch(notatnikProvider);
    final szukany = filtr.toLowerCase();
    return ListView(
      children: [
        for (final (i, notatka) in stan.notatki.indexed)
          if (notatka.tekst.toLowerCase().contains(szukany))
            PrzeciaganaPozycja(
              // Klucz wiąże stan pozycji z notatką, nie z miejscem na liście.
              key: ValueKey(notatka.numer),
              indeks: i,
              notatka: notatka,
              wybrana: i == stan.wybrana,
            ),
      ],
    );
  }
}

/// Pozycja, którą można chwycić (Draggable) i na którą można upuścić inną
/// pozycję (DragTarget). Dane przeciągania to indeks notatki.
class PrzeciaganaPozycja extends ConsumerWidget {
  const PrzeciaganaPozycja({
    super.key,
    required this.indeks,
    required this.notatka,
    required this.wybrana,
  });

  final int indeks;
  final Notatka notatka;
  final bool wybrana;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pozycja = PozycjaNotatki(
      indeks: indeks,
      notatka: notatka,
      wybrana: wybrana,
    );
    return DragTarget<int>(
      onWillAcceptWithDetails: (szczegoly) => szczegoly.data != indeks,
      onAcceptWithDetails: (szczegoly) =>
          ref.read(notatnikProvider.notifier).przenies(szczegoly.data, indeks),
      builder: (context, kandydaci, odrzuceni) {
        final z = kandydaci.firstOrNull;
        final linia = BorderSide(
          color: Theme.of(context).colorScheme.primary,
          width: 2,
        );
        return DecoratedBox(
          // Linia pokazuje, gdzie trafi notatka: nad pozycją, gdy idzie
          // w górę listy, pod nią, gdy idzie w dół.
          decoration: BoxDecoration(
            border: Border(
              top: z != null && z > indeks ? linia : BorderSide.none,
              bottom: z != null && z < indeks ? linia : BorderSide.none,
            ),
          ),
          child: Draggable<int>(
            data: indeks,
            dragAnchorStrategy: pointerDragAnchorStrategy,
            feedback: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(4),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(context.l10n.menuBezNazwy(notatka.numer)),
              ),
            ),
            childWhenDragging: Opacity(opacity: 0.4, child: pozycja),
            child: pozycja,
          ),
        );
      },
    );
  }
}
```

> **Pułapka:** bez `key: ValueKey(notatka.numer)` Flutter dopasowuje stare elementy do nowych po pozycji na liście (`Widget.canUpdate` porównuje tylko typ i klucz). Po przeniesieniu stan pierwszej pozycji (np. `_najechana` z `PozycjaNotatki`) zostałby na pierwszym miejscu i dostałaby go inna notatka. Z kluczem stan wędruje razem ze swoją notatką.

### Mysz chwyta od razu, palec nie

`Draggable` bez parametru `affinity` używa `ImmediateMultiDragGestureRecognizer`:

```dart zrodlo
      null => ImmediateMultiDragGestureRecognizer(allowedButtonsFilter: allowedButtonsFilter),
```

Ten rozpoznawacz zgłasza chęć przeciągania od razu przy wciśnięciu, ale wygrywa dopiero wtedy, gdy wskaźnik przesunie się dalej niż próg (`computeHitSlop`). Do tego czasu klik w `ListTile` ma szansę wygrać, więc kliknięcie bez ruchu dalej wybiera notatkę. Próg zależy od urządzenia (`gestures/events.dart`):

```dart zrodlo
    case PointerDeviceKind.mouse:
      return kPrecisePointerHitSlop;
```

`kPrecisePointerHitSlop` to 1 punkt, a palca i touchpada dotyczy `kTouchSlop`, czyli 18 punktów. Myszą przeciąganie zaczyna się prawie natychmiast, a palcem dopiero po wyraźnym ruchu. Przesunięcie o 2 punkty wystarczy więc, żeby zacząć przeciąganie myszą, a palcem nie.

Jeszcze dwie różnice względem telefonu:

- `LongPressDraggable` czeka na długie wciśnięcie. Na telefonie ma to sens (krótki ruch palcem przewija listę), ale myszą jest nieintuicyjne: szybki ruch po wciśnięciu anuluje długie wciśnięcie i przeciąganie się nie zaczyna. Na desktopie używaj `Draggable`.
- Domyślnie przeciąga tylko lewy przycisk: rozpoznawacze przeciągania przyjmują wyłącznie `buttons == kPrimaryButton` (`_defaultButtonAcceptBehavior` w `multidrag.dart`). Prawy przycisk dalej otwiera menu z modułu 1.4.

Przeciągania myszą w liście nie psuje też przewijanie: z modułu 1.4 wiesz, że lista na desktopie nie przewija się przeciąganiem myszą (`dragDevices`), więc oba gesty ze sobą nie konkurują.

![Notatnik na Linuksie w trakcie przeciągania: „Bez nazwy 1” jest przyciemniona na górze listy, podgląd jedzie za kursorem, a kreska pod „Bez nazwy 3” pokazuje, gdzie notatka wyląduje](img/m1_5_kolejnosc_linux.png)

### Gotowiec: `ReorderableListView`

Do samej zmiany kolejności w jednej liście jest gotowy widget `ReorderableListView`. Sam animuje rozsuwanie pozycji i przewija listę przy krawędzi. Na desktopie dokłada przy każdej pozycji uchwyt `Icons.drag_handle` i przeciąganie zaczyna się tylko od niego (`reorderable_list.dart` w material_ui):

```dart zrodlo
        case TargetPlatform.linux:
        case TargetPlatform.windows:
        case TargetPlatform.macOS:
```

Na telefonie uchwytów nie ma, a przeciąganie zaczyna długie wciśnięcie całej pozycji (`ReorderableDelayedDragStartListener`). Notatnik używa `Draggable` i `DragTarget`, żeby pokazać, jak działają, i dlatego, że te same widgety pozwalają przeciągać między różnymi miejscami, np. notatkę do kosza albo do innej listy. Jeśli potrzebujesz tylko kolejności w jednej liście, `ReorderableListView` zrobi to mniejszym kosztem.

## 3. Pliki z zewnątrz: wybór pakietu

Skoro Flutter nie przyjmuje przeciągania z systemu, potrzebny jest pakiet z kodem natywnym dla każdego systemu. Na pub.dev są dwa pakiety, które warto rozważyć. Dane z pub.dev i ze źródeł pakietów (stan na grudzień 2026):

| | `desktop_drop` | `super_drag_and_drop` |
|---|---|---|
| wersja, data | 0.8.4, 01.09.2026 (najnowsza 0.9.2, 20.10.2026; o wyborze niżej) | 0.9.1, 11.06.2025 |
| licencja | Apache-2.0 | MIT |
| wymagania | Dart ^3.5.0, Flutter >= 3.0.0 | Flutter >= 1.17.0 (`super_native_extensions`: >= 3.0.0) |
| systemy | macOS, Linux, Windows, Android, iOS, web | macOS, Linux, Windows, Android, iOS, web |
| kod natywny | Swift (Swift Package Manager albo CocoaPods), C++ z GTK; Dart rozmawia z nim kanałem platformowym `desktop_drop` | Rust (`super_native_extensions`), budowany przez cargokit |
| budowanie | kompilator z Xcode i CMake z `flutter build`, nic więcej | bez `rustup` pobiera gotowe biblioteki z wydań na GitHubie, z `rustup` kompiluje Rusta |
| przeciąganie z aplikacji na zewnątrz | nie | tak |
| Linux: biblioteki | tylko GTK 3 (`PkgConfig::GTK`), które aplikacja i tak ma | GTK 3 |

Notatnik używa `desktop_drop`. Przyjmuje to, czego potrzebujesz (pliki i katalogi), a buduje się tym samym kompilatorem co reszta projektu. `super_drag_and_drop` umie więcej (także przeciąganie na zewnątrz, sekcja 5), ale wnosi Rusta: przy pierwszym buildzie pobiera prekompilowane biblioteki z GitHuba albo wymaga zainstalowanego toolchainu. Ostatnie stabilne wydanie ma półtora roku (w sierpniu 2026 pojawiły się tylko wersje deweloperskie 0.10.0), a `flutter pub add super_drag_and_drop --dry-run` w projekcie pokazuje, że przy nim `device_info_plus` zostaje w wersji 11.5.0, choć dostępna jest 13.3.0 (ograniczenie `<12.0.0` w `super_native_extensions`).

### Dlaczego 0.8.4, a nie 0.9.2

Najnowsza wersja `desktop_drop` nie zgodzi się z pakietem, którego notatnik użyje w module 2.1 do okien otwierania i zapisu plików (`file_selector` zespołu Fluttera). Oba pakiety opisują plik klasą `XFile` z pakietu `cross_file`, ale wymagają różnych jego wersji. Tak kończy się `flutter pub get` z `desktop_drop: ^0.9.2` i `file_selector: ^1.1.0` w `pubspec.yaml`:

```console
$ flutter pub get
Resolving dependencies...
Because file_selector >=1.1.0 depends on file_selector_platform_interface ^2.7.0 which depends on cross_file ^0.3.0, file_selector >=1.1.0 requires cross_file ^0.3.0.
And because desktop_drop 0.9.2 depends on cross_file ^0.4.0 and no versions of desktop_drop match >0.9.2 <0.10.0, file_selector >=1.1.0 is incompatible with desktop_drop ^0.9.2.
So, because pulpit depends on both desktop_drop ^0.9.2 and file_selector ^1.1.0, version solving failed.


You can try the following suggestion to make the pubspec resolve:
* Consider downgrading your constraint on desktop_drop: flutter pub add desktop_drop:^0.8.4
Failed to update packages.
```

> **Pułapka:** pakiet, który dziś instaluje się bez kłopotu, może zablokować następny. `cross_file` 0.4.0 (wrzesień 2026) zmienił API niekompatybilnie, `desktop_drop` od 0.9.0 wymaga już nowej wersji, a `file_selector` jeszcze starej. `dependency_overrides` nic tu nie da: `file_selector_macos` tworzy pliki konstruktorem `XFile(ścieżka)`, którego w 0.4 nie ma. Zostaje propozycja z komunikatu: starsza linia `desktop_drop`, 0.8.x, oparta na `cross_file` 0.3. Gdy `file_selector` przejdzie na nowy `cross_file`, możesz podnieść `desktop_drop`; jego API w 0.9 jest jednak inne (sprawdź `CHANGELOG.md` pakietu).

### Jak działa `desktop_drop` 0.8.4

Na macOS wtyczka dokłada nad widokiem Fluttera przezroczysty podwidok `NSView` i rejestruje w nim typy przeciągania: adresy plików i „obietnice plików” (`NSFilePromiseReceiver`, którymi pliki wysyłają m.in. przeglądarki i programy pocztowe). Tekstu na tej liście nie ma (`DesktopDropPlugin.swift`):

```swift zrodlo
    var types = NSFilePromiseReceiver.readableDraggedTypes.map { NSPasteboard.PasteboardType($0) }
    types.append(.fileURL) // public.file-url
```

Podwidok nie nadpisuje `hitTest`, więc kliknięcia w oknie trafiają najpierw w niego. Do Fluttera docierają dalej łańcuchem responderów: `NSView` przekazuje nieobsłużone `mouseDown` do `nextResponder`, czyli do widoku nadrzędnego i dalej do `FlutterViewController`, który zamienia je na zdarzenia wskaźnika (`mouseDown:` w `FlutterViewController.mm`).

Na Linuksie widok Fluttera dostaje `gtk_drag_dest_set` z listą typów: transfer plików przez portal XDG, zwykły tekst (`STRING`) i, dopisaną przez `gtk_drag_dest_add_uri_targets`, listę adresów plików (`desktop_drop_plugin.cc`):

```cpp zrodlo
  static GtkTargetEntry entries[] = {
      {strdup("application/vnd.portal.filetransfer"), GTK_TARGET_OTHER_APP, 0},
      {strdup("STRING"), GTK_TARGET_OTHER_APP, 0}
  };
```

Portal ma znaczenie, gdy aplikacja albo menedżer plików działa w piaskownicy Flatpaka: wtedy zamiast ścieżki przychodzi klucz, a część Dartowa wtyczki zamienia go na pliki przez `org.freedesktop.portal.FileTransfer` na szynie D-Bus (stąd zależność od pakietu `dbus`). Opis tej drogi opiera się na źródłach pakietu, bez sprawdzenia w działaniu.

Kod natywny wysyła do Darta kanałem `desktop_drop` cztery rodzaje wiadomości: wejście nad okno, ruch, wyjście i upuszczenie, zawsze z położeniem kursora w oknie. Kanał platformowy to nazwana droga wiadomości między Dartem a kodem natywnym; szczegóły są w [module 3.1](../03-natywne/01-kanaly.md). Po stronie Darta wiadomości odbiera jeden obiekt, `DesktopDrop.instance`, i przekazuje je **każdemu** zamontowanemu `DropTarget`. Każdy sam sprawdza, czy kursor jest w jego prostokącie (`drop_target.dart`):

```dart zrodlo
    bool inBounds = renderBox.paintBounds.contains(position);
```

To nie jest test trafienia Fluttera: `DropTarget` przykryty innym widgetem albo dialogiem też dostanie upuszczenie, jeśli kursor jest w jego prostokącie. Pakiet ostrzega przed tym w dokumentacji parametru `enable`:

```dart zrodlo
  /// ATTENTION: You should disable drop target when you push a new page/widget in
  /// front of this drop target, since the drop target will still receive drag events
```

Cała droga od systemu do twojego kodu:

```mermaid
flowchart LR
    S["Finder albo menedżer plików"] -->|"przeciąganie systemu"| N["macOS: podwidok wtyczki<br/>Linux: widok Fluttera w GTK"]
    N -->|"kanał desktop_drop"| K["DesktopDrop.instance<br/>(Dart)"]
    K -->|"każdy DropTarget<br/>sprawdza swój prostokąt"| T["DropTarget"]
    T -->|"onDragEntered / onDragExited"| U["podpowiedź w oknie"]
    T -->|"onDragDone"| C["odczyt plików<br/>(XFile)"]
```

## 4. Upuszczanie plików w notatniku

Dodaj pakiet w wersji z poprzedniej sekcji (samo `flutter pub add desktop_drop` wybrałoby 0.9.2):

```console
$ flutter pub add desktop_drop:^0.8.4
```

Zmiana w `pubspec.yaml`:

```diff
   sdk: ^3.14.2
 
 dependencies:
+  desktop_drop: ^0.8.4
   flutter:
     sdk: flutter
   flutter_riverpod: ^3.5.0
```

Projektu natywnego nie zmieniasz: README pakietu nie wymaga żadnych entitlements, a przykład buduje się i uruchamia na macOS bez zmian w `macos/Runner`. Na Linuksie nie trzeba nowych bibliotek.

### Czytanie plików

`DropTarget.onDragDone` dostaje `DropDoneDetails`, a w nim listę `files`. Element listy to `DropItem`, czyli `XFile` z pakietu `cross_file` z dwoma dodatkami z macOS (o nich w podsekcji o piaskownicy). Konkretna klasa to `DropItemFile` albo `DropItemDirectory`, ale katalog jako `DropItemDirectory` oznacza tylko macOS; na Linuksie każda upuszczona ścieżka, także katalogu, przychodzi jako `DropItemFile`. `XFile` ma nazwę (`name`, ostatni człon ścieżki), ścieżkę (`path`) i metody odczytu (`readAsString`, `readAsBytes`).

Przeciągany tekst nie zostaje notatką. Na macOS wtyczka w ogóle go nie przyjmuje (nie ma go na liście typów), a na Linuksie przyjmuje (typ `STRING`), ale linie tekstu bez schematu adresu odrzuca, więc `files` jest puste. Adres z przeglądarki, np. `https://…`, przychodzi na Linuksie jako `DropItemFile` z tym adresem w miejscu ścieżki, a jego odczyt kończy się błędem.

`wczytajUpuszczone` przechodzi po plikach, odrzuca te o innym rozszerzeniu niż `.txt` i `.md`, a resztę czyta jako UTF-8. Zwraca rekord z tekstami do otwarcia i nazwami pominiętych plików. To czysta funkcja bez widgetów, więc łatwo ją testować.

```dart
// plik: lib/m1_5/pliki.dart
import 'package:desktop_drop/desktop_drop.dart';

/// Rozszerzenia plików, które notatnik otwiera jako notatki.
const rozszerzeniaNotatek = ['.txt', '.md'];

/// Wynik upuszczenia: teksty do otwarcia i nazwy pominiętych plików.
typedef Upuszczone = ({List<String> teksty, List<String> pominiete});

/// Czyta upuszczone pliki tekstowe. Pliki o innym rozszerzeniu albo takie,
/// których nie da się przeczytać jako UTF-8, trafiają do pominiętych.
Future<Upuszczone> wczytajUpuszczone(Iterable<DropItem> elementy) async {
  final teksty = <String>[];
  final pominiete = <String>[];
  for (final plik in elementy.whereType<DropItemFile>()) {
    final nazwa = plik.name.toLowerCase();
    if (!rozszerzeniaNotatek.any(nazwa.endsWith)) {
      pominiete.add(plik.name);
      continue;
    }
    try {
      teksty.add(await plik.readAsString());
    } on Exception {
      // Np. bajty, które nie są poprawnym UTF-8, albo brak dostępu.
      pominiete.add(plik.name);
    }
  }
  return (teksty: teksty, pominiete: pominiete);
}
```

> **Pułapka:** zepsuty UTF-8 kojarzy się z `FormatException`, bo tak kończy się `utf8.decode`. Ale `XFile.readAsString` z `cross_file` 0.3 woła na desktopie `File.readAsString` z `dart:io`, a ten zamienia błąd dekodowania na `FileSystemException`. Plik z bajtami `[0xff, 0xfe, 0x41]` przejdzie więc przez `on FormatException` z komunikatem `Failed to decode data using encoding 'utf-8', path = …`. Brak dostępu do pliku to też `FileSystemException`, dlatego funkcja łapie każdy `Exception`.

### Widget `UpuszczaniePlikow`

`UpuszczaniePlikow` owija dowolny widget w `DropTarget`. Gdy coś jest przeciągane nad oknem (`onDragEntered`), na wierzchu pojawia się półprzezroczysta podpowiedź. `onDragExited` ją chowa; pakiet woła go przy wyjściu z okna i przy upuszczeniu, tuż przed `onDragDone`. Podpowiedź leży w `IgnorePointer`, żeby nie przechwytywała zdarzeń wskaźnika przeznaczonych dla notatnika pod nią.

`enable` wyłącza cel, gdy ekran przykrywa inna trasa, np. okno informacji o notatce z modułu 1.4. Bez tego pliki upuszczone na dialog otworzyłyby się pod nim. `ModalRoute.of(context)` zwraca trasę, w której leży widget, a `isCurrent` mówi, czy jest na wierzchu. `ModalRoute.of` rejestruje przy tym zależność, więc `build` wykona się ponownie, gdy dialog się pojawi i gdy zniknie.

`onDragDone` to zwykła funkcja zwrotna (`void`), a odczyt plików jest asynchroniczny. `_upusc` czeka więc na `wczytajUpuszczone` sama, a potem otwiera każdy tekst jako notatkę. Po `await` widget mógł zniknąć, więc najpierw sprawdza `mounted`. Pominięte pliki zgłasza `SnackBar`.

```dart
// plik: lib/m1_5/upuszczanie.dart
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/notatnik.dart';
import '../wspolne/aplikacja.dart';
import 'pliki.dart';

/// Przyjmuje pliki przeciągnięte z Findera albo menedżera plików i otwiera
/// je jako notatki. Gdy plik jest nad oknem, pokazuje podpowiedź.
class UpuszczaniePlikow extends ConsumerStatefulWidget {
  const UpuszczaniePlikow({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<UpuszczaniePlikow> createState() => _UpuszczaniePlikowState();
}

class _UpuszczaniePlikowState extends ConsumerState<UpuszczaniePlikow> {
  var _nadOknem = false;

  Future<void> _upusc(DropDoneDetails szczegoly) async {
    final wynik = await wczytajUpuszczone(szczegoly.files);
    if (!mounted) return;
    wynik.teksty.forEach(ref.read(notatnikProvider.notifier).otworz);
    if (wynik.pominiete.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.przeciagnijPominiete(
              wynik.pominiete.length,
              wynik.pominiete.join(', '),
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final motyw = Theme.of(context);
    return DropTarget(
      // Pakiet wysyła zdarzenia także wtedy, gdy ekran przykrywa dialog.
      enable: ModalRoute.of(context)?.isCurrent ?? true,
      onDragEntered: (_) => setState(() => _nadOknem = true),
      onDragExited: (_) => setState(() => _nadOknem = false),
      onDragDone: _upusc,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (_nadOknem)
            IgnorePointer(
              child: ColoredBox(
                color: motyw.colorScheme.primary.withValues(alpha: 0.12),
                child: Center(
                  child: Text(
                    context.l10n.przeciagnijUpusc,
                    style: motyw.textTheme.headlineSmall,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
```

Nowe teksty (`lib/l10n/app_pl.arb`). `przeciagnijPominiete` odmienia „plik” przez liczbę mnogą ICU, jak w [module i18n 1.2](../../03-jezyki-i-motywy/01-jezyki/02-arb.md#1-polska-liczba-mnoga-cztery-kategorie-i-ułamki):

```json
  "przeciagnijUpusc": "Upuść pliki .txt lub .md, aby je otworzyć",
  "@przeciagnijUpusc": {"description": "Podpowiedź, gdy pliki są przeciągane nad oknem"},
  "przeciagnijPominiete": "{liczba, plural, =1{Pominięto 1 plik} few{Pominięto {liczba} pliki} many{Pominięto {liczba} plików} other{Pominięto {liczba} pliku}}: {nazwy}",
  "@przeciagnijPominiete": {"description": "Komunikat o upuszczonych plikach, których nie da się otworzyć", "placeholders": {"liczba": {"type": "int"}, "nazwy": {"type": "String"}}}
```

I angielskie (`lib/l10n/app_en.arb`):

```json
  "przeciagnijUpusc": "Drop .txt or .md files to open them",
  "przeciagnijPominiete": "Skipped {liczba, plural, =1{1 file} other{{liczba} files}}: {nazwy}"
```

Po zmianie ARB uruchom `flutter gen-l10n` (albo `flutter run`, które zrobi to samo).

### Ekran

Ekran tego modułu to kopia `lib/m1_4/notatnik_z_mysza.dart` zapisana jako `lib/m1_5/notatnik_przeciagany.dart`. Zmiany: nazwa ekranu, `ListaPrzeciagana` zamiast `ListaMyszy` i `UpuszczaniePlikow` wokół całego ekranu w `main`, żeby pliki dało się upuścić w dowolnym miejscu okna, także na edytor:

```diff
 import '../m1_2/ustawienia.dart';
 import '../wspolne/aplikacja.dart';
 import '../m1_3/skroty.dart';
-import 'lista_myszy.dart';
-import 'podzial.dart';
-import 'powiekszenie.dart';
+import '../m1_4/podzial.dart';
+import '../m1_4/powiekszenie.dart';
+import 'lista_przeciagana.dart';
+import 'upuszczanie.dart';
 
 void main() {
-  runApp(const ProviderScope(child: AplikacjaNotatnika(ekran: EkranMyszy())));
+  runApp(
+    const ProviderScope(
+      child: AplikacjaNotatnika(
+        // Pliki można upuścić w dowolnym miejscu okna.
+        ekran: UpuszczaniePlikow(child: EkranPrzeciagania()),
+      ),
+    ),
+  );
 }
 
-class EkranMyszy extends ConsumerStatefulWidget {
-  const EkranMyszy({super.key});
+class EkranPrzeciagania extends ConsumerStatefulWidget {
+  const EkranPrzeciagania({super.key});
 
   @override
-  ConsumerState<EkranMyszy> createState() => _EkranMyszyState();
+  ConsumerState<EkranPrzeciagania> createState() => _EkranPrzeciaganiaState();
 }
 
-class _EkranMyszyState extends ConsumerState<EkranMyszy> {
+class _EkranPrzeciaganiaState extends ConsumerState<EkranPrzeciagania> {
   static const _domyslnaSzerokosc = 240.0;
   final _szukaj = TextEditingController();
   final _fokusSzukania = FocusNode(debugLabel: 'szukaj');
 …
                             Expanded(
                               child: Shortcuts(
                                 shortcuts: skrotyListy,
-                                child: ListaMyszy(filtr: _szukaj.text),
+                                child: ListaPrzeciagana(filtr: _szukaj.text),
                               ),
                             ),
                           ],
```

<details><summary>Pełny plik: <code>lib/m1_5/notatnik_przeciagany.dart</code> (176 linii)</summary>

```dart
// plik: lib/m1_5/notatnik_przeciagany.dart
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
import '../m1_4/podzial.dart';
import '../m1_4/powiekszenie.dart';
import 'lista_przeciagana.dart';
import 'upuszczanie.dart';

void main() {
  runApp(
    const ProviderScope(
      child: AplikacjaNotatnika(
        // Pliki można upuścić w dowolnym miejscu okna.
        ekran: UpuszczaniePlikow(child: EkranPrzeciagania()),
      ),
    ),
  );
}

class EkranPrzeciagania extends ConsumerStatefulWidget {
  const EkranPrzeciagania({super.key});

  @override
  ConsumerState<EkranPrzeciagania> createState() => _EkranPrzeciaganiaState();
}

class _EkranPrzeciaganiaState extends ConsumerState<EkranPrzeciagania> {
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
                                child: ListaPrzeciagana(filtr: _szukaj.text),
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
$ flutter run -d macos -t lib/m1_5/notatnik_przeciagany.dart
```

Na Linuksie zamiast `-d macos` podaj `-d linux`. Tak zachowuje się to na Linuksie (X11) po przeciągnięciu na okno trzech plików (`lista.txt` z listą zakupów, `plan.md` z planem i `obraz.png`): nad oknem pojawia się podpowiedź, po upuszczeniu otwierają się dwie notatki („Bez nazwy 2” i „Bez nazwy 3”, obie bez kropki niezapisanych zmian), a `SnackBar` zgłasza „Pominięto 1 plik: obraz.png”. Przy przeciąganiu samego tekstu podpowiedź też się pojawia (wtyczka na Linuksie przyjmuje typ `STRING`), ale po upuszczeniu nic się nie otwiera. Przeciąganie notatek na liście działa w tym samym oknie.

![Notatnik na Linuksie, nad którym przeciągane są pliki: całe okno przykrywa podpowiedź „Upuść pliki .txt lub .md, aby je otworzyć”; biały kwadrat pod kursorem to domyślna ikona przeciągania programu źródłowego](img/m1_5_upusc_linux.png)

### macOS i piaskownica

Na macOS przykład buduje się i uruchamia bez zmian w `macos/Runner` (wtyczka wchodzi przez Swift Package Manager). Samo upuszczenie z Findera sprawdź ręcznie: poniższe punkty opierają się na źródłach pakietu i dokumentacji, nie na próbie w działaniu.

- Aplikacja w piaskownicy (a `pulpit` w niej jest) może czytać plik upuszczony przez użytkownika, bo upuszczenie to jawna decyzja użytkownika, jak wybór pliku w oknie otwierania. Mówi o tym dokumentacja App Sandbox Apple.
- Taki dostęp nie przetrwa ponownego uruchomienia aplikacji. Żeby otworzyć ten sam plik później, potrzebna jest zakładka z zakresem bezpieczeństwa (moduł 2.1). Wtyczka tworzy ją dla każdego upuszczonego elementu spoza kontenera aplikacji (`url.bookmarkData(options: [.withSecurityScope], …)`) i oddaje jako `DropItem.extraAppleBookmark`, a `DesktopDrop.instance.startAccessingSecurityScopedResource(bookmark:)` odtwarza z niej dostęp.
- Plik z „obietnicy” (`fromPromise` równe `true`) system zapisuje do katalogu tymczasowego w kontenerze aplikacji (`Drops/<data i godzina>`), więc jego ścieżka nie jest ścieżką oryginału.

## 5. Z aplikacji na zewnątrz

Przeciągnięcie notatki z listy do Findera i zapisanie jej tam jako pliku wymagałoby rozpoczęcia sesji przeciągania systemu: `beginDraggingSession(with:event:source:)` na macOS, `gtk_drag_begin_with_coordinates` w GTK. Flutter tego nie robi (`Draggable` kończy się na krawędzi okna), `desktop_drop` też nie (w jego kodzie natywnym nie ma żadnej z tych funkcji, także w 0.9.2). Robi to `super_drag_and_drop`: w źródłach `super_native_extensions` sesję zaczyna `beginDraggingSessionWithItems_event_source` (`rust/src/darwin/macos/drag.rs`) i `drag_begin_with_coordinates` (`rust/src/linux/drag.rs`), a w Darcie źródłem jest widget `DragItemWidget` z `DraggableWidget`.

W tej części przeciągania na zewnątrz nie ma. Kosztem byłby Rust w buildzie (sekcja 3), a zysk niewielki: plik notatki i tak zapiszesz poleceniem „Zapisz jako…” w module 2.1, a tekst skopiujesz przez schowek. Moduł nie pokazuje więc kodu z `super_drag_and_drop`. Jeśli przeciąganie na zewnątrz jest dla twojej aplikacji ważne (np. eksport obrazów z edytora graficznego), z dwóch ocenianych pakietów umie to tylko ten. Sprawdź wtedy, czy pakiet buduje się z twoją wersją Fluttera i czy możesz pobierać prekompilowane biblioteki w CI.

## 6. Testy

### Przeciąganie wewnątrz aplikacji

Przeciąganie myszą w teście to `TestGesture` z `kind: PointerDeviceKind.mouse`: wciśnięcie (`startGesture`), ruch o kilka punktów, żeby rozpoznawacz wygrał z klikiem, ruch nad cel i puszczenie (`up`). W trakcie widać podgląd i przyciemniony oryginał, więc tekst „Untitled 1” jest na ekranie dwa razy:

```dart nocheck
    final mysz = await tester.startGesture(
      tester.getCenter(find.text('Untitled 1')),
      kind: PointerDeviceKind.mouse,
    );
    await mysz.moveBy(const Offset(0, 5));
    await tester.pump();
    // Podgląd (feedback) i przyciemniony oryginał.
    expect(find.text('Untitled 1'), findsNWidgets(2));
```

Sprawdź też kreskę pod celem, kolejność po upuszczeniu i to, że wybrana notatka zmieniła miejsce razem ze swoją pozycją.

### Upuszczanie bez systemu

`DropTarget` z `desktop_drop` 0.8.4 przy montowaniu tylko rejestruje w Darcie odbiorcę wiadomości kanału `desktop_drop` i niczego nie wysyła do kodu natywnego. W teście widgetów, gdzie nie ma ani silnika, ani wtyczek, buduje się więc bez żadnych atrap. `XFile` z `cross_file` 0.3 ma wbudowaną implementację opartą na `dart:io`, więc prawdziwe pliki da się czytać bez przygotowań.

Samego przeciągania systemu w teście nie zasymulujesz, ale nie musisz: `DropTarget` to widget z publicznymi funkcjami zwrotnymi, a `DropEventDetails`, `DropDoneDetails` i `DropItemFile` mają publiczne konstruktory. Test znajduje `DropTarget` w drzewie i woła jego `onDragEntered`, `onDragExited` i `onDragDone` w tej kolejności, w jakiej woła je pakiet. Pliki są prawdziwe (katalog tymczasowy), a prawdziwe wejście i wyjście w teście widgetów działa tylko wewnątrz `tester.runAsync`, poza udawanym zegarem testu. `onDragDone` nie zwraca `Future`, więc test czeka w `runAsync`, aż notatki się otworzą:

```dart nocheck
    await tester.runAsync(() async {
      cel.onDragDone!(
        DropDoneDetails(
          files: [for (final sciezka in pliki) DropItemFile(sciezka)],
          localPosition: Offset.zero,
          globalPosition: Offset.zero,
        ),
      );
      // onDragDone nie zwraca Future: czekamy poza zegarem testu,
      // aż prawdziwy odczyt plików się skończy.
      for (var i = 0; i < 100; i++) {
        if (kontener.read(notatnikProvider).notatki.length == 3) break;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
```

Potem sprawdź treść otwartych notatek, ich stan „zapisana” i komunikat o pominiętych plikach. W osobnym teście otwórz dialog nad ekranem: `DropTarget` powinien mieć wtedy `enable` równe `false`, a po zamknięciu dialogu znowu `true`. Takie testy nie sprawdzają kodu natywnego wtyczki ani tego, czy system w ogóle wyśle upuszczenie. To sprawdza tylko uruchomiona aplikacja (sekcja 4).

## Ćwiczenia

### Ćwiczenie 1: Przenoszenie z klawiatury (Zadanie)

Przeciąganie wymaga myszy. Dodaj alternatywę z klawiatury: Alt+↑ i Alt+↓ przenoszą wybraną notatkę o jedno miejsce w górę i w dół. Napisz w `lib/m1_5/cwiczenie_klawiatura.dart` funkcję `skrotyPrzenoszenia(WidgetRef ref)`, która zwraca mapę dla `CallbackShortcuts` (moduł 1.3), i test.

<details>
<summary>Rozwiązanie referencyjne</summary>

Funkcja sprawdza granice listy, zanim zawoła `przenies`, bo `removeAt` i `insert` poza zakresem rzucają `RangeError`. Wybrana notatka zostaje wybrana dzięki `indexOf` w `przenies`, więc kilka naciśnięć pod rząd przenosi wciąż tę samą notatkę.

```dart
// plik: lib/m1_5/cwiczenie_klawiatura.dart
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/notatnik.dart';

/// Alt+↑ i Alt+↓ przenoszą wybraną notatkę o jedno miejsce: klawiaturowa
/// alternatywa przeciągania (do CallbackShortcuts nad listą).
Map<ShortcutActivator, VoidCallback> skrotyPrzenoszenia(WidgetRef ref) {
  void przesun(int o) {
    final stan = ref.read(notatnikProvider);
    final z = stan.wybrana;
    if (z == null) return;
    final na = z + o;
    if (na < 0 || na >= stan.notatki.length) return;
    ref.read(notatnikProvider.notifier).przenies(z, na);
  }

  return {
    const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true): () =>
        przesun(-1),
    const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true): () =>
        przesun(1),
  };
}
```

Mapę podajesz do `CallbackShortcuts(bindings: skrotyPrzenoszenia(ref), child: …)` nad listą. Na macOS Alt to Option. W polu tekstowym Option+↑ i Option+↓ przenoszą kursor na początek i koniec linii, a Alt+↑ i Alt+↓ na Linuksie na początek i koniec tekstu (`DefaultTextEditingShortcuts`). Z tym nie ma konfliktu: `CallbackShortcuts` reaguje tylko wtedy, gdy fokus jest w jego poddrzewie, czyli na liście, a pole wyszukiwania i edytor leżą poza nim.

W teście wybierz pierwszą z trzech notatek, przytrzymaj Alt i naciśnij raz strzałkę w górę (nic się nie dzieje) i trzy razy w dół (dwa ruchy i jeden poza końcem listy). Kolejność to potem `[2, 3, 1]`, a wybrana jest dalej notatka 1.

</details>

### Ćwiczenie 2: Upuszczony katalog (Zadanie)

Co dziś dzieje się z katalogiem upuszczonym na notatnik na macOS, a co na Linuksie? Napisz w `lib/m1_5/cwiczenie_katalog.dart` funkcję `rozwinKatalogi`, która zamienia każdy upuszczony katalog na jego pliki `.txt` i `.md` (bez podkatalogów, w kolejności nazw), a pliki przepuszcza bez zmian. Wynik ma się nadawać do `wczytajUpuszczone`.

<details>
<summary>Rozwiązanie referencyjne</summary>

Dziś katalog ginie po cichu na macOS, bo przychodzi jako `DropItemDirectory`, a `wczytajUpuszczone` bierze tylko `DropItemFile`. Na Linuksie przychodzi jako `DropItemFile` i trafia do pominiętych, bo jego nazwa nie kończy się na `.txt` ani `.md`. Skoro klasa elementu zależy od systemu, funkcja pyta o rodzaj system plików (`FileSystemEntity.isDirectory`).

```dart
// plik: lib/m1_5/cwiczenie_katalog.dart
import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';

import 'pliki.dart';

/// Zamienia każdy upuszczony katalog na jego pliki .txt i .md (bez
/// podkatalogów), w kolejności nazw. Pliki przechodzą bez zmian.
Future<List<DropItem>> rozwinKatalogi(Iterable<DropItem> elementy) async {
  final wynik = <DropItem>[];
  for (final element in elementy) {
    // macOS przysyła katalog jako DropItemDirectory, Linux jako zwykły
    // DropItemFile, więc o rodzaj pytamy system plików.
    if (!await FileSystemEntity.isDirectory(element.path)) {
      wynik.add(element);
      continue;
    }
    final wpisy = await Directory(element.path).list().toList();
    final sciezki = [
      for (final wpis in wpisy)
        if (wpis is File &&
            rozszerzeniaNotatek.any(wpis.path.toLowerCase().endsWith))
          wpis.path,
    ]..sort();
    wynik.addAll(sciezki.map(DropItemFile.new));
  }
  return wynik;
}
```

`Directory.list()` nie obiecuje żadnej kolejności, dlatego ścieżki są sortowane. W `UpuszczaniePlikow` zmienia się jedna linia: `wczytajUpuszczone(await rozwinKatalogi(szczegoly.files))`. W teście zbuduj katalog tymczasowy z plikami i podkatalogiem i podaj go w obu wariantach, jako `DropItemFile` i `DropItemDirectory`. Czy piaskownica macOS wpuszcza aplikację do plików w upuszczonym katalogu, sprawdź w uruchomionej aplikacji.

</details>

### Ćwiczenie 3: `LongPressDraggable` na liście (Przewidź wynik)

Zamień w `PrzeciaganaPozycja` `Draggable` na `LongPressDraggable` (te same parametry). Co się stanie, gdy wciśniesz przycisk myszy na „Untitled 1” i od razu przesuniesz kursor na „Untitled 3”? A co, gdy przytrzymasz przycisk bez ruchu przez sekundę i dopiero wtedy przesuniesz?

<details>
<summary>Odpowiedź</summary>

Przy szybkim ruchu nic się nie stanie: ani przeciągnięcie, ani wybór notatki. Długie wciśnięcie nie zdążyło minąć (domyślnie `kLongPressTimeout`, 500 ms), a ruch dalej niż próg je anuluje; klik też przegrywa, bo kursor odjechał. Po przytrzymaniu przez sekundę przeciąganie zacznie się normalnie. Dla użytkownika myszy to wygląda jak „przeciąganie czasem nie działa”, dlatego na desktopie zostań przy `Draggable`.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Kiedy / uwagi |
|---|---|---|
| `Draggable<T>(data:, feedback:, childWhenDragging:)` | element do chwycenia | myszą od 1 punktu ruchu, palcem od 18; tylko lewy przycisk |
| `LongPressDraggable<T>` | chwytanie po długim wciśnięciu | telefon; na desktopie nieintuicyjne |
| `dragAnchorStrategy: pointerDragAnchorStrategy` | podgląd przy kursorze | domyślnie podgląd w miejscu oryginału |
| `DragTarget<T>(onWillAcceptWithDetails:, onAcceptWithDetails:, builder:)` | miejsce upuszczenia | `builder` dostaje listę kandydatów |
| `ReorderableListView` | gotowa zmiana kolejności | na desktopie uchwyt `Icons.drag_handle` |
| `ValueKey` na pozycjach | stan wędruje z elementem | zawsze przy zmianie kolejności |
| `desktop_drop` 0.8.4: `DropTarget(onDragEntered:, onDragExited:, onDragDone:)` | pliki z systemu | 0.9 nie zgadza się z `file_selector` (`cross_file` 0.4) |
| `DropTarget(enable:)` | wyłącza cel | każdy cel dostaje zdarzenia w swoim prostokącie, także pod dialogiem |
| `ModalRoute.of(context)?.isCurrent` | czy trasa widgetu jest na wierzchu | przebudowa po otwarciu i zamknięciu dialogu |
| `DropDoneDetails.files` | upuszczone elementy (`DropItem`, czyli `XFile`) | `DropItemDirectory` tylko na macOS; tekst nie zostaje plikiem |
| `DropItem.extraAppleBookmark`, `fromPromise` | zakładka z zakresem bezpieczeństwa, plik z obietnicy (macOS) | do ponownego otwarcia pliku później (moduł 2.1) |
| `XFile.readAsString()` | odczyt pliku | zły UTF-8 przez `dart:io` to `FileSystemException` |
| funkcje zwrotne `DropTarget` w teście | upuszczenie bez systemu | odczyt plików w `tester.runAsync` |
| `super_drag_and_drop` | przeciąganie także na zewnątrz | Rust; prekompilowane biblioteki z GitHuba |

## Podsumowanie

1. Wewnątrz aplikacji przeciąganie robią `Draggable` i `DragTarget`, które porozumiewają się danymi Darta. Podgląd jest w `Overlay`, więc nie wyjdzie poza okno.
2. Myszą przeciąganie zaczyna się po 1 punkcie ruchu, palcem po 18, a klik bez ruchu dalej działa. Na desktopie używaj `Draggable`, nie `LongPressDraggable`. Do samej kolejności w jednej liście wystarczy `ReorderableListView`.
3. Flutter nie przyjmuje przeciągania z systemu ani nie wysyła go na zewnątrz. Pliki z Findera i menedżera plików przyjmuje pakiet `desktop_drop` (Swift i GTK, kanał platformowy). Notatnik używa linii 0.8, bo 0.9 wymaga `cross_file` 0.4, z którym nie zgadza się `file_selector` z modułu 2.1. Przeciąganie na zewnątrz umie `super_drag_and_drop` (Rust).
4. Upuszczone pliki czytaj w `onDragDone` przez `XFile` i obsłuż te, których nie da się przeczytać. Wyłącz `DropTarget`, gdy ekran przykrywa dialog. Na macOS upuszczenie z Findera przetestuj ręcznie.
5. W testach widgetów `DropTarget` z 0.8.4 buduje się bez atrap. Upuszczenie symulujesz, wołając funkcje zwrotne `DropTarget`, a prawdziwe pliki czytasz w `tester.runAsync`.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.4 Mysz i touchpad](04-mysz.md) · **Następny moduł:** [2.1 Pliki](../02-dane/01-pliki.md) · [Spis treści](../../README.md#część-4-flutter-na-desktopie-macos-i-linux)
