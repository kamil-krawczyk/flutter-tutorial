---
id: "1.3"
title: "Daty, liczby i tekst w języku użytkownika"
difficulty: "intermediate"
section: "01-jezyki"
prerequisites:
  - "ARB w praktyce"
---

# 1.3 Daty, liczby i tekst w języku użytkownika

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [ARB w praktyce](02-arb.md), [Jak Flutter wybiera język](01-wybor-jezyka.md); z części 1 sekcja [„Daty, liczby i kwoty”](../../01-podstawy/02-wyglad/04-jezyki.md#5-daty-liczby-i-kwoty) modułu 2.4
- **Cele nauki:**
  1. Wiedzieć, dlaczego `context.l10n.localeName` nie zawiera regionu, i formatować daty według języka z regionem (`en_GB`)
  2. Dobierać szkielety dat, rozumieć polskie formy miesięcy i wybór zegara 12- lub 24-godzinnego
  3. Poprawnie pokazywać chwile z serwera w UTC i liczyć dni kalendarzowe niezależnie od zmiany czasu
  4. Pisać czas względny („3 dni temu”) przez ARB, bo `intl` go nie ma
  5. Formatować liczby, procenty i kwoty w różnych walutach
  6. Wiedzieć, czego Dart i `intl` nie robią: sortowania według alfabetu języka, wielkich liter zależnych od języka i ustawiania `Intl.defaultLocale`

---

W module 1.1 został nierozwiązany problem. Użytkownik z `en_GB` dostaje dzięki `wybierzJezyk` brytyjski kalendarz Materiala, ale data sformatowana w komunikacie ARB jest nadal amerykańska, bo `context.l10n.localeName` to samo `en`. W module 1.2 ten sam problem dotyczył daty ostatniej zmiany w dzienniku. Ten moduł zaczyna od rozwiązania tego problemu.

Formatowanie łatwo potraktować jako drobiazg i napisać ręcznie, na przykład sklejając `${data.day}.${data.month}`. Działa to do pierwszego użytkownika z innego kraju. Zdradliwe są zwłaszcza daty, bo `3/4` dla jednych znaczy 3 kwietnia, a dla innych 4 marca, i nikt nie zobaczy w tym błędu, dopóki nie przyjdzie na spotkanie w złym dniu.

Potem przejdziesz przez wszystko, co w dzienniku zespołu trzeba sformatować: daty i godziny (z polskimi formami miesięcy i ustawieniem zegara 24-godzinnego), chwile z serwera w UTC, czas względny „3 dni temu”, liczby, procenty i kwoty w złotych i euro. Na końcu dwie rzeczy, które w Darcie nie zależą od języka, choć powinny: sortowanie imion po polsku i zamiana na wielkie litery. Wszystko trafi na jeden ekran, który pokaże różnicę między polskim, amerykańskim i brytyjskim zapisem.

## 1. Który język formatuje?

W aplikacji z `wybierzJezyk` z modułu 1.1 Brytyjczyk ma dwa „języki” naraz:

- `Localizations.localeOf(context)` to `en_GB`: tak wybrał język resolver i tego używają komponenty Material.
- `context.l10n.localeName` to `en`: tak nazywa się język wygenerowanej klasy tłumaczeń.

### Jak to działa: skąd `en` w `localeName`

Generator tworzy jedną klasę na każdy plik ARB. Z `app_en.arb` powstaje `AppLocalizationsEn` z konstruktorem `AppLocalizationsEn([String locale = 'en'])`. Wygenerowana funkcja `lookupAppLocalizations` wybiera klasę po kodzie języka i tworzy ją bez argumentu, więc dla `en_GB`, `en_US` i `en_PL` dostajesz ten sam obiekt z `localeName` równym `en`. Każdy parametr z formatem w ARB jest formatowany właśnie w tym języku: wygenerowany kod woła np. `intl.DateFormat.yMMMd(localeName)`.

Ten sam szkielet daty w trzech wariantach angielskiego:

| Język dla `intl` | `DateFormat.yMMMd` dla 24.12.2026 |
|---|---|
| `en` | Dec 24, 2026 |
| `en_GB` | 24 Dec 2026 |
| `en_PL` | Dec 24, 2026 |
| `pl_PL` | 24 gru 2026 |

`intl` przyjmuje język z regionem i sam szuka danych od najdokładniejszych: `en_GB` ma własne, a dla `en_PL` ich nie ma, więc `intl` cofa się do `en` (funkcja `verifiedLocale` w `intl/lib/src/intl_helpers.dart`). Możesz więc bez obaw podawać `intl` pełny wybrany język, także taki, którego nie zna.

### Trzy rozwiązania

**Formatowanie w kodzie z regionem.** Wartości, które nie są częścią zdania (data w nagłówku, kwota w kolumnie tabeli, godzina pod zdarzeniem), formatuj w kodzie, podając `intl` język z `Localizations.localeOf(context)`. Żeby nie powtarzać tego wywołania, dodaj rozszerzenie. Utwórz `lib/m1_3/jezyk_formatow.dart`:

```dart
// plik: lib/m1_3/jezyk_formatow.dart
import 'package:material_ui/material_ui.dart';

/// Skrót: język do formatowania dat i liczb w kodzie.
extension JezykFormatow on BuildContext {
  /// Wybrany język razem z regionem (en_GB, pl_PL), w zapisie, który
  /// rozumie intl. Region decyduje o formacie, a context.l10n.localeName
  /// zawiera tylko język pliku ARB (en, pl).
  String get jezykFormatow => Localizations.localeOf(this).toString();
}
```

`toString()` daje zapis z podkreśleniem (`en_GB`), którego oczekuje `intl`. Od teraz każdy przykład w tym module formatuje przez `context.jezykFormatow`, nigdy przez `context.l10n.localeName`.

**Plik ARB dla regionu.** Gdy data stoi w środku zdania z ARB, można dodać plik `lib/l10n/app_en_GB.arb` z jedną linią `"@@locale": "en_GB"`. Na kopii projektu generator tworzy wtedy klasę `AppLocalizationsEnGb extends AppLocalizationsEn` z konstruktorem `super('en_GB')`, dopisuje `Locale('en', 'GB')` do `supportedLocales`, a `lookupAppLocalizations` najpierw sprawdza kod regionu (`case 'GB': return AppLocalizationsEnGb();`). Brakujące komunikaty klasa dziedziczy po `AppLocalizationsEn`, więc generator nie zgłasza nieprzetłumaczonych tekstów. Wada: działa tylko dla regionów, dla których ktoś utworzył plik. Australijczyk z `en_AU` nadal dostanie `en`.

**Własny delegat.** Konstruktor `AppLocalizationsEn([String locale = 'en'])` przyjmuje dowolny język. Własny `LocalizationsDelegate` może więc tworzyć klasę języka z pełnym `Locale` użytkownika, a wtedy `localeName` to `en_GB`, `en_AU` czy `pl_PL`. To rozwiązanie działa dla każdego regionu, ale zastępuje wygenerowany delegat kodem, który trzeba uzupełniać o każdy nowy język. Napiszesz je w ćwiczeniu 3.

W tej części rama przykładów zostaje przy wygenerowanym delegacie, a ekrany formatują w kodzie przez `jezykFormatow`. Komunikaty ARB z datą w zdaniu formatują się według języka bez regionu. Tu to wystarcza, bo taki komunikat jest jeden (`arbOstatniaZmiana` z modułu 1.2), a przykłady sprawdzamy po polsku. Gdy twoja aplikacja ma wielu użytkowników z `en_GB` albo `es_MX`, wybierz drugie albo trzecie rozwiązanie.

## 2. Daty

Konstruktory nazwane `DateFormat` (`yMMMd`, `yMMMMEEEEd`, `yMd`…) to **szkielety**: mówią, które pola mają się pojawić, a o kolejności, separatorach i formach słów decyduje język. Wybierając szkielet, myśl o tym, co ma być widać, a nie o tym, jak to ma wyglądać.

| Szkielet | `pl` | `en` | `en_GB` |
|---|---|---|---|
| `yMMMMEEEEd` | czwartek, 24 grudnia 2026 | Thursday, December 24, 2026 | Thursday, 24 December 2026 |
| `yMMMd` | 24 gru 2026 | Dec 24, 2026 | 24 Dec 2026 |
| `yMd` | 24.12.2026 | 12/24/2026 | 24/12/2026 |
| `yMMMM` | grudzień 2026 | December 2026 | December 2026 |

### Polskie miesiące: mianownik i dopełniacz

Polski ma dwie formy nazwy miesiąca. W dacie stoi dopełniacz („24 grudnia”), a sama nazwa, np. w nagłówku kalendarza, to mianownik („grudzień 2026”). `intl` zna obie: szkielety z dniem (`MMMMd`, `yMMMMd`, a także własny wzorzec `'d MMMM'`) dają „grudnia”, a szkielety bez dnia (`LLLL`, `yMMMM`) dają „grudzień”.

Stąd zasada: nie składaj daty z kawałków. `'${dzien} ${DateFormat.LLLL(jezyk).format(data)}'` da „24 grudzień”, czyli błąd, którego nie zobaczysz po angielsku.

Druga polska cecha: nazwy miesięcy i dni tygodnia piszemy małą literą. Gdy nazwa otwiera nagłówek, użyj funkcji `toBeginningOfSentenceCase` z `intl`, która zamienia na wielką tylko pierwszą literę:

```dart nocheck
    final miesiac = toBeginningOfSentenceCase(
      DateFormat.yMMMM(jezyk).format(teraz),
      jezyk,
    );
```

Wynik to „Grudzień 2026” po polsku i bez zmian „December 2026” po angielsku. Drugi argument, język, ma znaczenie dla tureckiego i azerskiego, o czym w sekcji 8.

## 3. Godziny: zegar 12- czy 24-godzinny

Godzinę możesz sformatować na dwa sposoby i dają one różne wyniki.

**`DateFormat.jm(jezyk)`** z `intl` używa zwyczaju języka: 15:30 po polsku i brytyjsku, 3:30 PM po amerykańsku. `DateFormat.Hm` wymusza zapis 24-godzinny w każdym języku.

**`TimeOfDay.format(context)`** z Materiala dodatkowo uwzględnia ustawienie systemu „zawsze zegar 24-godzinny”. W `material_ui` (`lib/src/time.dart`) wywołuje `MaterialLocalizations.formatTimeOfDay` z argumentem `alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context)`, a przy `true` `GlobalMaterialLocalizations.timeOfDayFormat` zamienia format godziny języka na jego wersję 24-godzinną. Amerykanin, który przestawił w systemie zegar na 24 godziny, zobaczy więc 15:30 w `TimeOfDay.format` i 3:30 PM w `DateFormat.jm`. W teście widgetów ustawisz to przez `tester.platformDispatcher.alwaysUse24HourFormatTestValue`.

Skąd Flutter zna to ustawienie, zależy od platformy (źródła silnika, katalog `engine/src/flutter/`):

- **macOS:** `FlutterHourFormat.isAlwaysUse24HourFormat` (`shell/platform/darwin/common/framework/Source/FlutterHourFormat.mm`) prosi system o format godziny dla bieżącego języka (`dateFormatFromTemplate:@"j"`) i sprawdza, czy zawiera znacznik AM/PM. Uwzględnia więc przełącznik zegara 24-godzinnego z ustawień systemu. Silnik macOS wysyła tę wartość przy starcie i przy powiadomieniu `AppleInterfaceThemeChangedNotification`, czyli przy zmianie wyglądu systemu (`FlutterEngine.mm`).
- **Linux:** `fl_gnome_settings.cc` czyta klucz `clock-format` ze schematu `org.gnome.desktop.interface` i nasłuchuje jego zmian. Wartość `12h` daje zegar 12-godzinny, wszystko inne, także brak ustawień GNOME, daje 24-godzinny.
- **Web:** silnik webowy nigdy nie ustawia tej wartości (`alwaysUse24HourFormat = false` w konfiguracji `platform_dispatcher.dart`), więc decyduje tylko język.

> **Pułapka:** dwa formatery rozdzielają godzinę od AM/PM innym znakiem. `DateFormat.jm('en')` wstawia wąską twardą spację U+202F (w kodzie Darta `'3:30\u202FPM'`), a `TimeOfDay.format` zwykłą spację (`3:30 PM`). Na ekranie wyglądają prawie tak samo, ale test porównujący napisy przejdzie tylko z właściwym znakiem.

Gdy pokazujesz w aplikacji desktopowej samą godzinę, `TimeOfDay.format` szanuje wybór użytkownika i to on jest lepszy. Gdy potrzebujesz daty z godziną z `intl`, możesz zrobić to samo ręcznie: wybrać `Hm` zamiast `jm`, gdy `MediaQuery.alwaysUse24HourFormatOf(context)` zwraca `true`.

## 4. Strefy czasowe

`DateTime` w Darcie jest albo lokalny, albo w UTC (`isUtc`). `DateFormat` nie zamienia stref: formatuje pola obiektu (`hour`, `minute`) dokładnie takie, jakie są. Chwila przysłana przez serwer jako `2026-12-24T14:30:00Z` to po `DateTime.parse` obiekt w UTC, więc `DateFormat.Hm` pokaże „14:30”, choć w Warszawie jest wtedy 15:30. Ekran tego modułu pokazuje oba wiersze obok siebie:

```dart nocheck
          // ❌ DateFormat formatuje pola DateTime tak, jak są: tu w UTC.
          _Wiersz(
            l10n.formatyUtcBezZmiany,
            DateFormat.Hm(jezyk).format(zSerwera),
          ),
          _Wiersz(
            l10n.formatyUtcLokalnie,
            DateFormat.Hm(jezyk).format(zSerwera.toLocal()),
          ),
```

Zasada: **chwilę** (kiedy coś się stało) zamieniaj przed formatowaniem przez `toLocal()`. **Dzień** (termin zadania, data urodzin) to co innego: nie ma godziny, więc nie ma strefy. Projekt końcowy [części 2](../../02-riverpod/04-projekt/01-klient-tablicy.md) zapisuje termin zadania `due` jako północ UTC wybranego dnia i formatuje go bez `toLocal()`, bo zamiana przesunęłaby termin na dzień wcześniej u każdego na zachód od Greenwich.

### Dni kalendarzowe a zmiana czasu

Druga pułapka czeka przy liczeniu dni. Kusi, żeby „ile dni temu” policzyć jako różnicę lokalnych północy: `DateTime(2026, 3, 30).difference(DateTime(2026, 3, 29)).inDays`. W strefie z czasem letnim ta doba ma jednak 23 godziny, bo 29 marca 2026 w Polsce przestawia się zegarki z 2:00 na 3:00. `inDays` zaokrągla w dół, więc wynik to 0. Błąd widać tylko w strefie ze zmianą czasu, a serwer CI zwykle działa w UTC, więc takie testy uruchamiaj z jawną strefą. Strefę procesu testów ustawia zmienna `TZ`. Poniższe polecenie uruchamia test, którego tekst nie przytacza, a który sprawdza właśnie tę 23-godzinną dobę:

```console
$ TZ=Europe/Warsaw flutter test test/m1_3/fakty_test.dart --plain-name "zmianą czasu"
00:00 +0: (setUpAll)
00:00 +0: strefy czasowe Warszawa: lokalna doba przed zmianą czasu ma 23 godziny
00:00 +1: (tearDownAll)
00:00 +1: All tests passed!
```

W innej strefie ten test jest pomijany (`skip:`), bo sprawdza fakt o konkretnej strefie. Rozwiązanie: dzień kalendarzowy zamień na północ **UTC** tego dnia (`DateTime.utc(rok, miesiąc, dzień)`). W UTC nie ma zmiany czasu, więc różnica dwóch takich dat to zawsze pełne doby. Tak robi funkcja czasu względnego w następnej sekcji.

## 5. Czas względny: „3 dni temu”

Dziennik pokazuje świeże zdarzenia jako „przed chwilą”, „5 minut temu”, „wczoraj”. W pakiecie `intl` 0.20.3 nie ma formatu czasu względnego. Biblioteka `package:intl/intl.dart` eksportuje `DateFormat`, `NumberFormat`, `Bidi`, `BidiFormatter` i klasę `Intl` (z liczbą mnogą), osobna `package:intl/message_format.dart` daje `MessageFormat` do komunikatów ICU, a w źródłach pakietu słowo „relative” pojawia się tylko w komentarzach. Zrobisz to sam: ARB dostarczy zdania z liczbą mnogą, a mała funkcja wybierze, które z nich pokazać.

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "formatyPrzedChwila": "przed chwilą",
  "@formatyPrzedChwila": {"description": "Czas względny: mniej niż minuta temu"},
  "formatyMinutTemu": "{minuty, plural, one{minutę temu} few{{minuty} minuty temu} many{{minuty} minut temu} other{{minuty} minuty temu}}",
  "@formatyMinutTemu": {
    "description": "Czas względny w minutach (1–59)",
    "placeholders": {"minuty": {"type": "int"}}
  },
  "formatyGodzinTemu": "{godziny, plural, one{godzinę temu} few{{godziny} godziny temu} many{{godziny} godzin temu} other{{godziny} godziny temu}}",
  "@formatyGodzinTemu": {
    "description": "Czas względny w godzinach, tego samego dnia",
    "placeholders": {"godziny": {"type": "int"}}
  },
  "formatyDniTemu": "{dni, plural, one{dzień temu} few{{dni} dni temu} many{{dni} dni temu} other{{dni} dnia temu}}",
  "@formatyDniTemu": {
    "description": "Czas względny w dniach kalendarzowych (2–6)",
    "placeholders": {"dni": {"type": "int"}}
  },
  "formatyWczoraj": "wczoraj",
  "@formatyWczoraj": {"description": "Czas względny: poprzedni dzień kalendarzowy"}
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "formatyPrzedChwila": "just now",
  "formatyMinutTemu": "{minuty, plural, one{a minute ago} other{{minuty} minutes ago}}",
  "formatyGodzinTemu": "{godziny, plural, one{an hour ago} other{{godziny} hours ago}}",
  "formatyDniTemu": "{dni, plural, one{a day ago} other{{dni} days ago}}",
  "formatyWczoraj": "yesterday"
```

Formy `one` brzmią naturalnie bez liczby: „minutę temu”, „godzinę temu”, „a minute ago”. Polskie `few` i `many` przy dniach są takie same („2 dni temu”, „5 dni temu”), a `other` to dopełniacz liczby pojedynczej na wypadek ułamka. Opisy podają zakres liczb, bo tłumacz musi wiedzieć, że „dni” nigdy nie będzie równe 1 (to „wczoraj”).

Funkcja przyjmuje chwilę zdarzenia, chwilę „teraz”, tłumaczenia i język formatów. „Teraz” jest parametrem, a nie wywołaniem `DateTime.now()` w środku, żeby test mógł podać dowolną chwilę. Kolejne progi: mniej niż minuta, mniej niż godzina, ten sam dzień kalendarzowy, poprzedni dzień, mniej niż tydzień, a starsze zdarzenia dostają zwykłą datę. Utwórz `lib/m1_3/czas_wzgledny.dart`:

```dart
// plik: lib/m1_3/czas_wzgledny.dart
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';

/// Opisuje chwilę [kiedy] względem [teraz]: „przed chwilą”, „5 minut temu”,
/// „wczoraj”, „3 dni temu”, a starsze daty bezwzględnie.
String czasWzgledny(
  DateTime kiedy,
  DateTime teraz,
  AppLocalizations l10n,
  String jezyk,
) {
  // Daty z serwera bywają w UTC: porównujemy zawsze czas lokalny.
  final lokalnie = kiedy.toLocal();
  final roznica = teraz.difference(lokalnie);
  if (roznica.inMinutes < 1) return l10n.formatyPrzedChwila;
  if (roznica.inHours < 1) return l10n.formatyMinutTemu(roznica.inMinutes);

  final dni = _dzien(teraz).difference(_dzien(lokalnie)).inDays;
  if (dni == 0) return l10n.formatyGodzinTemu(roznica.inHours);
  if (dni == 1) return l10n.formatyWczoraj;
  if (dni < 7) return l10n.formatyDniTemu(dni);
  return DateFormat.yMMMd(jezyk).format(lokalnie);
}

/// Dzień kalendarzowy jako północ UTC. Różnica dwóch takich dat to zawsze
/// pełne doby, także w dniu zmiany czasu (doba lokalna ma wtedy 23 lub 25 h).
DateTime _dzien(DateTime chwila) =>
    DateTime.utc(chwila.year, chwila.month, chwila.day);
```

Dwie decyzje wynikają z sekcji 4. `toLocal()` na początku sprawia, że chwila z serwera w UTC i chwila lokalna dają ten sam wynik. `_dzien` liczy dni kalendarzowe przez północ UTC, więc zdarzenie z 23:00 oglądane o 1:00 w nocy to „wczoraj”, a nie „2 godziny temu”, także w noc zmiany czasu.

Wyniki dla chwil z ekranu, przy „teraz” równym 24 grudnia 2026, 15:30:

| Zdarzenie | `pl` | `en` |
|---|---|---|
| 30 s wcześniej | przed chwilą | just now |
| 5 min wcześniej | 5 minut temu | 5 minutes ago |
| 2 h wcześniej | 2 godziny temu | 2 hours ago |
| 23 grudnia, 18:00 | wczoraj | yesterday |
| 21 grudnia, 9:15 | 3 dni temu | 3 days ago |
| 10 grudnia, 12:00 | 10 gru 2026 | Dec 10, 2026 |

Funkcja obsługuje tylko przeszłość. Gdy zegar serwera trochę się spieszy i zdarzenie ma czas późniejszy niż „teraz”, różnica jest ujemna i wynik to „przed chwilą”. Termin „za 3 dni” wymagałby osobnych komunikatów („za {dni} dni”), nie zmiany znaku.

## 6. Liczby, procenty i kwoty

Konstruktory `NumberFormat` przyjmują język, a część z nich także walutę i liczbę miejsc po przecinku. Wyniki (twarde spacje U+00A0 zapisane jako zwykłe):

| Wywołanie | `pl` | `en` | `en_GB` |
|---|---|---|---|
| `decimalPattern` (1234567,891) | 1 234 567,891 | 1,234,567.891 | 1,234,567.891 |
| `percentPattern` (0,256) | 26% | 26% | 26% |
| `decimalPercentPattern(decimalDigits: 1)` (0,256) | 25,6% | 25.6% | |
| `compact` (1234) | 1,23 tys. | 1.23K | 1.23k |
| `compactLong` (1234) | 1,23 tysiąca | 1.23 thousand | |
| `currency(name: 'PLN')` (1234,5) | 1 234,50 PLN | PLN1,234.50 | |
| `simpleCurrency(name: 'PLN')` (1234,5) | 1 234,50 zł | zł1,234.50 | |
| `simpleCurrency(name: 'EUR')` (1234,5) | 1 234,50 € | €1,234.50 | |
| `simpleCurrency()` bez `name` (1) | 1,00 zł | $1.00 | £1.00 |

Co wynika z tej tabeli:

- **`currency` czy `simpleCurrency`.** Oba dostają walutę przez `name` (kod ISO 4217). `currency` pokazuje sam kod („PLN”), co jest jednoznaczne w tabelach i dokumentach finansowych. `simpleCurrency` pokazuje symbol („zł”, „€”), co jest czytelniejsze na co dzień.
- **Waluta nie wynika z języka.** `simpleCurrency()` bez `name` bierze walutę z języka i regionu: złote po polsku, dolary po angielsku, funty po brytyjsku. Kwota budżetu jest w złotych dla każdego użytkownika, dlatego `name` podajesz zawsze. To przypomnienie z [modułu podstaw](../../01-podstawy/02-wyglad/04-jezyki.md#5-daty-liczby-i-kwoty), ale w tabeli widać, że `en_GB` zamienia dolary na funty, a nie tylko zmienia zapis.
- **Miejsca po przecinku zależą od waluty.** `simpleCurrency(locale: 'pl', name: 'JPY')` formatuje 1234 jako „1 234 ¥”, bez groszy, bo jen ich nie ma. Nie ustawiaj `decimalDigits` ręcznie, chyba że chcesz celowo zaokrąglić.
- **Skróty zależą od regionu.** „1.23K” po amerykańsku i „1.23k” po brytyjsku: kolejny powód, żeby podawać `jezykFormatow`, a nie sam język.

Kwoty przechowuj w groszach jako `int` i dziel przez 100 dopiero przy formatowaniu (ekran formatuje `123450 / 100`). Dzielnik zależy od waluty: jen nie ma setnych części, więc jego kwot się nie dzieli. `double` nie przechowa dokładnie większości kwot z groszami, o czym mówi [moduł 10.1 z części 1 tutorialu Darta](../../../dart-tutorial/01-jezyk/10-standard-library/01-dart-core.md).

## 7. Sortowanie po polsku

Lista członków zespołu posortowana przez `sort()` wygląda tak:

```console
Anna, Lena, Szymon, Zenon, Łucja, Ścibor, Żaneta
```

Łucja trafiła za Zenona. `String.compareTo` porównuje napisy po jednostkach kodu UTF-16, a litery z polskimi znakami mają kody większe niż cały alfabet łaciński (`Ł` to U+0141, `Z` to U+005A). Z tego samego powodu „ala” trafi za „Zenon”, bo małe litery mają większe kody niż wielkie.

Poprawne sortowanie według reguł języka nazywa się **kolacją** (ang. *collation*) i opisuje je Unicode Collation Algorithm, a implementuje biblioteka ICU. Dart jej nie ma, `intl` 0.20.3 też nie: w źródłach pakietu nie ma ani klasy, ani funkcji porównującej napisy według języka. Przeglądarka ma `Intl.Collator` w JavaScripcie, ale to tylko web, a ta aplikacja działa też na macOS i Linuksie.

Do listy polskich imion i nazw nie trzeba pełnej kolacji: porównaj je według polskiego alfabetu, bez rozróżniania wielkości liter. Utwórz `lib/m1_3/sortowanie.dart`:

```dart
// plik: lib/m1_3/sortowanie.dart
/// Polski alfabet z literami spoza niego (q, v, x) na miejscach z łacińskiego.
const _alfabet = 'aąbcćdeęfghijklłmnńoópqrsśtuvwxyzźż';

/// Waga znaku: litery według polskiego alfabetu (bez rozróżniania wielkości),
/// pozostałe znaki (spacje, cyfry) według kodu, przed literami.
int _waga(String znak) {
  final pozycja = _alfabet.indexOf(znak.toLowerCase());
  return pozycja < 0 ? znak.codeUnitAt(0) : 0x10000 + pozycja;
}

/// Porównuje napisy według polskiego alfabetu: a < ą < b … ł … ś … ź < ż.
/// Przy tych samych literach wielka jest przed małą (Ala < ala).
///
/// Uproszczenie: litery spoza polskiego alfabetu (é, ü) mają wagę kodu
/// znaku, więc trafiają przed „a”. Pełną kolację daje ICU (np. Intl.Collator
/// w przeglądarce), której Dart ani intl nie mają.
int porownajPoPolsku(String a, String b) {
  final wspolna = a.length < b.length ? a.length : b.length;
  for (var i = 0; i < wspolna; i++) {
    final roznica = _waga(a[i]) - _waga(b[i]);
    if (roznica != 0) return roznica;
  }
  if (a.length != b.length) return a.length - b.length;
  return a.compareTo(b);
}
```

Każdy znak dostaje wagę. Litery z alfabetu mają wagę `0x10000 + pozycja`, większą niż kod każdego innego znaku z podstawowej płaszczyzny Unicode, więc spacje i cyfry stoją przed literami. `toLowerCase()` sprawia, że „Ala” i „ala” mają te same wagi, a dopiero przy identycznych literach `compareTo` stawia wielką literę przed małą. Wynik:

```console
Anna, Lena, Łucja, Szymon, Ścibor, Zenon, Żaneta
```

Ograniczenie jest zapisane w komentarzu: litery spoza polskiego alfabetu, np. „é” w imieniu „Renée”, dostają wagę swojego kodu i trafiają przed „a”. Gdy aplikacja sortuje dane w wielu językach, potrzebujesz pełnej kolacji: po stronie serwera (bazy danych mają kolacje wbudowane) albo przez natywną bibliotekę ICU.

## 8. Wielkie litery

`String.toUpperCase()` w Darcie nie przyjmuje języka. Dla polskiego to nie problem („Łódź” → „ŁÓDŹ”), ale są języki, w których wynik zależy od języka:

- **Turecki** ma dwie litery „i”: z kropką (i → İ) i bez (ı → I). `'istanbul'.toUpperCase()` daje „ISTANBUL”, a po turecku powinno być „İSTANBUL”. `intl` zna ten jeden przypadek, ale tylko w `toBeginningOfSentenceCase`: `toBeginningOfSentenceCase('istanbul', 'tr')` daje „İstanbul”, a z `'en'` daje „Istanbul”.
- **Niemieckie ß** nie ma wielkiej formy w starszej ortografii i zamienia się na „SS”. Tu Dart zachowuje się różnie na różnych platformach. W maszynie wirtualnej Darta (desktop i testy) `'straße'.toUpperCase()` daje „STRAßE”, a na webie Dart korzysta z JavaScriptowego `toUpperCase` i ekran tego modułu pokazuje „STRASSE”.

Wniosek dla aplikacji: nie zamieniaj na wielkie litery tekstów, które pokazujesz użytkownikowi. Jeśli projekt graficzny chce nagłówków wersalikami, niech tłumacz napisze je wersalikami w ARB. Motyw tego nie załatwi, bo `TextStyle` we Flutterze nie ma odpowiednika CSS-owego `text-transform`. Wielkie litery w kodzie zostaw do porównań technicznych, np. kodów walut.

## 9. `Intl.defaultLocale`

Z modułu podstaw wiesz, że `DateFormat.yMMMMd()` bez języka formatuje po angielsku, bo Flutter nie ustawia `Intl.defaultLocale`. W źródłach Fluttera, `flutter_localizations` i `material_ui` nie ma ani jednego przypisania do `Intl.defaultLocale`, więc po starcie aplikacji po polsku wartość to nadal `null`.

Jest jeszcze jeden szczegół. Gdy `intl` dostaje `null` jako język, woła `Intl.getCurrentLocale()`, a ta przy pierwszym wywołaniu **zapisuje** w `Intl.defaultLocale` wartość `Intl.systemLocale`, czyli `en_US` (`intl/lib/src/global_state.dart`). Pierwsze formatowanie bez języka zmienia więc stan globalny.

Dlaczego Flutter nie ustawia tej wartości za ciebie? Bo jest jedna na cały proces, a język w drzewie widgetów nie musi być jeden. [Moduł 1.4](04-przelaczanie.md) pokaże `Localizations.override`, które daje fragmentowi ekranu inny język niż reszcie aplikacji. Globalna wartość mówiłaby wtedy nieprawdę w jednym z tych miejsc. Gdy kod spoza widgetów (np. biblioteka, która formatuje bez parametru języka) potrzebuje języka, `Intl.withLocale('pl', () => …)` ustawia go tylko na czas jednego wywołania, przez strefę (`Zone`), bez zmiany wartości globalnej. We własnym kodzie zawsze podawaj język jawnie, właśnie przez `context.jezykFormatow`.

## 10. Ekran formatów

Ekran zbiera wszystkie formaty z tego modułu. Etykiety wierszy mają w nawiasach nazwy API, bo to ekran dla programisty. Dopisz do `lib/l10n/app_pl.arb`:

```json
  "formatyTytul": "Formaty w dzienniku",
  "@formatyTytul": {"description": "Tytuł ekranu z formatami dat, liczb i tekstu (moduł 1.3)"},
  "formatySekcjaDaty": "Daty i godziny",
  "@formatySekcjaDaty": {"description": "Nagłówek sekcji z datami i godzinami"},
  "formatySekcjaKiedy": "Kiedy to było?",
  "@formatySekcjaKiedy": {"description": "Nagłówek sekcji z czasem względnym (np. 3 dni temu)"},
  "formatySekcjaLiczby": "Liczby i kwoty",
  "@formatySekcjaLiczby": {"description": "Nagłówek sekcji z liczbami, procentami i kwotami"},
  "formatySekcjaTekst": "Tekst",
  "@formatySekcjaTekst": {"description": "Nagłówek sekcji z sortowaniem i wielkimi literami"},
  "formatyDataPelna": "Data pełna (yMMMMEEEEd)",
  "@formatyDataPelna": {"description": "Etykieta daty w formacie pełnym; nie tłumacz nazwy w nawiasie"},
  "formatyDataKrotka": "Data krótka (yMd)",
  "@formatyDataKrotka": {"description": "Etykieta daty w formacie liczbowym; nie tłumacz nazwy w nawiasie"},
  "formatyMiesiac": "Miesiąc (yMMMM, wielka litera)",
  "@formatyMiesiac": {"description": "Etykieta nazwy miesiąca z rokiem, np. nagłówek kalendarza; nie tłumacz nazwy w nawiasie"},
  "formatyGodzinaIntl": "Godzina (DateFormat.jm)",
  "@formatyGodzinaIntl": {"description": "Etykieta godziny sformatowanej przez intl; nie tłumacz nazwy w nawiasie"},
  "formatyGodzinaMaterial": "Godzina (TimeOfDay.format)",
  "@formatyGodzinaMaterial": {"description": "Etykieta godziny sformatowanej przez Material z ustawieniem 24 h systemu; nie tłumacz nazwy w nawiasie"},
  "formatyUtcBezZmiany": "Godzina z serwera w UTC, bez toLocal()",
  "@formatyUtcBezZmiany": {"description": "Etykieta antyprzykładu: godzina UTC pokazana bez zamiany na czas lokalny"},
  "formatyUtcLokalnie": "Godzina z serwera po toLocal()",
  "@formatyUtcLokalnie": {"description": "Etykieta godziny z serwera zamienionej na czas lokalny"},
  "formatyLiczba": "Liczba (decimalPattern)",
  "@formatyLiczba": {"description": "Etykieta liczby z separatorami; nie tłumacz nazwy w nawiasie"},
  "formatyProcent": "Postęp (percentPattern)",
  "@formatyProcent": {"description": "Etykieta procentu ukończenia projektu; nie tłumacz nazwy w nawiasie"},
  "formatyKwotaPln": "Budżet w złotych (currency)",
  "@formatyKwotaPln": {"description": "Etykieta kwoty w PLN z kodem waluty; nie tłumacz nazwy w nawiasie"},
  "formatyKwotaEur": "Budżet w euro (simpleCurrency)",
  "@formatyKwotaEur": {"description": "Etykieta kwoty w EUR z symbolem waluty; nie tłumacz nazwy w nawiasie"},
  "formatyKompakt": "Budżet w skrócie (compactSimpleCurrency)",
  "@formatyKompakt": {"description": "Etykieta kwoty w skrócie (np. 1,2 mln zł); nie tłumacz nazwy w nawiasie"},
  "formatySortowanieKod": "Sortowanie przez compareTo",
  "@formatySortowanieKod": {"description": "Etykieta listy imion posortowanej według kodów znaków"},
  "formatySortowaniePolskie": "Sortowanie po polsku",
  "@formatySortowaniePolskie": {"description": "Etykieta listy imion posortowanej według polskiego alfabetu"},
  "formatyWielkie": "Wielkie litery (toUpperCase)",
  "@formatyWielkie": {"description": "Etykieta przykładów zamiany na wielkie litery; nie tłumacz nazwy w nawiasie"}
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "formatyTytul": "Formats in the log",
  "formatySekcjaDaty": "Dates and times",
  "formatySekcjaKiedy": "When was it?",
  "formatySekcjaLiczby": "Numbers and amounts",
  "formatySekcjaTekst": "Text",
  "formatyDataPelna": "Full date (yMMMMEEEEd)",
  "formatyDataKrotka": "Short date (yMd)",
  "formatyMiesiac": "Month (yMMMM, capitalized)",
  "formatyGodzinaIntl": "Time (DateFormat.jm)",
  "formatyGodzinaMaterial": "Time (TimeOfDay.format)",
  "formatyUtcBezZmiany": "Server time in UTC, without toLocal()",
  "formatyUtcLokalnie": "Server time after toLocal()",
  "formatyLiczba": "Number (decimalPattern)",
  "formatyProcent": "Progress (percentPattern)",
  "formatyKwotaPln": "Budget in zloty (currency)",
  "formatyKwotaEur": "Budget in euro (simpleCurrency)",
  "formatyKompakt": "Budget, compact (compactSimpleCurrency)",
  "formatySortowanieKod": "Sorted with compareTo",
  "formatySortowaniePolskie": "Sorted the Polish way",
  "formatyWielkie": "Upper case (toUpperCase)"
```

Wygeneruj klasy (`flutter gen-l10n`). Plik ekranu zaczyna się od danych przykładowych na najwyższym poziomie, żeby testy mogły użyć tych samych wartości. „Teraz” jest stałą, a nie `DateTime.now()`, więc zrzut i testy dają zawsze ten sam czas względny:

```dart nocheck
/// Stała „teraz”, żeby zrzut i testy dawały zawsze ten sam wynik.
/// W aplikacji byłoby to DateTime.now().
final teraz = DateTime(2026, 12, 24, 15, 30);

/// Godzina zdarzenia, tak jak przysyła ją serwer: w UTC.
final zSerwera = DateTime.utc(2026, 12, 24, 14, 30);
```

W `build` ekran raz pobiera język formatów i przekazuje go każdemu formaterowi. Wiersze czasu względnego mają w tytule wynik `czasWzgledny`, a w podtytule datę bezwzględną, którą `DateFormat.yMMMd(jezyk).add_jm()` składa z dwóch szkieletów tak samo jak `"yMMMd+jm"` w ARB:

```dart nocheck
          for (final chwila in chwilePrzykladowe)
            _Wiersz(
              DateFormat.yMMMd(jezyk).add_jm().format(chwila),
              czasWzgledny(chwila, teraz, l10n, jezyk),
            ),
```

Reszta to wiersze `_Wiersz` (wartość w tytule, etykieta w podtytule, jak w ekranie z modułu 1.1) i nagłówki w kolorze `primary` z motywu.

<details><summary>Pełny plik: <code>lib/m1_3/formaty.dart</code> (167 linii)</summary>

```dart
// plik: lib/m1_3/formaty.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'czas_wzgledny.dart';
import 'jezyk_formatow.dart';
import 'sortowanie.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranFormatow())),
  );
}

/// Stała „teraz”, żeby zrzut i testy dawały zawsze ten sam wynik.
/// W aplikacji byłoby to DateTime.now().
final teraz = DateTime(2026, 12, 24, 15, 30);

/// Godzina zdarzenia, tak jak przysyła ją serwer: w UTC.
final zSerwera = DateTime.utc(2026, 12, 24, 14, 30);

/// Chwile zdarzeń z dziennika, od najnowszej.
final chwilePrzykladowe = [
  teraz.subtract(const Duration(seconds: 30)),
  teraz.subtract(const Duration(minutes: 5)),
  teraz.subtract(const Duration(hours: 2)),
  DateTime(2026, 12, 23, 18),
  DateTime(2026, 12, 21, 9, 15),
  DateTime(2026, 12, 10, 12),
];

/// Imiona do sortowania: polskie litery na początku imion.
const imionaPrzykladowe = [
  'Zenon',
  'Łucja',
  'Ścibor',
  'Anna',
  'Żaneta',
  'Szymon',
  'Lena',
];

/// Napisy, na których toUpperCase pokazuje swoje granice.
const doWielkichLiter = ['Łódź', 'straße', 'istanbul'];

/// Formaty dat, liczb i tekstu w języku wybranym przez Fluttera.
class EkranFormatow extends StatelessWidget {
  const EkranFormatow({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final jezyk = context.jezykFormatow;
    final motyw = Theme.of(context);
    final naglowek = motyw.textTheme.titleSmall?.copyWith(
      color: motyw.colorScheme.primary,
    );
    final godzinaMaterial = TimeOfDay.fromDateTime(teraz).format(context);
    final miesiac = toBeginningOfSentenceCase(
      DateFormat.yMMMM(jezyk).format(teraz),
      jezyk,
    );
    final posortowanePoKodach = [...imionaPrzykladowe]..sort();
    final posortowanePoPolsku = [...imionaPrzykladowe]..sort(porownajPoPolsku);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.formatyTytul)),
      body: ListView(
        children: [
          _Naglowek(l10n.formatySekcjaDaty, styl: naglowek),
          _Wiersz(
            l10n.formatyDataPelna,
            DateFormat.yMMMMEEEEd(jezyk).format(teraz),
          ),
          _Wiersz(l10n.formatyDataKrotka, DateFormat.yMd(jezyk).format(teraz)),
          _Wiersz(l10n.formatyMiesiac, miesiac),
          _Wiersz(l10n.formatyGodzinaIntl, DateFormat.jm(jezyk).format(teraz)),
          _Wiersz(l10n.formatyGodzinaMaterial, godzinaMaterial),
          // ❌ DateFormat formatuje pola DateTime tak, jak są: tu w UTC.
          _Wiersz(
            l10n.formatyUtcBezZmiany,
            DateFormat.Hm(jezyk).format(zSerwera),
          ),
          _Wiersz(
            l10n.formatyUtcLokalnie,
            DateFormat.Hm(jezyk).format(zSerwera.toLocal()),
          ),
          _Naglowek(l10n.formatySekcjaKiedy, styl: naglowek),
          for (final chwila in chwilePrzykladowe)
            _Wiersz(
              DateFormat.yMMMd(jezyk).add_jm().format(chwila),
              czasWzgledny(chwila, teraz, l10n, jezyk),
            ),
          _Naglowek(l10n.formatySekcjaLiczby, styl: naglowek),
          _Wiersz(
            l10n.formatyLiczba,
            NumberFormat.decimalPattern(jezyk).format(1234567.891),
          ),
          _Wiersz(
            l10n.formatyProcent,
            NumberFormat.percentPattern(jezyk).format(0.256),
          ),
          // Kwoty trzymaj w groszach (int), dziel dopiero do wyświetlenia.
          _Wiersz(
            l10n.formatyKwotaPln,
            NumberFormat.currency(
              locale: jezyk,
              name: 'PLN',
            ).format(123450 / 100),
          ),
          _Wiersz(
            l10n.formatyKwotaEur,
            NumberFormat.simpleCurrency(
              locale: jezyk,
              name: 'EUR',
            ).format(123450 / 100),
          ),
          _Wiersz(
            l10n.formatyKompakt,
            NumberFormat.compactSimpleCurrency(
              locale: jezyk,
              name: 'PLN',
            ).format(1250000),
          ),
          _Naglowek(l10n.formatySekcjaTekst, styl: naglowek),
          _Wiersz(l10n.formatySortowanieKod, posortowanePoKodach.join(', ')),
          _Wiersz(
            l10n.formatySortowaniePolskie,
            posortowanePoPolsku.join(', '),
          ),
          _Wiersz(
            l10n.formatyWielkie,
            doWielkichLiter.map((slowo) => slowo.toUpperCase()).join(', '),
          ),
        ],
      ),
    );
  }
}

class _Naglowek extends StatelessWidget {
  const _Naglowek(this.tekst, {required this.styl});

  final String tekst;
  final TextStyle? styl;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(tekst, style: styl),
    );
  }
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

</details>

Uruchom ekran po polsku:

```console
$ flutter run -d chrome -t lib/m1_3/formaty.dart --dart-define=JEZYK=pl
```

![Ekran „Formaty w dzienniku” po polsku: czwartek, 24 grudnia 2026; 24.12.2026; Grudzień 2026; godziny 15:30; godzina z serwera 14:30 bez toLocal i 15:30 po toLocal; czas względny od „przed chwilą” do „10 gru 2026”; liczby, procent, kwoty w PLN i EUR; sortowanie przez compareTo i po polsku; wielkie litery ŁÓDŹ, STRASSE, ISTANBUL](img/m1_3_formaty.png)

Godzina z serwera po `toLocal()` zależy od strefy komputera: na zrzucie to strefa Polski zimą (UTC+1). Ostatni wiersz pokazuje „STRASSE”, bo zrzut pochodzi z wersji webowej.

Teraz uruchom ten sam ekran bez `JEZYK`, w ciemnym motywie (`--dart-define=MOTYW=ciemny`). Przeglądarka zgłasza `en-GB`, `wybierzJezyk` zachowuje region, a `jezykFormatow` przekazuje go do `intl`:

![Górna część tego samego ekranu po angielsku z regionem en-GB, w ciemnym motywie: Thursday, 24 December 2026; 24/12/2026; godziny 15:30 zamiast 3:30 PM; czas względny w języku angielskim z datami w zapisie brytyjskim, np. 21 Dec 2026 09:15](img/m1_3_formaty_en_gb.png)

To jest rozwiązanie problemu z modułu 1.1: teksty są angielskie, bo pochodzą z `app_en.arb`, a daty i godziny brytyjskie, bo formatuje je `intl` z pełnym `en_GB`.

Testy modułu:

```console
$ flutter test test/m1_3
…
00:01 +28: All tests passed!
```

Testy sprawdzają ekran dla `pl_PL`, `en_US` i `en_GB`, ustawienie zegara 24-godzinnego, wszystkie tabele tego modułu, funkcję `czasWzgledny` i porównywanie po polsku.

## Ćwiczenia

### Ćwiczenie 1: Jedna data, dwa zapisy (Przewidź wynik)

Brytyjczyk uruchamia aplikację z `wybierzJezyk` w `MaterialApp`. Jedno miejsce pokazuje `context.l10n.arbOstatniaZmiana(d)` z modułu 1.2 (format `"yMMMd+jm"`), drugie `DateFormat.yMMMd(context.jezykFormatow).add_jm().format(d)`. Co zobaczy w każdym z nich dla 24 grudnia 2026, 15:30?

<details>
<summary>Odpowiedź</summary>

Komunikat ARB da „Last change: Dec 24, 2026 3:30 PM” (z U+202F przed PM), bo wygenerowana klasa formatuje w `localeName` równym `en`. Kod z `jezykFormatow` da „24 Dec 2026 15:30”, bo `intl` dostaje `en_GB`. Ten sam szkielet daje dwa różne zapisy na jednym ekranie: dlatego trzeba wybrać jedno z rozwiązań z sekcji 1 i stosować je konsekwentnie.

</details>

### Ćwiczenie 2: Spotkanie o złej godzinie (Znajdź błąd)

Serwer przysyła godzinę spotkania jako `"2026-12-24T14:30:00Z"`. Kod pokazuje ją przez `DateFormat.Hm(context.jezykFormatow).format(DateTime.parse(tekst))`. Użytkownik w Warszawie widzi 14:30, a spotkanie zaczyna się o 15:30 jego czasu. Dlaczego i jak to naprawić? Czy ta sama poprawka pasuje do terminu zadania przysłanego jako `"2026-12-24T00:00:00Z"`?

<details>
<summary>Odpowiedź</summary>

`Z` na końcu oznacza UTC, więc `DateTime.parse` zwraca obiekt z `isUtc == true`, a `DateFormat` formatuje jego pola bez zamiany strefy. Poprawka: `DateFormat.Hm(context.jezykFormatow).format(DateTime.parse(tekst).toLocal())`. Do terminu zadania ta poprawka nie pasuje. Termin to dzień, a nie chwila: serwer zapisał go jako północ UTC tego dnia, a `toLocal()` w strefie na zachód od Greenwich (np. w Nowym Jorku, UTC−5) dałoby 23 grudnia, 19:00, czyli inny dzień. Termin formatuj bez `toLocal()`, a do porównań z „dziś” zamieniaj dzisiejszą datę na północ UTC, tak jak `_dzien` w `czas_wzgledny.dart`.

</details>

### Ćwiczenie 3: Tłumaczenia z regionem (Zadanie)

Napisz w `lib/m1_3/cwiczenie_tlumaczenia_z_regionem.dart` funkcję `tlumaczeniaZRegionem(Locale)`, która zwraca tłumaczenia z `localeName` zawierającym region (`en_GB`, `pl_PL`), oraz delegat, który pozwala użyć jej w `MaterialApp`. Wskazówka: konstruktory `AppLocalizationsEn` i `AppLocalizationsPl` przyjmują język jako opcjonalny argument.

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: lib/m1_3/cwiczenie_tlumaczenia_z_regionem.dart
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/app_localizations_en.dart';
import '../l10n/app_localizations_pl.dart';

/// Tłumaczenia języka [jezyk], których localeName zawiera region (en_GB),
/// więc daty i liczby z formatem w ARB są formatowane według regionu.
AppLocalizations tlumaczeniaZRegionem(Locale jezyk) =>
    switch (jezyk.languageCode) {
      'en' => AppLocalizationsEn(jezyk.toString()),
      'pl' => AppLocalizationsPl(jezyk.toString()),
      // Język bez wpisu: zwykłe tłumaczenia, bez regionu.
      _ => lookupAppLocalizations(jezyk),
    };

/// Delegat, który zastępuje wygenerowany AppLocalizations.delegate.
class TlumaczeniaZRegionemDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const TlumaczeniaZRegionemDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.delegate.isSupported(locale);

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(tlumaczeniaZRegionem(locale));

  @override
  bool shouldReload(TlumaczeniaZRegionemDelegate old) => false;
}

/// Lista dla MaterialApp.localizationsDelegates zamiast
/// AppLocalizations.localizationsDelegates.
const delegatyZRegionem = <LocalizationsDelegate<dynamic>>[
  TlumaczeniaZRegionemDelegate(),
  ...GlobalMaterialLocalizations.delegates,
];
```

Funkcja wybiera klasę po kodzie języka, tak jak `lookupAppLocalizations`, ale przekazuje do konstruktora pełny `Locale` jako napis. `localeName` przechodzi przez `Intl.canonicalizedLocale`, więc `en_GB` zostaje `en_GB`. Liczba mnoga dalej działa, bo `Intl.pluralLogic` dla `en_GB` cofa się do reguł `en`. Język, którego funkcja nie zna (np. arabski po module 1.5), trafia do zwykłego `lookupAppLocalizations`: to bezpieczne, ale trzeba pamiętać o dopisaniu nowego języka.

Delegat ma typ `LocalizationsDelegate<AppLocalizations>`, więc `AppLocalizations.of(context)` i `context.l10n` znajdują jego wynik bez zmian. `isSupported` deleguje do wygenerowanego delegatu, żeby lista obsługiwanych języków była jedna. Lista `delegatyZRegionem` zastępuje w `MaterialApp` `AppLocalizations.localizationsDelegates`: wygenerowanego delegatu w niej nie ma, bo dwa delegaty tego samego typu to dwa źródła tych samych tłumaczeń. Z `delegatyZRegionem` komunikat `arbOstatniaZmiana` daje dla Brytyjczyka „Last change: 24 Dec 2026 15:30”.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Uwagi |
|---|---|---|
| `context.l10n.localeName` | język wygenerowanej klasy | bez regionu: `en` dla `en_GB` |
| `context.jezykFormatow` | `Localizations.localeOf(context).toString()` | podawaj go `DateFormat` i `NumberFormat` |
| `app_en_GB.arb` z samym `@@locale` | klasa z `localeName` `en_GB` | tylko dla regionów z plikiem |
| `DateFormat.yMMMd` itd. | szkielet: pola, nie kolejność | kolejność i formy ustala język |
| `MMMMd` / `LLLL`, `yMMMM` | „24 grudnia” / „grudzień” | nie składaj dat z kawałków |
| `toBeginningOfSentenceCase(s, jezyk)` | wielka pierwsza litera | zna tureckie i → İ |
| `DateFormat.jm` / `Hm` | godzina według języka / zawsze 24 h | ignoruje ustawienie systemu |
| `TimeOfDay.format(context)` | godzina z ustawieniem 24 h systemu | macOS, Linux (GNOME); web zawsze `false` |
| `alwaysUse24HourFormatTestValue` | ustawienie 24 h w teście | `clearAlwaysUse24HourTestValue` |
| `DateTime.parse('…Z')` | `DateTime` w UTC | chwila: `toLocal()`; dzień: bez |
| `DateTime.utc(r, m, d)` | dzień kalendarzowy bez zmiany czasu | różnica zawsze w pełnych dobach |
| `TZ=Europe/Warsaw flutter test` | strefa procesu testów | sprawdza zachowanie przy zmianie czasu |
| czas względny | ARB `plural` + własna funkcja | `intl` go nie ma |
| `currency(name:)` / `simpleCurrency(name:)` | kod / symbol waluty | `name` zawsze, waluta to dane |
| `compact`, `compactLong` | 1,23 tys. / 1,23 tysiąca | `en` „K”, `en_GB` „k” |
| `compareTo` | kolejność kodów UTF-16 | Ł, Ś, Ż za Z; brak kolacji w Darcie i `intl` |
| `porownajPoPolsku` | polski alfabet | uproszczenie: litery obce przed „a” |
| `toUpperCase()` | bez języka | VM: `STRAßE`, web: `STRASSE` |
| `Intl.defaultLocale` | Flutter go nie ustawia | pierwsze formatowanie bez języka zapisuje `en_US` |
| `Intl.withLocale(j, f)` | język na czas wywołania | przez `Zone`, bez zmiany globalnej |

## Podsumowanie

1. Wygenerowana klasa tłumaczeń ma `localeName` bez regionu, bo powstaje z pliku ARB języka. Formatuj w kodzie z `Localizations.localeOf(context)` (`context.jezykFormatow`), a dla dat w zdaniach ARB dodaj plik regionu albo własny delegat.
2. Szkielety `DateFormat` opisują pola, a język ustala resztę. Po polsku szkielety z dniem dają dopełniacz miesiąca, bez dnia mianownik; nagłówki dostają wielką literę przez `toBeginningOfSentenceCase`.
3. `DateFormat.jm` stosuje zwyczaj języka, `TimeOfDay.format` dodatkowo ustawienie zegara 24-godzinnego z macOS lub GNOME. Na webie tego ustawienia nie ma.
4. `DateFormat` nie zmienia stref. Chwile z serwera zamieniaj przez `toLocal()`, dni zostaw w UTC, a dni kalendarzowe licz przez północ UTC, żeby zmiana czasu nie zjadła doby.
5. `intl` nie ma czasu względnego. Zdania „5 minut temu” pochodzą z ARB z liczbą mnogą, a próg wybiera mała, testowalna funkcja z parametrem „teraz”.
6. Waluta to dane: podawaj `name`. `currency` pokazuje kod, `simpleCurrency` symbol, a liczba miejsc po przecinku wynika z waluty.
7. Dart i `intl` nie sortują według alfabetu języka ani nie zamieniają liter z uwzględnieniem języka. Proste porównanie według polskiego alfabetu wystarcza dla polskich imion, a `toUpperCase` daje różne wyniki w maszynie wirtualnej i na webie.
8. Flutter nie ustawia `Intl.defaultLocale`, bo język nie musi być jeden w całym drzewie. Podawaj język jawnie, a w kodzie spoza widgetów używaj `Intl.withLocale`.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.2 ARB w praktyce](02-arb.md) · **Następny moduł:** [1.4 Przełączanie języka w trakcie działania](04-przelaczanie.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
