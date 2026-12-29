---
id: "1.6"
title: "Języki na webie"
difficulty: "intermediate"
section: "01-jezyki"
prerequisites:
  - "Arabski: pismo od prawej do lewej"
---

# 1.6 Języki na webie

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Arabski: pismo od prawej do lewej](05-rtl.md), [Przełączanie języka w trakcie działania](04-przelaczanie.md); z części 1 moduł [Nawigacja z adresami: go_router](../../01-podstawy/04-nawigacja/02-go-router.md); z części 2 router w providerze z modułu [Sesja: trwałe tokeny, wygasanie i router](../../02-riverpod/02-aplikacja/03-sesja.md)
- **Cele nauki:**
  1. Wiedzieć, jak Flutter mówi przeglądarce i czytnikowi ekranu, w jakim języku jest strona, i nie psuć tego podglądem w innym języku
  2. Ustawiać tytuł karty przeglądarki w języku strony z jednego miejsca w kodzie
  3. Trzymać język w adresie strony (`/pl/dziennik`) z `go_router`: przekierowania, przełączanie, region z przeglądarki
  4. Ocenić opcję `use-deferred-loading` na liczbach z prawdziwego buildu: pliki, rozmiary, pierwsza klatka, Wasm
  5. Uruchomić aplikację bez dostępu do serwerów Google: CanvasKit i czcionki dla arabskiego z własnego serwera

---

W przeglądarce język to nie tylko sprawa aplikacji. Przeglądarka zgłasza listę języków użytkownika (to znasz z [modułu 1.1](01-wybor-jezyka.md#1-skąd-aplikacja-zna-języki-użytkownika)), a sama chce wiedzieć, w jakim języku jest strona: od tego zależy głos czytnika ekranu i propozycja tłumaczenia strony. Użytkownik kopiuje adres i wysyła go koledze, więc adres powinien nieść język. Karta przeglądarki ma tytuł, który widać na liście kart i w historii. A cała aplikacja Fluttera to w przeglądarce kilka megabajtów kodu i silnik graficzny pobierany domyślnie z serwerów Google, co ma znaczenie dla każdego, kto pyta „czy da się ładować tylko jeden język?” albo „czy to zadziała w sieci firmowej bez internetu?”.

W tym module zbudujesz aplikację, której język wynika z adresu: `/en` to strona startowa po angielsku, `/ar/dziennik` to dziennik z modułu 1.2 po arabsku. Po drodze naprawisz atrybut `lang` strony, który psuje podgląd innych języków z modułu 1.4, i ustawisz tytuł karty. Potem, na kopii projektu, zmierzysz w prawdziwym buildzie, co daje odroczone ładowanie tłumaczeń, i uruchomisz aplikację z zablokowanym dostępem do internetu.

## 1. Język strony: atrybut `lang`

Strona HTML ogłasza swój język atrybutem `lang` elementu `<html>`, np. `<html lang="pl">`. Korzysta z niego kilka programów, których aplikacja nie widzi: czytnik ekranu wybiera według niego głos i zasady wymowy, przeglądarka decyduje, czy zaproponować tłumaczenie strony, a sprawdzanie pisowni w polach tekstowych wybiera słownik. Flutter rysuje interfejs na płótnie, ale ten atrybut nadal ma znaczenie, bo czytnik ekranu czyta drzewo semantyki, które silnik webowy buduje z elementów HTML.

### Jak to działa: kto ustawia `lang`

Szablon `flutter create` ma w `web/index.html` element `<html>` bez atrybutu `lang`. Ustawia go dopiero Flutter, po starcie silnika. Drogę widać w źródłach:

1. Widget `Localizations` po wczytaniu języka zapisuje go w swoim stanie. Setter `locale` w `_LocalizationsState` (`flutter/lib/src/widgets/localizations.dart`) zgłasza go silnikowi: `WidgetsBinding.instance.platformDispatcher.setApplicationLocale(locale!)`.
2. Silnik webowy (`lib/web_ui/lib/src/engine/platform_dispatcher.dart`) przekazuje język każdemu widokowi, a widok strategii osadzenia.
3. Gdy aplikacja zajmuje całą stronę, `FullPageEmbeddingStrategy.setLocale` wykonuje `domDocument.documentElement!.setAttribute('lang', locale.toLanguageTag())`. Gdy jest osadzona w elemencie innej strony, `CustomElementEmbeddingStrategy` ustawia `lang` na tym elemencie, a nie na `<html>`.

Atrybut dostaje znacznik BCP 47 z `toLanguageTag()`, czyli razem z regionem: w Chrome z listą `en-GB, en-US, en` aplikacja z tego modułu ma `<html lang="en-GB">`.

> **Na desktopie:** `setApplicationLocale` w silniku obsługują tylko embeddery Androida i iOS (`shell/platform/android`, `shell/platform/darwin/ios`) oraz silnik webowy. Embeddery macOS i Linuksa tego wywołania nie implementują, więc na desktopie nic się nie dzieje i nie ma czego psuć.

### Semantyka fragmentu w innym języku

Każdy widget `Localizations` owija swoje poddrzewo w `Semantics` (metoda `build` w `localizations.dart`). Ten z `MaterialApp` ma `isApplicationLevel: true` i nie podaje języka. Każdy inny, w tym ten z `Localizations.override`, podaje `localeForSubtree: widget.locale` i `container: true`, czyli tworzy osobny węzeł semantyki ze swoim językiem. Silnik webowy przenosi ten język do drzewa semantyki: element semantyki, którego język różni się od języka rodzica, dostaje własny atrybut `lang` (`_updateLocale` w `lib/web_ui/lib/src/engine/semantics/semantics.dart`).

Tego właśnie potrzebuje czytnik ekranu: strona jest po angielsku, ale zdanie w podglądzie arabskim przeczyta arabskim głosem. W Chrome, po włączeniu dostępności, element semantyki arabskiego podglądu z sekcji 3 ma `lang="ar"`, a polskiego `lang="pl"`. To samo da się sprawdzić testem widgetu, bez przeglądarki: `getSemanticsData().locale` tekstu w podglądzie to `en`, a tekstu poza nim `null`.

### Pułapka z `Localizations.override`

[Moduł 1.4](04-przelaczanie.md#ekran) pokazał, że setter z punktu 1 wywołuje **każdy** widget `Localizations`, także ten z podglądu. Wygrywa język wczytany jako ostatni. W przykładzie z modułu 1.4 zbudowanym na web z `JEZYK=pl` strona ma po starcie `lang="en"`, bo angielski podgląd wczytał się po polskiej aplikacji. Autorzy Fluttera o tym wiedzą: w metodzie `build` widgetu `Localizations` stoi komentarz `TODO(chunhtai): notify engine about application locale if this is application level locale.`

Dopóki to się nie zmieni, możesz naprawić to sam. Pomysł: zaraz po tym, jak `Localizations` podglądu zgłosi swój język, zgłoś silnikowi ponownie język strony. Kolejność jest po naszej stronie: `Localizations` wczytuje język w `initState`, czyli zanim zbuduje dzieci, więc widget wstawiony **pod** nim zawsze wykona się później. Ten widget musi zareagować w trzech chwilach:

- **pierwsze wczytanie podglądu:** `didChangeDependencies` wykonuje się po `initState`,
- **zmiana języka strony albo podglądu:** rodzic buduje widget na nowo, więc wykonuje się `didUpdateWidget`,
- **asynchroniczne wczytanie podglądu** (delegat z sekcji 4): `Localizations` podglądu woła `setState` dopiero po wczytaniu, a jego dziecko nie jest wtedy budowane od nowa. Dlatego widget zależy od `Localizations.localeOf(context)`: nowy język podglądu powiadamia go przez `didChangeDependencies`.

Utwórz `lib/m1_6/podglad_jezyka.dart`:

```dart
// plik: lib/m1_6/podglad_jezyka.dart
import 'package:material_ui/material_ui.dart';

/// Fragment ekranu w innym języku, jak Localizations.override, ale bez
/// zmiany języka całej strony (atrybutu `lang` elementu `<html>` na webie).
class PodgladJezyka extends StatelessWidget {
  const PodgladJezyka({super.key, required this.jezyk, required this.child});

  final Locale jezyk;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      locale: jezyk,
      child: _JezykStrony(
        jezykStrony: Localizations.localeOf(context),
        child: child,
      ),
    );
  }
}

/// Zgłasza silnikowi język strony po każdym wczytaniu podglądu, bo
/// Localizations podglądu zgłosił przed chwilą swój.
class _JezykStrony extends StatefulWidget {
  const _JezykStrony({required this.jezykStrony, required this.child});

  final Locale jezykStrony;
  final Widget child;

  @override
  State<_JezykStrony> createState() => _JezykStronyState();
}

class _JezykStronyState extends State<_JezykStrony> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Zależność od Localizations podglądu: wywołanie po każdym wczytaniu.
    Localizations.localeOf(context);
    _zglos();
  }

  @override
  void didUpdateWidget(_JezykStrony stary) {
    super.didUpdateWidget(stary);
    _zglos();
  }

  void _zglos() {
    WidgetsBinding.instance.platformDispatcher.setApplicationLocale(
      widget.jezykStrony,
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
```

`PodgladJezyka` używasz tak samo jak `Localizations.override`, tylko bez `context`. Język strony pobiera z `Localizations.localeOf(context)` przed wejściem w podgląd, czyli z poziomu, na którym widget stoi.

Po zbudowaniu aplikacji z sekcji 3 i otwarciu jej w Chrome odczyt `document.documentElement.lang` daje `en-GB`, choć po aplikacji wczytały się jeszcze podglądy arabski i polski. Na desktopie ten widget nie zmienia nic, bo `setApplicationLocale` nic tam nie robi.

## 2. Tytuł karty

Tytuł karty pokazuje przeglądarka na liście kart, w historii i w zakładkach. W ramie przykładów ustawia go `onGenerateTitle` (moduł [0.2](../00-start/02-projekt.md#6-uruchamianie)). Działa tu ten sam wzór „ostatni wygrywa” co przy `lang`.

`WidgetsApp` zamienia `onGenerateTitle` na widget `Title` wewnątrz `Builder`, a całość wstawia jako dziecko `Localizations` (`app.dart`; komentarz przy `Builder` mówi, że daje on kontekst poniżej `Localizations`). Dzięki temu funkcja ma dostęp do `context.l10n` i wykonuje się ponownie po każdej zmianie języka. `Title` w `initState` i w `didUpdateWidget`, gdy tytuł się zmienił, woła `SystemChrome.setApplicationSwitcherDescription`, a silnik webowy obsługuje ten komunikat jedną linią: `domDocument.title = label` (`platform_dispatcher.dart`). Gdy aplikacja webowa nie ma `onGenerateTitle`, a `title` jest `null`, `WidgetsApp` nie tworzy widgetu `Title` wcale i zostaje `<title>` z `web/index.html`, w tym projekcie `jezyki_i_motywy`. Ten tytuł widać też, zanim silnik wystartuje. Uwaga na wartości domyślne: `null` to domyślny `title` w `MaterialApp.router`, ale zwykły `MaterialApp` ma domyślnie `title: ''`. Bez `onGenerateTitle` tworzy więc `Title` z pustym tekstem i karta traci tytuł z `index.html`.

Kusi, żeby każda strona ustawiała własny tytuł przez owinięcie w `Title(title: …)`. Ten widget nie wie jednak nic o nawigacji. Ustawia tytuł, gdy powstaje, i nie przywraca poprzedniego, gdy znika. Test otwiera stronę z `Title(title: 'Szczegóły')`, wraca z niej i sprawdza, co aplikacja wysłała do platformy:

```dart nocheck
    expect(find.text('start'), findsOneWidget);
    expect(tytuly, ['Aplikacja', 'Szczegóły']);
```

Po powrocie karta nadal nazywa się „Szczegóły”, bo strona pod spodem nie wysłała niczego od nowa. Wniosek: tytuł karty licz w jednym miejscu, z bieżącej trasy i bieżącego języka. Takim miejscem jest `onGenerateTitle`, o ile `MaterialApp` buduje się ponownie po każdej nawigacji. Tak zrobi aplikacja z następnej sekcji.

## 3. Język w adresie

W module 1.4 wybór języka leżał w `shared_preferences`. Na webie jest drugie naturalne miejsce: adres strony. Adres `/en/dziennik` niesie język razem z linkiem, przetrwa odświeżenie strony bez żadnego magazynu, a dwie karty mogą pokazywać tę samą aplikację w dwóch językach. Płaci się za to tym, że każdy adres w aplikacji musi zaczynać się od języka, a router musi umieć naprawić adres, który go nie ma albo ma zły.

Router znasz z [modułu 4.2 części 1](../../01-podstawy/04-nawigacja/02-go-router.md), a router w providerze z [modułu 2.3 części 2](../../02-riverpod/02-aplikacja/03-sesja.md). Dodaj pakiet:

```console
$ flutter pub add go_router
Resolving dependencies...
Downloading packages...
+ go_router 18.2.1
…
Changed 1 dependency!
```

```diff
   flutter:
     sdk: flutter
   flutter_riverpod: ^3.5.0
+  go_router: ^18.2.1
   intl: ^0.20.3
   material_ui: ^1.1.0
   riverpod_annotation: ^4.0.8
```

### Zasady adresów

Zanim powstanie router, ustal, co ma się dziać z każdym rodzajem adresu. Adres bez języka dostaje pierwszy znany aplikacji język z listy `navigator.languages`, wybrany tak samo jak w ramie przykładów (`wybierzJezyk`, a gdy ten nic nie znajdzie, `basicLocaleListResolution`, czyli język zapasowy `en`). W tabeli przeglądarka ma listę `pl-PL, en-US`:

| Adres | Wynik | Dlaczego |
|---|---|---|
| `/en/dziennik` | bez zmian, angielski | pierwszy segment to znany kod języka |
| `/` | `/pl` | brak języka: język przeglądarki |
| `/dziennik` | `/pl/dziennik` | stary adres bez języka: język dopisany na początku |
| `/en-GB/dziennik` | `/en/dziennik` | znacznik z regionem: w adresie tylko kod języka |
| `/de/dziennik` | `/pl/dziennik` | język, którego aplikacja nie zna: język przeglądarki |
| `/en/nie-ma` | strona „Page not found” | język jest, ale nie ma takiej strony |

W adresie stoi sam kod języka, bez regionu. Region pochodzi z przeglądarki, tak jak w `jezykAplikacji` z [modułu 1.4](04-przelaczanie.md#wybrany-język-z-regionem-systemu): angielski w przeglądarce z `en-GB` daje `Localizations.localeOf` równe `en-GB` i brytyjskie daty. Dzięki temu link `/en/dziennik` wysłany z Londynu do Nowego Jorku pokaże każdemu jego własne formaty.

Jak odróżnić `/de/dziennik` (zły język) od `/dziennik` (brak języka)? Po kształcie pierwszego segmentu: znacznik języka to dwie albo trzy litery, ewentualnie z dopiskami po myślniku (`en-GB`, `zh-Hant`). Wynika z tego zasada dla tras: żadna trasa pierwszego poziomu nie może mieć nazwy z dwóch albo trzech liter, bo router uzna ją za język.

Wszystkie zasady to zwykłe funkcje bez widgetów i bez routera, więc testuje się je w ułamku sekundy. Utwórz `lib/m1_6/adres.dart`:

```dart
// plik: lib/m1_6/adres.dart
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/wybor_jezyka.dart';

/// Kody języków aplikacji: en, ar, pl.
final kodyJezykow = {
  for (final jezyk in AppLocalizations.supportedLocales) jezyk.languageCode,
};

/// Pierwszy segment, który wygląda na znacznik języka: de, en-GB, zh_Hant.
final _znacznikJezyka = RegExp(r'^[a-zA-Z]{2,3}([-_][a-zA-Z0-9]{2,8})*$');

/// Kod języka z pierwszego segmentu adresu albo null, gdy go tam nie ma.
String? jezykZAdresu(Uri adres) {
  final segmenty = adres.pathSegments;
  if (segmenty.isEmpty || !kodyJezykow.contains(segmenty.first)) return null;
  return segmenty.first;
}

/// Język dla adresu bez języka: pierwszy znany z listy przeglądarki.
String jezykDomyslny(List<Locale> przegladarka) {
  const obslugiwane = AppLocalizations.supportedLocales;
  final jezyk =
      wybierzJezyk(przegladarka, obslugiwane) ??
      basicLocaleListResolution(przegladarka, obslugiwane);
  return jezyk.languageCode;
}

/// Adres w postaci `/<język>/…` albo null, gdy adres już ją ma.
/// /dziennik → /pl/dziennik, /en-GB/dziennik → /en/dziennik,
/// /de/dziennik → /pl/dziennik (dla domyślnego pl).
String? przekierowanieJezyka(Uri adres, String domyslny) {
  if (jezykZAdresu(adres) != null) return null;
  final segmenty = adres.pathSegments;
  if (segmenty.isEmpty) return '/$domyslny';
  final pierwszy = segmenty.first;
  if (!_znacznikJezyka.hasMatch(pierwszy)) {
    // Stary adres bez języka: dopisz język na początku.
    return adres.replace(path: '/$domyslny${adres.path}').toString();
  }
  // Znacznik języka: sam kod języka, jeśli go znamy, inaczej domyślny.
  final kod = pierwszy.split(RegExp('[-_]')).first.toLowerCase();
  return adresWJezyku(adres, kodyJezykow.contains(kod) ? kod : domyslny);
}

/// Ten sam adres w innym języku: /pl/dziennik?x=1 → /en/dziennik?x=1.
String adresWJezyku(Uri adres, String kod) {
  final reszta = adres.path.replaceFirst(RegExp('^/[^/]*'), '');
  return adres.replace(path: '/$kod$reszta').toString();
}

/// Język z adresu z regionem z listy przeglądarki (en → en_GB),
/// tak jak jezykAplikacji z modułu 1.4.
Locale? jezykZRegionem(String? kod, List<Locale> przegladarka) {
  if (kod == null) return null;
  for (final jezyk in przegladarka) {
    if (jezyk.languageCode == kod) return jezyk;
  }
  return Locale(kod);
}
```

`adresWJezyku` posłuży do przełączania języka: zamienia tylko pierwszy segment, więc użytkownik zostaje na tej samej stronie, z tymi samymi parametrami.

### Router

Router to provider `keepAlive`, jak w Riverpodzie 2.3. `redirect` na poziomie routera wykonuje się przy każdej nawigacji i woła `przekierowanieJezyka` z językiem przeglądarki. Listę języków przeglądarki daje `jezykiSystemuProvider` z modułu 1.4: na webie to `navigator.languages`, aktualne także po zmianie w ustawieniach przeglądarki.

```dart nocheck
@Riverpod(keepAlive: true)
GoRouter routerJezyka(Ref ref) {
  final router = GoRouter(
    redirect: (context, state) => przekierowanieJezyka(
      state.uri,
      jezykDomyslny(ref.read(jezykiSystemuProvider)),
    ),
    errorBuilder: (context, state) => const EkranBledu(),
```

Trasy to strona startowa `/:jezyk` z trasą podrzędną `dziennik`, czyli ekranem z modułu 1.2. Obie stoją w `ShellRoute`, którego rama (`RamaJezykow`) ma pod stroną pasek wyboru języka. Trasy mają nazwy (`start`, `dziennik`), bo z nazwy powstanie tytuł karty.

### Teksty

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "webTytul": "Język w adresie",
  "@webTytul": {"description": "Tytuł strony startowej przykładu z językiem w adresie URL (moduł 1.6)"},
  "webTytulKarty": "{ekran} – Języki i motywy",
  "@webTytulKarty": {
    "description": "Tytuł karty przeglądarki: nazwa bieżącej strony i nazwa aplikacji",
    "placeholders": {"ekran": {"type": "String", "example": "Dziennik zespołu"}}
  },
  "webAdres": "Adres strony (GoRouterState.uri)",
  "@webAdres": {"description": "Etykieta bieżącego adresu w aplikacji; nie tłumacz nazwy w nawiasie"},
  "webJezykiPrzegladarki": "Języki przeglądarki (navigator.languages)",
  "@webJezykiPrzegladarki": {"description": "Etykieta listy języków z ustawień przeglądarki; nie tłumacz nazwy w nawiasie"},
  "webBrakStrony": "Nie ma takiej strony",
  "@webBrakStrony": {"description": "Tytuł strony dla nieznanego adresu"},
  "webDoStartu": "Przejdź do strony startowej",
  "@webDoStartu": {"description": "Przycisk na stronie nieznanego adresu"}
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "webTytul": "Language in the address",
  "webTytulKarty": "{ekran} – Languages and themes",
  "webAdres": "Page address (GoRouterState.uri)",
  "webJezykiPrzegladarki": "Browser languages (navigator.languages)",
  "webBrakStrony": "Page not found",
  "webDoStartu": "Go to the start page"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "webTytul": "اللغة في العنوان",
  "webTytulKarty": "{ekran} – اللغات والسمات",
  "webAdres": "عنوان الصفحة (GoRouterState.uri)",
  "webJezykiPrzegladarki": "لغات المتصفح (navigator.languages)",
  "webBrakStrony": "الصفحة غير موجودة",
  "webDoStartu": "الانتقال إلى صفحة البداية"
```

Tytuł karty to osobny komunikat z parametrem, a nie sklejenie dwóch tekstów w kodzie: kolejność „strona – aplikacja” i znak między nimi należą do tłumaczenia. Wygeneruj klasy (`flutter gen-l10n`).

### Ekrany

Pasek wyboru języka to `SegmentedButton` z nazwami języków zapisanymi w nich samych (`przelaczNazwaJezyka` przez `lookupAppLocalizations`, jak w module 1.4). Zmiana języka to przejście pod ten sam adres w innym języku: `context.go(adresWJezyku(adres, wybrane.single))`.

Ekran startowy pokazuje adres, język aplikacji i języki przeglądarki, ma link do dziennika i podgląd zdarzenia w pozostałych językach, już przez `PodgladJezyka` z sekcji 1. Strona błędu (`EkranBledu`) ma przycisk do strony startowej. Utwórz `lib/m1_6/ekrany.dart`:

<details><summary>Pełny plik: <code>lib/m1_6/ekrany.dart</code> (133 linie)</summary>

```dart
// plik: lib/m1_6/ekrany.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../m1_2/dziennik.dart';
import '../m1_4/jezyk.dart';
import '../m1_5/izolacja.dart';
import '../wspolne/aplikacja.dart';
import 'adres.dart';
import 'podglad_jezyka.dart';

/// Rama stron z językiem w adresie: strona i pasek wyboru języka pod nią.
class RamaJezykow extends StatelessWidget {
  const RamaJezykow({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final adres = GoRouterState.of(context).uri;
    return Scaffold(
      body: child,
      bottomNavigationBar: BottomAppBar(
        child: Center(
          child: SegmentedButton<String>(
            segments: [
              for (final jezyk in AppLocalizations.supportedLocales)
                ButtonSegment(
                  value: jezyk.languageCode,
                  // Nazwa języka w nim samym: „English”, „العربية”.
                  label: Text(
                    lookupAppLocalizations(jezyk).przelaczNazwaJezyka,
                  ),
                ),
            ],
            selected: {Localizations.localeOf(context).languageCode},
            // Zmiana języka to przejście pod ten sam adres w innym języku.
            onSelectionChanged: (wybrane) =>
                context.go(adresWJezyku(adres, wybrane.single)),
          ),
        ),
      ),
    );
  }
}

/// Strona startowa: skąd aplikacja wzięła język i podgląd innych języków.
class EkranWeb extends ConsumerWidget {
  const EkranWeb({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final aktualny = Localizations.localeOf(context);
    final przegladarka = ref.watch(jezykiSystemuProvider);
    final motyw = Theme.of(context);
    final naglowek = motyw.textTheme.titleSmall?.copyWith(
      color: motyw.colorScheme.primary,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.webTytul)),
      body: ListView(
        children: [
          _Wiersz(l10n.webAdres, GoRouterState.of(context).uri.toString()),
          _Wiersz(l10n.przelaczWybrany, aktualny.toLanguageTag()),
          _Wiersz(
            l10n.webJezykiPrzegladarki,
            przegladarka.map((jezyk) => jezyk.toLanguageTag()).join(', '),
          ),
          ListTile(
            leading: const Icon(Icons.list),
            title: Text(l10n.arbTytul),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/${aktualny.languageCode}/dziennik'),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 4),
            child: Text(l10n.przelaczPodglad, style: naglowek),
          ),
          for (final jezyk in AppLocalizations.supportedLocales)
            if (jezyk.languageCode != aktualny.languageCode)
              PodgladJezyka(jezyk: jezyk, child: const _Probka()),
        ],
      ),
    );
  }
}

/// Strona dla adresu, którego nie zna router.
class EkranBledu extends StatelessWidget {
  const EkranBledu({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.webBrakStrony)),
      body: Center(
        child: TextButton(
          onPressed: () => context.go('/'),
          child: Text(l10n.webDoStartu),
        ),
      ),
    );
  }
}

/// Zdarzenie z dziennika w języku najbliższego Localizations.
class _Probka extends StatelessWidget {
  const _Probka();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListTile(
      title: Text(l10n.arbDodalZadania(izoluj(ala.imie), ala.rodzaj.name, 3)),
      subtitle: Text(l10n.przelaczNazwaJezyka),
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

### Aplikacja: język z adresu

Zostaje najważniejsze: `MaterialApp.router` musi dostać `locale` wynikające z adresu, a adres zmienia się przy każdej nawigacji. O nawigacji powiadamia `router.routerDelegate`, a jego `currentConfiguration` (typu `RouteMatchList`) zna adres (`uri`) i trasę (`lastOrNull?.route.name`). Najprostszy pomysł to owinąć `MaterialApp.router` w `ListenableBuilder` słuchający delegata.

> **Pułapka:** `ListenableBuilder(listenable: router.routerDelegate, …)` nad `MaterialApp.router` kończy się przy starcie błędem:
>
> ```console
> setState() or markNeedsBuild() called during build.
> This ListenableBuilder widget cannot be marked as needing to build because the framework is already
> in the process of building widgets.
> ```
>
> `Router` ustala trasę startową w trakcie budowania drzewa, a delegat od razu powiadamia słuchaczy. `ListenableBuilder` jest przodkiem routera, a przodka nie wolno oznaczyć do przebudowy w trakcie budowania potomków.

Rozwiązanie to `ConsumerStatefulWidget`, który sam słucha delegata i sprawdza fazę pracy Fluttera. Gdy powiadomienie przychodzi w trakcie budowania (`SchedulerPhase.persistentCallbacks`), odświeża się dopiero po klatce. Każda późniejsza nawigacja (kliknięcie, przycisk wstecz w przeglądarce, wpisany adres) przychodzi poza budowaniem i odświeża aplikację od razu, w tej samej klatce, w której router buduje nową stronę:

```dart nocheck
    // Trasę startową Router ustala w trakcie budowania drzewa, a wtedy
    // setState rodzica jest zabronione: odśwież dopiero po klatce.
    final faza = SchedulerBinding.instance.schedulerPhase;
    if (faza == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => odswiez());
    } else {
      odswiez();
    }
```

Pierwsza klatka nie może czekać na nawigację, więc do tego czasu język pochodzi z adresu, pod którym strona się otworzyła: `_router.routeInformationProvider.value.uri`. Dla adresu bez znanego języka (`/`, `/de/dziennik`) `jezykZAdresu` zwraca `null`, `MaterialApp` wybiera język z listy przeglądarki i jest to ten sam język, do którego za chwilę przekieruje router.

`onGenerateTitle` woła `tytulKarty` z bieżącą trasą. Funkcja rozpoznaje stronę błędu po `isError`, a pozostałe strony po nazwie trasy:

```dart nocheck
String tytulKarty(AppLocalizations l10n, RouteMatchList stan) {
  if (stan.isError) return l10n.webTytulKarty(l10n.webBrakStrony);
  return switch (stan.lastOrNull?.route.name) {
    'start' => l10n.webTytulKarty(l10n.webTytul),
    'dziennik' => l10n.webTytulKarty(l10n.arbTytul),
    _ => l10n.tytulAplikacji,
  };
}
```

`MaterialApp` buduje się po każdej nawigacji, więc `Title` w `WidgetsApp` dostaje nowy tytuł także po powrocie z dziennika, czyli tam, gdzie `Title` na stronie zawodził. Utwórz `lib/m1_6/web.dart` i uruchom generator providerów (`dart run build_runner build`):

<details><summary>Pełny plik: <code>lib/m1_6/web.dart</code> (128 linii)</summary>

```dart
// plik: lib/m1_6/web.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/app_localizations.dart';
import '../m1_2/dziennik.dart';
import '../m1_4/jezyk.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/wybor_jezyka.dart';
import 'adres.dart';
import 'ekrany.dart';

part 'web.g.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaWeb()));
}

/// Router stron z językiem w pierwszym segmencie adresu: /pl/dziennik.
@Riverpod(keepAlive: true)
GoRouter routerJezyka(Ref ref) {
  final router = GoRouter(
    redirect: (context, state) => przekierowanieJezyka(
      state.uri,
      jezykDomyslny(ref.read(jezykiSystemuProvider)),
    ),
    errorBuilder: (context, state) => const EkranBledu(),
    routes: [
      ShellRoute(
        builder: (context, state, child) => RamaJezykow(child: child),
        routes: [
          GoRoute(
            path: '/:jezyk',
            name: 'start',
            builder: (context, state) => const EkranWeb(),
            routes: [
              GoRoute(
                path: 'dziennik',
                name: 'dziennik',
                builder: (context, state) => const EkranDziennika(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}

/// Tytuł karty przeglądarki dla bieżącej trasy.
String tytulKarty(AppLocalizations l10n, RouteMatchList stan) {
  if (stan.isError) return l10n.webTytulKarty(l10n.webBrakStrony);
  return switch (stan.lastOrNull?.route.name) {
    'start' => l10n.webTytulKarty(l10n.webTytul),
    'dziennik' => l10n.webTytulKarty(l10n.arbTytul),
    _ => l10n.tytulAplikacji,
  };
}

/// Aplikacja, której język wynika z adresu strony.
class AplikacjaWeb extends ConsumerStatefulWidget {
  const AplikacjaWeb({super.key});

  @override
  ConsumerState<AplikacjaWeb> createState() => _AplikacjaWebState();
}

class _AplikacjaWebState extends ConsumerState<AplikacjaWeb> {
  late final GoRouter _router = ref.read(routerJezykaProvider);

  /// Trasa po ostatniej nawigacji i adres, z którego bierzemy język.
  /// Przed pierwszą nawigacją: adres startowy strony.
  late RouteMatchList _stan = _router.routerDelegate.currentConfiguration;
  late Uri _adres = _router.routeInformationProvider.value.uri;

  @override
  void initState() {
    super.initState();
    _router.routerDelegate.addListener(_poNawigacji);
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(_poNawigacji);
    super.dispose();
  }

  void _poNawigacji() {
    void odswiez() {
      if (!mounted) return;
      setState(() {
        _stan = _router.routerDelegate.currentConfiguration;
        _adres = _stan.uri;
      });
    }

    // Trasę startową Router ustala w trakcie budowania drzewa, a wtedy
    // setState rodzica jest zabronione: odśwież dopiero po klatce.
    final faza = SchedulerBinding.instance.schedulerPhase;
    if (faza == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => odswiez());
    } else {
      odswiez();
    }
  }

  @override
  Widget build(BuildContext context) {
    final przegladarka = ref.watch(jezykiSystemuProvider);
    return MaterialApp.router(
      routerConfig: _router,
      onGenerateTitle: (context) => tytulKarty(context.l10n, _stan),
      theme: motyw(Brightness.light),
      darkTheme: motyw(Brightness.dark),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: jezykZRegionem(jezykZAdresu(_adres), przegladarka),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
    );
  }
}
```

</details>

### Uruchomienie

```console
$ flutter run -d chrome -t lib/m1_6/web.dart
```

Bez `--dart-define=JEZYK`: tym razem język wybiera adres. Na webie `go_router` domyślnie trzyma trasę po znaku `#`, więc po starcie pasek adresu pokazuje `http://localhost:…/#/en` (w Chrome z listą `en-GB, en-US, en`). Adresy bez `#` wymagają konfiguracji serwera, opisanej w [sekcji 6 modułu 4.2 części 1](../../01-podstawy/04-nawigacja/02-go-router.md#6-adresy-w-przeglądarce-i-serwer). Zasady z tego modułu działają tak samo w obu wariantach.

![Strona „Language in the address” pod adresem /en: język aplikacji en-GB, języki przeglądarki en-GB, en-US, en; link „Team log”; w podglądzie zdanie arabskie wyrównane do prawej i polskie „Ala dodała 3 zadania”; na dole przełącznik English, العربية, Polski z zaznaczonym English](img/m1_6_web_en.png)

W zbudowanej aplikacji (`flutter build web`) wartości, których nie widać na ekranie, odczytasz w narzędziach deweloperskich Chrome. Na stronie startowej: `<html lang="en-GB">`, tytuł karty „Language in the address – Languages and themes”. Po zmianie adresu na `#/ar/dziennik`: dziennik po arabsku, `lang="ar"` i tytuł „سجل الفريق – اللغات والسمات”:

![Dziennik zespołu pod adresem /ar/dziennik: tytuł „سجل الفريق”, strzałka powrotu po prawej, zdarzenia i czas pracy po arabsku wyrównane do prawej; na dole przełącznik języków w odwrotnej kolejności, z zaznaczonym العربية](img/m1_6_web_ar_dziennik.png)

Sprawdzona została też zmiana listy języków przeglądarki na `pl-PL, en-US` ze zdarzeniem `languagechange`, które Chrome wysyła po zmianie ustawień. Wiersz „Języki przeglądarki” od razu pokazuje wtedy nową listę, bo `jezykiSystemuProvider` dostaje ją przez `didChangeLocales`, a adres `#/` przekierowuje już na `#/pl`. Język strony, którą użytkownik ma otwartą, się nie zmienia: w tej aplikacji o języku decyduje adres, a lista przeglądarki tylko podpowiada język dla adresu bez języka.

### Testy

Testy otwierają aplikację pod wybranym adresem przez `defaultRouteNameTestValue`, tak jak test z [modułu 3.2 części 2](../../02-riverpod/03-testy/02-testy-widgetow.md). Tytuły karty nagrywają, przechwytując kanał `SystemChannels.platform`: `setMockMethodCallHandler` zapisuje argument `label` każdego wywołania `SystemChrome.setApplicationSwitcherDescription`.

Sprawdzają przekierowania z tabeli, przełączanie języka paskiem (z kierunkiem `rtl` po arabsku), tytuł po powrocie z dziennika, stronę błędu i region z przeglądarki w podglądzie:

```console
$ flutter test -j 2 test/m1_6
…
00:01 +22: All tests passed!
```

## 4. Odroczone ładowanie tłumaczeń

Generator ma opcję `use-deferred-loading`. Jej opis (`flutter gen-l10n -h`) obiecuje mniejszy plik JavaScript na starcie: każdy język ładuje się dopiero wtedy, gdy jest potrzebny. Ten sam opis od razu uprzedza, że przy małej liczbie języków różnica jest pomijalna, a start może być nawet wolniejszy, i że opcja nie dotyczy innych platform. Poniżej są konkretne liczby. Wszystkie wyniki w tej sekcji pochodzą z kopii projektu z linią poniżej dopisaną na końcu `l10n.yaml`. Projekt tej części jej nie dostaje, bo, jak zaraz zobaczysz, opcja zmienia API wygenerowanego kodu.

```yaml
use-deferred-loading: true
```

### Co zmienia się w kodzie

Po `flutter gen-l10n` klasy języków są importowane z `deferred as`, a `lookupAppLocalizations` zwraca `Future`:

```console
$ grep -n "deferred as\|Future<AppLocalizations>\|loadLibrary" lib/l10n/app_localizations.dart
7:import 'app_localizations_ar.dart' deferred as app_localizations_ar;
8:import 'app_localizations_en.dart' deferred as app_localizations_en;
9:import 'app_localizations_pl.dart' deferred as app_localizations_pl;
549:  Future<AppLocalizations> load(Locale locale) {
561:Future<AppLocalizations> lookupAppLocalizations(Locale locale) {
565:      return app_localizations_ar.loadLibrary().then(
569:      return app_localizations_en.loadLibrary().then(
573:      return app_localizations_pl.loadLibrary().then(
```

Dwie konsekwencje dotyczą każdej platformy, nie tylko webu:

- **Kod, który używa `lookupAppLocalizations`, przestaje się kompilować.** W kopii projektu `flutter analyze` zgłasza 55 problemów: nazwy języków w ich własnym języku z modułów 1.4 i 1.6, `tlumaczeniaZRegionem` z ćwiczenia modułu 1.3 i testy modułów 1.2, 1.3 i 1.5, które tworzą klasy tłumaczeń bez widgetów. Typowy komunikat: `The getter 'przelaczNazwaJezyka' isn't defined for the type 'Future<AppLocalizations>'.`
- **Delegat jest asynchroniczny.** Wygenerowany `load` nie zwraca już `SynchronousFuture`, więc `Localizations` zachowuje się jak przy delegacie z pułapki w [module 1.4](04-przelaczanie.md#1-co-się-dzieje-po-zmianie-języka): przy starcie wstrzymuje pierwszą klatkę (`deferFirstFrame`), a do końca wczytywania buduje zamiast poddrzewa `SizedBox.shrink()`; przy zmianie języka zostawia stary język do końca wczytywania.

Druga konsekwencja dotyka testów widgetów. Wczytanie biblioteki odroczonej w maszynie wirtualnej Darta nigdy nie kończy się od razu (komentarz w `_loadLibrary` w `lib/_internal/vm/lib/lib_prefix.dart`: „Ensure the prefix's future does not complete until the next Turn even when loading is a no-op or synchronous”). W kopii projektu `test/start_test.dart` po `pumpWidget` nie znajduje żadnego tekstu (`Found 0 widgets with text "Languages and themes"`). Dopisanie `pump` z czasem (`tester.pump(const Duration(milliseconds: 100))`) naprawia test uruchomiony samodzielnie, ale nie każdy: test angielski uruchomiony po polskim nadal widział pusty ekran, także po kilku klatkach i odczekaniu w prawdziwym czasie (`tester.runAsync`).

### Pliki i rozmiary

Porównanie to dwa buildy kopii z ekranem dziennika z modułu 1.2 (`flutter build web -t lib/m1_2/dziennik.dart --dart-define=JEZYK=pl`): bez opcji i z nią. Rozmiary w bajtach, w nawiasie po kompresji `gzip -9`, którą stosuje typowy serwer:

| Plik | Bez odroczenia | Z odroczeniem |
|---|---|---|
| `main.dart.js` | 2 494 816 (714 292) | 2 416 334 (697 563) |
| `main.dart.js_2.part.js`: kod wspólny tłumaczeń | | 84 628 (19 519) |
| `main.dart.js_1.part.js`: `ar` | | 3 146 (919) |
| `main.dart.js_3.part.js`: `en` | | 1 192 (674) |
| `main.dart.js_4.part.js`: `pl` | | 1 383 (760) |

Mapę części zapisuje kompilator w `main.dart.js`: `deferredLibraryParts:{app_localizations_ar:[0,1],app_localizations_en:[0,2],app_localizations_pl:[0,3]}`. Każdy język potrzebuje dwóch plików: wspólnego (indeks 0 na liście, czyli `_2.part.js`) i własnego.

Trzy obserwacje:

- **Części językowe są małe, bo `dart2js` usuwa nieużywane komunikaty.** Klasa `AppLocalizationsPl` ma 74 gettery i metody, ale ekran dziennika używa dziesięciu i tylko one trafiają do pliku. W aplikacji, która używa wszystkich tekstów, części będą odpowiednio większe.
- **Największa część jest wspólna.** 84 KB to kod z `intl` (`Intl.pluralLogic`, `NumberFormat`, `DateFormat`), którego w tym programie używają tylko tłumaczenia, więc kompilator przeniósł go razem z nimi. Ładuje się przy każdym języku.
- **Polski użytkownik pobiera więcej, nie mniej.** Na starcie potrzebuje `main.dart.js`, części wspólnej i polskiej: 2 502 345 bajtów zamiast 2 494 816, w trzech zapytaniach zamiast jednego. Zysk pojawiłby się dopiero przy dziesiątkach języków z dużą liczbą tekstów.

### Pierwsza klatka

Co widzi użytkownik, gdy część językowa ładuje się wolno? Zbudowaną kopię otwarto w Chrome sterowanym przez Puppeteera (bibliotekę JavaScriptu do automatyzacji przeglądarki), który opóźniał odpowiedź na `main.dart.js_4.part.js` (polski) o 3 sekundy. Przeglądarka pobrała `main.dart.js`, potem jednocześnie `main.dart.js_2.part.js` i `main.dart.js_4.part.js`, a części arabskiej i angielskiej wcale. Zrzut po 2,5 sekundy to pusta biała strona: silnik działa, ale Flutter wstrzymał pierwszą klatkę do końca wczytywania tłumaczeń. Zrzut po 6 sekundach pokazuje gotowy dziennik po polsku. Każde opóźnienie sieci przy części językowej to więc wydłużony biały ekran startowy.

### Wasm

Ta sama kopia zbudowana z `--wasm` daje jeden moduł `main.dart.wasm` (1 970 563 bajty) i nie ma w nim podziału na części: teksty „Dziennik zespołu”, „Team log” i „Languages and themes” są w tym samym pliku. Build zawiera też wersję JavaScript z częściami jak w tabeli, którą dostanie przeglądarka bez obsługi Wasm. Opcja `use-deferred-loading` zmienia więc API i zachowanie startu w każdym buildzie, a pliki dzieli tylko w wersji JavaScript.

Jest jeszcze jeden koszt: `flutter build web --web-content-hash`, który dopisuje skrót zawartości do nazw plików, żeby przeglądarki nie trzymały starej wersji po wdrożeniu, według swojego opisu w `flutter build web -h` jest „Not supported with deferred imports”.

**Wniosek dla tego projektu:** trzy języki i kilkaset tekstów to za mało, żeby odroczone ładowanie się opłaciło, a cena (asynchroniczne `lookupAppLocalizations`, dłuższy biały ekran, trudniejsze testy) jest wysoka. Projekt tej opcji nie włącza. Przy kilkudziesięciu językach zmierz to samo na swojej aplikacji: zbuduj obie wersje i porównaj sumę plików, które pobiera jeden użytkownik.

## 5. Bez dostępu do serwerów Google

Dziennik po arabsku z [modułu 1.5](05-rtl.md#8-czcionki-z-arabskimi-znakami) rysuje litery czcionką `Noto Sans Arabic` pobraną w trakcie działania. To nie jedyny plik spoza twojego serwera. W kopii projektu zbudowanej zwykłym `flutter build web` z `JEZYK=ar` i otwartej w Chrome sterowanym przez Puppeteera, który wypisuje zapytania strony o pliki (`[zapytanie]`), przy starcie do innych serwerów niż `localhost` idą cztery zapytania:

```console
[zapytanie] https://www.gstatic.com/flutter-canvaskit/243fd893673d44defeb76ee3f6d310a5f386b419/chromium/canvaskit.wasm
[zapytanie] https://www.gstatic.com/flutter-canvaskit/243fd893673d44defeb76ee3f6d310a5f386b419/chromium/canvaskit.js
[zapytanie] https://fonts.gstatic.com/s/roboto/v32/KFOmCnqEu92Fr1Me4GZLCzYlKw.woff2
[zapytanie] https://fonts.gstatic.com/s/notosansarabic/v33/nwpxtLGrOAZMl5nJ_wfgRg3DrWFZWsnVBJ_sS6tlqHHFlhQ5l3sQWIHPqzCfyGyvvnCBFQLaig.woff2
```

To silnik graficzny CanvasKit, domyślna czcionka Roboto (silnik dodaje ją, gdy aplikacja nie ma własnej rodziny `Roboto`; `canvaskit/fonts.dart`) i czcionka zapasowa dla arabskiego. W sieci firmowej bez dostępu do internetu, w aplikacji instalowanej w zamkniętym środowisku albo po prostu u klienta, który blokuje zewnętrzne serwery, żaden z tych plików nie przyjdzie.

### Co się dzieje bez internetu

Gdy Puppeteer blokuje każde zapytanie poza `localhost`, strona z tym samym buildem zostaje biała, a w konsoli pojawia się:

```console
[BŁĄD STRONY] Failed to fetch dynamically imported module: https://www.gstatic.com/flutter-canvaskit/243fd893673d44defeb76ee3f6d310a5f386b419/chromium/canvaskit.js
[konsola] Failed to load font Roboto at https://fonts.gstatic.com/s/roboto/v32/KFOmCnqEu92Fr1Me4GZLCzYlKw.woff2
```

Bez silnika graficznego aplikacja nie wystartuje wcale. Pierwszy krok to opcja `--no-web-resources-cdn` (z opisu: „embed all web resources locally in the built app”): build dostaje katalog `canvaskit/`, a strona ładuje silnik z własnego serwera. Ta opcja robi jeszcze jedno, czego nie widać w opisie: dołącza do buildu `assets/fonts/fallback/Roboto-Regular.ttf` i dopisuje rodzinę `Roboto` do `FontManifest.json`, więc silnik nie pobiera już Roboto z sieci (`_bundleLocalRobotoFallback` w `flutter_tools/lib/src/build_system/targets/web.dart`, wykonywana tylko przy lokalnym CanvasKit).

Czcionek zapasowych dla innych pism ta opcja nie dołącza. Silnik szuka ich pod adresem `fontFallbackBaseUrl` z konfiguracji, a ten domyślnie wskazuje `https://fonts.gstatic.com/s/` (`configuration.dart`). Pełny adres czcionki to ten początek plus ścieżka z tabeli w silniku (`font_fallback_data.dart`), dla arabskiego `notosansarabic/v33/nwpxtLGrOAZMl5nJ_wfgRg3DrWFZWsnVBJ_sS6tlqHHFlhQ5l3sQWIHPqzCfyGyvvnCBFQLaig.woff2`. Build z `--no-web-resources-cdn` przy zablokowanej sieci startuje, ale arabskie litery zamieniają się w prostokąty. Łacińskie imiona i cyfry wyglądają normalnie, bo ma je dołączone Roboto:

![Dziennik po arabsku bez czcionki zapasowej: zamiast arabskich liter prostokąty, poprawnie widać tylko Ala, Olek, Strona, Aplikacja i cyfry](img/m1_6_bez_czcionki.png)

Konsola tłumaczy, co się stało. Silnik ponawia pobieranie co sekundę, po trzech próbach uznaje czcionkę za niedostępną, a potem próbuje kolejnych czcionek Noto, które mają choć część brakujących znaków:

```console
[konsola] Transient error (attempt 1) for Noto Sans Arabic: Flutter Web engine failed to complete HTTP request to fetch "https://fonts.gstatic.com/s/notosansarabic/v33/nwpxtLGrOAZMl5nJ_wfgRg3DrWFZWsnVBJ_sS6tlqHHFlhQ5l3sQWIHPqzCfyGyvvnCBFQLaig.woff2": TypeError: Failed to fetch. Retrying...
…
[konsola] Font Noto Sans Arabic at https://fonts.gstatic.com/s/notosansarabic/v33/nwpxtLGrOAZMl5nJ_wfgRg3DrWFZWsnVBJ_sS6tlqHHFlhQ5l3sQWIHPqzCfyGyvvnCBFQLaig.woff2 is permanently unavailable.
[konsola] Could not find a set of Noto fonts to display all missing characters. Please add a font asset for the missing characters. See: https://docs.flutter.dev/cookbook/design/fonts
[zablokowane] https://fonts.gstatic.com/s/notosansmath/v19/7Aump_cpkSecTWaHRlH2hyV5UHkD-V048PW0.woff2
[zablokowane] https://fonts.gstatic.com/s/notosanssyriac/v18/Ktk7AKuMeZjqPnXgyqribqzQqgW0LYiVqV7dXcP0C-VD9MaMyZfUL_FC.woff2
```

### Czcionki zapasowe z własnego serwera

`fontFallbackBaseUrl` ustawiasz w konfiguracji, którą strona przekazuje silnikowi przy starcie. Domyślny skrypt startowy `flutter_bootstrap.js` generuje `flutter build` z szablonu (`generateDefaultFlutterBootstrapScript` w `flutter_tools/lib/src/web/bootstrap.dart`). Własny plik `web/flutter_bootstrap.js` zastępuje szablon. Znaczniki `{{flutter_js}}` i `{{flutter_build_config}}` build zamieni na kod ładujący i konfigurację buildu, a `_flutter.loader.load` przyjmuje konfigurację silnika w polu `config`:

```js
{{flutter_js}}
{{flutter_build_config}}
_flutter.loader.load({
  config: {
    // Czcionki zapasowe z serwera aplikacji, nie z fonts.gstatic.com.
    fontFallbackBaseUrl: 'fonty/',
  },
});
```

Adres względny `fonty/` silnik łączy z adresem strony. Pod nim musi leżeć plik z dokładnie tą ścieżką, której szuka silnik: `web/fonty/notosansarabic/v33/nwpxtLGrOAZMl5nJ_wfgRg3DrWFZWsnVBJ_sS6tlqHHFlhQ5l3sQWIHPqzCfyGyvvnCBFQLaig.woff2`, pobrany raz z `fonts.gstatic.com/s/`. Wszystko, co leży w `web/`, `flutter build web` kopiuje do wyniku. Z tymi dwiema zmianami i `--no-web-resources-cdn` kopia projektu z zablokowaną siecią pobiera wyłącznie pliki z `localhost`:

```console
[zapytanie] canvaskit/chromium/canvaskit.js
[zapytanie] main.dart.js
[zapytanie] assets/fonts/MaterialIcons-Regular.otf
[zapytanie] assets/fonts/fallback/Roboto-Regular.ttf
[zapytanie] fonty/notosansarabic/v33/nwpxtLGrOAZMl5nJ_wfgRg3DrWFZWsnVBJ_sS6tlqHHFlhQ5l3sQWIHPqzCfyGyvvnCBFQLaig.woff2
```

i wygląda tak jak ekran z modułu 1.5. Kopia lokalna ma jedną wadę: ścieżka zawiera wersję czcionki (`v33`), a tabela należy do silnika. Po aktualizacji Fluttera porównaj ścieżki w `font_fallback_data.dart` z plikami w `web/fonty/` (dla każdego pisma, które pokazuje twoja aplikacja), inaczej zamiast liter znów pojawią się prostokąty. Projekt tej części tego nie robi i korzysta z domyślnego serwera, bo do ćwiczeń dostęp do internetu i tak masz.

## Ćwiczenia

### Ćwiczenie 1: Amerykański link w polskiej przeglądarce (Przewidź wynik)

Przeglądarka ma tylko `pl-PL`. Użytkownik otwiera link `#/en-US/dziennik?od=2026`. Pod jakim adresem wyląduje, w jakim języku zobaczy dziennik i jakie `Localizations.localeOf` dostanie aplikacja?

<details>
<summary>Odpowiedź</summary>

Pod `#/en/dziennik?od=2026`, po angielsku, z `localeOf` równym `en`. `en-US` wygląda na znacznik języka, a jego kod `en` aplikacja zna, więc `przekierowanieJezyka` zamienia pierwszy segment na `en` i zostawia resztę adresu z parametrem. Region `US` z adresu przepada celowo: region pochodzi z przeglądarki, a ta nie ma angielskiego, więc `jezykZRegionem` zwraca `Locale('en')` bez regionu.

</details>

### Ćwiczenie 2: Tytuł z dziennika (Znajdź błąd)

Ktoś chce, żeby karta z dziennikiem nazywała się „Dziennik zespołu – Języki i motywy”, i zamiast zmieniać `tytulKarty` owija w builderze trasy ekran dziennika w `Title(title: …, color: …, child: const EkranDziennika())`. Na stronie dziennika tytuł jest dobry. Co zgłosi tester?

<details>
<summary>Odpowiedź</summary>

Że po powrocie z dziennika strzałką karta nadal nazywa się „Dziennik zespołu…”. `Title` ustawia tytuł, gdy powstaje, i nie przywraca poprzedniego, gdy znika, a strona startowa pod spodem nic nie wysyła od nowa (sekcja 2). Do tego dwa źródła tytułu walczą ze sobą: przy każdej przebudowie `MaterialApp` z innym tytułem wygra to, które wywoła się później. Tytuł karty licz w jednym miejscu, z bieżącej trasy: dopisz gałąź w `tytulKarty`.

</details>

### Ćwiczenie 3: Pamiętany język na stronie głównej (Zadanie)

Adres `/` prowadzi do języka przeglądarki. Użytkownik, który w module 1.4 wybrał arabski, wolałby trafić pod `/ar`. Napisz w `lib/m1_6/cwiczenie_jezyk_startowy.dart` funkcję `String jezykStartowy(String? zapisany, List<Locale> przegladarka)`, która zwraca zapisany wybór (wartość spod klucza `WybranyJezyk.klucz`), jeśli to kod języka aplikacji, a w każdym innym przypadku język przeglądarki.

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: lib/m1_6/cwiczenie_jezyk_startowy.dart
import 'package:material_ui/material_ui.dart';

import '../m1_4/jezyk.dart';
import 'adres.dart';

/// Język dla adresu bez języka: zapisany wybór użytkownika (moduł 1.4),
/// a gdy go nie ma albo to „jak w systemie”, język przeglądarki.
String jezykStartowy(String? zapisany, List<Locale> przegladarka) {
  if (zapisany != null &&
      zapisany != jakWSystemie &&
      kodyJezykow.contains(zapisany)) {
    return zapisany;
  }
  return jezykDomyslny(przegladarka);
}
```

Zapis `system` (stała `jakWSystemie` z modułu 1.4) i kod języka, którego aplikacja już nie zna, traktujesz jak brak zapisu, tak jak `WybranyJezyk.build`. W routerze podmień drugi argument `przekierowanieJezyka` na `jezykStartowy(ref.read(preferencjeProvider).getString(WybranyJezyk.klucz), ref.read(jezykiSystemuProvider))`, a w `main` utwórz preferencje i podstaw je jak w module 1.4. Adres nadal wygrywa z zapisem: zapamiętany język dotyczy tylko adresu bez języka.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Uwagi |
|---|---|---|
| `<html lang>` | język strony dla czytnika ekranu i tłumacza | ustawia `Localizations` przez `setApplicationLocale`; ostatni wczytany wygrywa |
| `setApplicationLocale` | zgłoszenie języka silnikowi | web, Android, iOS; macOS i Linux: nic |
| `Semantics(localeForSubtree:)` | język fragmentu dla czytnika ekranu | `Localizations.override` ustawia go sam; na webie `lang` w drzewie semantyki |
| `PodgladJezyka` | podgląd bez zmiany `lang` strony | zgłasza język strony po każdym wczytaniu podglądu |
| `onGenerateTitle` | tytuł karty z `context.l10n` | `Title` pod `Localizations`; `domDocument.title` |
| `Title` na stronie | ostatni wygrywa | nie przywraca tytułu po powrocie |
| `/:jezyk/…` + `redirect` | język w adresie | sam kod języka, region z przeglądarki |
| `adresWJezyku` | ten sam adres w innym języku | przełączanie języka to `context.go` |
| `routerDelegate.currentConfiguration` | adres i trasa po nawigacji | `uri`, `lastOrNull?.route.name`, `isError` |
| `ListenableBuilder` nad `MaterialApp.router` | błąd przy starcie | powiadomienie w trakcie budowania; odśwież po klatce |
| `use-deferred-loading: true` | języki w osobnych częściach `.part.js` | `lookupAppLocalizations` zwraca `Future`; wstrzymana pierwsza klatka |
| `--wasm` | jeden `main.dart.wasm` | podział tylko w wersji JavaScript |
| `--no-web-resources-cdn` | CanvasKit i Roboto w buildzie | czcionki zapasowe nadal z `fontFallbackBaseUrl` |
| `fontFallbackBaseUrl` | skąd silnik bierze czcionki Noto | `_flutter.loader.load({config: …})` w `web/flutter_bootstrap.js` |

## Podsumowanie

1. Flutter ustawia `<html lang>` po każdym wczytaniu języka przez dowolny widget `Localizations`, więc podgląd innego języka może przestawić język całej strony. Widget, który po wczytaniu podglądu zgłasza ponownie język strony, to naprawia, a semantyka podglądu i tak dostaje własny `lang` dla czytnika ekranu.
2. Tytuł karty to też zasada „ostatni wygrywa”. Licz go w jednym miejscu, w `onGenerateTitle`, z bieżącej trasy i bieżącego języka.
3. Język w adresie (`/pl/dziennik`) niesie się z linkiem i przetrwa odświeżenie. Przekierowanie naprawia adresy bez języka i z nieznanym językiem, przełączanie to przejście pod ten sam adres w innym języku, a region pochodzi z przeglądarki.
4. `MaterialApp.router` może brać `locale` z adresu, ale słuchanie delegata routera nad nim wymaga odświeżenia po klatce przy starcie, bo trasę startową router ustala w trakcie budowania.
5. `use-deferred-loading` dzieli tłumaczenia na części tylko w buildzie JavaScript, zmienia `lookupAppLocalizations` w `Future` i wydłuża biały ekran startowy. Przy kilku językach daje więcej do pobrania, nie mniej.
6. Aplikacja webowa domyślnie pobiera CanvasKit, Roboto i czcionki dla innych pism z serwerów Google. `--no-web-resources-cdn` i własny `fontFallbackBaseUrl` z kopią czcionek w `web/` pozwalają jej działać bez internetu.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.5 Arabski: pismo od prawej do lewej](05-rtl.md) · **Następny moduł:** [1.7 Proces tłumaczenia](07-proces.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
