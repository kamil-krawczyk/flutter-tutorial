---
id: "5.1"
title: "Projekt: tablica na pulpicie"
difficulty: "advanced"
section: "05-projekt"
prerequisites:
  - "Menu"
  - "Skróty klawiszowe"
  - "Przeciągnij i upuść"
  - "Zasobnik i okna"
  - "Ciągła integracja"
---

# 5.1 Projekt: tablica na pulpicie

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** cała ta część, a zwłaszcza [Okno](../01-okno/01-okno.md), [Menu](../01-okno/02-menu.md), [Skróty klawiszowe](../01-okno/03-skroty.md), [Przeciągnij i upuść](../01-okno/05-przeciagnij.md), [Zasobnik i okna](../02-dane/03-zasobnik-okna.md) i [Dystrybucja na Linuksie](../04-dystrybucja/02-linux.md); klient tablicy po [module 3.1 części 3](../../03-jezyki-i-motywy/03-projekt/01-ustawienia-tablicy.md), zbudowany w [module 4.1 części 2](../../02-riverpod/04-projekt/01-klient-tablicy.md). Gdy nie masz projektu części 3, zacznij od [`tablica-po-czesci-3`](../../aplikacje-wzorcowe/README.md#aplikacja-tablica).
- **Cele nauki:**
  1. Dodać do istniejącej aplikacji wersję desktopową z osobnym punktem wejścia, tak żeby wersja webowa i jej testy zostały bez zmian
  2. Zbudować menu i skróty, które wiedzą, jaki ekran jest otwarty, choć stoją nad `Navigator`em
  3. Zapamiętać położenie, rozmiar i maksymalizację okna i rozwiązać konflikt z przywracaniem stanu AppKit
  4. Pokazać w zasobniku liczbę zadań na dziś, liczoną zapytaniem do lokalnej bazy, i chować okno zamiast kończyć aplikację
  5. Wysyłać pliki przeciągnięte na zadanie jako jego załączniki i zamienić odpowiedzi `413` i `415` serwera na zrozumiałe komunikaty
  6. Spakować tablicę do `.dmg` i `.deb` skryptami z działu 4

---

Klient tablicy z części 2 działa na macOS i na Linuksie, ale wygląda tam jak strona w oknie: nie ma menu ani skrótów, okno przy każdym starcie ma ten sam rozmiar i to samo położenie, a zamknięcie okna kończy aplikację. Serwer tablicy przyjmuje załączniki do zadań, a klient nie ma jak ich wysłać.

W tym module zrobisz z tablicy aplikację desktopową. Dostanie menu z poleceniami i skrótami, zapamięta stan okna, pokaże w zasobniku liczbę zadań na dziś i przyjmie pliki przeciągnięte z menedżera plików jako załączniki otwartego zadania. Na końcu spakujesz ją tak samo jak notatnik z działu 4. Każda część ma **specyfikację** (co ma działać), **wskazówki** (który moduł się przyda i na co uważać) i **rozwiązanie referencyjne** w rozwijanym bloku, z testami. Spróbuj najpierw bez niego. Tak wygląda zadanie tuż po upuszczeniu na nie zdjęcia:

![Okno „Tablica zadań” na Linuksie: pod paskiem tytułu menu „Tablica zadań” i „Zadania”, niżej projekt „Praca” z zadaniem „Raport roczny” na liście i jego szczegółami po prawej: termin poniedziałek 21 grudnia 2026, sekcja „Załączniki” z plikiem „2b9eefb4-zdjecie.png” o rozmiarze 1 KB; na dole komunikat „Dołączono 1 plik”](img/m5_1_zalacznik.png)

## 1. Jak pracować z tym modułem

Punktem wyjścia jest projekt `tablica` w przestrzeni roboczej `taskboard` po module 3.1 części 3 (170 testów, w tym goldeny). Rozwiązania referencyjne pokazują nowe pliki w całości, a zmienione pliki jako diff. Kolejność sekcji jest kolejnością pracy.

Rozwiązanie korzysta z kodu z tej części w najprostszej postaci, która wystarcza tablicy:

- **Okno** — `window_manager` i zapis geometrii w preferencjach ([1.1](../01-okno/01-okno.md#8-położenie-i-rozmiar-między-uruchomieniami)), z maksymalizacją z ćwiczenia tamtego modułu.
- **Menu i skróty** — `PlatformMenuBar` na macOS, `MenuBar` w oknie na Linuksie i wspólna lista poleceń ([1.2](../01-okno/02-menu.md)), skróty przez `CallbackShortcuts` ([1.3](../01-okno/03-skroty.md)).
- **Zasobnik** — `tray_manager` za interfejsem, który testy podmieniają atrapą, i chowanie okna przy zamknięciu ([2.3](../02-dane/03-zasobnik-okna.md)); jedna instancja na Linuksie ([2.2](../02-dane/02-dane-lokalne.md#5-jedna-instancja-aplikacji)).
- **Upuszczanie** — `desktop_drop` 0.8.4 ([1.5](../01-okno/05-przeciagnij.md)). Bez przeciągania z aplikacji na zewnątrz i bez list przeciąganych wewnątrz okna.
- **Paczki** — skrypty z [4.1](../04-dystrybucja/01-macos.md) i [4.2](../04-dystrybucja/02-linux.md) z innym punktem wejścia i inną nazwą.

Nowe i zmienione pliki:

```
tablica/
├── pubspec.yaml               desktop_drop, tray_manager, window_manager, zasób ikony
├── assets/zasobnik/ikona.png  ikona-szablon 36 × 36 (z modułu 2.3)
├── lib/
│   ├── main.dart              kontenerAplikacji() wspólny dla obu punktów wejścia
│   ├── main_pulpit.dart       punkt wejścia aplikacji desktopowej (nowy)
│   ├── pulpit/                okno, polecenia, zasobnik, upuszczanie, rama (nowe)
│   ├── dane/baza.dart         obserwujDoZrobienia
│   ├── l10n/                  13 kluczy pulpit… w trzech językach
│   └── ui/                    aplikacja (rama), zadania/zalaczniki (nowy), szczegoly_zadania
├── macos/Runner/              AppDelegate.swift, MainFlutterWindow.swift
├── linux/runner/my_application.cc, linux/paczka/pl.tutorial.tablica.desktop (nowy)
├── tool/                      paczka_macos.sh, paczka_deb.sh (nowe)
└── test/pulpit/               okno, polecenia, zasobnik, upuszczanie (nowe)
```

Do pracy potrzebujesz serwera do ćwiczeń z [modułu 2.1 Riverpoda](../../02-riverpod/02-aplikacja/01-warstwy.md) i konta Ali z projektami „Dom” i „Praca”, założonych klientem wiersza poleceń jak w [module 2.2 Riverpoda](../../02-riverpod/02-aplikacja/02-klient-rest.md). Zadania z terminem na dziś albo wcześniejszym pokaże ikona w zasobniku, więc nadaj kilku z nich taki termin. Aplikację desktopową uruchamiasz z nowego punktu wejścia:

```console
$ flutter run -d macos -t lib/main_pulpit.dart
```

Na Linuksie zamiast `macos` jest `linux`. Zrzuty w tym module pochodzą z kontenera Debiana z menedżerem okien openbox i panelem Xfce, tego samego co w module 2.3.

> **Jak czytać kod.** W diffach linia z `-` znika, a linia z `+` dochodzi. Linie bez znaku to kontekst, a ` …` oznacza pominięty fragment pliku.

## 2. Punkt wejścia i rama desktopowa

### Specyfikacja

- `flutter run -t lib/main_pulpit.dart` uruchamia wersję desktopową. `lib/main.dart` dalej służy wersji webowej i nie importuje pakietów desktopowych; `flutter build web` działa jak przed modułem.
- Wersja desktopowa owija wszystkie ekrany jedną ramą: menu, skróty, upuszczanie plików, tytuł okna i ikona w zasobniku. Testy z poprzednich części budują aplikację bez ramy i przechodzą bez zmian.
- Wszystkie nowe teksty są w trzech językach, z opisami dla tłumacza.

### Wskazówki

- Oba punkty wejścia potrzebują tego samego kontenera z wczytanymi ustawieniami ([moduł 2.7 Riverpoda](../../02-riverpod/02-aplikacja/07-ustawienia.md#4-bez-mignięcia-przy-starcie)). Wydziel jego tworzenie do funkcji.
- `MaterialApp.router` ma parametr `builder`: widget wokół `Navigator`a. Pod nim są już `Localizations`, motyw i `ScaffoldMessenger`, więc rama może korzystać z tłumaczeń i pokazywać komunikaty.
- Okno i ikona w zasobniku istnieją przed `runApp`: okno przygotuj w `main`, a w ramie aktualizuj tylko to, co zależy od języka i danych.

<details><summary>Rozwiązanie referencyjne: punkt wejścia i rama</summary>

Do zależności dochodzą trzy pakiety desktopowe, a do zasobów ikona z modułu 2.3 (`assets/zasobnik/` w sekcji `flutter` pliku `pubspec.yaml`). `desktop_drop` w wersji 0.8.4, tej samej co w module 1.5:

```console
$ flutter pub add desktop_drop:^0.8.4 tray_manager:^0.9.2 window_manager:^0.7.2
```

W `lib/main.dart` tworzenie kontenera trafia do funkcji `kontenerAplikacji`:

```diff
   // Wtyczki przed runApp potrzebują połączenia z silnikiem Fluttera,
   // które inaczej utworzyłby dopiero runApp.
   WidgetsFlutterBinding.ensureInitialized();
+  runApp(
+    UncontrolledProviderScope(
+      container: await kontenerAplikacji(),
+      child: const AplikacjaTablicy(),
+    ),
+  );
+}
+
+/// Kontener providerów z wczytanymi ustawieniami. Wspólny dla aplikacji
+/// webowej i desktopowej (lib/main_pulpit.dart).
+Future<ProviderContainer> kontenerAplikacji() async {
   final kontener = ProviderContainer(retry: bezPonawiania);
   // Język, motyw i wygląd wczytane przed pierwszą klatką: aplikacja
   // nie mignie domyślnym wyglądem. Błąd odczytu nie blokuje startu.
 …
   } on Exception catch (blad) {
     debugPrint('Ustawienia: $blad');
   }
-  runApp(
-    UncontrolledProviderScope(
-      container: kontener,
-      child: const AplikacjaTablicy(),
-    ),
-  );
+  return kontener;
 }
```

`AplikacjaTablicy` dostaje opcjonalną ramę i przekazuje ją do `builder`. Bez ramy, czyli w wersji webowej i w dotychczasowych testach, nic się nie zmienia:

```diff
 
 /// Korzeń aplikacji: motywy, języki i router.
 class AplikacjaTablicy extends ConsumerWidget {
-  const AplikacjaTablicy({super.key, this.delegaty = delegatyTekstow});
+  const AplikacjaTablicy({
+    super.key,
+    this.delegaty = delegatyTekstow,
+    this.rama,
+  });
 
   /// Tłumaczenia; testy podstawiają tu pseudolokalizację.
   final List<LocalizationsDelegate<Object?>> delegaty;
+
+  /// Rama wokół ekranów (MaterialApp.builder); desktop dokłada w niej
+  /// menu, skróty i zasobnik (lib/pulpit/rama.dart).
+  final TransitionBuilder? rama;
 
   @override
   Widget build(BuildContext context, WidgetRef ref) {
 …
       data: zUstawieniami(MediaQuery.of(context), wyglad),
       child: MaterialApp.router(
         routerConfig: ref.watch(routerProvider),
+        builder: rama,
         onGenerateTitle: (context) => context.l10n.tytulAplikacji,
         theme: motywy.jasny,
         darkTheme: motywy.ciemny,
```

Punkt wejścia desktopu przygotowuje okno (sekcja 3) i chowanie do zasobnika (sekcja 5), a potem uruchamia aplikację z ramą:

```dart
// plik: lib/main_pulpit.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'dane/preferencje.dart';
import 'main.dart' show kontenerAplikacji;
import 'pulpit/okno.dart';
import 'pulpit/rama.dart';
import 'pulpit/zasobnik.dart';
import 'ui/aplikacja.dart';

/// Tablica jako aplikacja desktopowa: flutter run -d macos -t lib/main_pulpit.dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final kontener = await kontenerAplikacji();
  final okno = kontener.read(oknoProvider);
  if (okno != null) {
    await przygotujOkno(okno, kontener.read(preferencjeProvider));
    // Chowaj okno tylko wtedy, gdy jest ikona, z której można je przywrócić.
    if (kontener.read(ikonaZasobnikaProvider) != null) {
      chowajPrzyZamknieciu(okno);
    }
  }
  runApp(
    UncontrolledProviderScope(
      container: kontener,
      child: const AplikacjaTablicy(rama: ramaPulpitu),
    ),
  );
}
```

Rama to cztery warstwy wokół ekranów. Kolejność ma znaczenie: menu i skróty są nad upuszczaniem, bo dialog nowego zadania otwiera się w `Navigator`ze, a nie w ramie:

```dart nocheck
Widget ramaPulpitu(BuildContext context, Widget? child) => RamaPulpitu(
  child: MenuTablicy(child: UpuszczanieZalacznikow(child: child!)),
);
```

Pełny plik `lib/pulpit/rama.dart` jest w sekcji 5. Nowe teksty dostają przedrostek `pulpit` i w opisie numer modułu. W szablonie `app_pl.arb`:

```json
  "pulpitMenuZadania": "Zadania",
  "@pulpitMenuZadania": {"description": "Menu poleceń zadań: na pasku menu macOS albo w pasku menu okna na Linuksie (desktop 5.1)"},
  "pulpitMenuOkno": "Okno",
  "@pulpitMenuOkno": {"description": "Menu okna na pasku menu macOS: minimalizacja, powiększenie, pełny ekran (desktop 5.1)"},
  "pulpitOProgramie": "O programie {nazwa}",
  "@pulpitOProgramie": {"description": "Pozycja menu otwierająca okno z nazwą i wersją aplikacji (desktop 5.1)", "placeholders": {"nazwa": {"type": "String"}}},
  "pulpitZakoncz": "Zakończ {nazwa}",
  "@pulpitZakoncz": {"description": "Pozycja menu i menu ikony w zasobniku kończąca aplikację (desktop 5.1)", "placeholders": {"nazwa": {"type": "String"}}},
  "pulpitPokaz": "Pokaż okno",
  "@pulpitPokaz": {"description": "Pozycja menu ikony w zasobniku pokazująca schowane okno (desktop 5.1)"},
  "pulpitNaDzis": "{nazwa}: {n, plural, =0{nic na dziś} one{1 zadanie na dziś} few{{n} zadania na dziś} many{{n} zadań na dziś} other{{n} zadania na dziś}}",
  "@pulpitNaDzis": {"description": "Podpowiedź ikony w zasobniku: nazwa aplikacji i liczba niezrobionych zadań z terminem dziś lub wcześniejszym (desktop 5.1)", "placeholders": {"nazwa": {"type": "String"}, "n": {"type": "int"}}},
  "pulpitUpusc": "Upuść plik, aby dołączyć go do zadania",
  "@pulpitUpusc": {"description": "Napis na oknie, gdy użytkownik przeciąga nad nim plik z menedżera plików (desktop 5.1)"},
  "pulpitDolaczono": "{n, plural, =0{Nie dołączono żadnego pliku} one{Dołączono 1 plik} few{Dołączono {n} pliki} many{Dołączono {n} plików} other{Dołączono {n} pliku}}",
  "@pulpitDolaczono": {"description": "Komunikat po wysłaniu upuszczonych plików jako załączników zadania (desktop 5.1)", "placeholders": {"n": {"type": "int"}}},
  "pulpitNiewyslane": "To zadanie nie dotarło jeszcze na serwer. Dołącz plik po synchronizacji.",
  "@pulpitNiewyslane": {"description": "Upuszczono plik na zadanie dodane bez sieci, którego serwer jeszcze nie zna (desktop 5.1)"},
  "pulpitZlyTyp": "Serwer przyjmuje tylko obrazy (PNG, JPEG, GIF, WebP) i pliki PDF",
  "@pulpitZlyTyp": {"description": "Serwer odrzucił typ upuszczonego pliku (415, desktop 5.1)"},
  "pulpitZaDuzy": "Plik jest za duży: serwer przyjmuje do 10 MB",
  "@pulpitZaDuzy": {"description": "Upuszczony plik przekracza limit serwera (413, desktop 5.1)"},
  "pulpitZalaczniki": "Załączniki",
  "@pulpitZalaczniki": {"description": "Nagłówek listy załączników w szczegółach zadania (desktop 5.1)"},
  "pulpitRozmiar": "{kb} KB",
  "@pulpitRozmiar": {"description": "Rozmiar załącznika w kilobajtach, pod jego nazwą (desktop 5.1)", "placeholders": {"kb": {"type": "int"}}}
```

W `app_en.arb`:

```json
  "pulpitMenuZadania": "Tasks",
  "pulpitMenuOkno": "Window",
  "pulpitOProgramie": "About {nazwa}",
  "pulpitZakoncz": "Quit {nazwa}",
  "pulpitPokaz": "Show window",
  "pulpitNaDzis": "{nazwa}: {n, plural, =0{nothing due today} one{1 task due today} other{{n} tasks due today}}",
  "pulpitUpusc": "Drop a file to attach it to the task",
  "pulpitDolaczono": "{n, plural, =0{No files attached} one{1 file attached} other{{n} files attached}}",
  "pulpitNiewyslane": "This task has not reached the server yet. Attach the file after syncing.",
  "pulpitZlyTyp": "The server accepts only images (PNG, JPEG, GIF, WebP) and PDF files",
  "pulpitZaDuzy": "The file is too large: the server accepts up to 10 MB",
  "pulpitZalaczniki": "Attachments",
  "pulpitRozmiar": "{kb} KB"
```

Plik `app_ar.arb` ma te same klucze, z sześcioma formami liczby mnogiej w `pulpitNaDzis` i `pulpitDolaczono`. Po zmianie plików ARB uruchom generator i kontrole z części 3:

```console
$ flutter gen-l10n
$ dart run tool/generuj_pseudo.dart
$ dart run tool/sprawdz_arb.dart
Pliki ARB: 3, klucze w szablonie: 106, uwagi: 0
```

</details>

## 3. Okno: rozmiar, położenie i maksymalizacja

### Specyfikacja

- Okno nie daje się zmniejszyć poniżej 640 × 480 punktów (z ramką).
- Przy starcie okno wraca do położenia i rozmiaru obszaru treści z poprzedniego uruchomienia. Było zmaksymalizowane — znowu jest, a zdjęcie maksymalizacji przywraca rozmiar sprzed niej.
- Pełny ekran i minimalizacja nie nadpisują zapisanego stanu. Zapis uszkodzony albo z modułu 1.1 (cztery liczby) daje start jak bez zapisu.
- Tytuł okna to przetłumaczona nazwa aplikacji, zmieniana razem z językiem.

### Wskazówki

- Kod z [sekcji 8 modułu 1.1](../01-okno/01-okno.md#8-położenie-i-rozmiar-między-uruchomieniami) zapisywał tylko geometrię. Maksymalizację dodaje odpowiedź do jego ćwiczenia: geometrię sprzed maksymalizacji i stan maksymalizacji zapisuj osobno.
- Zapis to lista pięciu napisów pod jednym kluczem. Inny klucz niż w notatniku nie jest potrzebny, bo to inna aplikacja z innym plikiem preferencji, ale odczyt musi odrzucić zapis o złej długości.
- Na Linuksie o położeniu decyduje menedżer okien: rozmiar wróci, położenie nie musi (moduł 1.1).
- Na macOS obok aplikacji okno przywraca także AppKit. Sprawdź, co wygra.

<details><summary>Rozwiązanie referencyjne: okno</summary>

Provider `oknoProvider` daje natywne okno, a w testach `null`. `przygotujOkno` ustawia najmniejszy rozmiar, przywraca zapis i słucha zdarzeń okna. Zapis idzie pół sekundy po ostatnim zdarzeniu, bo przeciąganie okna to dziesiątki zdarzeń, a przejście w pełny ekran to kilka kroków (moduł 1.1):

<details><summary>Pełny plik: <code>lib/pulpit/okno.dart</code> (90 linii)</summary>

```dart
// plik: lib/pulpit/okno.dart
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

part 'okno.g.dart';

/// Natywne okno aplikacji albo null (w testach okna nie ma).
@Riverpod(keepAlive: true)
Window? okno(Ref ref) => WindowManager.instance.getCurrent();

/// Najmniejsze okno (z ramką), w którym ekrany tablicy jeszcze się mieszczą.
const najmniejszeOkno = Size(640, 480);

/// Ile czekać po ostatnim ruchu okna, zanim zapiszemy jego stan.
const zwlokaZapisu = Duration(milliseconds: 500);

/// Stan okna między uruchomieniami: obszar treści sprzed maksymalizacji
/// i to, czy okno było zmaksymalizowane.
typedef StanOkna = ({Rect obszar, bool zmaksymalizowane});

const kluczStanuOkna = 'pulpit.okno';

/// Zapis w preferencjach: x, y, szerokość, wysokość i 1 albo 0.
List<String> doZapisu(StanOkna stan) => [
  for (final liczba in [
    stan.obszar.left,
    stan.obszar.top,
    stan.obszar.width,
    stan.obszar.height,
  ])
    '$liczba',
  stan.zmaksymalizowane ? '1' : '0',
];

/// Odczyt zapisu z [doZapisu]; null, gdy zapisu nie ma albo jest uszkodzony.
StanOkna? zZapisu(List<String>? zapis) {
  final liczby = zapis?.map(double.tryParse).toList();
  if (liczby == null || liczby.length != 5 || liczby.contains(null)) {
    return null;
  }
  final [x, y, szerokosc, wysokosc, maks] = liczby.cast<double>();
  if (szerokosc <= 0 || wysokosc <= 0) return null;
  return (
    obszar: Rect.fromLTWH(x, y, szerokosc, wysokosc),
    zmaksymalizowane: maks == 1,
  );
}

/// Przywraca stan okna z poprzedniego uruchomienia i zapisuje każdą zmianę.
Future<void> przygotujOkno(
  Window okno,
  SharedPreferencesAsync preferencje,
) async {
  okno.minimumSize = najmniejszeOkno.toNative();
  final zapisany = zZapisu(await preferencje.getStringList(kluczStanuOkna));
  var obszar = zapisany?.obszar;
  if (zapisany != null) {
    okno.contentBounds = zapisany.obszar.toNative();
    if (zapisany.zmaksymalizowane) okno.maximize();
  }
  Timer? zapis;
  okno.addListener((zdarzenie) {
    if (zdarzenie is! WindowMovedEvent &&
        zdarzenie is! WindowResizedEvent &&
        zdarzenie is! WindowMaximizedEvent &&
        zdarzenie is! WindowRestoredEvent) {
      return;
    }
    // Zapis po chwili spokoju: przeciąganie okna to dziesiątki zdarzeń.
    zapis?.cancel();
    zapis = Timer(zwlokaZapisu, () {
      if (okno.isFullScreen || okno.isMinimized) return;
      final zmaksymalizowane = okno.isMaximized;
      // Obszar zmaksymalizowanego okna to cały ekran; zostaje poprzedni,
      // do którego wróci okno po zdjęciu maksymalizacji.
      if (!zmaksymalizowane) obszar = okno.contentBounds.toRect();
      if (obszar case final obszar?) {
        unawaited(
          preferencje.setStringList(
            kluczStanuOkna,
            doZapisu((obszar: obszar, zmaksymalizowane: zmaksymalizowane)),
          ),
        );
      }
    });
  });
}
```

</details>

Test sprawdza zapis i odczyt, także zapis z modułu 1.1:

```dart nocheck
    // Zapis z desktop 1.1 (cztery liczby) albo cudzy: start jak bez zapisu.
    expect(zZapisu(['0', '0', '800', '600']), isNull);
```

Tytuł okna ustawia rama w sekcji 5, razem z ikoną w zasobniku, bo oba zależą od języka.

Na Linuksie zmaksymalizowane okno po ponownym starcie jest znowu zmaksymalizowane (`_NET_WM_STATE_MAXIMIZED_VERT`, `_NET_WM_STATE_MAXIMIZED_HORZ`), a po zdjęciu maksymalizacji wraca do zapisanych 1000 × 650. Położenie, tak jak w module 1.1, wybrał openbox.

> **Pułapka:** na macOS sam zapis geometrii w Darcie tu nie wystarcza: w preferencjach leży punkt (200, 150), a okno otwiera się na środku ekranu. Przyczynę widać po nadpisaniu `setFrame` w `MainFlutterWindow` z wypisaniem stosu wywołań: Dart ustawia zapisaną ramkę, a 60–100 ms później AppKit ustawia ją znowu, z `-[NSWindow restoreStateWithCoder:]` wywołanego przez `NSPersistentUIRestorer`. To przywracanie stanu okien, które AppKit robi sam dla okien z `isRestorable` równym `true` (tak jest domyślnie), z własnego zapisu z poprzedniego zamknięcia. Dwa mechanizmy przywracania nadpisują się nawzajem, więc aplikacja wyłącza systemowy. (W notatniku z modułu 1.1, który ma inny `MainFlutterWindow` i zamyka się inaczej, ten problem nie występuje.)

```swift
// plik: macos/Runner/MainFlutterWindow.swift
import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    // Położenie i rozmiar okna przywraca aplikacja (lib/pulpit/okno.dart).
    // Przywracanie stanu AppKit robiłoby to samo później i nadpisało jej
    // geometrię zapisaną przy poprzednim zamknięciu okna.
    self.isRestorable = false

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
```

Po tej zmianie okno z zapisem (200, 150, 1000 × 700) otwiera się w punkcie (200, 118) z ramką 1000 × 732: obszar treści wraca bez zmian, a ramka jest o pasek tytułu wyższa. Zapis ze stanem zmaksymalizowanym otwiera okno na całym obszarze roboczym ekranu.

</details>

## 4. Menu i skróty

### Specyfikacja

- Menu „Zadania” ma polecenia „Nowe zadanie” (Cmd+N na macOS, Ctrl+N na Linuksie), „Synchronizuj” (Cmd/Ctrl+R) i „Projekty”. Menu aplikacji ma „O programie”, „Ustawienia” (Cmd/Ctrl+,), „Wyloguj się” i „Zakończ” (Cmd/Ctrl+Q). Na macOS menu jest na pasku systemu, z systemowym „Ukryj” i menu „Okno”; na Linuksie w oknie, nad ekranami.
- Polecenie, które w bieżącym ekranie nie ma sensu, jest wyłączone w menu, a jego skrót nic nie robi: nowe zadanie i synchronizacja tylko w projekcie, nowe zadanie tylko z prawem edycji, ustawienia nie na ekranie ustawień.
- „Nowe zadanie” pyta o tytuł w dialogu i dodaje zadanie tak jak pole na liście zadań.
- Skróty działają na każdym ekranie.

### Wskazówki

- Menu stoi nad `Navigator`em, więc nie zna bieżącego ekranu z drzewa widgetów. Zna go router: `routerDelegate.currentConfiguration` i powiadomienia `routerDelegate`. Zrób z tego provider.
- Ekran dodany przez `push` (ustawienia) nie zmienia `currentConfiguration.uri`: to nadal adres ekranu pod spodem. Ostatnie dopasowanie listy to wtedy `ImperativeRouteMatch` z własną listą dopasowań.
- Dialogi potrzebują kontekstu pod `Navigator`em: `navigatorKey.currentContext` routera.
- `MenuBar` otwiera podmenu w `Overlay`. W ramie nie ma `Overlay`, bo `Navigator` ma swój pod ramą.
- Lista poleceń z modułu 1.2 wystarcza na oba menu i na skróty. Dialog nowego zadania nie musi być nowy: `DialogTytulu` ze szczegółów zadania wymaga tylko innego nagłówka i przycisku.

<details><summary>Rozwiązanie referencyjne: menu i skróty</summary>

`AdresEkranuProvider` trzyma adres ekranu na wierzchu. Polecenie jest rekordem z etykietą, skrótem i akcją; akcja `null` wyłącza pozycję menu, a skrót bez akcji nie trafia do `CallbackShortcuts`. Na macOS pozycje menu dostają te same skróty, ale klawisz najpierw dostaje Flutter (moduł 1.3), więc skrót z `CallbackShortcuts` działa w obu systemach tak samo:

<details><summary>Pełny plik: <code>lib/pulpit/polecenia.dart</code> (253 linie)</summary>

```dart
// plik: lib/pulpit/polecenia.dart
import 'dart:ui' show AppExitType;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../dane/konfiguracja.dart';
import '../domena/model.dart';
import '../sesja/sesja.dart';
import '../ui/nawigacja/trasy.dart';
import '../ui/projekty/ekran_projektow.dart' show wyloguj;
import '../ui/projekty/projekty.dart';
import '../ui/zadania/szczegoly_zadania.dart' show DialogTytulu;
import '../ui/zadania/zadania_projektu.dart';
import '../wspolne/rama.dart';

part 'polecenia.g.dart';

/// Adres bieżącego ekranu. Menu i skróty stoją nad Navigatorem, więc
/// o ekranie dowiadują się od routera, a nie z drzewa widgetów.
@Riverpod(keepAlive: true)
class AdresEkranu extends _$AdresEkranu {
  @override
  Uri build() {
    final delegat = ref.watch(routerProvider).routerDelegate;
    // Router powiadamia też w trakcie budowania drzewa (np. przy pierwszej
    // trasie), a wtedy Riverpod nie pozwala zmieniać providerów. Nowy
    // adres zapisujemy więc zaraz po bieżącej pracy synchronicznej.
    void zmiana() => Future.microtask(() {
      if (ref.mounted) state = naWierzchu(delegat.currentConfiguration);
    });
    delegat.addListener(zmiana);
    ref.onDispose(() => delegat.removeListener(zmiana));
    return naWierzchu(delegat.currentConfiguration);
  }
}

/// Adres ekranu na wierzchu. Ekran dodany przez push (np. ustawienia) to
/// osobna lista dopasowań na końcu konfiguracji, z własnym adresem.
Uri naWierzchu(RouteMatchList konfiguracja) =>
    switch (konfiguracja.matches.lastOrNull) {
      ImperativeRouteMatch(:final matches) => matches.uri,
      _ => konfiguracja.uri,
    };

/// Projekt z adresu `/projekty/7…` albo null.
int? projektZAdresu(Uri adres) => switch (adres.pathSegments) {
  ['projekty', final id, ...] => int.tryParse(id),
  _ => null,
};

/// Otwarte zadanie z adresu `/projekty/7?zadanie=3` albo null.
int? zadanieZAdresu(Uri adres) => projektZAdresu(adres) == null
    ? null
    : int.tryParse(adres.queryParameters['zadanie'] ?? '');

/// Skrót z klawiszem Cmd na macOS i Ctrl na Linuksie (desktop 1.2).
SingleActivator skrot(LogicalKeyboardKey klawisz) {
  final mac = defaultTargetPlatform == TargetPlatform.macOS;
  return SingleActivator(klawisz, meta: mac, control: !mac);
}

/// Pozycja menu z opcjonalnym skrótem; [wykonaj] null wyłącza pozycję.
typedef Polecenie = ({
  String etykieta,
  SingleActivator? skrot,
  VoidCallback? wykonaj,
});

/// Menu aplikacji (na pasku menu macOS albo w oknie na Linuksie) i skróty
/// tych samych poleceń, działające w każdym ekranie.
class MenuTablicy extends ConsumerWidget {
  const MenuTablicy({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final router = ref.watch(routerProvider);
    final adres = ref.watch(adresEkranuProvider);
    final projekt = projektZAdresu(adres);
    final zalogowany = ref.watch(sesjaProvider).value is Zalogowany;
    final rola = projekt == null
        ? null
        : ref.watch(projektProvider(projekt)).value?.role;
    // Dialogi potrzebują kontekstu pod Navigatorem, a menu jest nad nim.
    BuildContext nawigator() =>
        router.routerDelegate.navigatorKey.currentContext!;

    final Polecenie nowe = (
      etykieta: l10n.zadaniaNowe,
      skrot: skrot(LogicalKeyboardKey.keyN),
      wykonaj: projekt != null && (rola?.includes(ProjectRole.editor) ?? false)
          ? () => noweZadanie(nawigator(), ref, projekt)
          : null,
    );
    final Polecenie synchronizuj = (
      etykieta: l10n.zadaniaSynchronizuj,
      skrot: skrot(LogicalKeyboardKey.keyR),
      wykonaj: projekt == null
          ? null
          : () => ref
                .read(synchronizacjaProvider(projekt).notifier)
                .synchronizuj(),
    );
    final Polecenie projekty = (
      etykieta: l10n.projektyTytul,
      skrot: null,
      wykonaj: zalogowany ? () => router.go('/projekty') : null,
    );
    final Polecenie ustawienia = (
      etykieta: l10n.ustawieniaTytul,
      skrot: skrot(LogicalKeyboardKey.comma),
      wykonaj: adres.path == '/ustawienia'
          ? null
          : () => router.push('/ustawienia'),
    );
    final Polecenie wylogujSie = (
      etykieta: l10n.projektyWyloguj,
      skrot: null,
      wykonaj: zalogowany ? () => wyloguj(nawigator(), ref) : null,
    );
    final Polecenie oProgramie = (
      etykieta: l10n.pulpitOProgramie(l10n.tytulAplikacji),
      skrot: null,
      wykonaj: () => showAboutDialog(
        context: nawigator(),
        applicationName: l10n.tytulAplikacji,
        applicationVersion: wersjaAplikacji,
      ),
    );
    final Polecenie zakoncz = (
      etykieta: l10n.pulpitZakoncz(l10n.tytulAplikacji),
      skrot: skrot(LogicalKeyboardKey.keyQ),
      wykonaj: () =>
          ServicesBinding.instance.exitApplication(AppExitType.cancelable),
    );
    final zadania = [nowe, synchronizuj, projekty];

    // Skróty z tej samej listy: na Linuksie skrót przy pozycji menu to
    // tylko napis, a na macOS Flutter dostaje klawisz przed menu (desktop 1.3).
    final skroty = {
      for (final p in [...zadania, ustawienia, zakoncz])
        if ((p.skrot, p.wykonaj) case (final skrot?, final wykonaj?))
          skrot: wykonaj,
    };
    return CallbackShortcuts(
      bindings: skroty,
      child: defaultTargetPlatform == TargetPlatform.macOS
          ? PlatformMenuBar(
              menus: [
                PlatformMenu(
                  label: l10n.tytulAplikacji,
                  menus: [
                    _natywne([oProgramie, ustawienia]),
                    const PlatformMenuItemGroup(
                      members: [
                        PlatformProvidedMenuItem(
                          type: PlatformProvidedMenuItemType.hide,
                        ),
                      ],
                    ),
                    _natywne([wylogujSie, zakoncz]),
                  ],
                ),
                PlatformMenu(
                  label: l10n.pulpitMenuZadania,
                  menus: [_natywne(zadania)],
                ),
                PlatformMenu(
                  label: l10n.pulpitMenuOkno,
                  menus: const [
                    PlatformProvidedMenuItem(
                      type: PlatformProvidedMenuItemType.minimizeWindow,
                    ),
                    PlatformProvidedMenuItem(
                      type: PlatformProvidedMenuItemType.zoomWindow,
                    ),
                    PlatformProvidedMenuItem(
                      type: PlatformProvidedMenuItemType.toggleFullScreen,
                    ),
                  ],
                ),
              ],
              child: child,
            )
          // MenuBar otwiera podmenu w Overlay, a nad Navigatorem go nie ma.
          : Overlay.wrap(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MenuBar(
                    children: [
                      SubmenuButton(
                        menuChildren: [
                          ..._wOknie([oProgramie, ustawienia]),
                          const Divider(),
                          ..._wOknie([wylogujSie, zakoncz]),
                        ],
                        child: Text(l10n.tytulAplikacji),
                      ),
                      SubmenuButton(
                        menuChildren: _wOknie(zadania),
                        child: Text(l10n.pulpitMenuZadania),
                      ),
                    ],
                  ),
                  Expanded(child: child),
                ],
              ),
            ),
    );
  }

  static PlatformMenuItemGroup _natywne(List<Polecenie> polecenia) =>
      PlatformMenuItemGroup(
        members: [
          for (final p in polecenia)
            PlatformMenuItem(
              label: p.etykieta,
              shortcut: p.skrot,
              onSelected: p.wykonaj,
            ),
        ],
      );

  static List<Widget> _wOknie(List<Polecenie> polecenia) => [
    for (final p in polecenia)
      MenuItemButton(
        shortcut: p.skrot,
        onPressed: p.wykonaj,
        child: Text(p.etykieta),
      ),
  ];
}

/// Dialog nowego zadania w projekcie [projektId]: ten sam co przy zmianie
/// tytułu, z innym nagłówkiem i przyciskiem.
Future<void> noweZadanie(BuildContext context, WidgetRef ref, int projektId) =>
    showDialog<void>(
      context: context,
      builder: (context) => DialogTytulu(
        tytul: '',
        naglowek: context.l10n.zadaniaNowe,
        przycisk: context.l10n.zadaniaDodaj,
        zapisz: (tytul) =>
            ref.read(zadaniaProjektuProvider(projektId).notifier).dodaj(tytul),
      ),
    );
```

</details>

`DialogTytulu` dostaje opcjonalny nagłówek i napis przycisku (domyślnie „Zmień tytuł” i „Zapisz”), używane jako `widget.naglowek ?? l10n.szczegolyZmienTytul` i `widget.przycisk ?? l10n.zapisz`. Szczegóły zadania pokazują pod spodem listę załączników z sekcji 6:

```diff
           leading: const Icon(Icons.history),
           title: Text(l10n.szczegolyZmieniono(zadanie.updatedAt.toLocal())),
         ),
+        ZalacznikiZadania(zadanieId: zadanie.id),
       ],
     );
   }
 …
 class DialogTytulu extends StatefulWidget {
-  const DialogTytulu({super.key, required this.tytul, required this.zapisz});
+  const DialogTytulu({
+    super.key,
+    required this.tytul,
+    required this.zapisz,
+    this.naglowek,
+    this.przycisk,
+  });
```

Menu w oknie na Linuksie, z otwartym menu „Zadania” w projekcie „Praca”:

![Górna część okna tablicy na Linuksie: pasek menu z pozycjami „Tablica zadań” i „Zadania”; pod „Zadania” rozwinięte menu z pozycjami „Nowe zadanie Ctrl+N”, „Synchronizuj Ctrl+R” i „Projekty”, a za nim nagłówek projektu „Praca” i lista z zadaniem „Raport roczny”](img/m5_1_menu.png)

Testy naciskają skróty jak w module 1.3, w wariantach Linuksa i macOS. Atrapa serwera z części 2 sprawdza, że zadanie z dialogu dotarło na serwer:

```dart nocheck
    await wcisnij(tester, LogicalKeyboardKey.keyN);
    final dialog = find.byType(AlertDialog);
    expect(
      find.descendant(of: dialog, matching: find.text('Nowe zadanie')),
      findsOneWidget,
    );
```

> **Pułapka:** nie zmieniaj stanu providera od razu w słuchaczu routera. Test kończy się wtedy przy starcie aplikacji błędem `Tried to modify a provider while the widget tree was building.`: router powiadamia słuchaczy także w trakcie budowania drzewa, przy ustalaniu pierwszej trasy. `Future.microtask` przesuwa zmianę tuż za bieżącą pracę synchroniczną, a `ref.mounted` chroni przed zmianą stanu providera, który w międzyczasie zniknął.

> **Pułapka:** po `push('/ustawienia')` `currentConfiguration.uri` dalej wskazuje `/projekty/1`, więc menu oparte na tym adresie pozwalałoby dodać zadanie na ekranie ustawień. `naWierzchu` bierze adres z `ImperativeRouteMatch`, jeśli ostatni ekran przyszedł z `push`.

> **Pułapka:** `MenuBar` w `builder` bez `Overlay.wrap` kończy się błędem `No Overlay widget found.`: `Overlay` aplikacji należy do `Navigator`a, który jest pod ramą, a nie nad nią.

</details>

## 5. Zasobnik: zadania na dziś

### Specyfikacja

- Ikona w zasobniku pokazuje obok siebie liczbę niezrobionych zadań zalogowanego użytkownika z terminem dziś albo wcześniejszym, we wszystkich projektach z lokalnej kopii, a przy zerze samą ikonę. Podpowiedź mówi to samo zdaniem z liczbą mnogą: „Tablica zadań: 2 zadania na dziś”.
- Liczba zmienia się od razu po zmianie zadań (także z synchronizacji) i o północy.
- Menu ikony: „Pokaż okno”, kreska, „Zakończ Tablica zadań”. Podwójne kliknięcie ikony pokazuje okno.
- Zamknięcie okna chowa je, a aplikacja działa dalej. Na macOS kliknięcie ikony w Docku pokazuje okno; na Linuksie robi to ponowne uruchomienie programu.
- Teksty ikony i menu zmieniają się razem z językiem aplikacji.

### Wskazówki

- Kopia projektu w `drift` (moduł 2.5 Riverpoda) ma kolumny `uzytkownik`, `zrobione` i `termin`. `selectOnly` z `count()` i `watchSingle()` daje strumień liczby, który `drift` odświeża po każdej zmianie tabeli.
- Termin to dzień zapisany jako północ UTC. „Dziś” liczysz więc z lokalnej daty, ale porównujesz z `DateTime.utc`.
- `TrayIcon.setTitle` ustawia napis obok ikony: na macOS tytuł przycisku `NSStatusItem`, na Linuksie właściwość `XAyatanaLabel` elementu StatusNotifierItem (`tray_icon_macos.mm`, `tray_icon_linux.cpp` w `cnativeapi`). Czy panel Linuksa go pokaże, zależy od panelu.
- Chowanie okna i ikonę zrób tak jak w module 2.3, łącznie z `AppDelegate` na macOS. Na Linuksie potrzebna jest jedna instancja z modułu 2.2, bo inaczej ponowne uruchomienie otworzy drugą aplikację z drugą ikoną.

<details><summary>Rozwiązanie referencyjne: zasobnik</summary>

Zapytanie w `lib/dane/baza.dart`:

```diff
           .map((wiersz) => wiersz.read(kopie.kolejka)!)
           .get();
 
+  /// Ile niezrobionych zadań użytkownika ma termin [dzien] albo wcześniejszy,
+  /// we wszystkich jego kopiach. Nowa liczba po każdej zmianie w zadaniach.
+  Stream<int> obserwujDoZrobienia(String uzytkownik, DateTime dzien) {
+    final ile = zadania.id.count();
+    final zapytanie = selectOnly(zadania)
+      ..addColumns([ile])
+      ..where(
+        zadania.uzytkownik.equals(uzytkownik) &
+            zadania.zrobione.not() &
+            zadania.termin.isSmallerOrEqualValue(dzien),
+      );
+    return zapytanie.map((wiersz) => wiersz.read(ile)!).watchSingle();
+  }
+
   /// Usuwa wszystkie kopie użytkownika razem z kolejkami zmian.
   Future<void> usunKopie(String uzytkownik) => transaction(() async {
     await (delete(zadania)..where((z) => z.uzytkownik.equals(uzytkownik))).go();
```

Provider liczby, interfejs ikony i jego natywna implementacja oraz chowanie okna. Menu ikony budowane jest od nowa tylko wtedy, gdy zmienią się etykiety, a liczba i podpowiedź zmieniają się przy każdej nowej liczbie:

<details><summary>Pełny plik: <code>lib/pulpit/zasobnik.dart</code> (132 linie)</summary>

```dart
// plik: lib/pulpit/zasobnik.dart
import 'dart:async';

import 'package:flutter/foundation.dart' show VoidCallback, listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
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
import 'package:window_manager/window_manager.dart'
    show Window, WindowCloseRequestedEvent;

import '../dane/baza.dart';
import '../sesja/sesja.dart';
import 'okno.dart';

part 'zasobnik.g.dart';

/// Ile niezrobionych zadań ma termin dziś albo wcześniej, we wszystkich
/// projektach zalogowanego użytkownika, które są w lokalnej kopii.
/// O północy provider liczy od nowa, bo zmienia się „dziś”.
@riverpod
Stream<int> zadaniaNaDzis(Ref ref) {
  final email = ref.watch(
    sesjaProvider.select(
      (sesja) => switch (sesja.value) {
        Zalogowany(:final email) => email,
        _ => null,
      },
    ),
  );
  if (email == null) return Stream.value(0);
  final teraz = DateTime.now();
  final polnoc = DateTime(teraz.year, teraz.month, teraz.day + 1);
  final minutnik = Timer(polnoc.difference(teraz), ref.invalidateSelf);
  ref.onDispose(minutnik.cancel);
  // Termin to dzień zapisany jako północ UTC (szczegoly_zadania.dart).
  final dzis = DateTime.utc(teraz.year, teraz.month, teraz.day);
  return ref.watch(bazaProvider).obserwujDoZrobienia(email, dzis);
}

/// Pozycja menu ikony w zasobniku.
typedef PozycjaMenu = ({String etykieta, VoidCallback wybierz});

/// Ikona w zasobniku widziana z Darta: napis obok ikony (macOS i panele
/// z AppIndicator), podpowiedź i menu (null to kreska).
abstract interface class IkonaZasobnika {
  void ustaw({
    required String napis,
    required String podpowiedz,
    required List<PozycjaMenu?> menu,
  });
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
    ..isIconTemplate = true
    ..setContextMenuTrigger(ContextMenuTrigger.clicked)
    ..setVisible(true);
  // Bez słuchacza macOS nie obsługuje kliknięć ikony (desktop 2.3).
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
  void ustaw({
    required String napis,
    required String podpowiedz,
    required List<PozycjaMenu?> menu,
  }) {
    _ikona
      ..setTitle(napis)
      ..setTooltip(podpowiedz);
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

/// Zamknięcie okna (przycisk na ramce, Alt+F4) chowa je do zasobnika.
/// Zakończenie aplikacji (Cmd+Q, menu, zasobnik) działa jak dotąd.
void chowajPrzyZamknieciu(Window okno) {
  okno.addListener((zdarzenie) {
    if (zdarzenie is WindowCloseRequestedEvent) {
      zdarzenie.request.cancel();
      okno.hide();
    }
  });
}
```

</details>

Rama słucha liczby i języka. `didChangeDependencies` wywołuje się przy pierwszym budowaniu i po każdej zmianie `Localizations` nad ramą, więc to dobre miejsce na tytuł okna i teksty ikony:

<details><summary>Pełny plik: <code>lib/pulpit/rama.dart</code> (79 linii)</summary>

```dart
// plik: lib/pulpit/rama.dart
import 'dart:ui' show AppExitType;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/rama.dart';
import 'okno.dart';
import 'polecenia.dart';
import 'upuszczanie.dart';
import 'zasobnik.dart';

/// Rama desktopowa dla `MaterialApp.router(builder:)`: menu, skróty,
/// upuszczanie plików, tytuł okna i ikona w zasobniku.
Widget ramaPulpitu(BuildContext context, Widget? child) => RamaPulpitu(
  child: MenuTablicy(child: UpuszczanieZalacznikow(child: child!)),
);

/// Menu ikony: polecenia, które mają sens także przy schowanym oknie.
List<PozycjaMenu?> menuZasobnika(
  AppLocalizations l10n, {
  required VoidCallback pokaz,
  required VoidCallback zakoncz,
}) => [
  (etykieta: l10n.pulpitPokaz, wybierz: pokaz),
  null,
  (etykieta: l10n.pulpitZakoncz(l10n.tytulAplikacji), wybierz: zakoncz),
];

/// Trzyma tytuł okna i ikonę w zasobniku w zgodzie z językiem aplikacji
/// i liczbą zadań na dziś.
class RamaPulpitu extends ConsumerStatefulWidget {
  const RamaPulpitu({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<RamaPulpitu> createState() => _RamaPulpituState();
}

class _RamaPulpituState extends ConsumerState<RamaPulpitu> {
  @override
  void initState() {
    super.initState();
    ref.listenManual(zadaniaNaDzisProvider, (_, _) => _odswiez());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _odswiez(); // pierwszy raz i po każdej zmianie języka
  }

  void _odswiez() {
    final l10n = context.l10n;
    ref.read(oknoProvider)?.title = l10n.tytulAplikacji;
    final ikona = ref.read(ikonaZasobnikaProvider);
    if (ikona == null) return;
    final ile = ref.read(zadaniaNaDzisProvider).value ?? 0;
    ikona.ustaw(
      // Liczba obok ikony; przy zerze sama ikona.
      napis: ile == 0
          ? ''
          : NumberFormat.decimalPattern(l10n.localeName).format(ile),
      podpowiedz: l10n.pulpitNaDzis(l10n.tytulAplikacji, ile),
      menu: menuZasobnika(
        l10n,
        pokaz: () => ref.read(oknoProvider)?.show(),
        zakoncz: () =>
            ServicesBinding.instance.exitApplication(AppExitType.cancelable),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
```

</details>

Na macOS aplikacja nie kończy się po zamknięciu ostatniego okna i pokazuje okno po kliknięciu ikony w Docku:

```swift
// plik: macos/Runner/AppDelegate.swift
import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  // Okno schowane do zasobnika to nie koniec aplikacji (desktop 2.3).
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

Na Linuksie runner dostaje jedną instancję z modułu 2.2 i ikonę okna z motywu ikon, którą instaluje paczka z sekcji 7:

```diff
 static void my_application_activate(GApplication* application) {
   MyApplication* self = MY_APPLICATION(application);
 
+  // Jedna instancja (desktop 2.2): kolejne uruchomienie programu wywołuje
+  // activate w działającej instancji. Okno już jest, więc tylko je pokaż.
+  GList* okna = gtk_application_get_windows(GTK_APPLICATION(application));
+  if (okna != nullptr) {
+    gtk_window_present(GTK_WINDOW(okna->data));
+    return;
+  }
+
   GtkWindow* window =
       GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
   gtk_window_set_default_size(window, 1280, 720);
 …
   // gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
 
   gtk_window_set_title(window, "tablica");
+  // Ikona okna z motywu ikon, zainstalowana przez paczkę (desktop 4.2).
+  gtk_window_set_icon_name(window, APPLICATION_ID);
 
   g_autoptr(FlDartProject) project = fl_dart_project_new();
   fl_dart_project_set_dart_entrypoint_arguments(
 …
 
   return MY_APPLICATION(g_object_new(my_application_get_type(),
                                      "application-id", APPLICATION_ID, "flags",
-                                     G_APPLICATION_NON_UNIQUE, nullptr));
+                                     G_APPLICATION_DEFAULT_FLAGS, nullptr));
 }
```

Test ramy podmienia ikonę atrapą, a liczbę strumieniem z testu, i zmienia język:

```dart nocheck
    liczba.add(5);
    await tester.pump();
    expect(ikona.napis, '5');
    expect(ikona.podpowiedz, 'Tablica zadań: 5 zadań na dziś');

    jezyk.value = const Locale('en');
    await tester.pumpAndSettle();
    expect(ikona.podpowiedz, 'Task board: 5 tasks due today');
```

Test zapytania zapisuje w bazie w pamięci zadania na dziś, zaległe, jutrzejsze, bez terminu, zrobione i cudze. Liczy tylko dwa pierwsze.

Na Linuksie ikonę widać przez D-Bus. Po zalogowaniu i otwarciu projektu „Praca” z jednym zadaniem na dziś:

```console
$ gdbus call --session --dest org.kde.StatusNotifierItem-651-1 --object-path /StatusNotifierItem --method org.freedesktop.DBus.Properties.Get org.kde.StatusNotifierItem ToolTip
(<('', @a(iiay) [], 'Tablica zadań: 1 zadanie na dziś', '')>,)
$ gdbus call … org.kde.StatusNotifierItem XAyatanaLabel
(<'1'>,)
```

Panel Xfce pokazuje samą ikonę, bez liczby. Zamknięcie okna przez `wmctrl -c` chowa je (proces działa dalej), a ponowne uruchomienie programu kończy się od razu kodem 0 i pokazuje okno działającej instancji.

Dla macOS opis liczby obok ikony opiera się na kodzie `tray_icon_macos.mm` (`setTitle` przycisku `NSStatusItem`), więc sprawdź ją na swoim pasku menu. Chowanie okna i Dock działają tak jak w module 2.3, z tym samym `AppDelegate`.

</details>

## 6. Załączniki przeciągnięte na zadanie

### Specyfikacja

- Pliki przeciągnięte z menedżera plików na okno z otwartym zadaniem trafiają na serwer jako jego załączniki. Nad oknem pojawia się napis „Upuść plik, aby dołączyć go do zadania”.
- Bez otwartego zadania albo bez prawa edycji projektu okno nie przyjmuje plików. Katalogi są pomijane.
- Po upuszczeniu komunikat mówi, ile plików dołączono, albo dlaczego się nie udało: zły typ, za duży plik, zadanie, którego serwer jeszcze nie zna, inny błąd. Nowy komunikat zastępuje poprzedni.
- Szczegóły zadania pokazują listę załączników z nazwą i rozmiarem. Pusta lista, ładowanie i błąd nie zajmują miejsca.

### Wskazówki

- Serwer ma `POST /api/tasks/{id}/attachments` (formularz multipart) i `GET` z listą. `TaskboardApi` z `taskboard_shared` ma do nich `uploadAttachment` i `listAttachments`.
- Serwer rozpoznaje typ po pierwszych bajtach pliku (`lookupMimeType` z `headerBytes` w `attachment_store.dart`), a nie po nazwie. Przyjmuje PNG, JPEG, GIF, WebP i PDF, resztę odrzuca kodem `415`. Całe zapytanie ma limit `MAX_BODY_BYTES`, domyślnie 10 MB; większe kończy się kodem `413`.
- Zadanie dodane bez sieci ma ujemne id do pierwszej synchronizacji (moduł 2.5 Riverpoda).
- `DropTarget` ma parametr `enable`, a otwarte zadanie i projekt są w adresie z sekcji 4.

<details><summary>Rozwiązanie referencyjne: załączniki</summary>

`Attachment` dochodzi do typów eksportowanych przez `lib/domena/model.dart`. Lista załączników to osobny plik w `lib/ui/zadania/`, bo jest częścią szczegółów zadania, a nie desktopu:

<details><summary>Pełny plik: <code>lib/ui/zadania/zalaczniki.dart</code> (49 linii)</summary>

```dart
// plik: lib/ui/zadania/zalaczniki.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../dane/api.dart';
import '../../domena/model.dart';
import '../../wspolne/rama.dart';

part 'zalaczniki.g.dart';

/// Załączniki zadania z serwera. Zadanie, które nie dotarło jeszcze na
/// serwer (ujemne id), nie ma ich na pewno.
@riverpod
Future<List<Attachment>> zalaczniki(Ref ref, int zadanieId) async =>
    zadanieId < 0
    ? const []
    : ref.watch(apiProvider).listAttachments(zadanieId);

/// Lista załączników w szczegółach zadania. Pusta lista, ładowanie i błąd
/// (np. brak sieci) nie zajmują miejsca: załączniki to dodatek do zadania.
class ZalacznikiZadania extends ConsumerWidget {
  const ZalacznikiZadania({super.key, required this.zadanieId});

  final int zadanieId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zalaczniki = ref.watch(zalacznikiProvider(zadanieId)).value;
    if (zalaczniki == null || zalaczniki.isEmpty) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(title: Text(context.l10n.pulpitZalaczniki)),
        for (final zalacznik in zalaczniki)
          ListTile(
            leading: Icon(
              zalacznik.contentType.startsWith('image/')
                  ? Icons.image_outlined
                  : Icons.description_outlined,
            ),
            title: Text(zalacznik.name),
            subtitle: Text(
              context.l10n.pulpitRozmiar((zalacznik.size / 1024).ceil()),
            ),
          ),
      ],
    );
  }
}
```

</details>

Upuszczanie. `dolaczPliki` sprawdza rozmiar przed odczytem pliku: nie ma sensu czytać do pamięci pliku, który serwer i tak odrzuci. Granica jest o 1 KB niższa niż limit serwera, bo formularz multipart dokłada do pliku granice i nagłówki części:

<details><summary>Pełny plik: <code>lib/pulpit/upuszczanie.dart</code> (125 linii)</summary>

```dart
// plik: lib/pulpit/upuszczanie.dart
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taskboard_shared/taskboard_shared.dart' show TaskboardApi;

import '../dane/api.dart';
import '../domena/model.dart';
import '../ui/komunikaty.dart';
import '../ui/projekty/projekty.dart';
import '../ui/zadania/zalaczniki.dart';
import '../wspolne/rama.dart';
import 'polecenia.dart';

/// Największy plik, jaki przyjmie serwer z domyślnym MAX_BODY_BYTES.
/// Formularz multipart jest o kilkaset bajtów większy od pliku.
const najwiekszyZalacznik = 10 * 1024 * 1024 - 1024;

/// Plik większy niż [najwiekszyZalacznik]: nie ma sensu go czytać i wysyłać.
class ZaDuzyPlik implements Exception {
  const ZaDuzyPlik(this.nazwa);

  final String nazwa;
}

/// Wysyła upuszczone pliki jako załączniki zadania [zadanieId], po kolei.
/// Katalogi pomija. Zwraca liczbę wysłanych plików; pierwszy błąd przerywa
/// wysyłanie i leci dalej.
Future<int> dolaczPliki(
  TaskboardApi api,
  int zadanieId,
  List<DropItem> pliki,
) async {
  var wyslane = 0;
  for (final plik in pliki) {
    if (plik is DropItemDirectory) continue;
    if (await plik.length() > najwiekszyZalacznik) throw ZaDuzyPlik(plik.name);
    await api.uploadAttachment(zadanieId, plik.name, await plik.readAsBytes());
    wyslane++;
  }
  return wyslane;
}

/// Pliki przeciągnięte na okno z otwartym zadaniem trafiają na serwer jako
/// jego załączniki. Cel działa tylko z prawem edycji projektu.
class UpuszczanieZalacznikow extends ConsumerStatefulWidget {
  const UpuszczanieZalacznikow({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<UpuszczanieZalacznikow> createState() =>
      _UpuszczanieZalacznikowState();
}

class _UpuszczanieZalacznikowState
    extends ConsumerState<UpuszczanieZalacznikow> {
  var _nadOknem = false;

  Future<void> _upusc(int zadanieId, DropDoneDetails szczegoly) async {
    final l10n = context.l10n;
    final komunikaty = ScaffoldMessenger.of(context);
    String komunikat;
    if (zadanieId < 0) {
      // Zadanie z kopii, którego serwer jeszcze nie zna (Riverpod 2.5).
      komunikat = l10n.pulpitNiewyslane;
    } else {
      try {
        final wyslane = await dolaczPliki(
          ref.read(apiProvider),
          zadanieId,
          szczegoly.files,
        );
        komunikat = l10n.pulpitDolaczono(wyslane);
      } on Exception catch (blad) {
        if (!mounted) return;
        komunikat = switch (blad) {
          // Typ pliku serwer rozpoznaje po zawartości, nie po nazwie.
          ApiException(status: 415) => l10n.pulpitZlyTyp,
          ApiException(status: 413) || ZaDuzyPlik() => l10n.pulpitZaDuzy,
          _ => opisBledu(context, blad),
        };
      }
      ref.invalidate(zalacznikiProvider(zadanieId));
    }
    // Wynik nowego upuszczenia zastępuje poprzedni komunikat.
    komunikaty
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(komunikat)));
  }

  @override
  Widget build(BuildContext context) {
    final adres = ref.watch(adresEkranuProvider);
    final projekt = projektZAdresu(adres);
    final zadanie = zadanieZAdresu(adres);
    final rola = projekt == null
        ? null
        : ref.watch(projektProvider(projekt)).value?.role;
    final motyw = Theme.of(context);
    return DropTarget(
      enable: zadanie != null && (rola?.includes(ProjectRole.editor) ?? false),
      onDragEntered: (_) => setState(() => _nadOknem = true),
      onDragExited: (_) => setState(() => _nadOknem = false),
      onDragDone: (szczegoly) => _upusc(zadanie!, szczegoly),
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
                    context.l10n.pulpitUpusc,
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

</details>

Test widgetu woła wywołania zwrotne znalezionego `DropTarget` jak w module 1.5. Atrapa serwera rozpoznaje PNG po pierwszych bajtach, tak jak prawdziwy serwer:

```dart nocheck
    await upusc([plik('zdjecie.png', png)]);
    expect(find.text('Dołączono 1 plik'), findsOneWidget);
    expect(find.text('Załączniki'), findsOneWidget);
    expect(find.text('a1b2-zdjecie.png'), findsOneWidget);
    expect(find.text('2 KB'), findsOneWidget);

    // Typ rozpoznaje serwer, po zawartości: rozszerzenie nie pomoże.
    await upusc([plik('notatka.png', utf8.encode('to nie obraz'))]);
```

Na Linuksie całą drogę, z prawdziwym XDND, przejdziesz ze źródłem przeciągania w GTK jak w module 1.5. Upuszczony plik PNG daje widok ze zrzutu z początku modułu; serwer zapisuje go z przedrostkiem w rodzaju `2b9eefb4-`. Plik tekstowy daje komunikat „Serwer przyjmuje tylko obrazy (PNG, JPEG, GIF, WebP) i pliki PDF”.

Wysyłanie przerywa pierwszy błąd. Jeśli z trzech plików drugi jest za duży, pierwszy jest już na serwerze i pojawi się na liście, a komunikat powie tylko o błędzie. Przy częstym upuszczaniu wielu plików lepiej zbierać wyniki dla każdego pliku i pokazać je razem.

> **Pułapka:** samo `showSnackBar` nie wystarcza. Drugie upuszczenie zaraz po pierwszym pokazuje wtedy swój komunikat dopiero po zniknięciu poprzedniego, kilka sekund później: `ScaffoldMessenger` ustawia komunikaty w kolejce. `hideCurrentSnackBar` przed nowym komunikatem chowa stary z animacją; w teście kończy się to asercją `mounted` w `scaffold.dart` po rozebraniu drzewa, bo animacja trwa dłużej niż test. `removeCurrentSnackBar` usuwa komunikat od razu.

</details>

## 7. Paczki dla macOS i Linuksa

### Specyfikacja

- `tool/paczka_macos.sh` buduje wersję desktopową i pakuje ją do `build/macos/tablica-WERSJA.dmg`. `tool/paczka_deb.sh` robi to samo na Debianie lub Ubuntu, do `build/linux/tablica_WERSJA-NUMER_ARCH.deb`.
- Argumenty skryptów trafiają do `flutter build`, np. adres serwera: `--dart-define=TASKBOARD_SERVER=…`.
- Paczka `.deb` instaluje program `tablica`, plik `.desktop` z przetłumaczoną nazwą i ikonę, a okno aplikacji pasuje do swojego pliku `.desktop`.

### Wskazówki

- Skrypty notatnika z modułów 4.1 i 4.2 pakowały gotowy build: `flutter build` wołało się przed nimi ręcznie, a od modułu 4.3 robi to `tool/ci.sh`. Tablica nie ma jeszcze takiego skryptu, a jej wersja desktopowa ma inny punkt wejścia: niech skrypt buduje sam.
- Identyfikator aplikacji tablicy to `pl.tutorial.tablica` na obu systemach (`PRODUCT_BUNDLE_IDENTIFIER` i `APPLICATION_ID` z części 2). Od niego zależą nazwy pliku `.desktop` i ikony oraz `StartupWMClass`.

<details><summary>Rozwiązanie referencyjne: paczki</summary>

Skrypt dla macOS to skrypt z modułu 4.1 z buildem na początku i innymi nazwami:

```bash
#!/bin/bash
# plik: tool/paczka_macos.sh
# Buduje desktopową tablicę i pakuje ją do build/macos/tablica-WERSJA.dmg.
# Uruchom z katalogu projektu. Argumenty trafiają do flutter build, np.
#   tool/paczka_macos.sh --dart-define=TASKBOARD_SERVER=https://tablica.example.com
set -euo pipefail

flutter build macos -t lib/main_pulpit.dart "$@"

APP=build/macos/Build/Products/Release/tablica.app
PLIST="$APP/Contents/Info.plist"
WERSJA=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")
DMG=build/macos/tablica-$WERSJA.dmg

# Uszkodzonego podpisu nie ma sensu pakować.
codesign --verify --deep --strict "$APP"

# Zawartość obrazu: aplikacja i skrót do /Applications.
SKLAD=$(mktemp -d)
trap 'rm -rf "$SKLAD"' EXIT
ditto "$APP" "$SKLAD/tablica.app"
ln -s /Applications "$SKLAD/Applications"

# UDZO: obraz tylko do odczytu, skompresowany.
hdiutil create -volname "tablica $WERSJA" -srcfolder "$SKLAD" \
  -format UDZO -ov "$DMG"
```

Skrypt dla Linuksa zmienia w skrypcie z modułu 4.2 te same miejsca: build na początku, nazwy `tablica` i `pl.tutorial.tablica` oraz opis paczki. Reszta, z `dpkg-shlibdeps` i plikiem `control`, jest taka sama. Początek `tool/paczka_deb.sh`:

```bash nocheck
set -euo pipefail

flutter build linux -t lib/main_pulpit.dart "$@"

ID=pl.tutorial.tablica
```

i opis paczki:

```bash nocheck
Section: utils
Priority: optional
Description: tablica zadań z tutoriali Fluttera
 Klient tablicy zadań: projekty, zadania bez sieci, menu, skróty,
 załączniki przeciągane z menedżera plików, ikona w zasobniku.
```

Plik `.desktop`:

```ini
# plik: linux/paczka/pl.tutorial.tablica.desktop
[Desktop Entry]
Type=Application
Name=Task board
Name[pl]=Tablica zadań
Name[ar]=لوحة المهام
Comment=Projects and tasks, also offline
Comment[pl]=Projekty i zadania, także bez sieci
Exec=tablica
Icon=pl.tutorial.tablica
Terminal=false
Categories=Office;ProjectManagement;
StartupWMClass=pl.tutorial.tablica
```

W kontenerze Debiana `arm64`:

```console
$ tool/paczka_deb.sh
…
dpkg-deb: building package 'tablica' in 'build/linux/tablica_0.1.0-1_arm64.deb'.
$ dpkg-deb -I build/linux/tablica_0.1.0-1_arm64.deb
…
 Package: tablica
 Version: 0.1.0-1
 Architecture: arm64
…
 Section: utils
 Priority: optional
 Description: tablica zadań z tutoriali Fluttera
```

Po `apt-get install ./build/linux/tablica_0.1.0-1_arm64.deb` polecenie `tablica` otwiera okno z klasą `pl.tutorial.tablica.Pl.tutorial.tablica` w `wmctrl -lx`, zgodną ze `StartupWMClass`. Na macOS `tool/paczka_macos.sh` daje `build/macos/tablica-0.1.0.dmg`, z tym samym ostrzeżeniem `hdiutil` o przestarzałym poleceniu co w module 4.1. Podpis jest ad hoc; podpis Developer ID i notaryzacja wyglądają tak jak w modułach 4.1 i 4.3.

</details>

## 8. Czego nauczyła cię ta część

Tablica na pulpicie łączy całą tę część: okno z zapamiętanym stanem (1.1), menu na pasku macOS i w oknie Linuksa (1.2), skróty z Cmd albo Ctrl (1.3), upuszczanie plików z menedżera plików (1.5), preferencje w katalogu aplikacji (2.2), jedną instancję (2.2), ikonę w zasobniku i chowanie okna (2.3) oraz paczki (4.1, 4.2). Poza zakresem tablicy zostały mysz i touchpad (1.4), okna dialogowe plików (2.1), wiele okien (2.3), kanały platformowe i FFI (3.1, 3.2) oraz CI (4.3): tablica nie ma jeszcze `tool/ci.sh`, a zrobienie go według modułu 4.3 to dobre następne zadanie.

Sprawdzenie całości:

```console
$ dart run build_runner build
$ flutter analyze
No issues found!
$ flutter test -j 2
…
+184: All tests passed!
$ flutter build web
…
✓ Built build/web
```

184 testy to 170 testów sprzed modułu, które przechodzą bez zmian, i 14 nowych w `test/pulpit/`.

## Ćwiczenia

### Ćwiczenie 1: Zadanie bez sieci (Przewidź wynik)

Jest 21 grudnia. Tablica pokazuje w zasobniku „2”. Wyłączasz sieć i w projekcie „Dom” dodajesz zadanie, któremu ustawiasz termin na dziś. Potem przeciągasz na nie zdjęcie. Co pokaże ikona i jaki komunikat zobaczysz?

<details><summary>Odpowiedź</summary>

Ikona pokaże „3”. Zapytanie liczy zadania z lokalnej kopii, a zadanie dodane bez sieci jest w niej od razu; `drift` odświeża strumień po zapisie do tabeli zadań, więc liczba zmieni się bez synchronizacji.

Komunikat to „To zadanie nie dotarło jeszcze na serwer. Dołącz plik po synchronizacji.”. Zadanie ma do synchronizacji ujemne id, a serwer nie ma pod nim zadania, do którego mógłby dołączyć plik. `_upusc` sprawdza to przed wysłaniem, więc nie ma nawet próby połączenia.

</details>

### Ćwiczenie 2: Skrót w złym miejscu (Znajdź błąd)

Ktoś z zespołu uznał, że skróty należą do ekranów, i przeniósł `CallbackShortcuts` z `MenuTablicy` do ekranu zadań projektu, nad jego `Scaffold`. Menu zostało w ramie. Na ekranie projektu Ctrl+N działa. Co przestanie działać i dlaczego?

<details><summary>Odpowiedź</summary>

Na Linuksie Ctrl+, (ustawienia) i Ctrl+Q (zakończ) działają teraz tylko w ekranie projektu, a na liście projektów i w ustawieniach nic nie robią, choć menu dalej pokazuje przy nich skróty. Skrót przy pozycji `MenuItemButton` to tylko napis (moduł 1.3), więc nic nie zastąpi `CallbackShortcuts`. Klawisz trafia do `CallbackShortcuts` tylko wtedy, gdy fokus jest pod nim, a fokus jest w ekranie na wierzchu: po `push('/ustawienia')` to ekran ustawień, nie projektu.

Na macOS skróty pozycji `PlatformMenuItem` obsłużyłoby natywne menu (moduł 1.3), więc błąd widać tylko na Linuksie i w testach z wariantem Linuksa. W ramie skróty są nad wszystkimi ekranami, dlatego działają w każdym.

</details>

### Ćwiczenie 3: Projekty jeszcze nieotwarte (Pytanie)

Ala ma na serwerze trzy projekty, ale na tym komputerze otworzyła tylko „Pracę”. W „Domu” ma dwa zadania na dziś. Ikona pokazuje „1”. Czy to błąd? Jak go naprawić i ile to kosztuje?

<details><summary>Odpowiedź</summary>

Zgodnie ze specyfikacją to nie błąd: liczba dotyczy lokalnej kopii, a kopia projektu powstaje przy pierwszym otwarciu projektu (moduł 2.5 Riverpoda). Dzięki temu działa bez sieci i nie kosztuje żadnego zapytania. Ceną jest właśnie taki przypadek.

Pełna liczba wymaga danych z serwera. Najprościej: przy starcie i po zalogowaniu synchronizować wszystkie projekty z listy, a nie tylko otwarte. To jedna kopia na projekt na dysku i synchronizacja każdego projektu przy starcie. Lepszy byłby jeden punkt API, który zwraca liczbę zadań na dziś dla użytkownika, ale serwer go nie ma: trzeba by go dopisać w `packages/taskboard_server`. W obu wariantach zostaje pytanie, co pokazać bez sieci: ostatnią znaną liczbę z serwera czy liczbę z kopii.

</details>

## Ściągawka

| Element | Do czego | Uwaga |
|---|---|---|
| `flutter run -t lib/main_pulpit.dart` | osobny punkt wejścia desktopu | web dalej z `lib/main.dart`, bez pakietów desktopowych |
| `MaterialApp.router(builder:)` | rama wokół `Navigator`a | pod nią `Localizations`, motyw, `ScaffoldMessenger`; bez `Overlay` |
| `Overlay.wrap(child:)` | `MenuBar` w ramie | bez niego `No Overlay widget found.` |
| `routerDelegate.addListener` + `Future.microtask` | adres ekranu w providerze | router powiadamia też w trakcie budowania |
| `ImperativeRouteMatch(:final matches)` | adres ekranu dodanego przez `push` | `currentConfiguration.uri` to adres pod spodem |
| `navigatorKey.currentContext` | dialog z menu nad `Navigator`em | kontekst pod `Navigator`em |
| `isRestorable = false` (`MainFlutterWindow`) | wyłączenie przywracania stanu AppKit | inaczej AppKit nadpisze geometrię z Darta |
| `selectOnly` + `count()` + `watchSingle()` | liczba z bazy jako strumień | `drift` odświeża po zmianie tabeli |
| `TrayIcon.setTitle` | napis obok ikony | macOS: `NSStatusItem`; Linux: `XAyatanaLabel`, zależnie od panelu |
| `didChangeDependencies` | teksty zależne od języka poza drzewem | wywoływane też po zmianie `Localizations` |
| `DropTarget(enable:)` | upuszczanie tylko z otwartym zadaniem | adres z providera |
| `uploadAttachment` | załącznik zadania | typ po zawartości (`415`), limit 10 MB (`413`) |
| `removeCurrentSnackBar()` | nowy komunikat od razu | `showSnackBar` ustawia w kolejce |

## Podsumowanie

1. Wersja desktopowa ma osobny punkt wejścia i ramę w `MaterialApp.router(builder:)`. Wersja webowa i 170 dotychczasowych testów nie widzą pakietów desktopowych; kontener z ustawieniami jest wspólny.
2. Menu i skróty stoją nad `Navigator`em, więc o ekranie dowiadują się od routera przez provider. Router powiadamia w trakcie budowania, a ekran z `push` ma adres w `ImperativeRouteMatch`. Jedna lista poleceń daje menu na pasku macOS, menu w oknie Linuksa i skróty.
3. Stan okna to geometria sprzed maksymalizacji i osobny stan maksymalizacji. Na macOS trzeba wyłączyć przywracanie stanu AppKit, które nadpisywało geometrię ustawioną z Darta; na Linuksie położenie zależy od menedżera okien.
4. Liczba zadań na dziś to zapytanie `drift` jako strumień, przeliczany o północy. Ikona pokazuje ją napisem i podpowiedzią w języku aplikacji, a zamknięcie okna chowa je dzięki `AppDelegate` na macOS i jednej instancji na Linuksie.
5. Pliki przeciągnięte na otwarte zadanie idą na serwer jako załączniki. Serwer rozpoznaje typ po zawartości i ma limit rozmiaru, więc aplikacja tłumaczy `415` i `413` na komunikaty, a za duży plik odrzuca, zanim go przeczyta.
6. Paczki `.dmg` i `.deb` robią skrypty z działu 4 z buildem z nowego punktu wejścia.

<!-- nawigacja -->

---

**Poprzedni moduł:** [4.3 Ciągła integracja](../04-dystrybucja/03-ci.md) · **Następna część:** [5. Flutter w przeglądarce](../../05-web/00-start/01-w-pigulce.md) · [Spis treści](../../README.md#część-4-flutter-na-desktopie-macos-i-linux)
