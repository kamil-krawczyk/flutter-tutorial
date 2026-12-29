---
id: "1.1"
title: "Jak Flutter wybiera język"
difficulty: "intermediate"
section: "01-jezyki"
prerequisites:
  - "Projekt jezyki_i_motywy"
---

# 1.1 Jak Flutter wybiera język

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Projekt jezyki_i_motywy](../00-start/02-projekt.md); z części 1 sekcja [„Jak Flutter wybiera język”](../../01-podstawy/02-wyglad/04-jezyki.md#6-jak-flutter-wybiera-język) modułu 2.4
- **Cele nauki:**
  1. Wiedzieć, skąd macOS, Linux i przeglądarka biorą listę języków użytkownika i co z niej trafia do Fluttera
  2. Prześledzić algorytm `basicLocaleListResolution` krok po kroku i przewidzieć jego wynik, także w przypadkach nieoczywistych
  3. Świadomie ustawić język zapasowy przez `preferred-supported-locales`
  4. Napisać własny `localeListResolutionCallback` i wiedzieć, kiedy wywołuje go Flutter
  5. Testować wybór języka dla wielu list języków przez `localesTestValue`

---

[Moduł 2.4 części 1](../../01-podstawy/02-wyglad/04-jezyki.md#6-jak-flutter-wybiera-język) opisał wybór języka jedną regułą: Flutter bierze pierwszy język użytkownika, który zna aplikacja, a gdy żaden nie pasuje, pierwszy z `supportedLocales`. To prawda dla prostych przypadków. Uruchom jednak przykład z tego modułu w Chrome z listą języków `en-GB, en-US, en`. Użytkownik woli angielski brytyjski, a aplikacja zna tylko `en`. W jakim formacie zobaczy daty? W amerykańskim. A po dodaniu arabskiego w module 1.5 Niemiec zobaczyłby aplikację po arabsku, od prawej do lewej.

Żaden z tych przypadków nie jest błędem kompilacji ani wyjątkiem. Aplikacja działa, tylko pokazuje nie to, czego użytkownik oczekuje, a na komputerze programisty z jednym językiem systemu wszystko wygląda dobrze. Żeby przewidzieć wynik dla dowolnej listy, trzeba wiedzieć, skąd ta lista pochodzi i w jakiej kolejności algorytm szuka dopasowania.

W tym module zejdziesz do źródeł: kodu silnika Fluttera, który na każdej platformie zbiera listę języków, i funkcji `basicLocaleListResolution`, która z tej listy wybiera jeden. Potem ustalisz język zapasowy, napiszesz własny algorytm, który zachowuje region użytkownika, i zbudujesz ekran „Skąd ten język?”, który pokazuje cały łańcuch decyzji.

## 1. Skąd aplikacja zna języki użytkownika

Flutter nie pyta systemu o język w chwili, gdy go potrzebuje. Robi to warstwa pod nim: **embedder**, czyli kod platformy, który uruchamia silnik (na macOS w Objective-C, na Linuksie w C z GTK, w przeglądarce w Darcie skompilowanym do JavaScriptu albo Wasm). Embedder zbiera listę języków i przekazuje ją silnikowi, a ten udostępnia ją w Darcie jako `PlatformDispatcher.locales`: listę `Locale` w kolejności preferencji użytkownika. Gdy platforma zgłosi nową listę, `WidgetsBinding` powiadamia swoich obserwatorów metodą `didChangeLocales` (`handleLocaleChanged` w `flutter/lib/src/widgets/binding.dart`), a jednym z nich jest mechanizm wyboru języka w `MaterialApp`.

Każda platforma buduje tę listę inaczej. Poniżej opis na podstawie kodu źródłowego silnika (ścieżki w repozytorium Fluttera, katalog `engine/src/flutter/`).

**macOS.** Metoda `sendUserLocales` w `shell/platform/darwin/macos/framework/Source/FlutterEngine.mm` bierze `[NSLocale preferredLanguages]`, czyli listę z Ustawień systemowych (Ogólne → Język i region). Z każdego identyfikatora tworzy `NSLocale` i przekazuje silnikowi kod języka, skryptu, regionu i wariantu. Ta sama metoda jest zarejestrowana na powiadomienie `NSCurrentLocaleDidChangeNotification`, więc zmiana w ustawieniach systemu dociera do działającej aplikacji. macOS dopisuje do każdego języka region ustawiony w systemie: na Macu z językami angielskim i polskim i regionem Polska `preferredLanguages` zwraca `en-PL`, `pl-PL`, a nie `en`, `pl`.

**Linux.** Funkcja `setup_locales` w `shell/platform/linux/fl_engine.cc` woła `g_get_language_names()` z GLib. GLib (`glib/gcharset.c`) bierze pierwszą niepustą zmienną środowiskową z kolejności `LANGUAGE`, `LC_ALL`, `LC_MESSAGES`, `LANG`, dzieli ją po dwukropkach i dla każdego wpisu dodaje warianty od najdokładniejszego (`pl_PL.UTF-8`, `pl_PL`, `pl.UTF-8`, `pl`), a na końcu zawsze `C`. Embedder odcina z każdego wariantu kodowanie i modyfikator (`.UTF-8`, `@euro`), pomija duplikaty i puste wpisy. Dla `LANGUAGE=de:en_US` wynik to cztery języki (sprawdza to test silnika `fl_engine_test.cc`): `de`, `en_US`, `en`, `C`. Z `LANG=pl_PL.UTF-8` lista to `pl_PL`, `pl`, `C`. Dwie rzeczy odróżniają Linuksa od pozostałych platform: embedder nigdy nie ustawia skryptu (`script_code = nullptr`), a `setup_locales` jest wywoływana tylko raz, przy starcie silnika, więc zmiana języka systemu dotrze do aplikacji dopiero po jej ponownym uruchomieniu.

**Web.** Silnik webowy (`lib/web_ui/lib/src/engine/platform_dispatcher.dart`, funkcja `parseBrowserLanguages`) czyta `navigator.languages`, czyli listę z ustawień przeglądarki (w Chrome: Ustawienia → Języki). Każdy znacznik rozkłada przez JavaScriptowe `Intl.Locale` na język, skrypt i region, a znaczniki, których `Intl.Locale` nie przyjmie, pomija. Gdy lista jest pusta, podstawia `en-US`. Nasłuchuje też zdarzenia `languagechange` okna, więc zmiana języków w przeglądarce dociera do działającej aplikacji. Zrzuty ekranu w tej części pochodzą z Chrome uruchomionego bez interfejsu (w trybie headless), który zgłasza `en-GB, en-US, en`.

| Platforma | Źródło listy | Skrypt | Zmiana w trakcie działania |
|---|---|---|---|
| macOS | `NSLocale.preferredLanguages` (język i region w ustawieniach) | tak | tak (`NSCurrentLocaleDidChangeNotification`) |
| Linux | `LANGUAGE`, `LC_ALL`, `LC_MESSAGES`, `LANG` przez GLib, na końcu `C` | nigdy | nie, tylko przy starcie |
| web | `navigator.languages` | tak, jeśli jest w znaczniku | tak (zdarzenie `languagechange`) |

W testach widgetów listę podajesz ręcznie przez `tester.platformDispatcher.localesTestValue`. Bez tego test dostaje jeden język, `en-US`. Zmiana `localesTestValue` w trakcie testu wywołuje to samo powiadomienie `didChangeLocales` co prawdziwa platforma.

## 2. Algorytm dopasowania

Wybór języka w `MaterialApp` wykonuje klasa `LocalizationsResolver` (`flutter/lib/src/widgets/localizations.dart`). Jej metoda `_resolveLocales` próbuje po kolei trzech sposobów i bierze pierwszy wynik różny od `null`:

1. `localeListResolutionCallback`, jeśli go podasz (sekcja 4),
2. `localeResolutionCallback`, jeśli go podasz,
3. `basicLocaleListResolution` z `flutter/lib/src/widgets/app.dart`, domyślny algorytm, który zawsze coś zwraca.

Gdy `MaterialApp` ma ustawione `locale` (u nas przez `--dart-define=JEZYK`), resolver podaje tym funkcjom listę złożoną z tego jednego języka zamiast listy platformy. Dlatego wymuszony `de` daje język zapasowy, a nie „następny język systemu”: systemowej listy w ogóle nie ogląda.

### Jak to działa: `basicLocaleListResolution`

Funkcja dostaje listę języków użytkownika i języki aplikacji. Najpierw buduje z języków aplikacji słowniki do szybkiego szukania: pełny klucz (język, skrypt, region), język ze skryptem, język z regionem, sam język i sam region. Przy powtórzeniach zostaje pierwszy element `supportedLocales`, więc kolejność tej listy ma znaczenie. Potem przechodzi przez języki użytkownika po kolei:

```mermaid
flowchart TD
    nast(["następny język użytkownika U"]) --> d1{"U jest wśród języków aplikacji<br/>(język, skrypt i region)?"}
    d1 -- tak --> w1["zwróć U"]
    d1 -- nie --> d2{"U ma skrypt i aplikacja zna<br/>ten język z tym skryptem?"}
    d2 -- tak --> w2["zwróć ten język aplikacji"]
    d2 -- nie --> d3{"U ma region i aplikacja zna<br/>ten język z tym regionem?"}
    d3 -- tak --> w3["zwróć ten język aplikacji"]
    d3 -- nie --> d4{"wcześniejszy U pasował<br/>samym językiem?"}
    d4 -- tak --> w4["zwróć tamto dopasowanie"]
    d4 -- nie --> d5{"aplikacja zna sam język U?"}
    d5 -- tak --> z1["zapamiętaj dopasowanie;<br/>zwróć od razu, jeśli U jest pierwszy<br/>na liście, a drugi ma inny język"]
    d5 -- nie --> z2["zapamiętaj pierwsze<br/>dopasowanie samego regionu"]
    z1 --> z2
    z2 --> nast
    nast -. "lista się skończyła" .-> k["dopasowanie języka<br/>albo regionu<br/>albo pierwszy z supportedLocales"]
```

Najważniejsze konsekwencje, wszystkie sprawdzone testami (języki aplikacji `en`, `pl`, chyba że napisano inaczej):

| Języki użytkownika | Wynik | Dlaczego |
|---|---|---|
| `pl_PL` | `pl` | pasuje sam język; **region przepada** |
| `en_GB` | `en` | jak wyżej; daty Materiala będą amerykańskie |
| `de` | `en` | nic nie pasuje: pierwszy z `supportedLocales` |
| `de`, `pl` | `pl` | `pl` pasuje dokładnie |
| `pl_PL`, `en` | `pl` | dopasowanie samego języka na pierwszym miejscu wygrywa od razu |
| `fr`, `pl_PL`, `en` | `en` | `pl` pasuje tylko językiem i nie jest pierwsze, więc następne dokładne `en` je wyprzedza |
| `fr`, `pl_PL`, `en_US` | `pl` | `en_US` też pasuje tylko językiem, więc wygrywa zapamiętane `pl` |
| `pl_PL`, `pl`, `C` (Linux) | `pl` | |
| `en_PL`, `pl_PL` (Mac) | `en` | |
| lista pusta albo `null` | `en` | pierwszy z `supportedLocales` |
| `zh_Hant_TW` przy `en`, `zh`, `zh_Hant` | `zh_Hant` | język ze skryptem |
| `zh_TW` przy `en`, `zh`, `zh_Hant` | `zh` | bez skryptu (tak podaje Linux) Tajwan dostaje chiński uproszczony |
| `uk_PL` przy `en_US`, `pl_PL` | `pl_PL` | ukraińskiego brak, pasuje region |

Wiersz z `fr`, `pl_PL`, `en` zasługuje na uwagę. Użytkownik woli polski od angielskiego, a dostaje angielski. Algorytm uznaje dopasowanie samym językiem za „możliwie słabe” (komentarz w źródle: „languageCode-only matches are possibly low quality”) i pozwala, żeby następny język z dokładnym dopasowaniem je wyprzedził. Wyjątkiem jest pierwszy język na liście, któremu algorytm ufa od razu. Test tego przypadku:

```dart nocheck
    test('fr, pl_PL, en: dokładne en wygrywa z pl dopasowanym po języku', () {
      expect(
        wynik([const Locale('fr'), const Locale('pl', 'PL'), en], enPl),
        en,
      );
    });
```

Funkcja `wynik` to tylko skrót na wywołanie algorytmu, a `en` i `enPl` to język i lista języków aplikacji. `basicLocaleListResolution` jest zwykłą funkcją publiczną, więc testuje się ją bez widgetów, w ułamku sekundy. Dokumentacja Fluttera sama przyznaje, że ten algorytm „prioritizes speed at the cost of slightly less appropriate resolutions for edge cases” i nie uwzględnia odległości między językami. Pełny algorytm dopasowania opisuje standard Unicode TR35, a Flutter zostawia go aplikacjom, które go potrzebują.

> **Pułapka:** dopasowanie samym językiem gubi region. Użytkownik z `en_GB` dostaje `Localizations.localeOf(context)` równe `en`, a `MaterialLocalizations` formatuje 24 grudnia 2026 jako `12/24/2026`. Tu Brytyjczyk zauważy, że coś jest nie tak, bo nie ma dwudziestego czwartego miesiąca. Groźniejsza jest data `05/06/2026`: przeczyta ją jako 5 czerwca, a chodzi o 6 maja. Naprawisz to w sekcji 4.

## 3. Język zapasowy

Gdy nic nie pasuje, wygrywa pierwszy element `supportedLocales`. Tę listę generuje `gen-l10n` i według dokumentacji opcji `preferredSupportedLocales` w `flutter_tools/lib/src/localizations/gen_l10n.dart` sortuje ją alfabetycznie. Dziś to `en`, `pl`, więc językiem zapasowym jest angielski przypadkiem, a nie z wyboru.

Ten przypadek przestanie działać w module 1.5, gdy dodasz `app_ar.arb`. Na kopii projektu z dodatkowym plikiem `app_ar.arb` i bez dodatkowych opcji generator tworzy listę `Locale('ar')`, `Locale('en')`, `Locale('pl')`. Niemiec, Francuz i każdy, kogo języka aplikacja nie zna, zobaczyłby ją po arabsku, od prawej do lewej. Dlatego język zapasowy ustal jawnie, zanim to się stanie. Dopisz do `l10n.yaml`:

```diff
 template-arb-file: app_pl.arb
 output-localization-file: app_localizations.dart
 nullable-getter: false
+preferred-supported-locales: [en]
```

Lista w nawiasach podaje języki, które mają stanąć na początku `supportedLocales`, w tej kolejności; reszta zostaje za nimi alfabetycznie. Dziś wygenerowana lista się nie zmienia (`en`, `pl`), ale od modułu 1.5 będzie to `en`, `ar`, `pl`, a nie `ar`, `en`, `pl`. Wygeneruj klasy na nowo:

```console
$ flutter gen-l10n
Because l10n.yaml exists, the options defined there will be used instead.
To use the command line arguments, delete the l10n.yaml file in the Flutter project.
```

Warto dopisać test, który sprawdza, że `AppLocalizations.supportedLocales.first` to `en`: kolejność nie zmieni się wtedy po cichu.

Dlaczego angielski, a nie polski, skoro polski jest szablonem? Język zapasowy dostaje ktoś, czyjego języka aplikacja nie zna. Taki użytkownik częściej zrozumie angielski niż polski. Polska aplikacja dla polskiego urzędu może słusznie wybrać polski. To decyzja projektowa, a `preferred-supported-locales` pozwala ją zapisać tam, gdzie widać ją od razu.

> **Pułapka:** w `preferred-supported-locales` możesz podać tylko język, który ma plik ARB. Dla `[de]` generator przerywa pracę: `The preferred supported locale, 'de', cannot be added. Please make sure that there is a corresponding ARB file with translations for the locale, or remove the locale from the preferred supported locale list.`

## 4. Własny algorytm wyboru

`MaterialApp` przyjmuje dwie funkcje, które mogą zastąpić domyślny algorytm. Obie dostają języki aplikacji, różnią się pierwszym parametrem:

- **`localeListResolutionCallback`** (typ `LocaleListResolutionCallback`) dostaje całą listę języków użytkownika (`List<Locale>?`),
- **`localeResolutionCallback`** (typ `LocaleResolutionCallback`) dostaje tylko pierwszy z nich (`Locale?`).

Dokumentacja zaleca pierwszą, bo druga widzi tylko część informacji: dla listy `de`, `pl` dostałaby samo `de` i nie wiedziałaby, że użytkownik zna też polski. Obie mogą zwrócić `null`, co znaczy „nie wiem”: resolver przechodzi wtedy do następnego sposobu z listy w sekcji 2, a na końcu do `basicLocaleListResolution`. Obie muszą też obsłużyć `null` albo pustą listę, bo tak wygląda chwila, zanim platforma poda języki. Wywołanie następuje przy starcie, przy każdej zmianie języków systemu i przy zmianie `supportedLocales`. Przy ustawionym `locale` funkcje dostają listę z tym jednym językiem.

Nasz algorytm ma rozwiązać problem z pułapki: zachować region użytkownika. Zasada: **pierwszy język z listy użytkownika, którego język (bez regionu) zna aplikacja, i to razem z regionem**. Gdy żaden nie pasuje, zwracamy `null` i decyduje Flutter, czyli wygrywa język zapasowy. Ponieważ będzie go używać rama wszystkich kolejnych przykładów, funkcja trafia do `lib/wspolne/`:

```dart
// plik: lib/wspolne/wybor_jezyka.dart
import 'package:material_ui/material_ui.dart';

/// Wybiera język aplikacji z listy języków użytkownika.
///
/// Zwraca pierwszy język z listy, który aplikacja zna, razem z regionem
/// i skryptem (np. en_GB, a nie samo en). Gdy żaden nie pasuje, zwraca null
/// i Flutter użyje swojego algorytmu, czyli pierwszego z supportedLocales.
Locale? wybierzJezyk(List<Locale>? preferowane, Iterable<Locale> obslugiwane) {
  final znane = {for (final jezyk in obslugiwane) jezyk.languageCode};
  for (final jezyk in preferowane ?? const <Locale>[]) {
    if (znane.contains(jezyk.languageCode)) return jezyk;
  }
  return null;
}
```

Zbiór `znane` zawiera same kody języków aplikacji (`en`, `pl`). Pętla idzie w kolejności użytkownika, więc `fr`, `pl_PL`, `en` daje `pl_PL`: dokładnie to, czego chciał użytkownik, bez wyjątków dla „pierwszego na liście”. Funkcja zwraca język użytkownika, a nie element `supportedLocales`. To jest jej sens: `Localizations` dostanie `en_GB`, a nie `en`.

Czy wolno zwrócić język spoza `supportedLocales`? Tak, o ile każdy delegat umie go wczytać. `Localizations` sprawdza to w trybie debug metodą `isSupported` każdego delegata, a ta w wygenerowanym delegacie i w trzech delegatach z `GlobalMaterialLocalizations.delegates` (Material, Cupertino i widgetów) patrzy tylko na kod języka. Gdy któryś delegat odmówi, Flutter nie przerywa działania, tylko zgłasza ostrzeżenie `This application's locale, … is not supported by all of its localization delegates.` Wygenerowane `lookupAppLocalizations` wybiera klasę też po samym kodzie języka. Dla `en_GB` dostajesz więc angielskie teksty z `app_en.arb` i brytyjskie formaty komponentów Material.

> **Jak czytać kod.** Zmiany w znanych plikach pokazuję jako diff: linie z `+` dodajesz, z `-` usuwasz, pozostałe to kontekst, który pomaga znaleźć miejsce. `…` oznacza pominięty fragment pliku. Pełny plik po zmianach jest pod diffem, w rozwijanej sekcji.

W ramie przykładów dodaj import i jedną linię w `MaterialApp`. Zmień `lib/wspolne/aplikacja.dart`:

```diff
 
 import '../l10n/app_localizations.dart';
 import 'motyw.dart';
+import 'wybor_jezyka.dart';
 
 /// Język wymuszony przy uruchomieniu (--dart-define=JEZYK=en) albo null,
 /// gdy decyduje system lub przeglądarka.
 …
       localizationsDelegates: AppLocalizations.localizationsDelegates,
       supportedLocales: AppLocalizations.supportedLocales,
       locale: jezykUruchomienia(),
+      localeListResolutionCallback: wybierzJezyk,
       debugShowCheckedModeBanner: false,
       home: ekran,
     );
```

<details><summary>Pełny plik po zmianach: <code>lib/wspolne/aplikacja.dart</code> (49 linii)</summary>

```dart
// plik: lib/wspolne/aplikacja.dart
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'motyw.dart';
import 'wybor_jezyka.dart';

/// Język wymuszony przy uruchomieniu (--dart-define=JEZYK=en) albo null,
/// gdy decyduje system lub przeglądarka.
Locale? jezykUruchomienia() {
  const jezyk = String.fromEnvironment('JEZYK');
  return jezyk.isEmpty ? null : Locale(jezyk);
}

/// Motyw wymuszony przy uruchomieniu (--dart-define=MOTYW=jasny|ciemny).
ThemeMode trybMotywuUruchomienia() =>
    switch (const String.fromEnvironment('MOTYW')) {
      'jasny' => ThemeMode.light,
      'ciemny' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

/// Wspólna rama przykładów: motyw jasny i ciemny oraz języki.
class AplikacjaPrzykladu extends StatelessWidget {
  const AplikacjaPrzykladu({super.key, required this.ekran});

  /// Ekran, który pokazuje dany przykład.
  final Widget ekran;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.tytulAplikacji,
      theme: motyw(Brightness.light),
      darkTheme: motyw(Brightness.dark),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: jezykUruchomienia(),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
      home: ekran,
    );
  }
}

/// Skrót: context.l10n zamiast AppLocalizations.of(context).
extension Tlumaczenia on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
```

</details>

Od teraz każdy przykład tutorialu zachowuje region użytkownika. Efekt sprawdzony na `MaterialApp`, z funkcją i bez niej:

| Języki użytkownika | Callback | `Localizations.localeOf` | Data 24.12.2026 z `MaterialLocalizations` |
|---|---|---|---|
| `en_GB` | brak | `en` | `12/24/2026` |
| `en_GB` | `wybierzJezyk` | `en_GB` | `24/12/2026` |
| `en_PL`, `pl_PL` (Mac) | `wybierzJezyk` | `en_PL` | `12/24/2026` |
| `de` | zwraca `null` | `en` | `12/24/2026` |
| `en_GB`, ale `locale: Locale('en_GB')` | `wybierzJezyk` | `en` | `12/24/2026` |

Trzeci wiersz pokazuje granicę tego rozwiązania: `material_ui` nie ma osobnych formatów dla angielskiego w Polsce i dla `en_PL` używa zwykłych angielskich. Nic nie tracisz, ale też nic nie zyskujesz. Czwarty wiersz potwierdza, że `null` z funkcji przekazuje decyzję algorytmowi Fluttera. Ostatni to błąd, do którego wrócisz w ćwiczeniu 2.

> **Pułapka:** region trafia do `Localizations.localeOf(context)` i do komponentów Material, ale nie do wygenerowanych tekstów. `lookupAppLocalizations` dla `en_GB` tworzy `AppLocalizationsEn()` z domyślnym argumentem `'en'`, więc `context.l10n.localeName` to `en`. Komunikat z parametrem typu `DateTime` i formatem w ARB sformatuje datę po amerykańsku, mimo że kalendarz obok pokaże brytyjską. Jak formatować daty spójnie, pokaże [moduł 1.3](03-formaty.md). Ten moduł sprawdza tylko sam fakt: test `en_GB: teksty angielskie, data po brytyjsku` w sekcji 6 oczekuje `en` w wierszu „Text language”.

Algorytm ma też świadome ograniczenie. Porównuje same kody języków, więc nie rozróżnia skryptów: dla aplikacji z chińskim uproszczonym i tradycyjnym wybór należałoby zostawić `basicLocaleListResolution` albo uzupełnić skrypt samemu (ćwiczenie 3). Dla polskiego, angielskiego i arabskiego to bez znaczenia.

## 5. Ekran „Skąd ten język?”

Teraz zbudujesz ekran, który pokazuje cały łańcuch decyzji z tego modułu: listę platformy, język wymuszony przy uruchomieniu, języki aplikacji, wynik wyboru, język wygenerowanych tekstów i przykładową datę. Przyda się później za każdym razem, gdy aplikacja odezwie się w nieoczekiwanym języku.

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "wyborTytul": "Skąd ten język?",
  "@wyborTytul": {"description": "Tytuł ekranu diagnostycznego wyboru języka (moduł 1.1)"},
  "wyborPreferowane": "Języki systemu lub przeglądarki",
  "@wyborPreferowane": {"description": "Etykieta listy języków użytkownika podanej przez platformę"},
  "wyborWymuszony": "Wymuszony przez --dart-define=JEZYK",
  "@wyborWymuszony": {"description": "Etykieta języka podanego przy uruchomieniu; nie tłumacz nazwy opcji"},
  "wyborBrak": "brak",
  "@wyborBrak": {"description": "Wartość, gdy języka nie wymuszono"},
  "wyborObslugiwane": "Języki aplikacji (supportedLocales)",
  "@wyborObslugiwane": {"description": "Etykieta listy języków, które zna aplikacja; nie tłumacz nazwy w nawiasie"},
  "wyborWybrany": "Wybrany język (Localizations.localeOf)",
  "@wyborWybrany": {"description": "Etykieta języka, który wybrał Flutter; nie tłumacz nazwy w nawiasie"},
  "wyborJezykTekstow": "Język tekstów (AppLocalizations.localeName)",
  "@wyborJezykTekstow": {"description": "Etykieta języka wygenerowanej klasy tłumaczeń; nie tłumacz nazwy w nawiasie"},
  "wyborData": "Krótka data (MaterialLocalizations)",
  "@wyborData": {"description": "Etykieta daty 24 grudnia 2026 w krótkim formacie wybranego języka"}
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "wyborTytul": "Where does this language come from?",
  "wyborPreferowane": "System or browser languages",
  "wyborWymuszony": "Forced with --dart-define=JEZYK",
  "wyborBrak": "none",
  "wyborObslugiwane": "App languages (supportedLocales)",
  "wyborWybrany": "Chosen language (Localizations.localeOf)",
  "wyborJezykTekstow": "Text language (AppLocalizations.localeName)",
  "wyborData": "Short date (MaterialLocalizations)"
```

Nazwy API w nawiasach zostają bez tłumaczenia, bo to ekran dla programisty, a opisy kluczy mówią to tłumaczowi wprost. Wygeneruj klasy (`flutter gen-l10n`).

Ekran czyta każdą wartość z innego miejsca:

- listę platformy z `WidgetsBinding.instance.platformDispatcher.locales`, tę samą, którą dostaje resolver,
- język wymuszony z `jezykUruchomienia()` z ramy przykładów,
- wynik wyboru z `Localizations.localeOf(context)`,
- język tekstów z pola `localeName` wygenerowanej klasy,
- datę z `MaterialLocalizations.of(context).formatCompactDate`, czyli tak, jak formatuje ją `showDatePicker`.

Języki wypisuje metodą `toLanguageTag()`, więc zobaczysz `en-GB` tak, jak zapisuje je przeglądarka. Utwórz `lib/m1_1/wybor.dart`:

```dart
// plik: lib/m1_1/wybor.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranWyboru())));
}

/// Pokazuje, skąd wziął się język aplikacji.
class EkranWyboru extends StatelessWidget {
  const EkranWyboru({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final preferowane = WidgetsBinding.instance.platformDispatcher.locales;
    final wymuszony = jezykUruchomienia();
    final wybrany = Localizations.localeOf(context);
    final data = MaterialLocalizations.of(context)
        .formatCompactDate(DateTime(2026, 12, 24));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.wyborTytul)),
      body: ListView(
        children: [
          _Wiersz(l10n.wyborPreferowane, _tagi(preferowane)),
          _Wiersz(
            l10n.wyborWymuszony,
            wymuszony?.toLanguageTag() ?? l10n.wyborBrak,
          ),
          _Wiersz(
            l10n.wyborObslugiwane,
            _tagi(AppLocalizations.supportedLocales),
          ),
          _Wiersz(l10n.wyborWybrany, wybrany.toLanguageTag()),
          _Wiersz(l10n.wyborJezykTekstow, l10n.localeName),
          _Wiersz(l10n.wyborData, data),
        ],
      ),
    );
  }

  /// Języki jako znaczniki BCP 47 (pl-PL), w kolejności z listy.
  static String _tagi(Iterable<Locale> jezyki) =>
      jezyki.map((jezyk) => jezyk.toLanguageTag()).join(', ');
}

class _Wiersz extends StatelessWidget {
  const _Wiersz(this.etykieta, this.wartosc);

  final String etykieta;
  final String wartosc;

  @override
  Widget build(BuildContext context) {
    return ListTile(title: Text(wartosc), subtitle: Text(etykieta));
  }
}
```

Każdy wiersz to `ListTile` z wartością w tytule i etykietą pod spodem, więc ekran nie ma ani jednego koloru czy rozmiaru czcionki: wszystko pochodzi z motywu. Uruchom go z wymuszonym polskim:

```console
$ flutter run -d chrome -t lib/m1_1/wybor.dart --dart-define=JEZYK=pl
```

![Ekran „Skąd ten język?”: języki przeglądarki en-GB, en-US, en; wymuszony pl; języki aplikacji en, pl; wybrany pl; język tekstów pl; krótka data 24.12.2026](img/m1_1_wybor.png)

Przeglądarka zgłasza `en-GB, en-US, en`, ale tej listy nikt nie ogląda: `JEZYK=pl` ustawia `locale` w `MaterialApp`, więc resolver dostaje tylko `[pl]`. Uruchom ten sam ekran bez `JEZYK` (tu w ciemnym motywie, `--dart-define=MOTYW=ciemny`):

![Ten sam ekran bez wymuszonego języka: języki przeglądarki en-GB, en-US, en; wymuszony none; wybrany en-GB; język tekstów en; krótka data 24/12/2026](img/m1_1_wybor_przegladarka.png)

Teraz decyduje lista przeglądarki. `wybierzJezyk` bierze z niej pierwszy znany język razem z regionem, więc wybrany język to `en-GB`, data jest brytyjska, a teksty pochodzą z `app_en.arb` (`localeName` to `en`). Domyślny algorytm dałby tu `en` i datę `12/24/2026`. Na Macu z ustawieniami z sekcji 1 zobaczysz w pierwszym wierszu `en-PL, pl-PL`, a na Linuksie z `LANG=pl_PL.UTF-8` listę `pl-PL, pl, C`.

> **Na desktopie:** ekran czyta listę platformy w `build`, a `build` wykona się ponownie tylko wtedy, gdy zmieni się wybrany język (bo wtedy przebudowuje się `Localizations`). Jeśli dopiszesz w systemie język, który nie zmienia wyniku, pierwszy wiersz zostanie nieaktualny do następnej przebudowy. Jak reagować na każdą zmianę listy przez `didChangeLocales`, pokaże [moduł 1.4](04-przelaczanie.md). Na Linuksie zmiany i tak nie dotrą przed ponownym uruchomieniem.

## 6. Testy wyboru języka

Ręczne przestawianie języków systemu, żeby sprawdzić kilka list, jest powolne, a na Linuksie wymaga ponownego uruchomienia. Testy widgetów robią to w milisekundach: `localesTestValue` podmienia listę platformy, a resolver reaguje tak samo jak na prawdziwą zmianę.

Test ekranu potrzebuje dwóch pomocników. Pierwszy uruchamia ekran z podaną listą języków i od razu rejestruje jej przywrócenie, żeby kolejne testy dostały domyślne `en-US`:

```dart nocheck
Future<void> uruchom(WidgetTester tester, List<Locale> jezyki) async {
  tester.platformDispatcher.localesTestValue = jezyki;
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  await tester.pumpWidget(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranWyboru())),
  );
}
```

Drugi odczytuje wartość z wiersza o podanej etykiecie: znajduje tekst etykiety, idzie w górę drzewa do `ListTile` i zwraca tekst jego tytułu. Dzięki temu test mówi „wybrany język to `pl`”, a nie „gdzieś na ekranie są dwa napisy `pl`”:

```dart nocheck
String wartosc(WidgetTester tester, String etykieta) {
  final wiersz = tester.widget<ListTile>(
    find.ancestor(of: find.text(etykieta), matching: find.byType(ListTile)),
  );
  return (wiersz.title! as Text).data!;
}
```

Testy sprawdzają pięć sytuacji: drugi język z listy, język zapasowy, polski i brytyjski region oraz zmianę języka systemu w trakcie działania. W ostatnim po zmianie `localesTestValue` wystarczy `tester.pump()`: resolver dostaje `didChangeLocales`, wybiera nowy język i przebudowuje drzewo.

<details><summary>Pełny plik: <code>test/m1_1/wybor_test.dart</code> (73 linie)</summary>

```dart
// plik: test/m1_1/wybor_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_1/wybor.dart';
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

/// Uruchamia ekran wyboru tak, jakby system podał listę [jezyki].
Future<void> uruchom(WidgetTester tester, List<Locale> jezyki) async {
  tester.platformDispatcher.localesTestValue = jezyki;
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  await tester.pumpWidget(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranWyboru())),
  );
}

/// Wartość z wiersza ekranu o podanej etykiecie.
String wartosc(WidgetTester tester, String etykieta) {
  final wiersz = tester.widget<ListTile>(
    find.ancestor(of: find.text(etykieta), matching: find.byType(ListTile)),
  );
  return (wiersz.title! as Text).data!;
}

void main() {
  testWidgets('de, pl: niemieckiego brak, więc polski', (tester) async {
    await uruchom(tester, [const Locale('de'), const Locale('pl')]);
    expect(find.text('Skąd ten język?'), findsOneWidget);
    expect(wartosc(tester, 'Języki systemu lub przeglądarki'), 'de, pl');
    expect(wartosc(tester, 'Wybrany język (Localizations.localeOf)'), 'pl');
  });

  testWidgets('de: nic nie pasuje, więc język zapasowy en', (tester) async {
    await uruchom(tester, [const Locale('de')]);
    expect(find.text('Where does this language come from?'), findsOneWidget);
    expect(wartosc(tester, 'Chosen language (Localizations.localeOf)'), 'en');
  });

  testWidgets('pl_PL: region zostaje, data po polsku', (tester) async {
    await uruchom(tester, [const Locale('pl', 'PL')]);
    expect(wartosc(tester, 'Wybrany język (Localizations.localeOf)'), 'pl-PL');
    expect(
      wartosc(tester, 'Język tekstów (AppLocalizations.localeName)'),
      'pl',
    );
    expect(
      wartosc(tester, 'Krótka data (MaterialLocalizations)'),
      '24.12.2026',
    );
  });

  testWidgets('en_GB: teksty angielskie, data po brytyjsku', (tester) async {
    await uruchom(tester, [const Locale('en', 'GB')]);
    expect(
      wartosc(tester, 'Chosen language (Localizations.localeOf)'),
      'en-GB',
    );
    expect(
      wartosc(tester, 'Text language (AppLocalizations.localeName)'),
      'en',
    );
    expect(wartosc(tester, 'Short date (MaterialLocalizations)'), '24/12/2026');
  });

  testWidgets('zmiana języka systemu w trakcie działania', (tester) async {
    await uruchom(tester, [const Locale('pl', 'PL')]);
    expect(find.text('Skąd ten język?'), findsOneWidget);

    tester.platformDispatcher.localesTestValue = [const Locale('en', 'US')];
    await tester.pump();
    expect(find.text('Where does this language come from?'), findsOneWidget);
    expect(wartosc(tester, 'System or browser languages'), 'en-US');
  });
}
```

</details>

Uruchom testy modułu:

```console
$ flutter test test/m1_1
…
00:00 +32: All tests passed!
```

W liczbie 32 są też testy, których tekst nie pokazuje (dlatego po przepisaniu plików z tego modułu zobaczysz mniejszą): wiersze tabeli z sekcji 2 (zwykłe testy funkcji `basicLocaleListResolution`), kolejność `supportedLocales`, porównanie `MaterialApp` z callbackiem i bez, zachowanie `wybierzJezyk` i rozwiązania ćwiczeń.

## Ćwiczenia

### Ćwiczenie 1: Mac w Polsce (Przewidź wynik)

Na Macu z sekcji 1 lista języków to `en-PL`, `pl-PL`. Jaki język wybierze `basicLocaleListResolution` dla aplikacji z `en`, `pl`, a jaki `wybierzJezyk`? Jak w każdym przypadku `MaterialLocalizations` sformatuje 24 grudnia 2026? Co zmieni się, gdy użytkownik przestawi kolejność na `pl-PL`, `en-PL`?

<details>
<summary>Odpowiedź</summary>

`basicLocaleListResolution` zwróci `en`: `en_PL` nie pasuje dokładnie ani z regionem, ale pasuje samym językiem, a jako pierwszy na liście (i z innym językiem na drugim miejscu) wygrywa od razu. `wybierzJezyk` zwróci `en_PL`, bo `en` jest wśród języków aplikacji. Data w obu przypadkach to `12/24/2026`, bo `material_ui` nie ma formatów dla `en_PL` i używa angielskich. Po zmianie kolejności oba algorytmy wybiorą polski (`pl` i `pl_PL`), a data będzie `24.12.2026`.

</details>

### Ćwiczenie 2: `JEZYK=en_GB` (Znajdź błąd i popraw)

Chcesz obejrzeć ekran z sekcji 5 z brytyjskim regionem i uruchamiasz `flutter run -d chrome -t lib/m1_1/wybor.dart --dart-define=JEZYK=en_GB`. Ekran pokazuje w wierszu „Wymuszony” wartość `en_GB`, wybrany język to `en`, a data `12/24/2026`. Dlaczego? Wskazówka: porównaj zapis w drugim wierszu z pierwszym. Napisz w `lib/m1_1/cwiczenie_jezyk_opcji.dart` funkcję `Locale? jezykZOpcji(String tekst)`, która rozumie `pl`, `en_GB`, `en-GB`, `zh_Hant` i `zh_Hant_TW`.

<details>
<summary>Odpowiedź</summary>

`jezykUruchomienia()` tworzy `Locale('en_GB')`, czyli język o kodzie `en_GB` bez regionu. Dlatego `toLanguageTag()` wypisuje go z podkreśleniem (`en_GB`), a prawdziwy region z łącznikiem (`en-GB` w pierwszym wierszu). Dalej `wybierzJezyk` szuka kodu `en_GB` wśród `en`, `pl`, nie znajduje go i zwraca `null`. `basicLocaleListResolution` też nic nie dopasuje, więc wygrywa język zapasowy `en`. Konstruktor `Locale` niczego nie sprawdza, dlatego błąd jest cichy.

</details>

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: lib/m1_1/cwiczenie_jezyk_opcji.dart
import 'package:material_ui/material_ui.dart';

/// Zamienia wartość opcji JEZYK (pl, en_GB, en-GB, zh_Hant_TW) na Locale.
Locale? jezykZOpcji(String tekst) {
  if (tekst.isEmpty) return null;
  return switch (tekst.split(RegExp('[-_]'))) {
    [final jezyk] => Locale(jezyk),
    [final jezyk, final skrypt] when skrypt.length == 4 => Locale.fromSubtags(
      languageCode: jezyk,
      scriptCode: skrypt,
    ),
    [final jezyk, final region] => Locale(jezyk, region),
    [final jezyk, final skrypt, final region] => Locale.fromSubtags(
      languageCode: jezyk,
      scriptCode: skrypt,
      countryCode: region,
    ),
    _ => null,
  };
}

/// Wersja jezykUruchomienia(), która rozumie regiony i skrypty.
Locale? jezykUruchomieniaZRegionem() =>
    jezykZOpcji(const String.fromEnvironment('JEZYK'));
```

Wzorce listy w `switch` rozróżniają liczbę części. Przy dwóch częściach skrypt od regionu odróżnia długość: skrypt ma zawsze cztery litery, region dwie litery albo trzy cyfry. Strażnik `when` sprawdza to przed ogólniejszym wzorcem z regionem. Żeby użyć funkcji w ramie, zastąp w `jezykUruchomienia()` wyrażenie `Locale(jezyk)` wywołaniem `jezykZOpcji(jezyk)`. Ramy w tej części nie zmieniamy, bo przykłady używają tylko `pl` i `en`.

</details>

### Ćwiczenie 3: Chiński na Linuksie (Zadanie)

Aplikacja ma pliki `app_zh.arb` (chiński uproszczony) i `app_zh_Hant.arb` (tradycyjny). Użytkownik z Tajwanu na Linuksie ma `LANG=zh_TW.UTF-8`. Który wariant zobaczy przy domyślnym algorytmie i dlaczego ten sam użytkownik na Macu nie ma tego problemu? Napisz w `lib/m1_1/cwiczenie_chinski.dart` funkcję `wybierzZChinskim`, typu `LocaleListResolutionCallback`, która to naprawia dla Tajwanu, Hongkongu i Makau, a resztę decyzji zostawia `basicLocaleListResolution`.

<details>
<summary>Odpowiedź</summary>

Uproszczony. Embedder Linuksa nie ustawia skryptu, więc platforma podaje `zh_TW`. Dopasowanie języka ze skryptem nie zachodzi (brak skryptu), języka z regionem też nie (aplikacja nie ma `zh_TW`), więc zostaje sam język, czyli `zh`. macOS podaje `zh-Hant-TW` ze skryptem, a przeglądarka tak, jak zapisano go w jej ustawieniach: `Intl.Locale` nie dopisuje brakującego skryptu, więc znacznik `zh-TW` da ten sam problem co Linux.

</details>

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: lib/m1_1/cwiczenie_chinski.dart
import 'package:material_ui/material_ui.dart';

/// Regiony, w których pisze się po chińsku pismem tradycyjnym.
const _regionyTradycyjne = {'TW', 'HK', 'MO'};

/// Uzupełnia brakujący skrypt chińskiego (Linux go nie podaje),
/// a potem wybiera język domyślnym algorytmem Fluttera.
Locale? wybierzZChinskim(
  List<Locale>? preferowane,
  Iterable<Locale> obslugiwane,
) {
  final uzupelnione = [
    for (final jezyk in preferowane ?? const <Locale>[])
      if (jezyk.languageCode == 'zh' &&
          jezyk.scriptCode == null &&
          _regionyTradycyjne.contains(jezyk.countryCode))
        Locale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hant',
          countryCode: jezyk.countryCode,
        )
      else
        jezyk,
  ];
  return basicLocaleListResolution(uzupelnione, obslugiwane);
}
```

Funkcja nie wybiera języka sama, tylko poprawia dane wejściowe: dopisuje skrypt `Hant` tam, gdzie wynika on z regionu, i oddaje listę domyślnemu algorytmowi. Dzięki temu zachowuje wszystkie jego reguły dla pozostałych języków. W `MaterialApp` podajesz ją jako `localeListResolutionCallback: wybierzZChinskim`.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Uwagi |
|---|---|---|
| `PlatformDispatcher.locales` | języki użytkownika w kolejności preferencji | macOS: `preferredLanguages`; Linux: `LANGUAGE`…`LANG` + `C`; web: `navigator.languages` |
| `localesTestValue` | lista języków w teście | `addTearDown(...clearLocalesTestValue)`; domyślnie `en-US` |
| `basicLocaleListResolution` | domyślny wybór | dokładny → język+skrypt → język+region → sam język → region → pierwszy |
| dopasowanie samym językiem | region użytkownika przepada | `en_GB` → `en`, daty amerykańskie |
| `supportedLocales.first` | język zapasowy | `gen-l10n` sortuje alfabetycznie |
| `preferred-supported-locales: [en]` | ustala początek `supportedLocales` | tylko języki z plikiem ARB |
| `localeListResolutionCallback` | własny wybór z całej listy | `null` = decyduje następny sposób |
| `localeResolutionCallback` | własny wybór z pierwszego języka | wywoływany po pierwszym, jeśli tamten dał `null` |
| `MaterialApp.locale` | wymusza język | funkcje wyboru dostają `[locale]` zamiast listy platformy |
| `wybierzJezyk` (`lib/wspolne/wybor_jezyka.dart`) | pierwszy znany język z regionem | `en_GB` zostaje `en_GB` |
| `Localizations.localeOf(context)` | wybrany język | z regionem, jeśli wybór go zachował |
| `context.l10n.localeName` | język wygenerowanych tekstów | zawsze sam kod języka pliku ARB |
| `Locale('en_GB')` | błąd: język o kodzie `en_GB` | region to drugi argument albo `Locale.fromSubtags` |

## Podsumowanie

1. Listę języków użytkownika zbiera embedder: macOS z `NSLocale.preferredLanguages` (z regionem systemu, aktualizowana w trakcie działania), Linux ze zmiennych `LANGUAGE`, `LC_ALL`, `LC_MESSAGES`, `LANG` przez GLib (bez skryptu, z `C` na końcu, tylko przy starcie), przeglądarka z `navigator.languages` (aktualizowana zdarzeniem `languagechange`).
2. `LocalizationsResolver` próbuje kolejno `localeListResolutionCallback`, `localeResolutionCallback` i `basicLocaleListResolution`. Ustawione `locale` zastępuje listę platformy listą z jednym językiem.
3. `basicLocaleListResolution` szuka kolejno dopasowania pełnego, ze skryptem, z regionem i samego języka; dopasowanie samym językiem gubi region i może zostać wyprzedzone przez następny, dokładnie dopasowany język.
4. Język zapasowy to pierwszy element `supportedLocales`. `gen-l10n` sortuje je alfabetycznie, więc ustal go jawnie przez `preferred-supported-locales`, zanim dodasz język wcześniejszy w alfabecie niż `en`.
5. Własny `localeListResolutionCallback` może zwrócić język spoza `supportedLocales`, jeśli delegaty go obsługują. `wybierzJezyk` zachowuje region, więc komponenty Material formatują daty po brytyjsku dla `en_GB`. Wygenerowane teksty nadal używają samego kodu języka.
6. `localesTestValue` pozwala przetestować wybór języka dla dowolnej listy i zmianę języka w trakcie działania, bez zmiany ustawień systemu.

<!-- nawigacja -->

---

**Poprzedni moduł:** [0.2 Projekt `jezyki_i_motywy`](../00-start/02-projekt.md) · **Następny moduł:** [1.2 ARB w praktyce](02-arb.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
