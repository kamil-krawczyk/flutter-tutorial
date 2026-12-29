---
id: "2.1"
title: "Pliki"
difficulty: "intermediate"
section: "02-dane"
prerequisites:
  - "Przeciągnij i upuść"
---

# 2.1 Pliki

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Przeciągnij i upuść](../01-okno/05-przeciagnij.md)
- **Cele nauki:**
  1. Otwierać i zapisywać pliki przez okna dialogowe systemu z pakietu `file_selector` i wiedzieć, które ich napisy da się przetłumaczyć
  2. Rozumieć piaskownicę macOS: uprawnienie do plików wybranych przez użytkownika, różnicę między `DebugProfile.entitlements` a `Release.entitlements` i to, czego brakuje po ponownym uruchomieniu
  3. Znać zachowanie okna GTK na Linuksie: modalność, pytanie o nadpisanie, GTK albo portal XDG
  4. Czytać i zapisywać tekst bez niespodzianek: UTF-8, końce linii, zapis atomowy
  5. Zapamiętywać ostatnio otwierane pliki i testować kod plików z atrapą platformy

---

Notatnik z modułu 1.5 przyjmuje upuszczone pliki, ale nie umie ich zapisać: „Zapisz” zapamiętuje tekst w pamięci. W tym module dostaje menu Plik jak w każdym edytorze: Otwórz…, Otwórz ostatnie, Zapisz i Zapisz jako…. Notatka otwarta z pliku nazywa się jak plik, a zapis trafia z powrotem na dysk.

Samo czytanie i pisanie to kilka wywołań `dart:io`, ale na desktopie dochodzą cztery problemy. Okno wyboru pliku należy do systemu, a Flutter go nie ma. Na macOS aplikacja żyje w piaskownicy i bez zgody użytkownika nie przeczyta niczego poza swoim katalogiem, a po ponownym uruchomieniu traci dostęp nawet do plików, które użytkownik wcześniej wybrał. Pliki z innych systemów mają inne końce linii. A zapis przerwany w połowie potrafi zniszczyć plik.

Większość z nich nie ujawnia się przy pierwszej próbie na własnym komputerze i z własnym plikiem testowym. Wychodzą później: w wersji release, po ponownym uruchomieniu aplikacji albo przy pliku, który powstał w innym systemie.

## 1. Okno wyboru pliku: `file_selector`

Flutter nie ma okien dialogowych plików. Daje je pakiet `file_selector` zespołu Fluttera (1.1.0, 21.11.2025, BSD-3-Clause). Jak większość wtyczek składa się z części wspólnej i implementacji dla każdej platformy, które pub dobiera sam: `file_selector_macos` (0.9.5+2) pokazuje `NSOpenPanel` i `NSSavePanel`, a `file_selector_linux` (0.9.4+1) `GtkFileChooserNative`. Dart rozmawia z nimi przez kanał platformowy wygenerowany narzędziem Pigeon; kanały omawia [moduł 3.1](../03-natywne/01-kanaly.md), tu używasz gotowego API.

`file_selector` zwraca pliki jako `XFile` z pakietu `cross_file` 0.3, tak samo jak `desktop_drop` 0.8.4 z modułu 1.5. Dlatego tamten moduł został przy `desktop_drop` 0.8: z 0.9.x, które wymaga `cross_file` 0.4, `file_selector` by się nie zainstalował. Dodaj pakiet, a do testów jego interfejs platformy (sekcja 7):

```console
$ flutter pub add file_selector
$ flutter pub add dev:file_selector_platform_interface
```

> **Jak czytać kod.** Zmiany w znanych plikach są pokazane jako diff: linie z `+` dodajesz, z `-` usuwasz, pozostałe to kontekst. `…` oznacza pominięty fragment. Pełny plik po zmianach jest w rozwijanej sekcji pod diffem albo na końcu sekcji.

```diff
 dependencies:
   desktop_drop: ^0.8.4
+  file_selector: ^1.1.0
   flutter:
     sdk: flutter
 …
   shared_preferences_platform_interface: ^2.4.2
+  file_selector_platform_interface: ^2.7.0
```

Notatnikowi wystarczą trzy funkcje:

| Funkcja | Okno | Wynik |
|---|---|---|
| `openFile(acceptedTypeGroups:, initialDirectory:, confirmButtonText:)` | otwieranie jednego pliku | `XFile?` |
| `getSaveLocation(acceptedTypeGroups:, initialDirectory:, suggestedName:, confirmButtonText:)` | zapis: miejsce i nazwa | `FileSaveLocation?` (pole `path`) |
| `getDirectoryPath(initialDirectory:, confirmButtonText:)` | wybór katalogu | `String?` |

`null` znaczy, że użytkownik kliknął Anuluj. Filtr typów to lista `XTypeGroup(label:, extensions:)`; rozszerzenia możesz podać z kropką albo bez, bo `XTypeGroup` sam ją usuwa (`_removeLeadingDots` w `x_type_group.dart`). Notatnik używa listy `rozszerzeniaNotatek` (`['.txt', '.md']`) z modułu 1.5.

Których napisów okna dotyczą tłumaczenia aplikacji? Tylko dwóch: tekstu przycisku zatwierdzenia (`confirmButtonText`) i nazwy filtru (`label`, widocznej na Linuksie). Parametru z tytułem API nie ma. Resztę napisów rysuje system, a na Linuksie część z nich wpisał na stałe sam pakiet, co pokazuje sekcja 3.

## 2. macOS: panele i piaskownica

`file_selector_macos` ustawia w panelu `directoryURL`, `nameFieldStringValue`, `prompt` (przycisk zatwierdzenia) i `allowedContentTypes` (z rozszerzeń przez `UTType(filenameExtension:)`), a potem pokazuje go jako arkusz wysuwany z paska tytułu okna:

```swift zrodlo
    if let window = window {
      panel.beginSheetModal(for: window, completionHandler: completionAdapter)
    } else {
      completionAdapter(panel.runModal())
    }
```

`beginSheetModal(for:)` od razu wraca, więc wątek główny, na którym działa też Dart (moduł 0.1), się nie blokuje; wynik przychodzi w domknięciu i kończy `Future` w Darcie. Nazwa filtru (`label`) na macOS nigdzie się nie pokazuje: panel dostaje tylko sumę dozwolonych typów ze wszystkich grup.

### Uprawnienie: pliki wybrane przez użytkownika

Po dodaniu pakietu okno jeszcze nie działa: po wybraniu Plik > Otwórz… panel się nie pojawia, a `Future` z `openFile` nigdy się nie kończy. Przyczynę widać w dzienniku systemu (`log show --predicate 'process == "pulpit"'`):

```text
[com.apple.AppKit:OpenSavePanels] Unable to display open panel: your app is missing the User Selected File Read app sandbox entitlement. Please ensure that your app's target capabilities include the proper entitlements.
```

> **Pułapka:** AppKit w tej sytuacji nie woła domknięcia z `beginSheetModal`, więc `await openFile(…)` czeka w nieskończoność. Nie ma wyjątku ani komunikatu w konsoli `flutter run`, tylko wpis w dzienniku systemu.

`pulpit` działa w piaskownicy (App Sandbox, `com.apple.security.app-sandbox` w obu plikach uprawnień z `flutter create`). Aplikacja w piaskownicy widzi tylko swój kontener w `~/Library/Containers/pl.tutorial.pulpit` i pliki, do których dostała dostęp. Okno otwierania i zapisu to sposób na taki dostęp: pokazuje je osobny proces systemu, a wybrany plik system dopisuje do piaskownicy aplikacji (dokumentacja Apple [Accessing files from the macOS App Sandbox](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox)). Warunek: aplikacja ma uprawnienie `com.apple.security.files.user-selected.read-write` (albo `read-only`, jeśli tylko czyta). Dopisz je do **obu** plików:

```diff
 <plist version="1.0">
 <dict>
 	<key>com.apple.security.app-sandbox</key>
+	<true/>
+	<key>com.apple.security.files.user-selected.read-write</key>
 	<true/>
 	<key>com.apple.security.cs.allow-jit</key>
 	<true/>
```

```diff
 <dict>
 	<key>com.apple.security.app-sandbox</key>
 	<true/>
+	<key>com.apple.security.files.user-selected.read-write</key>
+	<true/>
 </dict>
 </plist>
```

Dlaczego dwa pliki? Projekt Xcode z `flutter create` podpisuje konfiguracje Debug i Profile plikiem `DebugProfile.entitlements`, a Release plikiem `Release.entitlements` (`CODE_SIGN_ENTITLEMENTS` w `macos/Runner.xcodeproj/project.pbxproj`). `DebugProfile` ma dodatkowo `com.apple.security.cs.allow-jit` i `com.apple.security.network.server`, których potrzebuje tryb debug (kompilator JIT Darta, połączenie z narzędziami). Uprawnienie dopisane tylko do jednego pliku to częsty błąd: `flutter run` działa, a zbudowana wersja release nie. Co trafiło do podpisu, pokazuje `codesign`:

```console
$ flutter build macos -t lib/m2_1/notatnik_z_plikami.dart
$ codesign -d --entitlements - build/macos/Build/Products/Release/pulpit.app
…
[Dict]
	[Key] com.apple.security.app-sandbox
	[Value]
		[Bool] true
	[Key] com.apple.security.files.user-selected.read-write
	[Value]
		[Bool] true
…
```

### Język panelu

Po dodaniu uprawnienia panel się pojawia, ale jego napisy są po angielsku nawet przy polskim języku systemu: „Save As:”, „Tags:”, „Where:”, „Cancel”. Po polsku jest tylko przycisk „Zapisz”, bo przyszedł z Darta. Resztę rysuje AppKit w języku, który wybiera z lokalizacji zadeklarowanych przez aplikację. `Info.plist` z `flutter create` ma tylko `CFBundleDevelopmentRegion` (angielski), więc system uznaje aplikację za angielską. Lista `CFBundleLocalizations` mówi mu, że aplikacja zna też polski:

```diff
 <dict>
 	<key>CFBundleDevelopmentRegion</key>
 	<string>$(DEVELOPMENT_LANGUAGE)</string>
+	<key>CFBundleLocalizations</key>
+	<array>
+		<string>en</string>
+		<string>pl</string>
+	</array>
 	<key>CFBundleExecutable</key>
 	<string>$(EXECUTABLE_NAME)</string>
 	<key>CFBundleIconFile</key>
```

Po tej zmianie ten sam panel ma „Zachowaj jako:”, „Tagi:”, „Gdzie:” i „Anuluj”. Język aplikacji we Flutterze dalej wybiera `localeListResolutionCallback` (moduł 0.2); `CFBundleLocalizations` dotyczy tylko napisów systemu. Dopisuj tu każdy język, który mają twoje pliki ARB. Panel zapisu sam pyta, czy zastąpić istniejący plik, więc na macOS notatnik o to nie pyta.

![Notatnik na macOS z arkuszem zapisu: przycisk „Zapisz” z tłumaczeń aplikacji, pola „Zachowaj jako”, „Tagi”, „Gdzie” i przycisk „Anuluj” po polsku od systemu](img/m2_1_zapisz_macos.png)

### Po ponownym uruchomieniu

Dostęp z panelu trwa do zakończenia aplikacji. Po ponownym uruchomieniu ta sama ścieżka, np. z listy ostatnich plików, kończy się błędem. Tak wygląda odczyt pliku spoza kontenera w uruchomionej aplikacji z piaskownicą (początek ścieżki skrócony):

```text
PathAccessException: Cannot open file, path = '~/…/pliki_proba/lista.txt' (OS Error: Operation not permitted, errno = 1)
```

`PathAccessException` to podklasa `FileSystemException` z `dart:io`. macOS ma na to mechanizm: **zakładki z zakresem bezpieczeństwa** (security-scoped bookmarks). Gdy aplikacja ma dostęp do pliku, `URL.bookmarkData(options: .withSecurityScope, …)` tworzy dla niego kilkaset bajtów, które można zapisać w preferencjach. Po ponownym uruchomieniu `URL(resolvingBookmarkData:…)` i `startAccessingSecurityScopedResource()` przywracają dostęp bez pytania użytkownika.

`file_selector` zakładek nie tworzy: zwraca tylko ścieżki, a w jego API nie ma nic o zakresie bezpieczeństwa. Zakładkę trzeba utworzyć kodem natywnym, póki dostęp z panelu trwa, a to oznacza własny kanał do Swifta. Tak też robi `desktop_drop` z modułu 1.5: dla upuszczonych plików spoza kontenera daje zakładkę w `extraAppleBookmark` i funkcję do jej otwarcia, ale dla plików z panelu jej nie dostaniesz. Własne kanały poznasz w [module 3.1](../03-natywne/01-kanaly.md).

Notatnik zostaje więc przy ścieżkach, a skutki są takie:

- Na Linuksie lista ostatnich działa w pełni: po ponownym uruchomieniu plik otwiera się od razu.
- W piaskownicy macOS plik z listy otwiera się od razu tylko w tym samym uruchomieniu, w którym użytkownik wybrał go w panelu. Po ponownym uruchomieniu odczyt kończy się `PathAccessException`, a notatnik otwiera wtedy panel w katalogu tego pliku: użytkownik wskazuje go jeszcze raz jednym kliknięciem i dostęp wraca do końca działania aplikacji.
- Pliki w kontenerze aplikacji działają zawsze, ale użytkownik zwykle tam niczego nie zapisuje.

Panel działa w osobnym procesie systemu, więc test nie wybierze w nim pliku. Cykl „wybór → zapis → lista ostatnich” testuj z atrapą okien (sekcja 7), a sam panel i uprawnienia sprawdzaj ręcznie na zbudowanej aplikacji.

## 3. Linux: `GtkFileChooserNative`

`file_selector_linux` tworzy okno funkcją `gtk_file_chooser_native_new` i pokazuje je przez `gtk_native_dialog_run`:

```cpp zrodlo
  g_autoptr(GtkFileChooserNative) dialog =
      GTK_FILE_CHOOSER_NATIVE(gtk_file_chooser_native_new(
          title, window, action, confirm_button_text, "_Cancel"));
```

Trzy rzeczy wynikają z tego kodu i z GTK 3.24.

**Okno jest modalne.** `gtk_native_dialog_run` (`gtknativedialog.c`) na czas działania ustawia `modal` na `TRUE` i kręci własną pętlę zdarzeń aż do odpowiedzi. Okno dostaje `_NET_WM_STATE_MODAL` i `WM_TRANSIENT_FOR` wskazujące okno notatnika (widać to w `xprop`), więc menedżer okien trzyma je nad notatnikiem. Według dokumentacji tej funkcji pętla „nie pozwala użytkownikowi działać w innych oknach tej samej grupy”, ale dalej obsługuje m.in. liczniki czasu i upuszczanie (DND).

**Tytuł i Anuluj są po angielsku.** Tytuł wpisał pakiet na stałe: „Open File”, „Save File” albo „Choose Directory”. Przycisk Anuluj to dosłowne `"_Cancel"`, a GTK tłumaczy tylko własny napis domyślny, nie tekst podany przez aplikację (`gtkfilechoosernative.c`). Po polsku są tylko przycisk zatwierdzenia i nazwa filtru z tłumaczeń notatnika. Napisy samego GTK („Recent”, „Home”, „Other Locations”) tłumaczy `gettext` z domeny `gtk30` (`/usr/share/locale/pl/LC_MESSAGES/gtk30.mo`); w systemie, z którego pochodzi zrzut, tych plików nie ma, więc też są po angielsku.

![Okno „Open File” GTK na Linuksie w katalogu bieżącej notatki: widać lista.txt i windows.txt, filtr „Notatki (.txt, .md)” i przycisk „Otwórz” z tłumaczeń aplikacji, tytuł i „Cancel” po angielsku](img/m2_1_otworz_linux.png)

**Zapis nie pyta o nadpisanie.** Właściwość `do-overwrite-confirmation` ma w GTK domyślnie wartość `FALSE` (`gtkfilechooser.c`), a pakiet jej nie ustawia. Wybranie w oknie zapisu istniejącego pliku od razu zwraca jego ścieżkę. Bez dodatkowego kodu „Zapisz jako…” po cichu zastąpiłoby plik, dlatego na Linuksie notatnik pyta sam (sekcja 6): „Plik kopia.txt już istnieje. Zastąpić go?” z przyciskami Anuluj i Zastąp.

### GTK czy portal XDG?

„Native” w nazwie znaczy: GTK wybierze najlepsze okno dla środowiska. W GTK 3.24 (`gtkfilechoosernative.c`) na Linuksie są dwie możliwości. Jeśli `gtk_should_use_portal()` w [`gtkprivate.c`](https://gitlab.gnome.org/GNOME/gtk/-/blob/3.24.38/gtk/gtkprivate.c#L272) zwróci prawdę, okno pokazuje osobny proces przez portal XDG (`org.freedesktop.portal.FileChooser` na szynie D-Bus), a według dokumentacji w tym pliku „może to być albo nie być okno GTK”, zależnie od środowiska. W przeciwnym razie GTK pokazuje we własnym procesie zwykły `GtkFileChooserDialog`. Portal jest używany tylko wtedy, gdy aplikacja działa we Flatpaku (istnieje plik `flatpak-info` w katalogu `$XDG_RUNTIME_DIR`) albo gdy zmienna środowiskowa `GTK_USE_PORTAL` ma wartość `1`. Zwykła aplikacja z paczki `.deb` dostaje więc okno GTK. Opis i zrzuty w tym module dotyczą wariantu bez portalu.

Cały cykl na Linuksie przejdziesz samą klawiaturą: Ctrl+O, Ctrl+L, wpisanie ścieżki, Enter. Plik z końcami linii `\r\n` otwiera się jako notatka „windows.txt”, Zapisz jako… proponuje katalog i nazwę bieżącego pliku, kopia trafia na dysk z `\r\n` (sprawdzisz to poleceniem `od -c`), zapis na istniejący plik pokazuje pytanie notatnika, a lista ostatnich przetrwa ponowne uruchomienie i otwiera pliki bez okna dialogowego.

Przy okazji: każdy plik wybrany w oknie GTK trafia do systemowej listy ostatnich plików, `~/.local/share/recently-used.xbel`. To lista menedżera plików i innych aplikacji GTK, niezależna od listy notatnika z sekcji 6.

## 4. Tekst w pliku: kodowanie i końce linii

Plik to bajty, a edytor potrzebuje tekstu. Notatnik zakłada UTF-8 i nie zgaduje innych kodowań. `utf8.decode` z `dart:convert` jest surowy: bajty, które nie są poprawnym UTF-8 (np. polskie litery w ISO-8859-2, gdzie „ż” to bajt `0xBF`), dają `FormatException`, a nie tekst z krzaczkami. Notatnik zamieni ten wyjątek na komunikat „latin2.txt: to nie jest tekst UTF-8”. Z kolei znacznik BOM (`EF BB BF`) na początku pliku `utf8.decode` sam pomija; tak mówi dokumentacja `Utf8Codec.decode`. `dart:convert` zna jeszcze tylko `latin1` i `ascii`; innych kodowań nie ma.

Końce linii to drugi problem. Linux i macOS kończą linie znakiem `\n`, Windows parą `\r\n`. Flutter wyświetla oba poprawnie: `a\r\nb` to w akapicie dwie linie, tak jak `a\nb`. Kłopot zaczyna się przy edycji: Enter w polu tekstowym zawsze wstawia samo `\n`. Na macOS robi to embedder (`FlutterTextInputPlugin.mm`):

```objc zrodlo
    [self insertText:@"\n" replacementRange:self.selectedRange];
```

a na Linuksie `fl_text_input_handler.cc`:

```cpp zrodlo
          self->text_model->AddCodePoint('\n');
```

Plik z Windows po edycji miałby więc pomieszane końce linii. Dlatego notatnik przy odczycie zamienia `\r\n` na `\n`, zapamiętuje, którego końca używał plik, i przy zapisie zamienia z powrotem. Obie funkcje są czyste (bez wejścia i wyjścia), więc łatwo je testować:

```dart
// plik: lib/m2_1/tekst_pliku.dart
import 'dart:convert';
import 'dart:typed_data';

/// Tekst pliku po odczycie: końce linii zamienione na '\n' i koniec linii,
/// którego używał plik.
typedef TekstPliku = ({String tekst, String koniecLinii});

/// Dekoduje bajty pliku jako UTF-8 (BOM na początku pomija utf8.decode)
/// i zamienia '\r\n' na '\n'. Rzuca [FormatException], gdy bajty nie są
/// poprawnym UTF-8.
TekstPliku odczytajTekst(Uint8List bajty) {
  final tekst = utf8.decode(bajty);
  if (!tekst.contains('\r\n')) return (tekst: tekst, koniecLinii: '\n');
  return (tekst: tekst.replaceAll('\r\n', '\n'), koniecLinii: '\r\n');
}

/// Zamienia tekst z edytora na bajty pliku (UTF-8 bez BOM) z końcem linii
/// [koniecLinii].
Uint8List zakodujTekst(String tekst, String koniecLinii) => utf8.encode(
  koniecLinii == '\n' ? tekst : tekst.replaceAll('\n', koniecLinii),
);
```

Ścieżkę i koniec linii pliku przechowuje notatka. `Notatka` dostaje dwa pola, getter `nazwa` (ostatni człon ścieżki) i metodę `kopia`, żeby zmiana tekstu nie gubiła ścieżki. `otworz` z modułu 1.5 przyjmuje teraz opcjonalnie ścieżkę i koniec linii, a nowa metoda `zapisano` oznacza notatkę jako zapisaną w danym pliku. Szuka notatki po numerze, nie bierze bieżącej, bo zapis jest asynchroniczny i w tym czasie użytkownik mógł wybrać inną notatkę.

```diff
 
 part 'notatnik.g.dart';
 
-/// Jedna otwarta notatka. Do czasu zapisu do pliku (moduł 2.1) notatka
+/// Jedna otwarta notatka. Dopóki nie ma pliku ([sciezka] równa null),
 /// nazywa się „Bez nazwy N”, a „zapis” zapamiętuje tekst w pamięci.
 @immutable
 class Notatka {
-  const Notatka({required this.numer, this.tekst = '', this.zapisany = ''});
+  const Notatka({
+    required this.numer,
+    this.tekst = '',
+    this.zapisany = '',
+    this.sciezka,
+    this.koniecLinii = '\n',
+  });
 
   final int numer;
   final String tekst;
   final String zapisany;
 
+  /// Plik notatki (moduł 2.1) albo null.
+  final String? sciezka;
+
+  /// Koniec linii w pliku: '\n' albo '\r\n'. Tekst w edytorze ma zawsze '\n'.
+  final String koniecLinii;
+
   bool get niezapisana => tekst != zapisany;
+
+  /// Nazwa pliku bez katalogu (macOS i Linux dzielą ścieżki znakiem /).
+  String? get nazwa => sciezka?.substring(sciezka!.lastIndexOf('/') + 1);
+
+  Notatka kopia({String? tekst, String? zapisany, String? sciezka}) => Notatka(
+    numer: numer,
+    tekst: tekst ?? this.tekst,
+    zapisany: zapisany ?? this.zapisany,
+    sciezka: sciezka ?? this.sciezka,
+    koniecLinii: koniecLinii,
+  );
 }
 
 /// Otwarte notatki i indeks wybranej (null, gdy nic nie jest otwarte).
 …
   }
 
   /// Otwiera tekst (np. z upuszczonego pliku) jako nową, niezmienioną notatkę.
-  void otworz(String tekst) {
+  void otworz(String tekst, {String? sciezka, String koniecLinii = '\n'}) {
     nowa();
     _zmienBiezaca(
-      (notatka) => Notatka(numer: notatka.numer, tekst: tekst, zapisany: tekst),
+      (notatka) => Notatka(
+        numer: notatka.numer,
+        tekst: tekst,
+        zapisany: tekst,
+        sciezka: sciezka,
+        koniecLinii: koniecLinii,
+      ),
     );
   }
 
 …
   void wybierz(int indeks) =>
       state = StanNotatnika(notatki: state.notatki, wybrana: indeks);
 
-  void zmienTekst(String tekst) => _zmienBiezaca(
-    (notatka) =>
-        Notatka(numer: notatka.numer, tekst: tekst, zapisany: notatka.zapisany),
-  );
+  void zmienTekst(String tekst) =>
+      _zmienBiezaca((notatka) => notatka.kopia(tekst: tekst));
 
-  void zapisz() => _zmienBiezaca(
-    (notatka) => Notatka(
-      numer: notatka.numer,
-      tekst: notatka.tekst,
-      zapisany: notatka.tekst,
-    ),
-  );
+  void zapisz() =>
+      _zmienBiezaca((notatka) => notatka.kopia(zapisany: notatka.tekst));
+
+  /// Notatka [numer] trafiła do pliku [sciezka] z treścią [tekst]. Szuka jej
+  /// po numerze, bo w czasie zapisu użytkownik mógł wybrać inną notatkę.
+  void zapisano(int numer, {required String sciezka, required String tekst}) {
+    state = StanNotatnika(
+      notatki: [
+        for (final notatka in state.notatki)
+          notatka.numer == numer
+              ? notatka.kopia(zapisany: tekst, sciezka: sciezka)
+              : notatka,
+      ],
+      wybrana: state.wybrana,
+    );
+  }
 
   /// Zamyka wybraną notatkę i wybiera sąsiednią (albo nic).
   void zamknij() {
```

Na liście notatek, w podglądzie przeciągania (moduł 1.5) i w oknie informacji (moduł 1.4) notatka z plikiem pokazuje nazwę pliku zamiast „Bez nazwy N”. W każdym z tych miejsc zmienia się jedna linia, np. w `lib/m1_4/lista_myszy.dart`:

```diff
             onSecondaryTapUp: (szczegoly) =>
                 _otworzMenu(szczegoly.localPosition),
             child: ListTile(
-              title: Text(l10n.menuBezNazwy(notatka.numer)),
+              title: Text(notatka.nazwa ?? l10n.menuBezNazwy(notatka.numer)),
               trailing: _najechana
                   ? IconButton(
                       icon: const Icon(Icons.close),
```

Tak samo w `lib/m1_4/informacje.dart` (`title: Text(notatka.nazwa ?? l10n.menuBezNazwy(notatka.numer))`) i w `lib/m1_5/lista_przeciagana.dart` (`notatka.nazwa ?? context.l10n.menuBezNazwy(notatka.numer)` w `feedback`).

## 5. Zapis atomowy

`File.writeAsBytes` otwiera plik, obcina go do zera i zapisuje nowe bajty. Jeśli aplikacja padnie albo skończy się miejsce na dysku w połowie zapisu, na dysku zostaje pusty albo ucięty plik, a starej wersji już nie ma. Bezpieczniej zapisać bajty do pliku tymczasowego w tym samym katalogu i dopiero potem zamienić go z docelowym przez `rename`. Na macOS i Linuksie `File.rename` to wywołanie systemowe `rename`, które podmienia istniejący plik docelowy w jednym kroku: inny program widzi albo stary plik, albo nowy, nigdy połowę. Plik tymczasowy musi leżeć na tym samym systemie plików co docelowy, dlatego obok niego, a nie w `/tmp`.

`flush: true` każe poczekać, aż system zapisze dane na dysk, zanim `rename` je podmieni. Bez tego po awarii zasilania mógłby zostać nowy, ale pusty plik.

```dart
// plik: lib/m2_1/zapis.dart
import 'dart:io';
import 'dart:typed_data';

/// Zapisuje plik tak, żeby nigdy nie został w połowie zapisany: bajty
/// trafiają najpierw do pliku tymczasowego w tym samym katalogu, a potem
/// rename zamienia go z docelowym w jednym kroku.
Future<void> zapiszAtomowo(String sciezka, Uint8List bajty) async {
  final tymczasowy = File('$sciezka.zapis');
  try {
    await tymczasowy.writeAsBytes(bajty, flush: true);
    await tymczasowy.rename(sciezka);
  } on PathAccessException {
    // Brak prawa do tworzenia plików w katalogu (np. piaskownica macOS
    // daje dostęp tylko do wybranego pliku): zapis wprost.
    await _usun(tymczasowy);
    await File(sciezka).writeAsBytes(bajty, flush: true);
  } on FileSystemException {
    // Np. brak miejsca na dysku: oryginał zostaje nietknięty.
    await _usun(tymczasowy);
    rethrow;
  }
}

Future<void> _usun(File plik) async {
  try {
    await plik.delete();
  } on FileSystemException {
    // Pliku nie ma albo nie da się go usunąć: ważniejszy jest pierwszy błąd.
  }
}
```

Po co rezerwowy zapis bezpośrednio do pliku? Piaskownica macOS rozszerza dostęp tylko o wybrany plik, a nie o jego katalog (dokumentacja Apple, strona podlinkowana w sekcji 2; wyjątkiem jest wybór katalogu w panelu). Pliku `notatka.txt.zapis` obok wybranego aplikacja nie utworzy, więc zostaje zwykły zapis. To samo dzieje się w katalogu bez prawa zapisu dla użytkownika (np. z prawami `555`), i tak najłatwiej przetestować tę drogę. Na Linuksie zapis atomowy widać po numerze i-węzła (`stat -c %i`): po Ctrl+S plik ma nowy numer, a w katalogu nie zostaje plik tymczasowy.

Rezerwa działa tylko przy braku uprawnień (`PathAccessException`). Zapis bezpośredni obcina oryginał, więc przy innym błędzie, np. gdy zabraknie miejsca na dysku, zniszczyłby starą wersję, a nowej i tak by nie zapisał. Funkcja usuwa wtedy niedokończony plik `.zapis` i zgłasza błąd, a notatka na dysku zostaje taka, jaka była.

Zapis przez `rename` ma też swoją cenę: tworzy nowy plik. Oryginalne uprawnienia (np. `600`), twarde dowiązania i rozszerzone atrybuty nie przechodzą na nowy plik, a `dart:io` nie ma funkcji do ustawiania uprawnień. Jeśli ścieżka jest dowiązaniem symbolicznym, `rename` zastąpi samo dowiązanie zwykłym plikiem, a plik, na który wskazywało, zostanie ze starą treścią. Dla notatek to akceptowalne; edytor plików konfiguracyjnych musiałby to obsłużyć.

## 6. Ostatnio otwierane i polecenia menu

### Lista ostatnich plików

`OstatnioOtwierane` to lista ścieżek najwyżej pięciu plików w preferencjach (`SharedPreferencesWithCache` z modułu 1.1), najnowsza pierwsza, bez powtórzeń. Preferencje mają gotowe metody dla list tekstów (`getStringList`, `setStringList`), więc własny format nie jest potrzebny. Provider ma `keepAlive`, bo lista ma żyć przez całe działanie aplikacji, także gdy menu jest zamknięte.

```dart
// plik: lib/m2_1/ostatnie.dart
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_1/preferencje.dart';

part 'ostatnie.g.dart';

/// Lista „Otwórz ostatnie”: ścieżki plików, najnowszy pierwszy, bez
/// powtórzeń. W piaskownicy macOS sama ścieżka nie przywraca dostępu
/// po ponownym uruchomieniu (moduł 2.1, sekcja 2).
@Riverpod(keepAlive: true)
class OstatnioOtwierane extends _$OstatnioOtwierane {
  static const klucz = 'pliki.ostatnie';
  static const najwyzej = 5;

  @override
  List<String> build() =>
      ref.watch(preferencjeProvider).getStringList(klucz) ?? const [];

  Future<void> dodaj(String sciezka) => _ustaw(
    [sciezka, ...state.where((s) => s != sciezka)].take(najwyzej).toList(),
  );

  Future<void> usun(String sciezka) =>
      _ustaw([...state.where((s) => s != sciezka)]);

  Future<void> _ustaw(List<String> sciezki) async {
    state = sciezki;
    await ref.read(preferencjeProvider).setStringList(klucz, sciezki);
  }
}
```

### Polecenia menu Plik

`PlikiNotatnika` łączy okna, odczyt, zapis i listę ostatnich w polecenia menu. Dostaje `Ref` z providera, więc sięga po notatnik i listę ostatnich. Teksty okien potrzebują tłumaczeń, a `PlikiNotatnika` nie ma `BuildContext`, więc ekran podaje `AppLocalizations` w argumencie.

Otwieranie: `openFile` z filtrem notatek zaczyna w katalogu pliku bieżącej notatki (`initialDirectory`), a `wczytaj` czyta bajty, dekoduje je i otwiera notatkę (albo wybiera już otwartą, jeśli to ten sam plik) i dopisuje plik do ostatnich. `wczytaj` jest publiczne, bo przyda się też w ćwiczeniu 3.

`otworzOstatni` rozróżnia dwa błędy. Brak dostępu (`PathAccessException`, piaskownica macOS po ponownym uruchomieniu, sekcja 2) otwiera okno otwierania w katalogu pliku, a plik zostaje na liście. Każdy inny błąd (pliku już nie ma, nie jest UTF-8) usuwa plik z listy i idzie dalej do ekranu:

```dart nocheck
    } on BladPliku catch (blad) {
      if (blad.przyczyna is PathAccessException) {
        // Brak dostępu, np. w piaskownicy macOS po ponownym uruchomieniu:
        // okno otwierania w katalogu pliku, żeby użytkownik wskazał go znowu.
        return otworz(l10n, katalog: katalogPliku(sciezka));
      }
      await _ostatnie.usun(sciezka); // pliku nie ma albo jest uszkodzony
      rethrow;
    }
```

Zapis: `zapisz` bez pliku zachowuje się jak `zapiszJako`, a `zapiszJako` proponuje nazwę bieżącego pliku albo „Bez nazwy N.txt” i katalog bieżącego pliku. Na Linuksie, gdy wybrany plik istnieje, pyta funkcję `czyNadpisac` od ekranu (sekcja 3); na macOS zapytał już panel. Do pliku trafia tekst notatki z chwili rozpoczęcia zapisu, a `zapisano` oznacza jako zapisany właśnie ten tekst. Jeśli użytkownik coś dopisze w trakcie zapisu, notatka zostanie słusznie oznaczona jako zmieniona.

Każdy błąd wejścia i wyjścia wychodzi z `PlikiNotatnika` jako `BladPliku` ze ścieżką i przyczyną, a `komunikatBledu` zamienia go na tekst dla użytkownika. Powód pochodzi od systemu (`osError.message`, np. „Operation not permitted”) i jest w języku systemu, nie aplikacji; nazwa pliku i reszta zdania pochodzą z tłumaczeń.

<details><summary>Pełny plik: <code>lib/m2_1/pliki_notatnika.dart</code> (164 linie)</summary>

```dart
// plik: lib/m2_1/pliki_notatnika.dart
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/app_localizations.dart';
import '../m1_2/notatnik.dart';
import '../m1_5/pliki.dart' show rozszerzeniaNotatek;
import 'ostatnie.dart';
import 'tekst_pliku.dart';
import 'zapis.dart';

part 'pliki_notatnika.g.dart';

/// Nazwa pliku bez katalogu (macOS i Linux dzielą ścieżki znakiem /).
String nazwaPliku(String sciezka) =>
    sciezka.substring(sciezka.lastIndexOf('/') + 1);

/// Katalog pliku: tam zaczynają okna dialogowe.
String katalogPliku(String sciezka) =>
    sciezka.substring(0, sciezka.lastIndexOf('/'));

/// Błąd odczytu albo zapisu pliku [sciezka]. [przyczyna] to wyjątek
/// z dart:io (FileSystemException) albo dekodowania (FormatException).
class BladPliku implements Exception {
  const BladPliku(this.sciezka, this.przyczyna);

  final String sciezka;
  final Object przyczyna;
}

/// Komunikat dla użytkownika: nazwa pliku i powód (powód od systemu).
String komunikatBledu(AppLocalizations l10n, BladPliku blad) {
  final nazwa = nazwaPliku(blad.sciezka);
  return switch (blad.przyczyna) {
    FormatException() => l10n.plikiNieUtf8(nazwa),
    FileSystemException(:final osError, :final message) => l10n.plikiBlad(
      nazwa,
      osError?.message ?? message,
    ),
    final inna => l10n.plikiBlad(nazwa, '$inna'),
  };
}

/// Pytanie, czy zastąpić istniejący plik [nazwa]; zadaje je ekran.
typedef CzyNadpisac = Future<bool> Function(String nazwa);

@Riverpod(keepAlive: true)
PlikiNotatnika plikiNotatnika(Ref ref) => PlikiNotatnika(ref);

/// Polecenia menu Plik, które czytają i zapisują pliki na dysku.
class PlikiNotatnika {
  PlikiNotatnika(this._ref);

  final Ref _ref;

  Notatnik get _notatnik => _ref.read(notatnikProvider.notifier);
  OstatnioOtwierane get _ostatnie =>
      _ref.read(ostatnioOtwieraneProvider.notifier);

  /// Plik > Otwórz… [katalog] to miejsce startu okna (domyślnie katalog
  /// pliku bieżącej notatki).
  Future<void> otworz(AppLocalizations l10n, {String? katalog}) async {
    final plik = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: l10n.plikiFiltr, extensions: rozszerzeniaNotatek),
      ],
      initialDirectory: katalog ?? _katalogBiezacej(),
      confirmButtonText: l10n.plikiPrzyciskOtworz,
    );
    if (plik == null) return; // Anuluj
    await wczytaj(plik.path);
  }

  /// Plik > Otwórz ostatnie > [sciezka].
  Future<void> otworzOstatni(AppLocalizations l10n, String sciezka) async {
    try {
      await wczytaj(sciezka);
    } on BladPliku catch (blad) {
      if (blad.przyczyna is PathAccessException) {
        // Brak dostępu, np. w piaskownicy macOS po ponownym uruchomieniu:
        // okno otwierania w katalogu pliku, żeby użytkownik wskazał go znowu.
        return otworz(l10n, katalog: katalogPliku(sciezka));
      }
      await _ostatnie.usun(sciezka); // pliku nie ma albo jest uszkodzony
      rethrow;
    }
  }

  /// Plik > Zapisz: do pliku notatki, a gdy go nie ma, jak Zapisz jako…
  Future<void> zapisz(AppLocalizations l10n, CzyNadpisac czyNadpisac) async {
    final notatka = _ref.read(notatnikProvider).biezaca;
    if (notatka == null) return;
    final sciezka = notatka.sciezka;
    if (sciezka == null) return zapiszJako(l10n, czyNadpisac);
    await _zapisz(notatka, sciezka);
  }

  /// Plik > Zapisz jako…
  Future<void> zapiszJako(
    AppLocalizations l10n,
    CzyNadpisac czyNadpisac,
  ) async {
    final notatka = _ref.read(notatnikProvider).biezaca;
    if (notatka == null) return;
    final miejsce = await getSaveLocation(
      initialDirectory: _katalogBiezacej(),
      suggestedName: notatka.nazwa ?? '${l10n.menuBezNazwy(notatka.numer)}.txt',
      confirmButtonText: l10n.menuZapisz,
    );
    if (miejsce == null) return; // Anuluj
    final sciezka = miejsce.path;
    // Okno GTK z file_selector nie pyta o nadpisanie; panel macOS pyta sam.
    if (defaultTargetPlatform == TargetPlatform.linux &&
        await File(sciezka).exists() &&
        !await czyNadpisac(nazwaPliku(sciezka))) {
      return;
    }
    await _zapisz(notatka, sciezka);
    await _ostatnie.dodaj(sciezka);
  }

  /// Otwiera plik o znanej ścieżce jako notatkę (albo wybiera już otwarty)
  /// i dopisuje go do ostatnich.
  Future<void> wczytaj(String sciezka) async {
    final otwarte = _ref.read(notatnikProvider).notatki;
    final indeks = otwarte.indexWhere((n) => n.sciezka == sciezka);
    if (indeks >= 0) {
      _notatnik.wybierz(indeks); // już otwarty: bez drugiej kopii
    } else {
      final TekstPliku plik;
      try {
        plik = odczytajTekst(await File(sciezka).readAsBytes());
      } on Exception catch (e) {
        throw BladPliku(sciezka, e);
      }
      _notatnik.otworz(
        plik.tekst,
        sciezka: sciezka,
        koniecLinii: plik.koniecLinii,
      );
    }
    await _ostatnie.dodaj(sciezka);
  }

  String? _katalogBiezacej() {
    final sciezka = _ref.read(notatnikProvider).biezaca?.sciezka;
    return sciezka == null ? null : katalogPliku(sciezka);
  }

  Future<void> _zapisz(Notatka notatka, String sciezka) async {
    try {
      await zapiszAtomowo(
        sciezka,
        zakodujTekst(notatka.tekst, notatka.koniecLinii),
      );
    } on FileSystemException catch (e) {
      throw BladPliku(sciezka, e);
    }
    _notatnik.zapisano(notatka.numer, sciezka: sciezka, tekst: notatka.tekst);
  }
}
```

</details>

### Menu i skróty

`MenuNotatnika` z modułu 1.2 dostaje opcjonalny parametr `pliki` z poleceniami. Bez niego menu wygląda jak dotąd, więc wcześniejsze przykłady się nie zmieniają. Z nim w menu Plik pojawiają się Otwórz… (Cmd/Ctrl+O), podmenu Otwórz ostatnie i Zapisz jako… (Cmd/Ctrl+Shift+S), a „Zapisz” woła zapis do pliku zamiast zapisu w pamięci. Podmenu to `PlatformMenu` wewnątrz `PlatformMenu` na macOS i `SubmenuButton` w `MenuBar` na Linuksie. Pusta lista ostatnich pokazuje wyłączoną pozycję „Brak ostatnich plików” (pozycja bez `onSelected`/`onPressed` jest wyłączona, moduł 1.2).

```diff
     defaultTargetPlatform == TargetPlatform.macOS &&
     !const bool.fromEnvironment('MENU_W_OKNIE');
 
+/// Polecenia plików (moduł 2.1): Otwórz…, Otwórz ostatnie, Zapisz jako…
+/// i „Zapisz” do pliku zamiast zapisu w pamięci.
+typedef PoleceniaPlikow = ({
+  VoidCallback otworz,
+  List<({String nazwa, VoidCallback otworz})> ostatnie,
+  VoidCallback zapisz,
+  VoidCallback zapiszJako,
+});
+
 /// Menu notatnika: na pasku menu macOS albo jako pasek w oknie.
 class MenuNotatnika extends ConsumerWidget {
-  const MenuNotatnika({super.key, this.szukaj, required this.child});
+  const MenuNotatnika({
+    super.key,
+    this.szukaj,
+    this.pliki,
+    required this.child,
+  });
 
   final Widget child;
 
   /// Edycja > Znajdź (moduł 1.3); bez tego polecenia menu Edycja nie ma.
   final VoidCallback? szukaj;
+
+  /// Polecenia plików (moduł 2.1); bez nich menu Plik ma tylko Nowa,
+  /// Zapisz i Zamknij.
+  final PoleceniaPlikow? pliki;
 
   @override
   Widget build(BuildContext context, WidgetRef ref) {
 …
     final jezyk = Localizations.localeOf(context).languageCode;
 
     // Wspólne dla obu wersji menu: null wyłącza pozycję.
-    final zapisz = stan.biezaca?.niezapisana ?? false ? notatnik.zapisz : null;
+    final zapisz = stan.biezaca?.niezapisana ?? false
+        ? pliki?.zapisz ?? notatnik.zapisz
+        : null;
+    final zapiszJako = stan.biezaca == null ? null : pliki?.zapiszJako;
     final zamknij = stan.biezaca == null ? null : notatnik.zamknij;
     void przelaczListe() =>
         ref.read(pokazListeProvider.notifier).ustaw(!pokazListe);
 …
                 shortcut: skrot(LogicalKeyboardKey.keyN),
                 onSelected: notatnik.nowa,
               ),
+              if (pliki case final pliki?) ...[
+                PlatformMenuItem(
+                  label: l10n.plikiOtworz,
+                  shortcut: skrot(LogicalKeyboardKey.keyO),
+                  onSelected: pliki.otworz,
+                ),
+                PlatformMenu(
+                  label: l10n.plikiOstatnie,
+                  menus: [
+                    for (final plik in pliki.ostatnie)
+                      PlatformMenuItem(
+                        label: plik.nazwa,
+                        onSelected: plik.otworz,
+                      ),
+                    if (pliki.ostatnie.isEmpty)
+                      PlatformMenuItem(label: l10n.plikiBrakOstatnich),
+                  ],
+                ),
+              ],
               PlatformMenuItem(
                 label: l10n.menuZapisz,
                 shortcut: skrot(LogicalKeyboardKey.keyS),
                 onSelected: zapisz,
               ),
+              if (pliki != null)
+                PlatformMenuItem(
+                  label: l10n.plikiZapiszJako,
+                  shortcut: skrot(LogicalKeyboardKey.keyS, shift: true),
+                  onSelected: zapiszJako,
+                ),
               PlatformMenuItem(
                 label: l10n.menuZamknijNotatke,
                 shortcut: skrot(LogicalKeyboardKey.keyW),
 …
                   onPressed: notatnik.nowa,
                   child: Text(l10n.menuNowa),
                 ),
+                if (pliki case final pliki?) ...[
+                  MenuItemButton(
+                    shortcut: skrot(LogicalKeyboardKey.keyO),
+                    onPressed: pliki.otworz,
+                    child: Text(l10n.plikiOtworz),
+                  ),
+                  SubmenuButton(
+                    menuChildren: [
+                      for (final plik in pliki.ostatnie)
+                        MenuItemButton(
+                          onPressed: plik.otworz,
+                          child: Text(plik.nazwa),
+                        ),
+                      if (pliki.ostatnie.isEmpty)
+                        MenuItemButton(child: Text(l10n.plikiBrakOstatnich)),
+                    ],
+                    child: Text(l10n.plikiOstatnie),
+                  ),
+                ],
                 MenuItemButton(
                   shortcut: skrot(LogicalKeyboardKey.keyS),
                   onPressed: zapisz,
                   child: Text(l10n.menuZapisz),
                 ),
+                if (pliki != null)
+                  MenuItemButton(
+                    shortcut: skrot(LogicalKeyboardKey.keyS, shift: true),
+                    onPressed: zapiszJako,
+                    child: Text(l10n.plikiZapiszJako),
+                  ),
                 MenuItemButton(
                   shortcut: skrot(LogicalKeyboardKey.keyW),
                   onPressed: zamknij,
```

Ekran tego modułu to kopia `lib/m1_5/notatnik_przeciagany.dart` zapisana jako `lib/m2_1/notatnik_z_plikami.dart`. `main` tworzy preferencje przed `runApp` (lista ostatnich ma być znana przy pierwszej klatce menu). Dochodzą dwie intencje i skróty dla nich, akcje Otwórz, Zapisz i Zapisz jako, które wołają `PlikiNotatnika`, oraz parametr `pliki` menu. `_plik` wykonuje polecenie i pokazuje błąd w `SnackBar`; po `await` sprawdza `mounted`, bo ekran mógł w tym czasie zniknąć. `zapytajONadpisanie` to pytanie o nadpisanie z sekcji 3: zwykły `AlertDialog`, a zamknięcie go bez wyboru (Esc, kliknięcie obok) znaczy „nie zastępuj”.

```diff
 import 'package:flutter_riverpod/flutter_riverpod.dart';
 import 'package:material_ui/material_ui.dart';
+import 'package:shared_preferences/shared_preferences.dart';
 
 import '../m1_1/okno.dart' show oknoProvider;
+import '../m1_1/preferencje.dart';
 import '../m1_2/menu.dart';
 …
 import '../m1_4/powiekszenie.dart';
-import 'lista_przeciagana.dart';
-import 'upuszczanie.dart';
+import '../m1_5/lista_przeciagana.dart';
+import '../m1_5/upuszczanie.dart';
+import 'ostatnie.dart';
+import 'pliki_notatnika.dart';
 
-void main() {
+Future<void> main() async {
+  WidgetsFlutterBinding.ensureInitialized();
+  final preferencje = await SharedPreferencesWithCache.create(
+    cacheOptions: const SharedPreferencesWithCacheOptions(
+      allowList: {OstatnioOtwierane.klucz},
+    ),
+  );
   runApp(
-    const ProviderScope(
-      child: AplikacjaNotatnika(
-        // Pliki można upuścić w dowolnym miejscu okna.
-        ekran: UpuszczaniePlikow(child: EkranPrzeciagania()),
+    ProviderScope(
+      overrides: [preferencjeProvider.overrideWithValue(preferencje)],
+      child: const AplikacjaNotatnika(
+        ekran: UpuszczaniePlikow(child: EkranPlikow()),
       ),
     ),
   );
 }
 
-class EkranPrzeciagania extends ConsumerStatefulWidget {
-  const EkranPrzeciagania({super.key});
+/// Pytanie o zastąpienie istniejącego pliku (Zapisz jako… na Linuksie).
+Future<bool> zapytajONadpisanie(BuildContext context, String nazwa) async {
+  if (!context.mounted) return false;
+  final l10n = context.l10n;
+  final zastap = await showDialog<bool>(
+    context: context,
+    builder: (context) => AlertDialog(
+      content: Text(l10n.plikiNadpisac(nazwa)),
+      actions: [
+        TextButton(
+          onPressed: () => Navigator.pop(context, false),
+          child: Text(l10n.anuluj),
+        ),
+        TextButton(
+          onPressed: () => Navigator.pop(context, true),
+          child: Text(l10n.plikiZastap),
+        ),
+      ],
+    ),
+  );
+  return zastap ?? false;
+}
 
+class OtworzIntent extends Intent {
+  const OtworzIntent();
+}
+
+class ZapiszJakoIntent extends Intent {
+  const ZapiszJakoIntent();
+}
+
+class EkranPlikow extends ConsumerStatefulWidget {
+  const EkranPlikow({super.key});
+
   @override
-  ConsumerState<EkranPrzeciagania> createState() => _EkranPrzeciaganiaState();
+  ConsumerState<EkranPlikow> createState() => _EkranPlikowState();
 }
 
-class _EkranPrzeciaganiaState extends ConsumerState<EkranPrzeciagania> {
+class _EkranPlikowState extends ConsumerState<EkranPlikow> {
 …
     _fokusEdytora.requestFocus();
   }
 
+  /// Wykonuje polecenie pliku; błąd pokazuje na dole okna.
+  Future<void> _plik(
+    Future<void> Function(PlikiNotatnika pliki) polecenie,
+  ) async {
+    try {
+      await polecenie(ref.read(plikiNotatnikaProvider));
+    } on BladPliku catch (blad) {
+      if (!mounted) return;
+      final komunikat = komunikatBledu(context.l10n, blad);
+      ScaffoldMessenger.of(context)
+          .showSnackBar(SnackBar(content: Text(komunikat)));
+    }
+  }
+
   @override
   Widget build(BuildContext context) {
+    final l10n = context.l10n;
+    Future<bool> czyNadpisac(String nazwa) =>
+        zapytajONadpisanie(context, nazwa);
     final notatnik = ref.read(notatnikProvider.notifier);
 …
       body: Shortcuts(
-        shortcuts: skrotyNotatnika(),
+        shortcuts: {
+          ...skrotyNotatnika(),
+          skrot(LogicalKeyboardKey.keyO): const OtworzIntent(),
+          skrot(LogicalKeyboardKey.keyS, shift: true): const ZapiszJakoIntent(),
+        },
         child: Actions(
           actions: {
             NowaNotatkaIntent: CallbackAction<NowaNotatkaIntent>(
               onInvoke: (_) => notatnik.nowa(),
             ),
+            OtworzIntent: CallbackAction<OtworzIntent>(
+              onInvoke: (_) => _plik((pliki) => pliki.otworz(l10n)),
+            ),
             ZapiszIntent: CallbackAction<ZapiszIntent>(
-              onInvoke: (_) => notatnik.zapisz(),
+              onInvoke: (_) =>
+                  _plik((pliki) => pliki.zapisz(l10n, czyNadpisac)),
             ),
+            ZapiszJakoIntent: CallbackAction<ZapiszJakoIntent>(
+              onInvoke: (_) =>
+                  _plik((pliki) => pliki.zapiszJako(l10n, czyNadpisac)),
+            ),
 …
             child: MenuNotatnika(
               szukaj: _szukajNotatek,
+              pliki: (
+                otworz: () => _plik((pliki) => pliki.otworz(l10n)),
+                ostatnie: [
+                  for (final sciezka in ref.watch(ostatnioOtwieraneProvider))
+                    (
+                      nazwa: nazwaPliku(sciezka),
+                      otworz: () =>
+                          _plik((pliki) => pliki.otworzOstatni(l10n, sciezka)),
+                    ),
+                ],
+                zapisz: () => _plik((pliki) => pliki.zapisz(l10n, czyNadpisac)),
+                zapiszJako: () =>
+                    _plik((pliki) => pliki.zapiszJako(l10n, czyNadpisac)),
+              ),
               child: Row(
```

![Notatnik na Linuksie z rozwiniętym menu Plik: Nowa notatka, Otwórz…, Otwórz ostatnie z podmenu lista.txt, kopia.txt i windows.txt, Zapisz (wyłączone), Zapisz jako…, Zamknij notatkę, Zakończ Notatnik](img/m2_1_ostatnie_linux.png)

### Teksty

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "plikiOtworz": "Otwórz…",
  "@plikiOtworz": {"description": "Menu Plik: wybór pliku do otwarcia"},
  "plikiOstatnie": "Otwórz ostatnie",
  "@plikiOstatnie": {"description": "Menu Plik: podmenu ostatnio otwieranych plików"},
  "plikiBrakOstatnich": "Brak ostatnich plików",
  "@plikiBrakOstatnich": {"description": "Wyłączona pozycja pustego podmenu ostatnich plików"},
  "plikiZapiszJako": "Zapisz jako…",
  "@plikiZapiszJako": {"description": "Menu Plik: zapis notatki do nowego pliku"},
  "plikiPrzyciskOtworz": "Otwórz",
  "@plikiPrzyciskOtworz": {"description": "Przycisk zatwierdzający w oknie dialogowym otwierania"},
  "plikiFiltr": "Notatki (.txt, .md)",
  "@plikiFiltr": {"description": "Nazwa filtru plików w oknie dialogowym (Linux)"},
  "plikiNieUtf8": "{nazwa}: to nie jest tekst UTF-8",
  "@plikiNieUtf8": {"description": "Błąd: plik ma inne kodowanie niż UTF-8", "placeholders": {"nazwa": {"type": "String"}}},
  "plikiBlad": "{nazwa}: {powod}",
  "@plikiBlad": {"description": "Błąd odczytu lub zapisu pliku; powód to komunikat systemu", "placeholders": {"nazwa": {"type": "String"}, "powod": {"type": "String"}}},
  "plikiNadpisac": "Plik {nazwa} już istnieje. Zastąpić go?",
  "@plikiNadpisac": {"description": "Pytanie przed zapisem na istniejący plik (Linux)", "placeholders": {"nazwa": {"type": "String"}}},
  "plikiZastap": "Zastąp",
  "@plikiZastap": {"description": "Przycisk: zastąp istniejący plik"}
```

I angielskie (`lib/l10n/app_en.arb`):

```json
  "plikiOtworz": "Open…",
  "plikiOstatnie": "Open Recent",
  "plikiBrakOstatnich": "No Recent Files",
  "plikiZapiszJako": "Save As…",
  "plikiPrzyciskOtworz": "Open",
  "plikiFiltr": "Notes (.txt, .md)",
  "plikiNieUtf8": "{nazwa}: not UTF-8 text",
  "plikiBlad": "{nazwa}: {powod}",
  "plikiNadpisac": "{nazwa} already exists. Replace it?",
  "plikiZastap": "Replace"
```

Przycisk zapisu w oknie dialogowym używa istniejącego `menuZapisz`, a Anuluj w pytaniu o nadpisanie wspólnego `anuluj`. Po zmianach uruchom generatory i przykład:

```console
$ flutter gen-l10n
$ dart run build_runner build
$ flutter run -d macos -t lib/m2_1/notatnik_z_plikami.dart
```

Na Linuksie zamiast `-d macos` podaj `-d linux`.

## 7. Testy

### Atrapa platformy

W teście widgetów nie ma kodu natywnego, więc prawdziwe `openFile` skończyłoby się błędem kanału. Wtyczki federacyjne, czyli podzielone na część wspólną i implementacje platform, mają jednak miejsce na atrapę: funkcje `file_selector` wołają `FileSelectorPlatform.instance`, a tę statyczną zmienną test może podmienić. `AtrapaOkien` dziedziczy po `FileSelectorPlatform` (stąd zależność `file_selector_platform_interface` w `dev_dependencies`), zapisuje każde pytanie notatnika i odpowiada ścieżką podaną przez test albo `null` jak Anuluj. `getDirectoryPath` z pakietu woła `getDirectoryPathWithOptions`, dlatego atrapa nadpisuje właśnie tę metodę.

```dart nocheck
/// Podstawia atrapę za implementację file_selector na czas testu.
AtrapaOkien atrapaOkien(String? odpowiedz) {
  final oryginal = FileSelectorPlatform.instance;
  final atrapa = AtrapaOkien(odpowiedz);
  FileSelectorPlatform.instance = atrapa;
  addTearDown(() => FileSelectorPlatform.instance = oryginal);
  return atrapa;
}
```

<details><summary>Pełny plik: <code>test/m2_1/atrapa_okien.dart</code> (72 linie)</summary>

```dart
// plik: test/m2_1/atrapa_okien.dart
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

/// Jedno pytanie notatnika do okna dialogowego.
typedef Pytanie = ({
  String metoda,
  List<XTypeGroup>? typy,
  String? katalog,
  String? przycisk,
  String? nazwa,
});

/// Atrapa okien dialogowych systemu: zapamiętuje pytania notatnika
/// i odpowiada ścieżką [odpowiedz] (null to Anuluj).
class AtrapaOkien extends FileSelectorPlatform {
  AtrapaOkien(this.odpowiedz);

  final String? odpowiedz;
  final pytania = <Pytanie>[];

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    pytania.add((
      metoda: 'openFile',
      typy: acceptedTypeGroups,
      katalog: initialDirectory,
      przycisk: confirmButtonText,
      nazwa: null,
    ));
    return odpowiedz == null ? null : XFile(odpowiedz!);
  }

  @override
  Future<FileSaveLocation?> getSaveLocation({
    List<XTypeGroup>? acceptedTypeGroups,
    SaveDialogOptions options = const SaveDialogOptions(),
  }) async {
    pytania.add((
      metoda: 'getSaveLocation',
      typy: acceptedTypeGroups,
      katalog: options.initialDirectory,
      przycisk: options.confirmButtonText,
      nazwa: options.suggestedName,
    ));
    return odpowiedz == null ? null : FileSaveLocation(odpowiedz!);
  }

  @override
  Future<String?> getDirectoryPathWithOptions(FileDialogOptions options) async {
    pytania.add((
      metoda: 'getDirectoryPath',
      typy: null,
      katalog: options.initialDirectory,
      przycisk: options.confirmButtonText,
      nazwa: null,
    ));
    return odpowiedz;
  }
}

/// Podstawia atrapę za implementację file_selector na czas testu.
AtrapaOkien atrapaOkien(String? odpowiedz) {
  final oryginal = FileSelectorPlatform.instance;
  final atrapa = AtrapaOkien(odpowiedz);
  FileSelectorPlatform.instance = atrapa;
  addTearDown(() => FileSelectorPlatform.instance = oryginal);
  return atrapa;
}
```

</details>

W pierwszym teście naciśnij Cmd+O (wariant macOS) i Ctrl+O (Linux) i sprawdź, że do „systemu” poszło `openFile` z przyciskiem „Open” i filtrem „Notes (.txt, .md)” z rozszerzeniami `['txt', 'md']`. Pozostałe przypadki testuj na prawdziwych plikach w katalogu tymczasowym:

- plik z `\r\n` otwiera się jako „windows.txt” z `\n` w edytorze i wraca na dysk z `\r\n`, bez pliku tymczasowego w katalogu;
- zapis nowej notatki pyta o nazwę „Untitled 1.txt”;
- Zapisz jako… na istniejący plik pyta o nadpisanie tylko w wariancie Linux, a przycisk „Replace” w pytaniu daje `true`;
- lista ostatnich przeżywa „restart” (drugie drzewo widgetów na tych samych preferencjach) i otwiera plik bez okna dialogowego;
- plik bez prawa odczytu (`chmod 000`, ten sam `PathAccessException` co w piaskownicy) otwiera okno w swoim katalogu i zostaje na liście, a plik, którego już nie ma, znika z niej z komunikatem „usuniety.txt: No such file or directory”;
- plik w ISO-8859-2 daje komunikat „latin2.txt: not UTF-8 text” i nie otwiera notatki.

### Wejście i wyjście w teście widgetów

Testy widgetów działają na udawanym zegarze, a prawdziwe operacje na plikach kończą się w prawdziwej pętli zdarzeń, którą udostępnia tylko `tester.runAsync` (moduł 1.5). Dlatego w testach wołaj polecenia `PlikiNotatnika` w `runAsync`:

```dart nocheck
    await tester.runAsync(() => pliki.otworz(l10n));
    await tester.pump();
    expect(find.text('windows.txt'), findsOneWidget);
```

> **Pułapka:** test, który naciska Ctrl+O i potem tylko woła `tester.pump`, nigdy nie zobaczy otwartej notatki. Atrapa odpowiada od razu, więc `File.readAsBytes` rusza, ale jego wynik przychodzi z prawdziwej pętli zdarzeń, a `pump` przesuwa tylko udawany zegar. Ten sam test z `await tester.runAsync(…)` między kolejnymi `pump` otwiera notatkę. Prościej od razu wołać polecenie w `runAsync`, jak wyżej.

Funkcje z sekcji 4 i 5 nie potrzebują widgetów, więc wystarczy im zwykły `test`: `utf8.decode` z BOM i z bajtami ISO-8859-2, zapis na istniejący plik i plik bez prawa odczytu.

## Ćwiczenia

### Ćwiczenie 1: Stary Mac (Zadanie)

Mac OS do wersji 9 kończył linie samym `\r`. Napisz w `lib/m2_1/cwiczenie_konce.dart` funkcję `odczytajTekstCR`, która działa jak `odczytajTekst`, ale rozpoznaje też taki plik, i test, że plik z każdym z trzech końców linii wraca z `zakodujTekst` bajt w bajt.

<details>
<summary>Rozwiązanie referencyjne</summary>

Kolejność sprawdzania ma znaczenie: `\r` jest częścią `\r\n`, więc najpierw para, potem samo `\r`.

```dart
// plik: lib/m2_1/cwiczenie_konce.dart
import 'dart:convert';
import 'dart:typed_data';

import 'tekst_pliku.dart';

/// Jak odczytajTekst, ale rozpoznaje też samo '\r' (stary Mac OS).
TekstPliku odczytajTekstCR(Uint8List bajty) {
  final tekst = utf8.decode(bajty);
  // Kolejność ma znaczenie: najpierw para '\r\n', potem samo '\r'.
  for (final koniec in ['\r\n', '\r']) {
    if (tekst.contains(koniec)) {
      return (tekst: tekst.replaceAll(koniec, '\n'), koniecLinii: koniec);
    }
  }
  return (tekst: tekst, koniecLinii: '\n');
}
```

`zakodujTekst` nie wymaga zmian: zamienia `\n` na dowolny zapamiętany koniec linii. W teście przejdź pętlą po `'\n'`, `'\r\n'` i `'\r'`.

</details>

### Ćwiczenie 2: Uprawnienie tylko w jednym pliku (Przewidź wynik)

Usuń `com.apple.security.files.user-selected.read-write` z `Release.entitlements`, zostaw je w `DebugProfile.entitlements`. Co się stanie po Plik > Otwórz… w `flutter run -d macos`, a co w aplikacji z `flutter build macos`?

<details>
<summary>Odpowiedź</summary>

`flutter run` buduje konfigurację Debug, podpisaną plikiem `DebugProfile.entitlements`, więc panel się otworzy. Wersja z `flutter build macos` to Release: panel się nie pojawi, w dzienniku systemu będzie „Unable to display open panel: your app is missing the User Selected File Read app sandbox entitlement”, a `Future` z `openFile` nigdy się nie zakończy. `codesign -d --entitlements -` na zbudowanej aplikacji nie pokaże `com.apple.security.files.user-selected.read-write`. Dlatego uprawnienia sprawdzaj na buildzie release.

</details>

### Ćwiczenie 3: Otwórz katalog (Zadanie)

Dodaj polecenie, które otwiera naraz wszystkie notatki z wybranego katalogu. Napisz w `lib/m2_1/cwiczenie_katalog.dart` funkcję `otworzKatalog(WidgetRef ref, AppLocalizations l10n)`: okno wyboru katalogu, potem każdy plik `.txt` i `.md` z tego katalogu (bez podkatalogów, w kolejności nazw) jako notatka. Pliki, których nie da się otworzyć, pomiń, a ich nazwy zwróć, żeby ekran mógł je pokazać.

<details>
<summary>Rozwiązanie referencyjne</summary>

`getDirectoryPath` zwraca ścieżkę katalogu, a `Directory.list` jego zawartość. Otwieranie robi `wczytaj` z `PlikiNotatnika`, więc pliki trafiają też na listę ostatnich, a błędy przychodzą jako `BladPliku`. W piaskownicy macOS wybór katalogu w panelu daje dostęp do całej jego zawartości (dokumentacja Apple z sekcji 2), więc odczyt plików z listy się uda.

```dart
// plik: lib/m2_1/cwiczenie_katalog.dart
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../m1_5/pliki.dart' show rozszerzeniaNotatek;
import 'pliki_notatnika.dart';

/// Plik > Otwórz katalog…: otwiera jako notatki pliki .txt i .md
/// z katalogu wybranego w oknie dialogowym (bez podkatalogów). Pliki,
/// których nie da się otworzyć, pomija i zwraca ich nazwy.
Future<List<String>> otworzKatalog(WidgetRef ref, AppLocalizations l10n) async {
  final katalog = await getDirectoryPath(
    confirmButtonText: l10n.plikiPrzyciskOtworz,
  );
  if (katalog == null) return const []; // Anuluj
  final wpisy = await Directory(katalog).list().toList();
  final sciezki = [
    for (final wpis in wpisy)
      if (wpis is File &&
          rozszerzeniaNotatek.any(wpis.path.toLowerCase().endsWith))
        wpis.path,
  ]..sort();
  final pominiete = <String>[];
  for (final sciezka in sciezki) {
    try {
      await ref.read(plikiNotatnikaProvider).wczytaj(sciezka);
    } on BladPliku {
      pominiete.add(nazwaPliku(sciezka));
    }
  }
  return pominiete;
}
```

W teście podstaw `AtrapaOkien` z katalogiem tymczasowym, w którym leżą `a.txt`, `b.md`, `obraz.png` i `zly.txt` z bajtami, które nie są UTF-8. Sprawdź, że do „systemu” poszło `getDirectoryPath`, że otworzyły się dwie notatki i że wynik to `['zly.txt']`. Pozycję menu dopiszesz tak jak Otwórz…, z nowym kluczem ARB.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Kiedy / uwagi |
|---|---|---|
| `openFile(acceptedTypeGroups:, initialDirectory:, confirmButtonText:)` | okno otwierania | `XFile?`; `null` to Anuluj |
| `getSaveLocation(…, suggestedName:)` | okno zapisu | `FileSaveLocation?`; na Linuksie bez pytania o nadpisanie |
| `getDirectoryPath()` | wybór katalogu | w piaskownicy daje dostęp do całego katalogu |
| `XTypeGroup(label:, extensions:)` | filtr typów | kropki usuwa sam; `label` widać tylko na Linuksie |
| tytuł i Anuluj okna | napisy systemu | macOS: `CFBundleLocalizations`; Linux: na stałe po angielsku w pakiecie |
| `com.apple.security.files.user-selected.read-write` | dostęp do plików z panelu | w **obu** plikach `.entitlements`; bez niego panel się nie pokaże |
| `PathAccessException` | brak dostępu (`Operation not permitted`) | piaskownica macOS po ponownym uruchomieniu |
| zakładki z zakresem bezpieczeństwa | dostęp po restarcie | `file_selector` ich nie ma; kod natywny, moduł 3.1 |
| `gtk_native_dialog_run` | okno GTK modalne | własna pętla zdarzeń do odpowiedzi |
| `utf8.decode(bajty)` | bajty na tekst | zły UTF-8: `FormatException`; BOM pomija |
| `\r\n` → `\n` i z powrotem | końce linii | Enter we Flutterze wstawia `\n` |
| plik obok + `flush: true` + `rename` | zapis atomowy | nowy plik: uprawnienia oryginału giną |
| `FileSelectorPlatform.instance = atrapa` | atrapa okien w teście | wejście i wyjście tylko w `runAsync` |

## Podsumowanie

1. Flutter nie ma okien dialogowych plików. Daje je `file_selector`: `NSOpenPanel`/`NSSavePanel` jako arkusz na macOS i `GtkFileChooserNative` na Linuksie. Z tłumaczeń aplikacji pochodzą tylko przycisk zatwierdzenia i nazwa filtru.
2. Aplikacja w piaskownicy macOS czyta tylko pliki wskazane przez użytkownika i potrzebuje do tego uprawnienia `files.user-selected.read-write` w `DebugProfile.entitlements` i w `Release.entitlements`. Bez niego panel się nie pokazuje, a `Future` w Darcie czeka bez końca. `CFBundleLocalizations` tłumaczy napisy panelu.
3. Dostęp z panelu kończy się wraz z aplikacją, a `file_selector` nie daje zakładek, które by go przywróciły. Notatnik po `PathAccessException` otwiera panel w katalogu pliku; pełne „Otwórz ostatnie” wymaga kodu natywnego.
4. Okno GTK z `file_selector` jest modalne, ma angielski tytuł i Anuluj i nie pyta o nadpisanie pliku, więc to pytanie zadaje notatnik.
5. Tekst czytaj jako ścisły UTF-8, normalizuj końce linii i zapisuj z tymi, które miał plik. Zapisuj atomowo przez plik tymczasowy i `rename`, z zapisem wprost jako rezerwą.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.5 Przeciągnij i upuść](../01-okno/05-przeciagnij.md) · **Następny moduł:** [2.2 Dane lokalne](02-dane-lokalne.md) · [Spis treści](../../README.md#część-4-flutter-na-desktopie-macos-i-linux)
