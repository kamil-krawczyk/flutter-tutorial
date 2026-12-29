---
id: "2.3"
title: "Zasobnik i okna"
difficulty: "intermediate"
section: "02-dane"
prerequisites:
  - "Dane lokalne"
---

# 2.3 Zasobnik i okna

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Dane lokalne](02-dane-lokalne.md) (sesja, jedna instancja); [Okno](../01-okno/01-okno.md) (`window_manager`, zamykanie z pytaniem)
- **Cele nauki:**
  1. Wiedzieć, jak działa ikona w zasobniku na macOS (`NSStatusItem`) i na Linuksie (StatusNotifierItem przez D-Bus) i czego wymaga od systemu
  2. Dodać ikonę z przetłumaczonym menu i podpowiedzią przez pakiet `tray_manager`, tak żeby resztę kodu dało się testować bez natywnej ikony
  3. Chować okno do zasobnika zamiast kończyć aplikację, zgodnie z zamykaniem z modułu 1.1 oraz sesją i jedną instancją z modułu 2.2
  4. Znać stan wielu okien we Flutterze 3.50, ocenić pakiet z osobnym silnikiem na okno i zrobić drugi widok w jednym oknie

---

Komunikatory, menedżery schowka i klienty synchronizacji działają w tle: zamknięcie okna ich nie kończy, a do aplikacji wraca się przez małą ikonę na pasku menu macOS albo w zasobniku panelu Linuksa. Notatnik z modułu 2.2 już przeżywa ponowne uruchomienie, bo zapisuje sesję. W tym module dostanie taką ikonę: z menu „Pokaż notatnik”, „Nowa notatka” i „Zakończ”, z podpowiedzią o niezapisanych notatkach, a zamknięcie okna schowa je, zamiast kończyć aplikację.

Schowanie okna zamiast zamknięcia to kilka linii kodu, ale zmienia umowę z użytkownikiem: od tej chwili drogą powrotu jest ikona. Na GNOME bez rozszerzenia AppIndicator ikona się nie pokaże, a aplikacja się o tym nie dowie, więc po zamknięciu okna zostaje działający program, którego nie widać.

Druga część modułu odpowiada na pytanie, czy notatka może dostać własne okno. Zobaczysz, co we Flutterze 3.50 jest gotowe, a co nie, ile kosztuje pakiet, który daje każdemu oknu osobny silnik, i jak zrobić drugi widok notatki w jednym oknie, ze wspólnym stanem Riverpoda.

## 1. Zasobnik na macOS i na Linuksie

Flutter nie ma API zasobnika: ani framework, ani embeddery macOS i Linuksa nie znają ikon na pasku. To zadanie dla kodu natywnego, a systemy robią je bardzo różnie.

**macOS.** Ikonę po prawej stronie paska menu tworzy aplikacja przez `NSStatusBar.system.statusItem(withLength:)`. Obiekt `NSStatusItem` należy do procesu aplikacji: działa, dopóki działa proces, i zawsze jest widoczny (o ile pasek ma miejsce). Kliknięcie obsługuje sama aplikacja: pokazuje menu albo robi coś innego.

**Linux.** Tu ikonę rysuje panel pulpitu, a nie aplikacja. Obecny standard to [StatusNotifierItem](https://www.freedesktop.org/wiki/Specifications/StatusNotifierItem/) (SNI) z KDE: aplikacja publikuje na sesyjnej szynie D-Bus obiekt z ikoną, podpowiedzią i menu, a potem zgłasza go usłudze `org.kde.StatusNotifierWatcher`. Panel, który obsługuje SNI, sam rysuje ikonę i menu, które czyta przez D-Bus (interfejs `com.canonical.dbusmenu`). AppIndicator to biblioteka Canonical, która implementuje tę samą specyfikację. KDE Plasma i Xfce obsługują SNI same, GNOME tylko z rozszerzeniem AppIndicator (Ubuntu ma je włączone), o czym uprzedza README pakietu `tray_manager`. Wynika z tego ograniczenie, które wróci w sekcji 3: **aplikacja na Linuksie nie wie na pewno, czy jej ikonę ktoś pokazuje.**

### Wybór pakietu

| Cecha | `tray_manager` 0.9.2 | `system_tray` 2.0.3 |
|---|---|---|
| autorzy, licencja | LeanFlutter (autorzy `window_manager`), MIT | MIT |
| ostatnia wersja | 1 grudnia 2026 | 19 kwietnia 2023 |
| platformy | macOS, Linux, Windows | macOS, Linux, Windows |
| budowa | warstwa nad `nativeapi` 0.6.3, tym samym rdzeniem C++ co `window_manager` z [modułu 1.1](../01-okno/01-okno.md#3-pakiet-window_manager-ocena) | wtyczka z kanałem platformowym |
| Linux | SNI przez D-Bus z GIO; bez `libayatana-appindicator` | — |
| w projekcie `pulpit` | dodaje tylko sam siebie | nie rozwiązuje się z Riverpodem 3 |

`tray_manager` od wersji 0.7 stoi na `nativeapi`, więc w projekcie, który ma już `window_manager` 0.7, nie dokłada żadnej biblioteki natywnej:

```console
$ flutter pub add tray_manager
Resolving dependencies...
Downloading packages...
  cross_file 0.3.5+5 (0.4.1 available)
  dbus 0.7.15 (0.8.1 available)
  desktop_drop 0.8.4 (0.9.2 available)
  material_color_utilities 0.13.0 (0.13.1 available)
  test_api 0.7.14 (0.7.16 available)
+ tray_manager 0.9.2
  vector_math 2.4.3 (2.4.4 available)
Changed 1 dependency!
6 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

Linuksowy kod ikony (`tray_icon_linux.cpp` w `cnativeapi`) zamiast biblioteki AppIndicator rozmawia z D-Bus przez GDBus z GLib, którą GTK i tak ładuje. Do budowania potrzebne są więc tylko nagłówki GTK 3, X11 i Xi, które `window_manager` wymagał już w module 1.1. W zbudowanym bundlu `ldd lib/libcnativeapi.so` pokazuje `libgtk-3.so.0` i `libgio-2.0.so.0`, a żadnej biblioteki `appindicator`. Starsze wydania (`tray_manager` 0.5.x i `nativeapi` przed 0.3.0) wymagały pakietu `libayatana-appindicator3-dev`. Poradniki, które każą go instalować, dotyczą tamtych wersji (zmianę opisuje CHANGELOG `tray_manager`: „`libayatana-appindicator3-dev` is not one of them”).

> **Pułapka:** `flutter pub add system_tray` nie zgłasza błędu, tylko po cichu wybiera wersję 0.1.1 z czerwca 2022 („+ system_tray 0.1.1 (2.0.3 available)”). Dopiero prośba o aktualną wersję pokazuje przyczynę: „Because system_tray >=2.0.0 depends on uuid ^3.0.6 and riverpod >=3.3.2-dev.1 depends on uuid ^4.5.1, system_tray >=2.0.0 is incompatible with riverpod >=3.3.2-dev.1.” Po `flutter pub add` zawsze sprawdź, która wersja się zainstalowała.

## 2. Ikona i jej menu

### Plik ikony

Ikona to plik PNG w zasobach aplikacji: `assets/zasobnik/ikona.png`, 36 × 36 pikseli, czarny rysunek kartki na przezroczystym tle. Dopisz katalog do `pubspec.yaml`:

```diff
   path_provider: ^2.1.7
   riverpod_annotation: ^4.0.8
   shared_preferences: ^2.5.6
+  tray_manager: ^0.9.2
   window_manager: ^0.7.2
 
 dev_dependencies:
 …
 flutter:
   generate: true
   uses-material-design: true
+  assets:
+    - assets/zasobnik/
```

Na macOS ikona ma domyślnie 18 × 18 punktów (`icon_size_ = Size{18, 18}` w `tray_icon_macos.mm`), więc 36 pikseli to rozmiar dla ekranu Retina. Rysunek jest czarny, bo ikona to **szablon** (`isIconTemplate`): macOS bierze z niej tylko kanał przezroczystości i maluje ją kolorem paska menu, białym w trybie ciemnym i czarnym w jasnym. Na Linuksie szablon koloruje sam pakiet: kolorem z ustawienia jasny/ciemny portalu XDG, a bez niego kolorem tekstu z motywu GTK aplikacji (`ReadForeground` w `tray_icon_linux.cpp`). Motyw aplikacji i kolor panelu nie muszą do siebie pasować: jeśli motyw GTK daje biały kolor tekstu, ikona wychodzi biała i na jasnym panelu jest prawie niewidoczna.

### Ikona przez FFI, reszta przez interfejs

Obiekty `TrayIcon`, `Menu` i `MenuItem` z `tray_manager` to uchwyty do obiektów C++ wołanych przez FFI. W teście widgetów taka ikona albo nie zadziała, albo (gorzej) pojawi się na pasku komputera, na którym działa test. Dlatego notatnik widzi ikonę przez mały interfejs z jedną metodą, a obiekt natywny tworzy jeden provider, który testy zastępują atrapą, tak jak `oknoProvider` w module 1.1:

```dart nocheck
/// Pozycja menu ikony w zasobniku.
typedef PozycjaMenu = ({String etykieta, VoidCallback wybierz});

/// Ikona w zasobniku widziana z Darta: podpowiedź i menu (null to kreska).
abstract interface class IkonaZasobnika {
  void ustaw({required String podpowiedz, required List<PozycjaMenu?> menu});
}
```

Provider zwraca `null`, gdy system ikony nie obsługuje. Na macOS `TrayManager.isSupported()` zwraca zawsze `true`, na Linuksie sprawdza tylko, czy da się połączyć z sesyjną szyną D-Bus (`TrayManager::IsSupported` w `tray_manager_linux.cpp` z `cnativeapi`). Obecności panelu, który pokaże ikonę, nie sprawdza. `ImageAsset.fromAsset` szuka pliku tam, gdzie Flutter kładzie zasoby: w `App.framework/Resources/flutter_assets` pakietu `.app` albo w `data/flutter_assets` obok pliku wykonywalnego na Linuksie (`image_asset.dart` w `nativeapi_flutter`). `ContextMenuTrigger.clicked` każe otwierać menu po zwykłym kliknięciu. Na Linuksie decyduje o tym panel, a pakiet tylko mu to podpowiada.

```dart nocheck
  ikona
    ..icon = ImageAsset.fromAsset('assets/zasobnik/ikona.png')
    // Szablon: kolor ikony dobiera macOS do paska, a na Linuksie pakiet
    // do motywu GTK albo ustawień jasny/ciemny.
    ..isIconTemplate = true
    // Kliknięcie ikony otwiera menu (na Linuksie robi to panel).
    ..setContextMenuTrigger(ContextMenuTrigger.clicked)
    ..setVisible(true);
```

> **Pułapka:** na macOS ikona bez żadnego słuchacza nie reaguje na kliknięcia, także gdy ma menu i `ContextMenuTrigger.clicked`. `tray_icon_macos.mm` ustawia akcję przycisku na pasku dopiero w `StartEventListening`, a tę metodę woła pierwszy `addListener` („Event handlers will be set up automatically when first listener is added”). Dlatego provider dodaje słuchacza, który przy okazji obsługuje podwójne kliknięcie: pokazuje okno. Na GNOME z rozszerzeniem AppIndicator to jedyne kliknięcie, które dociera do aplikacji: rozszerzenie samo otwiera menu po pojedynczym kliknięciu, a aplikację woła dopiero przy podwójnym (komentarz przy `"Activate"` w `tray_icon_linux.cpp`).

`_IkonaNatywna` buduje natywne menu od nowa tylko wtedy, gdy zmieniły się etykiety. Podpowiedź ustawia za każdym razem, bo to jedno tanie wywołanie. Każda pozycja dostaje słuchacza, który na `MenuItemClickedEvent` woła funkcję pozycji. Starego menu nie trzeba zwalniać ręcznie: podpięte menu żyje po stronie natywnej, a obiekt Darta zwolni finalizator.

<details><summary>Pełny plik: <code>lib/m2_3/ikona_zasobnika.dart</code> (83 linie)</summary>

```dart
// plik: lib/m2_3/ikona_zasobnika.dart
import 'package:flutter/foundation.dart' show VoidCallback, listEquals;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tray_manager/tray_manager.dart'
    show
        ContextMenuTrigger,
        ImageAsset,
        Menu,
        MenuItem,
        MenuItemClickedEvent,
        MenuItemType,
        TrayIcon,
        TrayIconDoubleClickedEvent,
        TrayManager;

import '../m1_1/okno.dart' show oknoProvider;

part 'ikona_zasobnika.g.dart';

/// Pozycja menu ikony w zasobniku.
typedef PozycjaMenu = ({String etykieta, VoidCallback wybierz});

/// Ikona w zasobniku widziana z Darta: podpowiedź i menu (null to kreska).
abstract interface class IkonaZasobnika {
  void ustaw({required String podpowiedz, required List<PozycjaMenu?> menu});
}

/// Ikona aplikacji w zasobniku albo null, gdy system jej nie obsługuje
/// (Linux bez sesyjnej szyny D-Bus). Testy podstawiają atrapę.
@Riverpod(keepAlive: true)
IkonaZasobnika? ikonaZasobnika(Ref ref) {
  if (!TrayManager.instance.isSupported()) return null;
  final ikona = TrayIcon.create();
  if (ikona == null) return null;
  ikona
    ..icon = ImageAsset.fromAsset('assets/zasobnik/ikona.png')
    // Szablon: kolor ikony dobiera macOS do paska, a na Linuksie pakiet
    // do motywu GTK albo ustawień jasny/ciemny.
    ..isIconTemplate = true
    // Kliknięcie ikony otwiera menu (na Linuksie robi to panel).
    ..setContextMenuTrigger(ContextMenuTrigger.clicked)
    ..setVisible(true);
  // Bez słuchacza macOS nie obsługuje kliknięć ikony. Podwójne kliknięcie
  // (na GNOME: aktywacja ikony) pokazuje okno.
  ikona.addListener((zdarzenie) {
    if (zdarzenie is TrayIconDoubleClickedEvent) {
      ref.read(oknoProvider)?.show();
    }
  });
  ref.onDispose(ikona.dispose);
  return _IkonaNatywna(ikona);
}

class _IkonaNatywna implements IkonaZasobnika {
  _IkonaNatywna(this._ikona);

  final TrayIcon _ikona;

  List<String?> _etykiety = const [];

  @override
  void ustaw({required String podpowiedz, required List<PozycjaMenu?> menu}) {
    _ikona.setTooltip(podpowiedz);
    final etykiety = [for (final pozycja in menu) pozycja?.etykieta];
    if (listEquals(etykiety, _etykiety)) return; // menu bez zmian
    final nowe = Menu.create()!;
    for (final pozycja in menu) {
      if (pozycja == null) {
        nowe.addSeparator();
        continue;
      }
      final element = MenuItem.createWithLabelAndType(
        pozycja.etykieta,
        MenuItemType.normal,
      )!;
      element.addListener((zdarzenie) {
        if (zdarzenie is MenuItemClickedEvent) pozycja.wybierz();
      });
      nowe.addItem(element);
    }
    _ikona.setContextMenu(nowe);
    _etykiety = etykiety;
  }
}
```

</details>

`tray_manager` eksportuje własną klasę `Image` (obraz `nativeapi`), która zderzyłaby się z widgetem `Image` z `material_ui`. Dlatego plik importuje z pakietu tylko potrzebne nazwy (`show`) i nie importuje Materiala wcale.

### Menu i podpowiedź z tłumaczeń

Menu ikony ma tylko polecenia, które mają sens przy schowanym oknie. Opisuje je czysta funkcja, którą łatwo sprawdzić w teście i rozszerzyć (ćwiczenie 1). „Nowa notatka” i „Zakończ Notatnik” używają kluczy z modułu 1.2:

```dart nocheck
List<PozycjaMenu?> menuZasobnika(
  AppLocalizations l10n, {
  required VoidCallback pokaz,
  required VoidCallback nowa,
  required VoidCallback zakoncz,
}) => [
  (etykieta: l10n.zasobnikPokaz, wybierz: pokaz),
  (etykieta: l10n.menuNowa, wybierz: nowa),
  null,
  (etykieta: l10n.menuZakoncz(l10n.tytulAplikacji), wybierz: zakoncz),
];
```

Teksty muszą trafić do ikony na początku, po każdej zmianie języka i po każdej zmianie notatek (podpowiedź liczy niezapisane). Robi to widget `Zasobnik`, który niczego nie rysuje, tylko pilnuje ikony. Zmianę języka łapie `didChangeDependencies`: `context.l10n` szuka `Localizations` w drzewie, więc Flutter wywoła tę metodę ponownie po zmianie języka, jak przy tytule okna w [module 1.1](../01-okno/01-okno.md#5-tytuł-okna-z-tłumaczeń). Zmiany notatek łapie `ref.listenManual` w `initState`: słuchacz zapisany raz, który Riverpod sam usunie razem z widgetem.

```dart nocheck
  @override
  void initState() {
    super.initState();
    ref.listenManual(notatnikProvider, (_, _) => _odswiez());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _odswiez(); // pierwszy raz i po każdej zmianie języka
  }
```

„Zakończ” prosi embedder o zakończenie z możliwością odmowy, tak jak pozycja menu Plik w module 1.2. Ma to znaczenie w sekcji 3.

<details><summary>Pełny plik: <code>lib/m2_3/zasobnik.dart</code> (87 linii)</summary>

```dart
// plik: lib/m2_3/zasobnik.dart
import 'dart:ui' show AppExitType;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart'
    show Window, WindowCloseRequestedEvent;

import '../l10n/app_localizations.dart';
import '../m1_1/okno.dart' show oknoProvider;
import '../m1_2/notatnik.dart';
import '../wspolne/aplikacja.dart';
import 'ikona_zasobnika.dart';

/// Menu ikony: polecenia, które mają sens także przy schowanym oknie.
List<PozycjaMenu?> menuZasobnika(
  AppLocalizations l10n, {
  required VoidCallback pokaz,
  required VoidCallback nowa,
  required VoidCallback zakoncz,
}) => [
  (etykieta: l10n.zasobnikPokaz, wybierz: pokaz),
  (etykieta: l10n.menuNowa, wybierz: nowa),
  null,
  (etykieta: l10n.menuZakoncz(l10n.tytulAplikacji), wybierz: zakoncz),
];

/// Zamknięcie okna (przycisk na ramce, Alt+F4) chowa je do zasobnika.
/// Zakończenie aplikacji (Cmd+Q, menu, wylogowanie) działa jak dotąd.
void chowajPrzyZamknieciu(Window okno) {
  okno.addListener((zdarzenie) {
    if (zdarzenie is WindowCloseRequestedEvent) {
      zdarzenie.request.cancel();
      okno.hide();
    }
  });
}

/// Trzyma ikonę w zasobniku w zgodzie z językiem i stanem notatnika.
class Zasobnik extends ConsumerStatefulWidget {
  const Zasobnik({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<Zasobnik> createState() => _ZasobnikState();
}

class _ZasobnikState extends ConsumerState<Zasobnik> {
  @override
  void initState() {
    super.initState();
    ref.listenManual(notatnikProvider, (_, _) => _odswiez());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _odswiez(); // pierwszy raz i po każdej zmianie języka
  }

  void _odswiez() {
    final ikona = ref.read(ikonaZasobnikaProvider);
    if (ikona == null) return;
    final l10n = context.l10n;
    final notatki = ref.read(notatnikProvider).notatki;
    final niezapisane = notatki.where((n) => n.niezapisana).length;
    ikona.ustaw(
      podpowiedz: l10n.zasobnikPodpowiedz(l10n.tytulAplikacji, niezapisane),
      menu: menuZasobnika(
        l10n,
        pokaz: _pokaz,
        nowa: () {
          ref.read(notatnikProvider.notifier).nowa();
          _pokaz();
        },
        zakoncz: () =>
            ServicesBinding.instance.exitApplication(AppExitType.cancelable),
      ),
    );
  }

  void _pokaz() => ref.read(oknoProvider)?.show();

  @override
  Widget build(BuildContext context) => widget.child;
}
```

</details>

Dopisz do `lib/l10n/app_pl.arb` (polski ma cztery formy liczby: 1, 2–4, 5 i więcej, ułamki):

```json
  "zasobnikPokaz": "Pokaż notatnik",
  "@zasobnikPokaz": {"description": "Menu ikony w zasobniku: pokazuje okno aplikacji i przenosi je na wierzch"},
  "zasobnikPodpowiedz": "{aplikacja}: {liczba, plural, =0{wszystko zapisane} =1{1 niezapisana notatka} few{{liczba} niezapisane notatki} many{{liczba} niezapisanych notatek} other{{liczba} niezapisanej notatki}}",
  "@zasobnikPodpowiedz": {"description": "Podpowiedź ikony w zasobniku: nazwa aplikacji i liczba notatek z niezapisanymi zmianami", "placeholders": {"aplikacja": {"type": "String"}, "liczba": {"type": "int"}}},
  "zasobnikZamknijWidok": "Zamknij drugi widok",
  "@zasobnikZamknijWidok": {"description": "Podpowiedź przycisku, który zamyka panel z drugim widokiem notatki"}
```

I angielskie (`lib/l10n/app_en.arb`):

```json
  "zasobnikPokaz": "Show Notepad",
  "zasobnikPodpowiedz": "{aplikacja}: {liczba, plural, =0{all saved} =1{1 unsaved note} other{{liczba} unsaved notes}}",
  "zasobnikZamknijWidok": "Close second view"
```

`zasobnikZamknijWidok` przyda się w sekcji 4. Uruchom generatory:

```console
$ flutter gen-l10n
$ dart run build_runner build
```

### Ikona na obu systemach

Tak wyglądają podpowiedź i menu ikony na macOS w obu językach:

| Język | Podpowiedź | Menu |
|---|---|---|
| angielski | Notepad: all saved | Show Notepad · New note · — · Quit Notepad |
| polski (Widok › Polski) | Notatnik: 1 niezapisana notatka | Pokaż notatnik · Nowa notatka · — · Zakończ Notatnik |

Przełączenie języka w menu Widok zmienia i podpowiedź, i menu ikony, bez ponownego uruchomienia.

Na zrzucie z Linuksa ikonę pokazuje panel Xfce (wtyczka „Status Tray” z xfce4-panel 4.18). Z lewej podpowiedź po najechaniu myszą, z prawej menu po kliknięciu, przy schowanym oknie notatnika:

![Panel Xfce z białą ikoną kartki: z lewej podpowiedź „Notatnik: 1 niezapisana notatka”, z prawej rozwinięte menu „Pokaż notatnik”, „Nowa notatka”, „Zakończ Notatnik”](img/m2_3_zasobnik_linux.png)

To menu narysował panel, a nie Flutter ani GTK aplikacji. Panel czyta je przez D-Bus i to samo możesz zrobić ty, poleceniem `gdbus`. Nazwa obiektu na szynie zawiera numer procesu:

```console
$ gdbus call --session --dest org.kde.StatusNotifierItem-558-1 --object-path /StatusNotifierItem/Menu --method com.canonical.dbusmenu.GetLayout 0 "@i -1" '["label","enabled","type"]'
(uint32 2, (0, @a{sv} {}, [<(1403138496, {'enabled': <true>, 'visible': <true>, 'label': <'Show Notepad'>}, @av [])>, <(1403138928, {'enabled': <true>, 'visible': <true>, 'label': <'New note'>}, @av [])>, <(1403139360, {'enabled': <true>, 'visible': <true>, 'type': <'separator'>}, @av [])>, <(1403139792, {'enabled': <true>, 'visible': <true>, 'label': <'Quit Notepad'>}, @av [])>]))
```

Kliknięcie w panelu to dla aplikacji wywołanie `com.canonical.dbusmenu.Event` z numerem pozycji i zdarzeniem `clicked`. To samo wywołanie wysłane z `gdbus` uruchamia `wybierz` pozycji w Darcie.

Bez panelu (sama szyna D-Bus, bez usługi `StatusNotifierWatcher`) aplikacja działa dalej, obiekt ikony jest na szynie, a w dzienniku pojawia się jedna linia:

```console
[nativeapi] SNI: no StatusNotifierWatcher found; tray icon may not appear
```

Gdy panel wystartuje później, pakiet powinien zgłosić ikonę sam: obserwuje pojawienie się usługi `StatusNotifierWatcher` na szynie (`OnWatcherAppeared` w `tray_icon_linux.cpp`).

## 3. Chowanie do zasobnika

### Zamknięcie okna to nie zakończenie aplikacji

Po module 1.1 notatnik nie rozróżnia dwóch rzeczy, które użytkownik rozróżnia: zamknięcia okna (przycisk na ramce, Alt+F4) i zakończenia aplikacji (Cmd+Q, Plik › Zakończ, wylogowanie). Obie drogi kończą się wywołaniem `onExitRequested`: na Linuksie przez sygnał `delete-event` okna, na macOS przez `windowShouldClose`, który w module 1.1 zamieniliśmy na `NSApp.terminate`. Z ikoną w zasobniku te drogi mają się rozejść:

```mermaid
flowchart TD
    Z["Zamknięcie okna:<br>przycisk na ramce, Alt+F4"] --> R{"WindowCloseRequestedEvent<br>(window_manager / nativeapi)"}
    R -->|"jest ikona: request.cancel()"| H["okno.hide()<br>aplikacja działa dalej"]
    R -->|"brak ikony: jak w module 1.1"| E
    K["Zakończenie aplikacji:<br>Cmd+Q, Plik › Zakończ,<br>Zakończ w menu ikony, wylogowanie"] --> E["System.requestAppExit"]
    E --> S["onExitRequested:<br>Autozapis zapisuje sesję"]
    S --> X["exit: koniec procesu"]
    H --> P["Pokaż notatnik w menu ikony,<br>Dock (macOS),<br>drugie uruchomienie (Linux)"]
    P --> W["okno znowu widoczne"]
```

Rozdzielenie robi `window_manager`. Jego `Window` zgłasza zdarzenie `WindowCloseRequestedEvent` z obiektem `request`. Wywołanie `request.cancel()` zatrzymuje zamknięcie. Ważne jest to, że zdarzenie przychodzi **przed** mechanizmami z modułu 1.1. Na macOS `cnativeapi` podmienia metody `performClose:` i `__close` okna (tę drugą macOS 26 i nowsze wysyłają po kliknięciu przycisku na ramce, `window_close_macos.mm`). Delegat z `windowShouldClose` dostaje głos dopiero wtedy, gdy Dart zamknięcie przepuści. Na Linuksie pakiet dodaje do sygnału `delete-event` haczyk emisji i na czas pytania blokuje innych odbiorców sygnału, w tym `FlView`:

```cpp zrodlo
  // GLib explicitly forbids stop_emission from an emission hook. Temporarily
  // block only currently unblocked instance handlers, leaving our normal
  // handler first.
```

Zdarzenie przychodzi do Darta asynchronicznie, a natywne zamknięcie czeka na odpowiedź. Funkcja `chowajPrzyZamknieciu` z `zasobnik.dart` anuluje zamknięcie i chowa okno:

```dart nocheck
void chowajPrzyZamknieciu(Window okno) {
  okno.addListener((zdarzenie) {
    if (zdarzenie is WindowCloseRequestedEvent) {
      zdarzenie.request.cancel();
      okno.hide();
    }
  });
}
```

Zakończenie aplikacji idzie dalej starą drogą, przez `onExitRequested`. W tym przykładzie słucha go `Autozapis` z modułu 2.2: zapisuje sesję i zgadza się na wyjście. Gdyby ekran pytał o niezapisane zmiany jak w module 1.1, musiałby najpierw pokazać schowane okno (`okno.show()`), bo dialog w niewidocznym oknie czekałby na odpowiedź, której nikt nie da.

### Notatnik w zasobniku

Przykład to `main` z modułu 2.2 plus trzy rzeczy: ikona, chowanie przy zamknięciu i drugi widok z sekcji 4. Okno chowa się **tylko wtedy, gdy ikona istnieje**. Bez sesyjnej szyny D-Bus provider zwraca `null` i zamknięcie okna kończy aplikację jak dotąd, bo schowanego okna nie dałoby się przywrócić.

```dart
// plik: lib/m2_3/notatnik_w_zasobniku.dart
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m1_1/okno.dart' show oknoProvider;
import '../m1_1/preferencje.dart';
import '../m1_2/notatnik_z_menu.dart';
import '../m1_5/upuszczanie.dart';
import '../m2_1/notatnik_z_plikami.dart';
import '../m2_1/ostatnie.dart';
import '../m2_2/autozapis.dart';
import 'drugi_widok.dart';
import 'ikona_zasobnika.dart';
import 'zasobnik.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {OstatnioOtwierane.klucz},
    ),
  );
  final dane = await getApplicationSupportDirectory();
  final kontener = ProviderContainer(
    overrides: [
      preferencjeProvider.overrideWithValue(preferencje),
      plikSesjiProvider.overrideWithValue(File('${dane.path}/sesja.json')),
    ],
  );
  await przywrocSesje(kontener);
  // Chowaj okno tylko wtedy, gdy jest ikona, z której można je przywrócić.
  final okno = kontener.read(oknoProvider);
  if (okno != null && kontener.read(ikonaZasobnikaProvider) != null) {
    chowajPrzyZamknieciu(okno);
  }
  runApp(
    UncontrolledProviderScope(
      container: kontener,
      child: const AplikacjaNotatnika(
        ekran: Zasobnik(
          child: UpuszczaniePlikow(
            child: ZDrugimWidokiem(child: EkranPlikow()),
          ),
        ),
      ),
    ),
  );
}
```

```console
$ flutter run -d macos -t lib/m2_3/notatnik_w_zasobniku.dart
```

### Pułapka macOS: ostatnie widoczne okno

> **Pułapka:** bez zmiany w runnerze przykład na macOS kończy się po kliknięciu przycisku zamknięcia, choć zdarzenie `WindowCloseRequestedEvent` dociera do Darta i zostaje anulowane. Bez `okno.hide()` okno zostaje, a aplikacja działa. Z `okno.hide()` proces znika, także wtedy, gdy schowanie opóźnić o sekundę. Przyczyną jest `AppDelegate` z szablonu: `applicationShouldTerminateAfterLastWindowClosed` zwraca `true`, a AppKit traktuje schowanie (`orderOut:`) jedynego okna jak zamknięcie ostatniego. Po zmianie na `false` schowane okno czeka na powrót, a aplikacja działa dalej.

Zmiana nie psuje modułu 1.1: tam przycisk zamknięcia kończy aplikację przez `windowShouldClose` i `NSApp.terminate`, a nie przez „ostatnie okno”. Przykład z modułu 2.2 (bez ikony) dalej kończy się po kliknięciu przycisku zamknięcia.

Druga zmiana w `AppDelegate` dotyczy powrotu. Gdy okno jest schowane, kliknięcie ikony w Docku albo ponowne `open pulpit.app` aktywuje działającą aplikację (moduł 2.2), ale okna nie pokazuje: bez poniższej metody okno po `open pulpit.app` zostaje schowane. AppKit pyta wtedy delegata `applicationShouldHandleReopen(_:hasVisibleWindows:)`, a `FlutterAppDelegate` tej metody nie implementuje (nie ma jej w `FlutterAppDelegate.h`), więc dopisujemy ją sami: bez widocznych okien pokaż główne okno Fluttera (`mainFlutterWindow`). Zmień `macos/Runner/AppDelegate.swift`:

```diff
 
 @main
 class AppDelegate: FlutterAppDelegate {
+  // Schowanie jedynego okna do zasobnika (moduł 2.3) nie może kończyć
+  // aplikacji. Przycisk zamknięcia i tak kończy ją przez windowShouldClose
+  // w MainFlutterWindow (moduł 1.1).
   override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
-    return true
+    return false
   }
 
   override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
     return true
   }
+
+  // Kliknięcie ikony w Docku albo ponowne uruchomienie (open) przy oknie
+  // schowanym do zasobnika: pokaż okno.
+  override func applicationShouldHandleReopen(
+    _ sender: NSApplication, hasVisibleWindows flag: Bool
+  ) -> Bool {
+    if !flag {
+      mainFlutterWindow?.makeKeyAndOrderFront(nil)
+    }
+    return true
+  }
 }
```

<details><summary>Pełny plik po zmianach: <code>macos/Runner/AppDelegate.swift</code> (27 linii)</summary>

```swift
// plik: macos/Runner/AppDelegate.swift
import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  // Schowanie jedynego okna do zasobnika (moduł 2.3) nie może kończyć
  // aplikacji. Przycisk zamknięcia i tak kończy ją przez windowShouldClose
  // w MainFlutterWindow (moduł 1.1).
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  // Kliknięcie ikony w Docku albo ponowne uruchomienie (open) przy oknie
  // schowanym do zasobnika: pokaż okno.
  override func applicationShouldHandleReopen(
    _ sender: NSApplication, hasVisibleWindows flag: Bool
  ) -> Bool {
    if !flag {
      mainFlutterWindow?.makeKeyAndOrderFront(nil)
    }
    return true
  }
}
```

</details>

### Linux: jedna instancja przywraca okno

Na Linuksie nic nie trzeba dopisywać. Od [modułu 2.2](02-dane-lokalne.md#5-jedna-instancja-aplikacji) drugie uruchomienie programu wywołuje `activate` w działającej instancji, a ta woła `gtk_window_present` na swoim oknie. Ta funkcja GTK pokazuje także okno schowane, i `window_manager` używa jej w `Window::Show` (`window_linux.cpp`). Sprawdzisz to z terminala: po `wmctrl -c Notepad` okno znika, a proces działa. Kolejne uruchomienie `pulpit` kończy się kodem 0, a okno pierwszej instancji znów jest widoczne.

Na niektórych pulpitach to jedyna droga powrotu. Na GNOME bez rozszerzenia AppIndicator ikona się nie pokaże, a aplikacja tego nie wie (sekcja 1), więc zamknięcie okna je schowa i użytkownik zostanie bez okna i bez ikony. Uruchomienie aplikacji jeszcze raz, z menu programów, przywróci okno tylko dzięki jednej instancji. Bez niej powstałaby druga instancja, a dwie instancje nadpisują sobie sesję (moduł 2.2). Jeśli twoja aplikacja ma działać także na GNOME bez rozszerzenia, daj użytkownikowi ustawienie „Zamykaj zamiast chować” albo nie chowaj okna wcale.

### Sesja przy schowanym oknie

Schowanie okna nie kończy procesu, więc `Autozapis` dalej zapisuje sesję sekundę po każdej zmianie. Zakończenie z menu ikony przechodzi przez `onExitRequested`, także przy schowanym oknie. Na macOS po „Quit Notepad” z menu ikony proces się kończy, a `sesja.json` zawiera wpisany tekst. Polecenie `osascript -e 'tell application id "pl.tutorial.pulpit" to quit'` przy schowanym oknie daje to samo. Na Linuksie po „Quit Notepad” (także wywołanym przez `com.canonical.dbusmenu.Event`) proces się kończy, a plik `~/.local/share/pl.tutorial.pulpit/sesja.json` ma na przykład taką treść:

```console
$ cat ~/.local/share/pl.tutorial.pulpit/sesja.json
{"wersja":2,"wybrana":0,"notatki":[{"numer":1,"tekst":"linux","zapisany":"","sciezka":null,"koniecLinii":"\n"}]}
```

## 4. Wiele okien

### Co ma Flutter 3.50

Flutter od dawna rysuje w wielu widokach naraz: `runApp` to tylko `runWidget` z jednym domyślnym widokiem, a widget `View` wiąże poddrzewo z dowolnym `FlutterView`. Brakuje tworzenia natywnych okien. API do tego jest w `packages/flutter/lib/src/widgets/_window.dart`: `WindowController(size:, title:, …)` tworzy okno, a widget `Window(controller:, child:)` rysuje w nim poddrzewo. Wszystkie okna działają w jednym silniku i jednym isolate'cie, więc mogą dzielić jeden `ProviderScope`.

Tego API nie da się jednak użyć w aplikacji na kanale stable:

- plik nie jest eksportowany przez żadną bibliotekę Fluttera, a każda klasa ma adnotację `@internal`. Komentarz na początku pliku mówi: „Do not import this file in production applications or packages published to pub.dev. Flutter will make breaking changes to this file, even in patch versions.”
- każdy konstruktor rzuca `UnsupportedError`, gdy `isWindowingEnabled` jest `false`. Wartość pochodzi z flag, z którymi narzędzie `flutter` zbudowało aplikację (`foundation/_features.dart`).
- flagę `windowing` włącza `flutter config --enable-windowing`, ale `flutter_tools/lib/src/features.dart` udostępnia ją tylko na kanale `master`:

```dart zrodlo
const windowingFeature = Feature(
  name: 'support for windowing on macOS, Linux, and Windows',
  configSetting: 'enable-windowing',
  environmentOverride: 'FLUTTER_WINDOWING',
  runtimeId: 'windowing',
  master: FeatureChannelSetting(available: true),
);
```

Możesz to sprawdzić testem. Importuje on wewnętrzne pliki Fluttera tylko po to, żeby pokazać ich stan, stąd komentarz `ignore_for_file`:

```dart
// plik: test/m2_3/fakty_test.dart
// Wewnętrzne API Fluttera: tylko po to, żeby sprawdzić jego stan.
// ignore_for_file: implementation_imports, invalid_use_of_internal_member
import 'dart:ui' show Size;

import 'package:flutter/src/foundation/_features.dart';
import 'package:flutter/src/widgets/_window.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('API wielu okien jest we Flutterze 3.50 stable wyłączone', () {
    expect(isWindowingEnabled, isFalse);
    expect(
      () => WindowController(size: const Size(400, 300)),
      throwsA(
        isA<UnsupportedError>().having(
          (e) => e.message,
          'message',
          contains('Windowing APIs are not enabled.'),
        ),
      ),
    );
  });
}
```

Kod okien jest jednak w wersji stable. Biblioteka silnika macOS z Fluttera 3.50.2 eksportuje funkcje, które woła `_window_macos.dart`, np. `InternalFlutter_WindowController_CreateRegularWindow` (widać je w `nm -gU` pliku `FlutterMacOS.framework`). `isWindowingEnabled` to zwykła zmienna, którą aplikacja mogłaby nadpisać przed startem. Pakiet `nativeapi_flutter` opisuje taki sposób w komentarzu `windowing.dart`. Nie rób tego w aplikacji, którą wydajesz: to API zmieni się bez ostrzeżenia, a zespół Fluttera uprzedza, że może to zrobić nawet w wydaniu z poprawkami. Śledź [zgłoszenie #30701](https://github.com/flutter/flutter/issues/30701) i wróć do tematu, gdy API trafi do stable bez `@internal`.

### Pakiet z osobnym silnikiem na okno: `desktop_multi_window`

Pakiety, które dają wiele okien już dziś, robią to inaczej: każde okno dostaje **własny silnik Fluttera**. Najpopularniejszy z nich to `desktop_multi_window`:

| Cecha | `desktop_multi_window` 0.3.1 |
|---|---|
| autorzy, licencja | Mixin Network; plik `LICENSE` to Apache-2.0, a README kończy się „MIT” |
| wersja i data | 0.3.1 z 26 sierpnia 2026 (0.3.0 z października 2025 przepisała API) |
| platformy | macOS, Linux, Windows |
| nowe okno | `FlutterViewController(project:)` na macOS i `fl_view_new(project)` na Linuksie: nowy silnik, nowy isolate, `main()` od początku z argumentami `["multi_window", id, argumenty]` |
| wtyczki w nowym oknie | nie działają, dopóki runner ich nie zarejestruje: README każe dopisać wywołanie zwrotne w `MainFlutterWindow.swift` i `my_application.cc` |
| komunikacja | `WindowMethodChannel`: wiadomości kodowane jak w kanale platformowym, przez kod natywny |
| z `window_manager` | README każe użyć forka `window_manager` z GitHuba (stare API sprzed `nativeapi`) |

Koszt wynika z wiersza „nowe okno”. Każde okno to osobny isolate z własną pamięcią: osobny `ProviderScope`, osobny `Notatnik`, osobne preferencje w pamięci podręcznej. Notatka otwarta w drugim oknie nie zobaczy zmian z pierwszego, dopóki nie wyślesz ich przez `WindowMethodChannel` i nie przyjmiesz po drugiej stronie, a każdy zapis wspólnego pliku (sesji, preferencji) wymaga uzgodnienia, kto pisze. To ten sam problem co dwie instancje aplikacji z modułu 2.2, tylko w jednym procesie. Druga sprawa to pamięć i start: każdy silnik ładuje własny isolate i własny kontekst rysowania. W [module 2.2](02-dane-lokalne.md#5-jedna-instancja-aplikacji) drugi `FlView` w tym samym procesie (z szablonowego `activate`) kończy się pustym oknem i komunikatem „Failed to setup compositor shaders, unable to make OpenGL context current”. Tam był to skutek uboczny szablonu, a `desktop_multi_window` tworzy drugi silnik celowo, ale przypadek pokazuje, że drugi silnik nie jest za darmo.

Ten moduł nie dodaje `desktop_multi_window` do projektu. Ocena opiera się na kodzie źródłowym pakietu i jego README.

### Drugi widok w jednym oknie

Często „drugie okno” ma tylko pokazać coś obok: inną notatkę, podgląd albo listę. Do tego wystarcza jedno okno z dwoma panelami, a stanu nie trzeba synchronizować, bo oba panele czytają te same providery. Notatnik dostaje panel „drugi widok” po prawej stronie, włączany skrótem Cmd+Shift+P na macOS i Ctrl+Shift+P na Linuksie. Pokazuje tekst wybranej notatki tylko do odczytu i zmienia się na żywo, gdy piszesz w edytorze.

Stan panelu to numer notatki albo `null`, gdy panel jest zamknięty:

```dart nocheck
@riverpod
class DrugiWidok extends _$DrugiWidok {
  @override
  int? build() => null;

  void pokaz(int numer) => state = numer;

  void zamknij() => state = null;
}
```

`ZDrugimWidokiem` owija ekran notatnika w `Row` i dodaje panel, gdy jest numer. Skrót obsługuje `CallbackShortcuts`: zdarzenie klawisza, którego nie obsłużył nikt niżej (edytor, `Shortcuts` notatnika), wędruje w górę drzewa i trafia tutaj ([moduł 1.3](../01-okno/03-skroty.md)). `skrot` to funkcja z modułu 1.2, która wybiera Cmd albo Ctrl:

```dart nocheck
    return CallbackShortcuts(
      bindings: {skrot(LogicalKeyboardKey.keyP, shift: true): przelacz},
```

`PodgladNotatki` szuka notatki po numerze, a nie po pozycji na liście, bo pozycja zmienia się po przeciągnięciu (moduł 1.5) i zamknięciu innej notatki. Gdy notatki już nie ma, pokazuje tekst `menuPusto`. Lista rozwijana pozwala wybrać inną notatkę.

```dart nocheck
    final notatki = ref.watch(notatnikProvider).notatki;
    final notatka = notatki.where((n) => n.numer == numer).firstOrNull;
```

<details><summary>Pełny plik: <code>lib/m2_3/drugi_widok.dart</code> (108 linii)</summary>

```dart
// plik: lib/m2_3/drugi_widok.dart
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_2/menu.dart' show skrot;
import '../m1_2/notatnik.dart';
import '../wspolne/aplikacja.dart';

part 'drugi_widok.g.dart';

/// Numer notatki w drugim widoku albo null, gdy widok jest zamknięty.
@riverpod
class DrugiWidok extends _$DrugiWidok {
  @override
  int? build() => null;

  void pokaz(int numer) => state = numer;

  void zamknij() => state = null;
}

/// Okno z drugim widokiem obok [child]: zamiast drugiego okna systemu
/// panel w tym samym oknie, z tym samym stanem Riverpoda.
class ZDrugimWidokiem extends ConsumerWidget {
  const ZDrugimWidokiem({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final numer = ref.watch(drugiWidokProvider);
    void przelacz() {
      final widok = ref.read(drugiWidokProvider.notifier);
      final biezaca = ref.read(notatnikProvider).biezaca;
      if (numer != null) return widok.zamknij();
      if (biezaca != null) widok.pokaz(biezaca.numer);
    }

    return CallbackShortcuts(
      bindings: {skrot(LogicalKeyboardKey.keyP, shift: true): przelacz},
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: child),
          if (numer != null) ...[
            const VerticalDivider(width: 1),
            SizedBox(width: 320, child: PodgladNotatki(numer: numer)),
          ],
        ],
      ),
    );
  }
}

/// Drugi widok: tekst wybranej notatki, na żywo, tylko do odczytu.
class PodgladNotatki extends ConsumerWidget {
  const PodgladNotatki({super.key, required this.numer});

  final int numer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final notatki = ref.watch(notatnikProvider).notatki;
    final notatka = notatki.where((n) => n.numer == numer).firstOrNull;
    final widok = ref.read(drugiWidokProvider.notifier);
    return Material(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SizedBox(width: 16),
              Expanded(
                child: DropdownButton<int>(
                  value: notatka?.numer,
                  isExpanded: true,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final n in notatki)
                      DropdownMenuItem(
                        value: n.numer,
                        child: Text(n.nazwa ?? l10n.menuBezNazwy(n.numer)),
                      ),
                  ],
                  onChanged: (numer) => widok.pokaz(numer!),
                ),
              ),
              IconButton(
                tooltip: l10n.zasobnikZamknijWidok,
                icon: const Icon(Icons.close),
                onPressed: widok.zamknij,
              ),
            ],
          ),
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: SelectableText(notatka?.tekst ?? l10n.menuPusto),
            ),
          ),
        ],
      ),
    );
  }
}
```

</details>

Panel leży poza `Scaffold` notatnika, dlatego sam ma `Material`: bez niego `DropdownButton` i `IconButton` nie mają na czym rysować. Tak wygląda notatnik na macOS: lista „Bez nazwy 1” do zakupów w drugim widoku, a w edytorze druga notatka, która z niej korzysta.

![Okno macOS „Notepad”: z lewej lista notatek Untitled 1 i Untitled 2, w środku edytor z tekstem „Draft: buy milk and bread on the way home”, z prawej drugi widok z listą wyboru „Untitled 1”, przyciskiem zamknięcia i tekstem „Shopping list - milk - bread”](img/m2_3_drugi_widok_macos.png)

Czego drugi widok nie zastąpi: okna na drugim monitorze i okna, które użytkownik układa niezależnie od głównego. Jeśli twoja aplikacja tego potrzebuje, masz dziś do wyboru pakiet z osobnymi silnikami (z kosztem opisanym wyżej) albo czekanie na API Fluttera.

### Testy

Testy nie powinny dotykać natywnej ikony. Podstaw za `ikonaZasobnikaProvider` atrapę, która zapamiętuje ostatnią podpowiedź i menu, i sprawdź etykiety po angielsku i po polsku, formy liczby w podpowiedzi (1, 2–4 i 5 niezapisanych) i „New note” z menu ikony. Atrapa implementuje jedną metodę interfejsu:

```dart nocheck
class AtrapaIkony implements IkonaZasobnika {
  String? podpowiedz;
  List<PozycjaMenu?> menu = const [];

  @override
  void ustaw({required String podpowiedz, required List<PozycjaMenu?> menu}) {
    this.podpowiedz = podpowiedz;
    this.menu = menu;
  }
```

W teście drugiego widoku naciśnij Ctrl+Shift+P (testy widgetów udają domyślnie Androida, więc `skrot` wybiera Ctrl), wpisz tekst w edytorze i sprawdź, że drugi widok go pokazuje. Sprawdź też, że widok zostaje przy swojej notatce po utworzeniu nowej. „Quit” z menu ikony trzeba sprawdzić w uruchomionej aplikacji: `TestWidgetsFlutterBinding` nadpisuje `exitApplication` i odpowiada `cancel`, nie wysyłając niczego do kanału platformy.

## Ćwiczenia

### Ćwiczenie 1: Ostatnie pliki w menu ikony (Zadanie)

Napisz w `lib/m2_3/cwiczenie_ostatnie.dart` funkcję `menuZOstatnimi`, która przyjmuje to samo co `menuZasobnika` i dodatkowo listę `ostatnie` w kształcie z modułu 2.1 (`({String nazwa, VoidCallback otworz})`) oraz `ile` (domyślnie 3). Najwyżej `ile` plików ma stać między „Nowa notatka” a „Zakończ”, oddzielonych kreskami. Przy pustej liście menu ma się nie zmienić.

<details>
<summary>Rozwiązanie referencyjne</summary>

Funkcja nie powtarza pozycji, tylko wstawia pliki w środek menu z `menuZasobnika`:

```dart
// plik: lib/m2_3/cwiczenie_ostatnie.dart
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'ikona_zasobnika.dart';
import 'zasobnik.dart';

/// Menu ikony z najwyżej [ile] ostatnio otwieranymi plikami między
/// „Nowa notatka” a „Zakończ”, oddzielonymi kreskami.
List<PozycjaMenu?> menuZOstatnimi(
  AppLocalizations l10n, {
  required VoidCallback pokaz,
  required VoidCallback nowa,
  required VoidCallback zakoncz,
  required List<({String nazwa, VoidCallback otworz})> ostatnie,
  int ile = 3,
}) {
  final menu = menuZasobnika(l10n, pokaz: pokaz, nowa: nowa, zakoncz: zakoncz);
  if (ostatnie.isEmpty) return menu;
  return [
    ...menu.take(2),
    null,
    for (final plik in ostatnie.take(ile))
      (etykieta: plik.nazwa, wybierz: plik.otworz),
    ...menu.skip(2),
  ];
}
```

Żeby użyć jej w `Zasobnik`, w `_odswiez` zbuduj listę jak w `EkranPlikow` (moduł 2.1): `nazwaPliku(sciezka)` i funkcję, która woła `otworzOstatni` z `plikiNotatnikaProvider`, a potem pokazuje okno. W `initState` dodaj drugi `ref.listenManual(ostatnioOtwieraneProvider, …)`, bo menu zależy teraz też od listy ostatnich. Uwaga na `_IkonaNatywna`: porównuje tylko etykiety, więc dwa pliki `notatki.txt` z różnych katalogów po zamianie miejsc dałyby to samo menu ze starymi funkcjami. Dopisz wtedy katalog do etykiety albo porównuj ścieżki. W testach sprawdź menu bez plików i z czterema plikami.

</details>

### Ćwiczenie 2: GNOME bez rozszerzenia (Przewidź wynik)

Notatnik z tego modułu działa na GNOME bez rozszerzenia AppIndicator. Użytkownik pisze notatkę i klika przycisk zamknięcia okna. Co zobaczy, co stanie się z procesem i sesją, i jak wróci do notatki? Co by się stało, gdyby runner miał jeszcze flagę `G_APPLICATION_NON_UNIQUE` sprzed modułu 2.2?

<details>
<summary>Odpowiedź</summary>

Sesyjna szyna D-Bus jest, więc `isSupported()` zwraca `true`, ikona powstaje, a zamknięcie okna je chowa. Panelu dla ikony nie ma, więc użytkownik nie widzi ani okna, ani ikony. W dzienniku jest tylko „no StatusNotifierWatcher found”. Proces działa, a `Autozapis` zapisał sesję sekundę po ostatniej zmianie. Powrót daje ponowne uruchomienie aplikacji: druga instancja przekazuje `activate` pierwszej, a ta pokazuje schowane okno (`gtk_window_present`). Z `G_APPLICATION_NON_UNIQUE` powstałaby druga, niezależna instancja: wczytałaby tę samą sesję, a potem obie zapisywałyby `sesja.json` na zmianę. Pierwsza dalej wisiałaby w tle bez okna, aż do wylogowania.

</details>

### Ćwiczenie 3: Podgląd w osobnym oknie (Pytanie)

Ktoś z zespołu proponuje zastąpić drugi widok osobnym oknem z `desktop_multi_window`, „żeby podgląd dało się przenieść na drugi monitor”. Co trzeba dopisać, żeby podgląd w nowym oknie zmieniał się na żywo, jak teraz?

<details>
<summary>Odpowiedź</summary>

Nowe okno to nowy silnik i nowy isolate, który uruchamia `main()` od początku, ale z argumentami `multi_window`. Ma własny `ProviderScope` i pusty `Notatnik`. Trzeba więc: w `main` rozpoznać argumenty i uruchomić w nowym oknie inny ekran; w głównym oknie słuchać `notatnikProvider` i wysyłać tekst notatki (albo cały stan) przez `WindowMethodChannel` do okna podglądu; w oknie podglądu przyjąć wiadomość i włożyć ją do własnego providera; obsłużyć zamknięcie okna podglądu i zmianę wybranej notatki. Do tego rejestracja wtyczek dla nowego silnika w `MainFlutterWindow.swift` i `my_application.cc`, jeśli podgląd ma używać choćby `window_manager`. W jednym oknie żadna z tych rzeczy nie jest potrzebna, bo oba panele czytają ten sam provider.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Kiedy / uwagi |
|---|---|---|
| `NSStatusItem` | ikona na pasku menu macOS | należy do procesu; zawsze widoczna |
| StatusNotifierItem (SNI) | ikona w panelu Linuksa przez D-Bus | rysuje panel; GNOME tylko z rozszerzeniem AppIndicator |
| `TrayIcon.create()` (`tray_manager` 0.9) | ikona przez FFI (`nativeapi`) | trzymaj w providerze; w testach atrapa |
| `isIconTemplate = true` | ikona-szablon | macOS: kolor paska; Linux: kolor z motywu GTK albo portalu |
| `setContextMenuTrigger(clicked)` | menu po kliknięciu | na macOS działa dopiero z `addListener` |
| `TrayManager.instance.isSupported()` | czy ikona ma szansę działać | Linux: tylko czy jest szyna D-Bus, nie czy jest panel |
| `WindowCloseRequestedEvent` + `request.cancel()` | zatrzymuje zamknięcie okna | przychodzi przed `windowShouldClose` i `delete-event` |
| `okno.hide()` / `okno.show()` | chowa i pokazuje okno | `show()` na Linuksie to `gtk_window_present` |
| `applicationShouldTerminateAfterLastWindowClosed` | koniec po ostatnim oknie | przy chowaniu do zasobnika: `false` |
| `applicationShouldHandleReopen` | Dock / `open` przy schowanym oknie | pokaż `mainFlutterWindow` |
| `_window.dart`, `WindowController` | wiele okien w jednym silniku | `@internal`, flaga tylko na `master` |
| `desktop_multi_window` | okno = osobny silnik i isolate | brak wspólnego stanu; `WindowMethodChannel` |

## Podsumowanie

1. Flutter nie ma API zasobnika. Na macOS ikonę tworzy aplikacja (`NSStatusItem`), na Linuksie publikuje ją przez D-Bus (StatusNotifierItem), a rysuje panel, jeśli w ogóle jest.
2. `tray_manager` 0.9 stoi na `nativeapi`, jak `window_manager` 0.7, i na Linuksie nie potrzebuje biblioteki AppIndicator. Ikonę trzymaj w jednym providerze, a resztę kodu pisz do interfejsu, który testy zastępują atrapą.
3. Menu i podpowiedź ikony to zwykłe teksty z ARB: widget `Zasobnik` odświeża je po zmianie języka (`didChangeDependencies`) i stanu (`ref.listenManual`).
4. Zamknięcie okna i zakończenie aplikacji to dwie drogi: `WindowCloseRequestedEvent` z `request.cancel()` chowa okno, a zakończenie dalej idzie przez `onExitRequested` i zapisuje sesję. Na macOS trzeba wyłączyć kończenie po ostatnim oknie i obsłużyć `applicationShouldHandleReopen`. Na Linuksie okno przywraca jedna instancja z modułu 2.2.
5. API wielu okien we Flutterze 3.50 istnieje, ale jest `@internal` i włączane tylko na `master`. Pakiety takie jak `desktop_multi_window` dają każdemu oknu osobny silnik, więc stan trzeba synchronizować wiadomościami. Drugi widok w jednym oknie korzysta ze wspólnego stanu bez dodatkowego kodu.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.2 Dane lokalne](02-dane-lokalne.md) · **Następny moduł:** [3.1 Kanały platformowe](../03-natywne/01-kanaly.md) · [Spis treści](../../README.md#część-4-flutter-na-desktopie-macos-i-linux)
