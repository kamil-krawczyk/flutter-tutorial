---
id: "0.1"
title: "Języki i motywy w pigułce"
difficulty: "beginner"
section: "00-start"
prerequisites:
  - "Motyw: kolory, style tekstu, jasny i ciemny"
  - "Języki od pierwszego dnia"
  - "Ustawienia: język i motyw jako providery"
---

# 0.1 Języki i motywy w pigułce

## Informacje o module

- **Poziom trudności:** beginner
- **Wymagania wstępne:** z [części 1](../../README.md#część-1-flutter-od-podstaw) moduły [Motyw: kolory, style tekstu, jasny i ciemny](../../01-podstawy/02-wyglad/01-motyw.md) i [Języki od pierwszego dnia](../../01-podstawy/02-wyglad/04-jezyki.md); z [części 2](../../README.md#część-2-stan-aplikacji-z-riverpodem) moduł [Ustawienia: język i motyw jako providery](../../02-riverpod/02-aplikacja/07-ustawienia.md)
- **Cele nauki:**
  1. Odróżniać internacjonalizację od lokalizacji i wiedzieć, która z nich jest pracą programisty
  2. Rozumieć budowę `Locale`: język, skrypt i region, oraz to, co każda z tych części zmienia w aplikacji
  3. Czytać komunikaty w formacie ICU MessageFormat i wiedzieć, dlaczego zdanie należy do tłumacza, a nie do kodu
  4. Prześledzić drogę tekstu od pliku ARB do ekranu: `gen-l10n`, `AppLocalizations`, wybór języka, `Localizations`
  5. Znać części motywu (`ThemeData`, `ColorScheme`, `TextTheme`, motywy komponentów) i wiedzieć, co z nimi zrobimy w dziale 2

---

Znasz już podstawy. Z części 1 umiesz dodać plik ARB, napisać polską liczbę mnogą i zbudować motyw z jednego koloru źródłowego. Z części 2 umiesz przełączać język i motyw w ustawieniach i zapamiętać wybór. To wystarcza dla aplikacji w dwóch językach i dwóch motywach, dopóki nic nie pójdzie nie tak. Ta część zaczyna się tam, gdzie tamte się kończą: dlaczego Brytyjczyk widzi daty w formacie amerykańskim, co się stanie po dodaniu arabskiego, jak sprawdzić, że żaden tekst nie wyjdzie poza przycisk, i jak pozwolić użytkownikowi wybrać kolor akcentu albo wczytać całą skórkę z pliku.

Takie braki rzadko wychodzą na komputerze autora, który ma system w jednym języku, jasny motyw i domyślny rozmiar tekstu. Zgłasza je dopiero ktoś z innymi ustawieniami, a wtedy poprawka potrafi oznaczać przegląd wszystkich ekranów: szukanie tekstów sklejanych z kawałków, odstępów liczonych od lewej strony i kolorów wpisanych prosto w widgety. Kosztuje to mniej, gdy od początku wiadomo, które decyzje należą do kodu, a które do plików tłumaczeń i motywu.

Ten moduł nie ma jeszcze projektu (utworzysz go w [module 0.2](02-projekt.md)). Porządkuje pojęcia, z których korzysta cała część, i pokazuje, które z nich pogłębimy w kolejnych modułach.

Mapa pojęć:

| Pojęcie | Jednym zdaniem | Gdzie dalej |
|---|---|---|
| internacjonalizacja (i18n) | przygotowanie kodu na wiele języków: żadnych tekstów ani formatów na sztywno | cała część |
| lokalizacja (l10n) | dostarczenie konkretnego języka: tłumaczenia, formaty, kierunek pisma | [1.2](../01-jezyki/02-arb.md), [1.7](../01-jezyki/07-proces.md) |
| `Locale` | identyfikator języka: kod języka, opcjonalnie skrypt i region | sekcja 2, [1.1](../01-jezyki/01-wybor-jezyka.md) |
| lista języków użytkownika | języki z systemu albo przeglądarki, w kolejności preferencji | [1.1](../01-jezyki/01-wybor-jezyka.md) |
| ICU MessageFormat | składnia komunikatów z liczbą mnogą i wariantami (`plural`, `select`) | sekcja 3, [1.2](../01-jezyki/02-arb.md) |
| `gen-l10n` | generator, który z plików ARB robi klasę Darta `AppLocalizations` | sekcja 4 |
| `Localizations` | widget, który trzyma wybrany język i wczytane tłumaczenia | sekcja 4, [1.4](../01-jezyki/04-przelaczanie.md) |
| `ThemeData` | cały motyw: paleta, style tekstu, wygląd komponentów | sekcja 5, [2.1](../02-motywy/01-anatomia.md) |
| `ThemeExtension` | własne wartości w motywie, np. kolory statusów | [2.2](../02-motywy/02-tokeny.md) |

## 1. Internacjonalizacja a lokalizacja

Te dwa słowa często występują razem i bywają mylone, a oznaczają dwie różne prace wykonywane przez różne osoby.

**Internacjonalizacja** (w skrócie **i18n**, bo między „i” a „n” jest 18 liter angielskiego *internationalization*) to przygotowanie aplikacji na dowolny język, zanim jeszcze wiadomo, jakie to będą języki. To praca programisty. Zinternacjonalizowana aplikacja nie ma w kodzie ani jednego tekstu dla użytkownika, nie formatuje dat i kwot ręcznie, nie skleja zdań z kawałków i nie zakłada, że tekst biegnie od lewej do prawej. Wszystko, co zależy od języka, pobiera z jednego miejsca.

**Lokalizacja** (**l10n**, od *localization*) to dostarczenie konkretnego języka: przetłumaczone teksty, formy liczby mnogiej, formaty dat, liczb i walut, kierunek pisma. To w dużej części praca tłumacza. Dobrze zinternacjonalizowana aplikacja daje się zlokalizować bez zmiany kodu: dodajesz plik `app_de.arb` i aplikacja mówi po niemiecku.

Ten podział wyjaśnia, dlaczego od pierwszego przykładu w tym tutorialu obowiązuje zasada „żadnych tekstów na sztywno”. Każdy `Text('Zapisz')` to miejsce, którego tłumacz nie zobaczy, a każde `'$n zadań'` to błąd w każdym języku z inną liczbą mnogą. Internacjonalizacji nie da się dołożyć na końcu bez przeglądania całego kodu. Lokalizację można dokładać przez całe życie aplikacji.

To samo dotyczy wyglądu. Kolor wpisany w widgecie (`Colors.blue`) jest dla motywu tym, czym tekst na sztywno dla tłumaczeń: miejscem, którego nie zmieni ani ciemny motyw, ani kolor akcentu wybrany przez użytkownika, ani skórka z pliku. Dlatego ta część łączy oba tematy. W obu chodzi o to samo: kod opisuje **rolę** („tytuł ekranu”, „tło przycisku głównego”), a konkretną wartość dostarcza coś z zewnątrz, zależnie od języka albo motywu.

## 2. `Locale`: język, skrypt, region

Flutter opisuje język obiektem `Locale` z biblioteki `dart:ui`. Według dokumentacji klasy to identyfikator języka Unicode (Unicode Language Identifier, standard UTS #35), czyli do trzech części:

| Część | Pole | Przykłady | Co zmienia |
|---|---|---|---|
| język | `languageCode` | `pl`, `en`, `ar`, `zh` | które tłumaczenia, liczba mnoga, kierunek pisma |
| skrypt (pismo) | `scriptCode` | `Latn`, `Cyrl`, `Hans`, `Hant` | którym alfabetem pisać ten sam język |
| region | `countryCode` | `PL`, `GB`, `US`, `TW` | formaty dat, liczb i waluty, pierwszy dzień tygodnia |

Język jest obowiązkowy, pozostałe części są opcjonalne. Krótszy konstruktor przyjmuje język i region, a pełny `Locale.fromSubtags` wszystkie trzy:

```dart nocheck
    const plPl = Locale('pl', 'PL');
    expect(plPl.toString(), 'pl_PL');
    expect(plPl.toLanguageTag(), 'pl-PL');
    expect(plPl == const Locale('pl'), isFalse);
```

`toString()` łączy części podkreśleniem i tak zapisuje języki Flutter (i nazwy plików ARB: `app_pl.arb`, `app_en_GB.arb`). `toLanguageTag()` daje znacznik BCP 47 z łącznikiem, którego używają przeglądarki i standardy sieciowe. Ostatnia linia jest ważna dla modułu 1.1: `pl` i `pl_PL` to dwa **różne** obiekty, więc dopasowanie języka użytkownika do języków aplikacji musi umieć zejść z regionu na sam język.

Kiedy potrzebny jest skrypt? Gdy ten sam język pisze się różnymi alfabetami. Chiński na Tajwanie i w Hongkongu używa pisma tradycyjnego (`Hant`), w Chinach kontynentalnych uproszczonego (`Hans`). Serbski pisze się cyrylicą i łacinką. Dla polskiego i angielskiego skryptu się nie podaje.

```dart nocheck
    const tajwan = Locale.fromSubtags(
      languageCode: 'zh',
      scriptCode: 'Hant',
      countryCode: 'TW',
    );
    expect(tajwan.toString(), 'zh_Hant_TW');
    expect(tajwan.toLanguageTag(), 'zh-Hant-TW');
```

Łatwo się potknąć o dwie rzeczy. Po pierwsze, `Locale` zamienia przestarzałe kody na aktualne według rejestru IANA: `Locale('iw')` ma `languageCode` równe `he` (hebrajski), a region `BU` (Birma) zamienia się w `MM`. Po drugie, konstruktor niczego nie sprawdza. `Locale('en_GB')` to poprawny obiekt Darta, tylko jego kod języka to `en_GB`, a nie `en` z regionem `GB`. W [module 1.1](../01-jezyki/01-wybor-jezyka.md) zobaczysz, że taki błąd po cichu daje język zapasowy.

Te przykłady możesz uruchomić jako test w projekcie, który utworzysz w module 0.2.

## 3. ICU MessageFormat: zdanie należy do tłumacza

Tekst z liczbą nie jest jednym tekstem. „1 zdarzenie”, „2 zdarzenia”, „5 zdarzeń”, „22 zdarzenia”: po polsku forma zależy od końcówki liczby, po angielsku tylko od tego, czy liczba to jeden. Arabski ma sześć form, japoński jedną. Programista nie może tego obsłużyć `if`-em, bo nie zna reguł każdego języka, a tłumacz nie może poprawić `if`-a w kodzie.

**ICU MessageFormat** rozwiązuje to tak, że cała logika wariantów siedzi w samym tekście komunikatu. Nazwa pochodzi od biblioteki ICU (International Components for Unicode), która ten format spopularyzowała. Pliki ARB używają jego składni:

```json
"pigulkaZdarzenia": "{liczba, plural, =0{Brak zdarzeń} one{Jedno zdarzenie} few{{liczba} zdarzenia} many{{liczba} zdarzeń} other{{liczba} zdarzenia}}"
```

Kod wywołuje tylko `l10n.pigulkaZdarzenia(5)`. Które formy istnieją i jak brzmią, decyduje tłumacz w pliku swojego języka. Angielska wersja tego samego klucza ma tylko `=0`, `one` i `other`, a kod się nie zmienia. Kategorie `one`, `few`, `many`, `other` to nazwy z reguł liczby mnogiej CLDR (bazy danych językowych Unicode), a nie liczby: po polsku `few` obejmuje 2–4, 22–24, 32–34 i tak dalej, a `other` ułamki („1,5 zdarzenia”).

Dla tego komunikatu generator tworzy metodę, która deleguje wybór formy do pakietu `intl` (`Intl.pluralLogic` z językiem tłumaczenia) i formatuje liczbę według języka. Wywołana z polskim tłumaczeniem daje kolejno dla 0, 1, 2, 5, 12, 22, 1,5 i 1234:

```console
Brak zdarzeń, Jedno zdarzenie, 2 zdarzenia, 5 zdarzeń, 12 zdarzeń, 22 zdarzenia, 1,5 zdarzenia, 1 234 zdarzenia
```

W ostatniej liczbie separator tysięcy to twarda spacja (U+00A0), bo tak każe polski format liczb (w kluczu jest `"format": "decimalPattern"`, o formatach parametrów będzie moduł 1.2).

Poza `plural` ICU ma `select`, czyli wybór wariantu według wartości tekstowej. Po polsku przydaje się do rodzaju gramatycznego: „Ala dodała”, „Olek dodał”. Oba mechanizmy można zagnieżdżać. Wszystko to, razem z pułapkami generatora, jest tematem [modułu 1.2](../01-jezyki/02-arb.md). Na razie zapamiętaj zasadę z części 1: **jeden klucz to jedno pełne zdanie**, a liczby, imiona i daty są jego parametrami.

## 4. Droga tekstu: od pliku ARB do ekranu

Gdy w `build` piszesz `context.l10n.tytulAplikacji`, tekst przechodzi dwa etapy. Pierwszy dzieje się podczas budowania aplikacji, drugi podczas jej działania:

```mermaid
flowchart LR
    subgraph budowanie["Podczas budowania"]
        arb["app_pl.arb (szablon)<br/>app_en.arb"] --> gen["gen-l10n"]
        yaml["l10n.yaml"] --> gen
        gen --> klasy["AppLocalizations<br/>AppLocalizationsPl<br/>AppLocalizationsEn"]
    end
    subgraph dzialanie["Podczas działania"]
        platforma["języki systemu<br/>lub przeglądarki"] --> wybor["MaterialApp:<br/>wybór języka"]
        wybor --> loc["Localizations:<br/>delegaty wczytują tłumaczenia"]
        loc --> ekran["context.l10n.klucz<br/>w build()"]
    end
    klasy --> wybor
```

**Podczas budowania** narzędzie `gen-l10n` czyta `l10n.yaml` i pliki ARB i zapisuje zwykły kod Darta. Klasa abstrakcyjna `AppLocalizations` ma getter albo metodę na każdy klucz szablonu, a każdy język dostaje podklasę z tekstami wpisanymi jako stałe:

```dart nocheck
class AppLocalizationsPl extends AppLocalizations {
  AppLocalizationsPl([String locale = 'pl']) : super(locale);

  @override
  String get tytulAplikacji => 'Języki i motywy';
```

Tłumaczenia są więc kodem skompilowanym razem z aplikacją, a nie plikiem JSON wczytywanym w czasie działania. Literówka w nazwie klucza to błąd kompilacji, a brak tłumaczenia jest wykrywany przy generowaniu. Ceną jest to, że nowy tekst wymaga nowego wydania aplikacji. Jak to obejść, gdy to za mało, pokaże [moduł 1.8](../01-jezyki/08-z-serwera.md).

**Podczas działania** `MaterialApp` dostaje dwie listy z wygenerowanej klasy: `supportedLocales` (jakie języki zna aplikacja) i `localizationsDelegates` (kto umie wczytać tłumaczenia). Porównuje języki aplikacji z listą języków użytkownika, którą podaje system albo przeglądarka, i wybiera jeden. Jak dokładnie, to temat [modułu 1.1](../01-jezyki/01-wybor-jezyka.md). Wybrany język trafia do widgetu `Localizations`, który prosi każdego delegata o tłumaczenia. Delegat wygenerowany przez `gen-l10n` nie musi niczego wczytywać, tylko tworzy obiekt właściwej podklasy, dlatego zwraca `SynchronousFuture`:

```dart nocheck
  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }
```

Pozostałe delegaty, `GlobalMaterialLocalizations.delegates` z pakietu `material_ui`, dostarczają teksty samych komponentów (podpowiedź „Wstecz”, nazwy miesięcy w kalendarzu) i formaty dat dla Materiala. `Localizations` udostępnia wynik poddrzewu tak samo jak `Theme`: przez `InheritedWidget`. Wygenerowane `of` to tylko wyszukanie w drzewie:

```dart nocheck
  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }
```

Skrót `context.l10n` ze szkieletu woła właśnie tę metodę. Ponieważ to wyszukanie w drzewie, widget, który go użył, przebuduje się sam, gdy zmieni się język. Na tym opiera się przełączanie języka w locie z części 2. `Localizations` robi jeszcze jedną rzecz, ważną w [module 1.5](../01-jezyki/05-rtl.md): owija swoje poddrzewo w `Directionality` z kierunkiem pisma wybranego języka (`flutter/lib/src/widgets/localizations.dart`). Dla arabskiego cały układ ekranu odwróci się bez ani jednej zmiany w kodzie ekranów, o ile ekrany używają kierunków logicznych („początek” i „koniec” zamiast „lewo” i „prawo”).

## 5. Motyw w pigułce

Motywy działają na tej samej zasadzie co tłumaczenia: dane w drzewie, sięgasz po nie przez `of(context)`, a widgety przebudowują się, gdy dane się zmienią. Szczegółowo opisał to [moduł 2.1 części 1](../../01-podstawy/02-wyglad/01-motyw.md). Tutaj tylko mapa:

- **`ThemeData`** to cały motyw. `MaterialApp` dostaje dwa (`theme` i `darkTheme`) i wybiera jeden według `themeMode`.
- **`ColorScheme`** to paleta ról: `primary` i `onPrimary`, `surface` i `onSurface`, `error`, `outline` i kilkadziesiąt innych. `ColorScheme.fromSeed` wylicza ją z jednego koloru źródłowego tak, żeby każda para „tło + treść” była czytelna.
- **`TextTheme`** to skala typograficzna Material 3: od `displayLarge` do `labelSmall`, z kolorem dobranym do palety.
- **Motywy komponentów** (`filledButtonTheme`, `cardTheme`, `appBarTheme`, …) zmieniają domyślny wygląd wszystkich przycisków, kart czy pasków naraz.
- **`Theme.of(context)`** zwraca najbliższe `ThemeData`. Widget `Theme(data: …)` niżej w drzewie podmienia motyw dla fragmentu ekranu.

Komponenty Material nie mają kolorów wpisanych na sztywno. `FilledButton` bierze tło z `colorScheme.primary`, a tekst z `onPrimary`, chyba że motyw komponentu albo parametr `style` mówi inaczej. Dlatego zmiana palety zmienia całą aplikację.

Czego w tym brakuje? Paleta Material ma role ogólne, a aplikacja ma własne potrzeby: kolor „sukces” i „ostrzeżenie” dla statusów zadań, wspólne odstępy i promienie. Wpisane w widgetach byłyby kolorami na sztywno. Dział 2 to uzupełnia:

| Moduł | Co dodaje do motywu |
|---|---|
| [2.1 Anatomia motywu](../02-motywy/01-anatomia.md) | role palety w szczegółach, warianty algorytmu `fromSeed` i kontrast, skąd komponenty biorą domyślne kolory |
| [2.2 Tokeny projektowe](../02-motywy/02-tokeny.md) | własne wartości w motywie przez `ThemeExtension`: kolory statusów, odstępy, promienie |
| [2.3 Animacja zmiany motywu](../02-motywy/03-animacja.md) | płynne przejście między motywami, także dla własnych tokenów |
| [2.4 Kolor akcentu wybierany przez użytkownika](../02-motywy/04-akcent.md) | kolor wybierany przez użytkownika i paleta wyliczana w locie |
| [2.5 Skórki z pliku](../02-motywy/05-skorki.md) | cały motyw wczytany z pliku JSON, z walidacją czytelności |
| [2.6 Dostępność wyglądu](../02-motywy/06-dostepnosc.md) | gęstość, wysoki kontrast, powiększony tekst |
| [2.7 Testy golden](../02-motywy/07-golden.md) | zrzuty ekranów porównywane w testach dla każdej kombinacji języka i motywu |

## 6. Plan tej części

Ta część ma cztery działy. Dział 0 to ten przegląd i projekt. Dział 1 (moduły 1.1–1.8) zajmuje się językami: wyborem języka, plikami ARB, formatami, przełączaniem, pismem od prawej do lewej, specyfiką webu, procesem tłumaczeń i tłumaczeniami pobieranymi z serwera. Dział 2 (2.1–2.7) to motywy z tabeli powyżej. Dział 3 łączy wszystko w ekranie ustawień klienta tablicy zadań z części 2: polski, angielski i arabski, tryb jasny i ciemny, akcent, skórki i testy golden.

Przykłady działają na macOS, Linuksie i w przeglądarce. Tam, gdzie platformy się różnią (skąd biorą listę języków, czy zgłaszają wysoki kontrast), moduły podają, co robi kod silnika Fluttera na każdej z nich.

## Ćwiczenia

### Ćwiczenie 1: i18n czy l10n? (Dopasuj)

Do której pracy należy każde zadanie: internacjonalizacji czy lokalizacji?

1. Zamiana `Text('Zapisz')` na `Text(context.l10n.zapisz)`.
2. Dopisanie form `few` i `many` w `app_pl.arb`.
3. Zamiana `EdgeInsets.only(left: 16)` na `EdgeInsetsDirectional.only(start: 16)`.
4. Dodanie pliku `app_de.arb`.
5. Zamiana `'${data.day}.${data.month}.${data.year}'` na formatowanie przez `DateFormat` z językiem aplikacji.

<details>
<summary>Odpowiedź</summary>

Internacjonalizacja: 1, 3 i 5. Każda z tych zmian usuwa z kodu założenie o konkretnym języku (tekst, kierunek pisma, format daty) i nie wymaga wiedzy o żadnym języku. Lokalizacja: 2 i 4. To dostarczenie treści dla konkretnego języka, bez zmiany kodu Darta.

</details>

### Ćwiczenie 2: Który `Locale`? (Pytanie)

Zapisz jako `Locale` w Darcie: (a) polski, (b) angielski brytyjski, (c) serbski pisany łacinką, (d) chiński tradycyjny używany w Hongkongu. Co zwróci `toLanguageTag()` dla (d)? Czym różni się `Locale('PL')` od `Locale('pl')`?

<details>
<summary>Odpowiedź</summary>

(a) `Locale('pl')`, (b) `Locale('en', 'GB')`, (c) `Locale.fromSubtags(languageCode: 'sr', scriptCode: 'Latn')`, (d) `Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant', countryCode: 'HK')`, a jego `toLanguageTag()` to `zh-Hant-HK`. Części `Locale` rozróżniają wielkość liter (dokumentacja klasy: „The subtag values are _case sensitive_”), więc `Locale('PL')` jest innym obiektem niż `Locale('pl')` i nie pasuje do pliku `app_pl.arb`. Konstruktor nie zgłosi błędu, bo poprawności nie sprawdza.

</details>

### Ćwiczenie 3: Gdzie zmienić? (Pytanie)

Klient prosi o trzy zmiany: (a) w angielskiej wersji „Delete” ma się zmienić na „Remove”, (b) wszystkie karty w aplikacji mają mieć ramkę zamiast cienia, (c) tekst „Usunięto 3 zadania” ma po polsku poprawnie odmieniać liczbę. W którym pliku lub miejscu wprowadzisz każdą z nich, jeśli aplikacja trzyma się zasad z tego modułu?

<details>
<summary>Odpowiedź</summary>

(a) Tylko w `app_en.arb`, przy kluczu tego tekstu. Kod i inne języki zostają bez zmian. (b) W motywie, w `cardTheme` (`ThemeData`), a nie w każdym widgecie `Card`. (c) W `app_pl.arb`: komunikat dostaje `plural` z formami `one`, `few`, `many` i `other`. Jeśli kod skleja ten tekst z kawałków (`'Usunięto $n ${l10n.zadania}'`), trzeba najpierw zmienić kod na jeden klucz z parametrem, czyli poprawić internacjonalizację.

</details>

## Ściągawka

| Pojęcie / API | Co to jest | Uwagi |
|---|---|---|
| i18n | przygotowanie kodu na wiele języków | praca programisty, raz |
| l10n | dostarczenie konkretnego języka | praca tłumacza, przez całe życie aplikacji |
| `Locale('pl', 'PL')` | język i region | `toString()` → `pl_PL`, `toLanguageTag()` → `pl-PL` |
| `Locale.fromSubtags(…)` | język, skrypt, region | `zh_Hant_TW`; skrypt to 4 litery |
| `{n, plural, one{…} few{…} many{…} other{…}}` | liczba mnoga ICU | kategorie CLDR, `other` obowiązkowe |
| `{x, select, a{…} other{…}}` | wariant według wartości | np. rodzaj gramatyczny |
| `gen-l10n` | ARB → klasa `AppLocalizations` | podczas budowania; tłumaczenia to kod |
| `supportedLocales` | języki aplikacji | porównywane z listą języków użytkownika |
| `localizationsDelegates` | kto wczytuje tłumaczenia | twoje + `GlobalMaterialLocalizations` |
| `Localizations` | wybrany język i tłumaczenia w drzewie | dodaje też `Directionality` |
| `ThemeData` | cały motyw | `theme`, `darkTheme`, `themeMode` w `MaterialApp` |
| `ColorScheme`, `TextTheme` | role kolorów, skala typograficzna | z nich biorą wartości komponenty |
| `Theme.of(context)` | najbliższy motyw | przebudowuje przy zmianie |

## Podsumowanie

1. Internacjonalizacja to przygotowanie kodu (żadnych tekstów, formatów i kierunków na sztywno), lokalizacja to dostarczenie języka (tłumaczenia, formy, formaty). Tę samą zasadę stosujemy do wyglądu: kod mówi o rolach, wartości dostarcza motyw.
2. `Locale` ma język, opcjonalny skrypt i opcjonalny region. `pl` i `pl_PL` to różne obiekty. Konstruktor nie sprawdza poprawności, a przestarzałe kody zamienia na aktualne.
3. ICU MessageFormat trzyma warianty (`plural`, `select`) w samym komunikacie, więc formy liczby mnogiej każdego języka ustala tłumacz, a kod przekazuje tylko parametry.
4. Tekst przechodzi dwa etapy: `gen-l10n` podczas budowania zamienia ARB na kod Darta, a podczas działania `MaterialApp` wybiera język, `Localizations` wczytuje tłumaczenia przez delegaty i udostępnia je w drzewie.
5. Motyw działa tak samo: `ThemeData` w drzewie, `Theme.of(context)`, komponenty biorą wartości z ról palety. Dział 2 dokłada własne tokeny, animację, akcent, skórki, dostępność i testy golden.

<!-- nawigacja -->

---

**Poprzednia część:** [2. Stan aplikacji z Riverpodem](../../02-riverpod/04-projekt/01-klient-tablicy.md) · **Następny moduł:** [0.2 Projekt `jezyki_i_motywy`](02-projekt.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
