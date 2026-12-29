---
id: "1.4"
title: "Przełączanie języka w trakcie działania"
difficulty: "intermediate"
section: "01-jezyki"
prerequisites:
  - "Daty, liczby i tekst w języku użytkownika"
---

# 1.4 Przełączanie języka w trakcie działania

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Daty, liczby i tekst w języku użytkownika](03-formaty.md), [Jak Flutter wybiera język](01-wybor-jezyka.md); z części 2 moduł [Ustawienia: język i motyw jako providery](../../02-riverpod/02-aplikacja/07-ustawienia.md)
- **Cele nauki:**
  1. Wiedzieć, co dzieje się w drzewie widgetów po zmianie języka: co się przebudowuje i dlaczego stan ekranu przetrwa
  2. Zapamiętać wybór języka w `shared_preferences` przez synchroniczny provider i bezpiecznie odczytać zapis, którego aplikacja nie rozumie
  3. Śledzić listę języków systemu przez `didChangeLocales` i łączyć wybór użytkownika z regionem systemu
  4. Pokazać fragment ekranu w innym języku przez `Localizations.override` i znać skutki uboczne tego widgetu
  5. Wiedzieć, kiedy i gdzie ustawić `Intl.defaultLocale`

---

[Moduł 2.7 części 2](../../02-riverpod/02-aplikacja/07-ustawienia.md) zbudował ustawienia języka i motywu: dwa `AsyncNotifier` z zapisem w `shared_preferences`, osobną zapisaną wartość „jak w systemie”, wczytanie przed `runApp` i przyciski z nazwami języków zapisanymi w nich samych. Tamten moduł pokazał, jak to zrobić. Ten odpowiada na pytania, które pojawiają się, gdy aplikacja już działa: co dokładnie przebudowuje się po kliknięciu „English” i dlaczego wpisany tekst nie znika? Dlaczego Brytyjczyk, który wybrał angielski, dostaje amerykańskie daty? Jak pokazać, co oznacza „jak w systemie”, skoro system może zmienić zdanie w trakcie działania aplikacji? I co z `Intl.defaultLocale`, którego Flutter nie ustawia?

Bez tych odpowiedzi łatwo „naprawiać” przełączanie na siłę, na przykład uruchamiając aplikację od nowa po zmianie języka, i stracić przy tym to, co użytkownik właśnie wpisywał. Tymczasem większość pracy Flutter robi sam, a kłopoty biorą się z miejsc, które trzymają własną kopię języka albo czytają go tylko raz.

Zbudujesz ekran wyboru języka z trzema rodzajami informacji: wyborem (z podpowiedzią, który język daje dziś system), podglądem zdarzenia z dziennika w pozostałych językach i sekcją diagnostyczną, która pokazuje, co widzi aplikacja. Wybór zapiszesz prościej niż w Riverpodzie 2.7, bez `AsyncValue`.

## 1. Co się dzieje po zmianie języka

Zmiana języka to w Flutterze zwykła zmiana parametru `locale` widgetu `MaterialApp`. Nic nie jest uruchamiane od nowa: ani aplikacja, ani ekrany. Cała praca dzieje się w kilku miejscach drzewa, a wiedza o nich wyjaśnia, dlaczego przełączanie jest tanie i dlaczego czasem nie działa tak, jak się spodziewasz.

### Jak to działa: od `locale` do przebudowy

```mermaid
flowchart TD
    klik(["użytkownik wybiera „English”"]) --> ustaw["WybranyJezyk.ustaw('en'):<br/>stan 'en', zapis w tle"]
    ustaw --> app["jezykAplikacjiProvider → en_GB<br/>AplikacjaJezyka.build"]
    app --> ma["MaterialApp(locale: en_GB)"]
    ma --> res["LocalizationsResolver.update<br/>(wywołuje wybierzJezyk)"]
    res --> load{"Localizations.load:<br/>wszystkie delegaty<br/>synchroniczne?"}
    load -- tak --> nowe["nowe zasoby od razu,<br/>w tej samej klatce"]
    load -- nie --> stare["stary język do końca wczytywania,<br/>potem setState z nowymi zasobami"]
    nowe --> dep["_LocalizationsScope.updateShouldNotify:<br/>przebudowa widgetów zależnych<br/>(context.l10n, localeOf, Directionality)"]
    stare --> dep
```

Po kolei, według źródeł Fluttera (`flutter/lib/src/widgets/app.dart` i `localizations.dart`):

1. `WidgetsApp` (wewnątrz `MaterialApp`) porównuje nowe parametry ze starymi w `_shouldUpdateLocalizations`: `locale`, obie funkcje wyboru, `supportedLocales` i delegaty. Gdy coś się zmieniło, przekazuje je `LocalizationsResolver`, który ponownie wybiera język algorytmem z [modułu 1.1](01-wybor-jezyka.md), łącznie z naszym `wybierzJezyk`.
2. Widget `Localizations` dostaje nowy język i w `didUpdateWidget` woła `load`, czyli metodę `load` każdego delegata. Jeśli wszystkie zwrócą `SynchronousFuture`, nowe zasoby są gotowe od razu, w tej samej klatce. Wygenerowany delegat tak robi (`return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));` w `app_localizations.dart`), delegaty `material_ui` też.
3. Nowe zasoby trafiają do `_LocalizationsScope`, czyli `InheritedWidget`, którego `updateShouldNotify` porównuje mapę zasobów. Flutter oznacza do przebudowy **tylko** widgety, które od niego zależą: te, które wywołały `Localizations.of` (a więc `context.l10n` i `MaterialLocalizations.of`) albo `Localizations.localeOf`. `Localizations` buduje też na nowo swój `Directionality`, ale ten powiadamia zależne widgety (tekst, `Row`, `ListTile`) tylko wtedy, gdy zmienił się kierunek pisma, czyli w module 1.5.
4. Struktura drzewa się nie zmienia, więc elementy i obiekty `State` zostają te same. Tekst wpisany w `TextField`, pozycja przewinięcia listy i otwarte okna dialogowe przetrwają zmianę języka.

Punkt 3 można sprawdzić testem. Ekran ma dwa widgety: jeden wyświetla `context.l10n.tytulAplikacji`, drugi to pusty `SizedBox`. Każdy liczy swoje wywołania `build`:

```dart nocheck
class _ZTekstem extends StatelessWidget {
  const _ZTekstem();

  @override
  Widget build(BuildContext context) {
    budowania.update('z tekstem', (n) => n + 1, ifAbsent: () => 1);
    return Text(context.l10n.tytulAplikacji);
  }
}
```

Po zmianie języka z polskiego na angielski i jednej klatce liczniki wyglądają tak:

```dart nocheck
    expect(budowania, {'ekran': 1, 'z tekstem': 2, 'bez tekstu': 1});
```

Ekran (rodzic obu widgetów) i widget bez tekstu nie zbudowały się ponownie. To ważne dla wydajności i dla rozumienia błędów: widget, który odczytał język raz i zapamiętał go w polu `State` (np. w `initState`), nie dowie się o zmianie, bo nie zależy od `Localizations`. Język zawsze czytaj w `build`.

Druga konsekwencja punktu 2: przełączenie nie ma animacji. Motyw w `MaterialApp` przenika się przez `AnimatedTheme`, a język zmienia się w następnej klatce. Jeśli chcesz łagodnego przejścia, animuj pojedyncze teksty, a nie całe poddrzewo. Klucz zależny od języka na całym ekranie wymusza utworzenie go od nowa i kasuje stan, co zobaczysz w ćwiczeniu 2.

> **Pułapka:** delegat, którego `load` musi na coś czekać (tłumaczenia z pliku albo z sieci), zmienia zachowanie. Komentarz w `_LocalizationsState.load` mówi: „Don't rebuild the dependent widgets until the resources for the new locale have finished loading. Until then the old locale will continue to be used.” Przy delegacie z opóźnieniem 100 ms ekran jest tuż po zmianie nadal po polsku, a po 100 ms po angielsku. Przy starcie aplikacji Flutter wstrzymuje wtedy pierwszą klatkę (`deferFirstFrame`). Wrócisz do tego w modułach [1.6](06-web.md) i [1.8](08-z-serwera.md).

## 2. Zapamiętany wybór bez czekania

W Riverpodzie 2.7 odczyt preferencji był asynchroniczny (`SharedPreferencesAsync`), więc providery ustawień były `AsyncNotifier`, a to pociągnęło trzy rzeczy: wzorzec `AsyncValue(:final value, hasValue: true)` w korzeniu, czekanie na koniec `build` w `ustaw` (pułapka z nadpisaniem wyboru) i własny `ProviderContainer` przed `runApp`, żeby uniknąć mignięcia. To działa, ale da się zrobić prościej.

`shared_preferences` ma drugą klasę, **`SharedPreferencesWithCache`**. Tworzy się ją raz, asynchronicznie: `create` czyta wszystkie klucze z listy `allowList` do pamięci. Potem `getString` jest synchroniczne i czyta z pamięci, a `setString` od razu zmienia pamięć i dopiero potem zapisuje na platformie (`_cache[key] = value; return _platformMethods.setString(key, value);` w `shared_preferences/lib/src/shared_preferences_async.dart`). Jeśli obiekt powstanie w `main` przed `runApp`, provider języka może być zwykłym `Notifier` z synchronicznym `build`.

| | Riverpod 2.7 | ten moduł |
|---|---|---|
| magazyn | `SharedPreferencesAsync` | `SharedPreferencesWithCache` |
| provider | `AsyncNotifier<Locale?>` | `Notifier<String?>` |
| przed `runApp` | `ProviderContainer` + `await read(p.future)` | `await SharedPreferencesWithCache.create(...)` |
| w korzeniu | wzorzec `hasValue: true` | zwykła wartość |
| wyścig `build` z `ustaw` | trzeba czekać na `future` | nie istnieje: `build` jest synchroniczny |
| koszt | | lista kluczy znana z góry (`allowList`) |

### Provider, który trzeba podstawić

Obiekt preferencji powstaje w `main`, a providery muszą go dostać. Wzorzec znany z Riverpoda: provider, który bez podstawienia rzuca wyjątek, i `overrideWithValue` w `ProviderScope`. Utwórz `lib/m1_4/preferencje.dart`:

```dart
// plik: lib/m1_4/preferencje.dart
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'preferencje.g.dart';

/// Preferencje z pamięcią podręczną: odczyt jest synchroniczny.
/// Tworzy je main() przed runApp i podstawia przez overrideWithValue.
@Riverpod(keepAlive: true)
SharedPreferencesWithCache preferencje(Ref ref) =>
    throw UnimplementedError('Podstaw preferencje w ProviderScope(overrides:)');
```

Wyjątek z jasnym komunikatem jest lepszy niż wartość domyślna: test, który zapomni o podstawieniu, od razu powie, czego brakuje.

### Wybór użytkownika

Wybór to kod języka (`pl`, `en`) albo `null`, czyli „jak w systemie”. Zapis jest taki jak w 2.7: kod albo osobna wartość `system`, a brak zapisu oznacza wartość początkową z `--dart-define=JEZYK`. Odczyt ma jedną nową regułę. Zapis mógł powstać w innej wersji aplikacji: nowszej, która znała więcej języków, albo starszej, z językiem, który usunięto. `Locale('de')` w `MaterialApp.locale` dałoby wtedy po cichu język zapasowy, a przycisk „Deutsch” nie istniałby na ekranie, więc żaden przycisk nie byłby zaznaczony. Dlatego `build` przyjmuje tylko kody z `AppLocalizations.supportedLocales`, a każdą inną wartość, łącznie z `system`, traktuje jak „jak w systemie”:

```dart nocheck
    return switch (zapisany ?? jezykUruchomienia()?.languageCode) {
      final kod? when znane.contains(kod) => kod,
      // Brak wyboru, „system” albo język, którego ta wersja nie zna.
      _ => null,
    };
```

Wzorzec `final kod?` pasuje tylko do wartości różnej od `null` i od razu wiąże ją ze zmienną, a strażnik `when` sprawdza, czy aplikacja zna ten język. `ustaw` nie musi na nic czekać: zmienia stan i zapisuje. Interfejs reaguje od razu, bo `state = kod` powiadamia obserwatorów synchronicznie.

Ten sam plik zawiera jeszcze dwa providery, które omawia sekcja 3. Utwórz `lib/m1_4/jezyk.dart`:

<details><summary>Pełny plik: <code>lib/m1_4/jezyk.dart</code> (64 linie)</summary>

```dart
// plik: lib/m1_4/jezyk.dart
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';
import 'preferencje.dart';

part 'jezyk.g.dart';

/// Zapisana wartość „jak w systemie”, odróżniona od braku zapisu.
const jakWSystemie = 'system';

/// Wybór użytkownika: kod języka (pl, en) albo null, czyli „jak w systemie”.
@Riverpod(keepAlive: true)
class WybranyJezyk extends _$WybranyJezyk {
  static const klucz = 'przelacz.jezyk';

  @override
  String? build() {
    final zapisany = ref.watch(preferencjeProvider).getString(klucz);
    final znane = {
      for (final jezyk in AppLocalizations.supportedLocales) jezyk.languageCode,
    };
    return switch (zapisany ?? jezykUruchomienia()?.languageCode) {
      final kod? when znane.contains(kod) => kod,
      // Brak wyboru, „system” albo język, którego ta wersja nie zna.
      _ => null,
    };
  }

  Future<void> ustaw(String? kod) async {
    state = kod;
    await ref.read(preferencjeProvider).setString(klucz, kod ?? jakWSystemie);
  }
}

/// Lista języków systemu, aktualna także po zmianie w trakcie działania.
@Riverpod(keepAlive: true)
class JezykiSystemu extends _$JezykiSystemu with WidgetsBindingObserver {
  @override
  List<Locale> build() {
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    ref.onDispose(() => binding.removeObserver(this));
    return binding.platformDispatcher.locales;
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    state = locales ?? const [];
  }
}

/// Wartość dla MaterialApp.locale. Null: „jak w systemie”. Wybrany język
/// dostaje region z listy systemu, jeśli ten język w niej jest (en_GB).
@riverpod
Locale? jezykAplikacji(Ref ref) {
  final kod = ref.watch(wybranyJezykProvider);
  if (kod == null) return null;
  for (final systemowy in ref.watch(jezykiSystemuProvider)) {
    if (systemowy.languageCode == kod) return systemowy;
  }
  return Locale(kod);
}
```

</details>

To pierwsze providery w projekcie, więc pierwszy raz uruchom generator (opisany w [module 0.2 części 2](../../02-riverpod/00-start/02-projekt.md#5-build_runner)):

```console
$ dart run build_runner build
…
  Built with build_runner/aot in 19s; wrote 4 outputs.
```

Powstają `preferencje.g.dart` i `jezyk.g.dart` z `preferencjeProvider`, `wybranyJezykProvider`, `jezykiSystemuProvider` i `jezykAplikacjiProvider`.

> **Pułapka:** `SharedPreferencesWithCache` obsługuje tylko klucze z `allowList`. Gdy w kolejnej wersji dopiszesz klucz motywu i zapomnisz o liście, pierwszy odczyt rzuci `ArgumentError`: `przelacz.motyw is not included in the PreferencesFilter allowlist`. Lista w `main` musi rosnąć razem z ustawieniami.

## 3. „Jak w systemie” na żywo

W [module 1.1](01-wybor-jezyka.md) został jeszcze jeden brak: ekran „Skąd ten język?” czytał listę języków platformy w `build`, więc po zmianie w systemie, która nie zmieniała wyniku wyboru, pokazywał nieaktualną listę. Na ekranie wyboru języka ten problem jest poważniejszy. Pod „Jak w systemie” chcesz napisać, który język system daje dziś, także wtedy, gdy użytkownik wybrał polski i aplikacja nie przebudowuje się po zmianie systemu.

### Lista języków systemu jako provider

O zmianie listy języków Flutter powiadamia obserwatorów `WidgetsBinding` metodą `didChangeLocales`. Są trzy miejsca, w których można by jej szukać, i tylko jedno się nadaje:

- **`PlatformDispatcher.onLocaleChanged`** zajmuje już `WidgetsBinding` (`platformDispatcher.onLocaleChanged = handleLocaleChanged;` w `widgets/binding.dart`). Nadpisanie odcięłoby od zmian `MaterialApp`.
- **`AppLifecycleListener`** sam jest obserwatorem `WidgetsBinding`, ale udostępnia tylko wywołania cyklu życia (`onResume`, `onPause`, `onExitRequested`…). Wywołania dla języków nie ma.
- **`WidgetsBindingObserver`** to mixin z pustymi metodami, w tym `didChangeLocales(List<Locale>? locales)`. Dołączasz go do klasy i rejestrujesz obiekt przez `addObserver`. To jest właściwe miejsce.

Provider jest dobrym miejscem na taki obserwator, bo ma początek i koniec życia. `build` rejestruje notifier i zwraca bieżącą listę, `ref.onDispose` go wyrejestrowuje, a `didChangeLocales` ustawia nowy stan:

```dart nocheck
@Riverpod(keepAlive: true)
class JezykiSystemu extends _$JezykiSystemu with WidgetsBindingObserver {
  @override
  List<Locale> build() {
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    ref.onDispose(() => binding.removeObserver(this));
    return binding.platformDispatcher.locales;
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    state = locales ?? const [];
  }
}
```

Każdy widget, który obserwuje `jezykiSystemuProvider`, przebuduje się po zmianie listy, niezależnie od tego, czy zmienił się język aplikacji. Gdy użytkownik wybrał polski, a lista systemu zmieni się na `en-US`, aplikacja zostaje po polsku, ale podpis pod „Jak w systemie” zmienia się na „Teraz: English”.

> **Na desktopie:** zmiana dotrze tylko tam, gdzie platforma ją zgłasza. Według [modułu 1.1](01-wybor-jezyka.md#1-skąd-aplikacja-zna-języki-użytkownika) macOS i przeglądarka zgłaszają ją w trakcie działania, a Linux czyta listę tylko przy starcie silnika. Kod jest ten sam, różni się tylko to, czy `didChangeLocales` kiedykolwiek zostanie wywołane.

### Wybrany język z regionem systemu

Teraz problem z wprowadzenia. Brytyjczyk z listą `en-GB, en-US, en` wybiera w aplikacji „English”. Riverpod 2.7 przekazałby `MaterialApp` `Locale('en')`, resolver dostałby listę z tym jednym językiem, a `wybierzJezyk` nie miałby skąd wziąć regionu: daty `12/24/2026`. Wybór użytkownika dotyczy języka, a region to inna informacja, którą system zna. Provider `jezykAplikacji` łączy jedno z drugim: przy wybranym języku szuka go na liście systemu i bierze stamtąd region.

```dart nocheck
Locale? jezykAplikacji(Ref ref) {
  final kod = ref.watch(wybranyJezykProvider);
  if (kod == null) return null;
  for (final systemowy in ref.watch(jezykiSystemuProvider)) {
    if (systemowy.languageCode == kod) return systemowy;
  }
  return Locale(kod);
}
```

| Języki systemu | Wybór | `MaterialApp.locale` | `Localizations.localeOf` |
|---|---|---|---|
| `en-GB, en-US, en` | jak w systemie | `null` | `en-GB` (z `wybierzJezyk`) |
| `en-GB, en-US, en` | polski | `pl` | `pl` |
| `pl-PL, en-GB` | angielski | `en-GB` | `en-GB` |
| `pl-PL` | angielski | `en` | `en` |

Provider obserwuje listę systemu, więc region nadąża za systemem: jeśli Brytyjczyk usunie angielski z ustawień, aplikacja zostanie po angielsku, ale z formatami amerykańskimi (ćwiczenie 1).

## 4. Rama z providerem

Rama przykładów `AplikacjaPrzykladu` bierze język z `--dart-define` i zostaje bez zmian, bo używają jej wszystkie wcześniejsze moduły. Ten moduł ma własną ramę, `ConsumerWidget`, która różni się od wspólnej dwiema rzeczami: `locale` pochodzi z `jezykAplikacjiProvider`, a `builder` ustawia `Intl.defaultLocale` (o tym w sekcji 6). Utwórz `lib/m1_4/aplikacja_jezyka.dart`:

```dart
// plik: lib/m1_4/aplikacja_jezyka.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/wybor_jezyka.dart';
import 'jezyk.dart';

/// Rama przykładów z językiem z providera zamiast z --dart-define.
class AplikacjaJezyka extends ConsumerWidget {
  const AplikacjaJezyka({super.key, required this.ekran});

  final Widget ekran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.tytulAplikacji,
      theme: motyw(Brightness.light),
      darkTheme: motyw(Brightness.dark),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: ref.watch(jezykAplikacjiProvider),
      localeListResolutionCallback: wybierzJezyk,
      builder: (context, child) {
        // Tylko dla bibliotek, które formatują bez parametru języka.
        Intl.defaultLocale = Localizations.localeOf(context).toString();
        return child!;
      },
      debugShowCheckedModeBanner: false,
      home: ekran,
    );
  }
}
```

`localeListResolutionCallback: wybierzJezyk` zostaje, bo przy „jak w systemie” (`locale: null`) to on zachowuje region. Przy wybranym języku dostaje listę z jednym językiem, już z regionem z systemu.

## 5. Ekran wyboru języka

### Teksty

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "przelaczTytul": "Język aplikacji",
  "@przelaczTytul": {"description": "Tytuł ekranu wyboru języka (moduł 1.4)"},
  "przelaczJakWSystemie": "Jak w systemie",
  "@przelaczJakWSystemie": {"description": "Wybór języka: taki jak w systemie lub przeglądarce"},
  "przelaczTeraz": "Teraz: {jezyk}",
  "@przelaczTeraz": {
    "description": "Podpis pod „Jak w systemie”: który język daje dziś system",
    "placeholders": {"jezyk": {"type": "String", "example": "English"}}
  },
  "przelaczNazwaJezyka": "Polski",
  "@przelaczNazwaJezyka": {"description": "Nazwa TEGO języka zapisana w nim samym (nie tłumacz na inny język)"},
  "przelaczJezyk": "{kod, select, pl{polski} en{angielski} other{{kod}}}",
  "@przelaczJezyk": {
    "description": "Nazwa języka o podanym kodzie w języku tego pliku",
    "placeholders": {"kod": {"type": "String", "example": "en"}}
  },
  "przelaczNotatka": "Notatka do dziennika",
  "@przelaczNotatka": {"description": "Etykieta pola tekstowego; jego treść ma przetrwać zmianę języka"},
  "przelaczPodglad": "W innych językach",
  "@przelaczPodglad": {"description": "Nagłówek podglądu przykładowego zdarzenia w pozostałych językach"},
  "przelaczSekcjaStan": "Co widzi aplikacja",
  "@przelaczSekcjaStan": {"description": "Nagłówek sekcji diagnostycznej"},
  "przelaczJezykiSystemu": "Języki systemu (didChangeLocales)",
  "@przelaczJezykiSystemu": {"description": "Etykieta listy języków systemu; nie tłumacz nazwy w nawiasie"},
  "przelaczWybrany": "Język aplikacji (Localizations.localeOf)",
  "@przelaczWybrany": {"description": "Etykieta języka, którego używa aplikacja; nie tłumacz nazwy w nawiasie"},
  "przelaczIntl": "Domyślny język intl (Intl.defaultLocale)",
  "@przelaczIntl": {"description": "Etykieta globalnego języka pakietu intl; nie tłumacz nazwy w nawiasie"}
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "przelaczTytul": "App language",
  "przelaczJakWSystemie": "System language",
  "przelaczTeraz": "Currently: {jezyk}",
  "przelaczNazwaJezyka": "English",
  "przelaczJezyk": "{kod, select, pl{Polish} en{English} other{{kod}}}",
  "przelaczNotatka": "Log note",
  "przelaczPodglad": "In other languages",
  "przelaczSekcjaStan": "What the app sees",
  "przelaczJezykiSystemu": "System languages (didChangeLocales)",
  "przelaczWybrany": "App language (Localizations.localeOf)",
  "przelaczIntl": "Default intl locale (Intl.defaultLocale)"
```

Wygeneruj klasy (`flutter gen-l10n`). Dwa klucze nazywają języki i robią to na dwa sposoby:

- **`przelaczNazwaJezyka`** to nazwa języka pliku zapisana w nim samym („Polski”, „English”). Ekran czyta ją przez `lookupAppLocalizations(jezyk)`, tak jak w Riverpodzie 2.7: dzięki temu użytkownik, który przypadkiem przełączył aplikację na nieznany sobie język, znajdzie swój.
- **`przelaczJezyk`** to nazwa języka o podanym kodzie **w bieżącym języku** („angielski” po polsku, „Polish” po angielsku). Tego nie da się wziąć z innego pliku ARB, bo słowo „angielski” istnieje tylko po polsku. Komunikat to `select` po kodzie języka z gałęzią `other{{kod}}`: język dodany bez uzupełnienia tego komunikatu pokaże przynajmniej swój kod. W [module 1.5](05-rtl.md) dopiszesz tu arabski.

### Ekran

Ekran ma cztery części. Pierwsza to wybór w `RadioGroup`. Od Fluttera 3.35 parametry `groupValue` i `onChanged` w `RadioListTile` są przestarzałe (`'Use a RadioGroup ancestor to manage group value instead.'` w `material_ui/lib/src/radio_list_tile.dart`): wartość i reakcję na zmianę trzyma jeden `RadioGroup` nad wszystkimi przyciskami. Typ wartości to `String?`, a „jak w systemie” to przycisk z wartością `null`. Podpis pod nim mówi, co dałby system. Ekran liczy to tak samo jak resolver: najpierw `wybierzJezyk`, a gdy ten zwróci `null`, domyślny algorytm Fluttera.

```dart nocheck
    // Co dałby system, gdyby użytkownik wybrał „jak w systemie”.
    final zSystemu =
        wybierzJezyk(systemowe, obslugiwane) ??
        basicLocaleListResolution(systemowe, obslugiwane);
```

Druga część to `TextField` z notatką do dziennika. Nie robi nic poza tym, że ma stan, który powinien przetrwać zmianę języka (sekcja 1, punkt 4).

Trzecia część to podgląd: zdarzenie z dziennika w każdym języku poza bieżącym. Służy do tego **`Localizations.override`**, który wstawia w drzewo nowy widget `Localizations` z innym językiem i tymi samymi delegatami co najbliższy przodek. Wszystko pod nim, łącznie z `context.l10n`, `MaterialLocalizations` i `context.jezykFormatow` z modułu 1.3, widzi ten język:

```dart nocheck
          for (final jezyk in obslugiwane)
            if (jezyk.languageCode != aktualny.languageCode)
              Localizations.override(
                context: context,
                locale: jezyk,
                child: const _Probka(),
              ),
```

`_Probka` nie wie, że jest w podglądzie: to zwykły `StatelessWidget`, który bierze teksty z `context.l10n`, a format daty z `context.jezykFormatow`. Tak samo możesz pokazać w innym języku dowolny fragment ekranu, np. wydruk dla klienta zagranicznego. `Localizations` ustawia też `Directionality` dla swojego poddrzewa, więc w module 1.5 podgląd po arabsku sam ułoży się od prawej do lewej w środku polskiego ekranu.

> **Na webie:** `Localizations.override` ma skutek uboczny poza drzewem. Każdy widget `Localizations` po wczytaniu języka zgłasza go silnikowi (`platformDispatcher.setApplicationLocale` w setterze `locale` w `localizations.dart`), także ten z podglądu. Silnik webowy wpisuje ten język do atrybutu `lang` elementu `<html>` (`full_page_embedding_strategy.dart`). W tym przykładzie zbudowanym na web z `JEZYK=pl` strona ma po starcie `lang="en"`, bo podgląd angielski wczytał się po polskiej aplikacji, a po przełączeniu na angielski `lang="pl"`. Czytnik ekranu i tłumacz przeglądarki dostają wtedy złą informację o języku strony. Jeśli to ważne, pokazuj podgląd bez `Localizations.override`, np. przez `lookupAppLocalizations(jezyk)` i jawny język formatów. Atrybutem `lang` zajmie się [moduł 1.6](06-web.md).

Czwarta część to diagnostyka: lista języków systemu z `jezykiSystemuProvider`, `Localizations.localeOf(context)` i `Intl.defaultLocale`. Utwórz `lib/m1_4/przelaczanie.dart`. `main` tworzy preferencje przed `runApp` i podstawia je przez `overrideWithValue`. `WidgetsFlutterBinding.ensureInitialized()` jest potrzebne z tego samego powodu co w Riverpodzie 2.7: korzystamy z wtyczki przed `runApp`.

<details><summary>Pełny plik: <code>lib/m1_4/przelaczanie.dart</code> (151 linii)</summary>

```dart
// plik: lib/m1_4/przelaczanie.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../m1_2/dziennik.dart';
import '../m1_3/jezyk_formatow.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/wybor_jezyka.dart';
import 'aplikacja_jezyka.dart';
import 'jezyk.dart';
import 'preferencje.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Jeden odczyt przed runApp, potem już tylko pamięć podręczna.
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {WybranyJezyk.klucz},
    ),
  );
  runApp(
    ProviderScope(
      overrides: [preferencjeProvider.overrideWithValue(preferencje)],
      child: const AplikacjaJezyka(ekran: EkranJezyka()),
    ),
  );
}

/// Wybór języka: „jak w systemie” albo konkretny, zmiana w locie.
class EkranJezyka extends ConsumerWidget {
  const EkranJezyka({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final wybor = ref.watch(wybranyJezykProvider);
    final systemowe = ref.watch(jezykiSystemuProvider);
    const obslugiwane = AppLocalizations.supportedLocales;
    // Co dałby system, gdyby użytkownik wybrał „jak w systemie”.
    final zSystemu =
        wybierzJezyk(systemowe, obslugiwane) ??
        basicLocaleListResolution(systemowe, obslugiwane);
    final aktualny = Localizations.localeOf(context);
    final motyw = Theme.of(context);
    final naglowek = motyw.textTheme.titleSmall?.copyWith(
      color: motyw.colorScheme.primary,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.przelaczTytul)),
      body: ListView(
        children: [
          RadioGroup<String?>(
            groupValue: wybor,
            onChanged: (kod) =>
                ref.read(wybranyJezykProvider.notifier).ustaw(kod),
            child: Column(
              children: [
                RadioListTile<String?>(
                  value: null,
                  title: Text(l10n.przelaczJakWSystemie),
                  subtitle: Text(
                    l10n.przelaczTeraz(
                      lookupAppLocalizations(zSystemu).przelaczNazwaJezyka,
                    ),
                  ),
                ),
                for (final jezyk in obslugiwane)
                  RadioListTile<String?>(
                    value: jezyk.languageCode,
                    // Nazwa w tym języku i w bieżącym: „English”, „angielski”.
                    title: Text(
                      lookupAppLocalizations(jezyk).przelaczNazwaJezyka,
                    ),
                    subtitle: Text(l10n.przelaczJezyk(jezyk.languageCode)),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: InputDecoration(labelText: l10n.przelaczNotatka),
            ),
          ),
          _Naglowek(l10n.przelaczPodglad, styl: naglowek),
          for (final jezyk in obslugiwane)
            if (jezyk.languageCode != aktualny.languageCode)
              Localizations.override(
                context: context,
                locale: jezyk,
                child: const _Probka(),
              ),
          _Naglowek(l10n.przelaczSekcjaStan, styl: naglowek),
          _Wiersz(
            l10n.przelaczJezykiSystemu,
            systemowe.map((jezyk) => jezyk.toLanguageTag()).join(', '),
          ),
          _Wiersz(l10n.przelaczWybrany, aktualny.toLanguageTag()),
          _Wiersz(l10n.przelaczIntl, '${Intl.defaultLocale}'),
        ],
      ),
    );
  }
}

/// Przykładowe zdarzenie z dziennika w języku najbliższego Localizations.
class _Probka extends StatelessWidget {
  const _Probka();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListTile(
      title: Text(l10n.arbDodalZadania(ala.imie, ala.rodzaj.name, 3)),
      subtitle: Text(
        DateFormat.yMMMMEEEEd(context.jezykFormatow)
            .format(DateTime(2026, 12, 24)),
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

Uruchom przykład, wpisz coś w notatce i przełącz język:

```console
$ flutter run -d chrome -t lib/m1_4/przelaczanie.dart --dart-define=JEZYK=pl
```

![Ekran „Język aplikacji” po polsku: zaznaczony „Polski”, pod „Jak w systemie” napis „Teraz: English”, pod nazwami języków ich polskie nazwy „angielski” i „polski”; notatka „Spotkanie o 10”; podgląd „Ala added 3 tasks”, „Thursday, December 24, 2026”; diagnostyka: języki systemu en-GB, en-US, en, język aplikacji pl, Intl.defaultLocale pl](img/m1_4_jezyk_pl.png)

Nic nie zapisano, więc obowiązuje `JEZYK=pl`. Przeglądarka zgłasza `en-GB, en-US, en`, dlatego „Jak w systemie” dałoby angielski. Kliknij „English”:

![Ten sam ekran po kliknięciu „English”: tytuł „App language”, notatka „Spotkanie o 10” bez zmian pod etykietą „Log note”, podgląd po polsku „Ala dodała 3 zadania”, „czwartek, 24 grudnia 2026”; język aplikacji en-GB, Intl.defaultLocale en_GB](img/m1_4_jezyk_en.png)

Notatka została, a język aplikacji to `en-GB`, nie `en`: region pochodzi z listy przeglądarki. Podgląd pokazuje teraz polski. Odśwież stronę: aplikacja wraca po angielsku, bo wybór leży w `localStorage`.

## 6. `Intl.defaultLocale`

[Moduł 1.3](03-formaty.md#9-intldefaultlocale) wyjaśnił, dlaczego Flutter nie ustawia `Intl.defaultLocale`, i ustalił zasadę: we własnym kodzie zawsze podawaj język jawnie. Zostaje kod, którego nie piszesz: biblioteka, która formatuje datę przez `DateFormat.yMd()` bez języka i nie daje go podać. Dla niej trzeba ustawić wartość globalną, i to w miejscu, które zna wynik wyboru języka, a nie tylko wartość z providera (przy „jak w systemie” provider ma `null`).

Takim miejscem jest `builder` w `MaterialApp`. Jego wynik `WidgetsApp` wstawia pod `Localizations` (w `app.dart` całe drzewo z `builder` trafia jako `child` do `Localizations(isApplicationLevel: true, …)`), więc `Localizations.localeOf(context)` w nim działa, a sam `builder` zależy od `Localizations` i wykona się po każdej zmianie języka, zanim przebudują się ekrany pod nim:

```dart nocheck
      builder: (context, child) {
        // Tylko dla bibliotek, które formatują bez parametru języka.
        Intl.defaultLocale = Localizations.localeOf(context).toString();
        return child!;
      },
```

Ostatni wiersz ekranu pokazuje wynik: `pl` po starcie i `en_GB` po wybraniu angielskiego. Zapis z podkreśleniem, który daje `toString()`, to ten sam, którego używa `jezykFormatow`.

> **Pułapka:** wartość globalna nie wie nic o `Localizations.override`. W angielskim podglądzie w polskiej aplikacji `DateFormat.yMMMMd()` bez języka daje „24 grudnia 2026”, a z `Localizations.localeOf(context)` „December 24, 2026”. Dlatego `Intl.defaultLocale` to tylko zabezpieczenie dla cudzego kodu. Własny kod, także `_Probka`, podaje język jawnie.

## 7. Testy z preferencjami

Testy potrzebują `SharedPreferencesWithCache`, a ten, jak każda klasa `shared_preferences`, rozmawia z implementacją platformy. W testach jej nie ma, ale pakiet `shared_preferences_platform_interface` ma implementację w pamięci. Pakiet jest już w projekcie jako zależność pośrednia; żeby importować go w testach (bez uwagi analizatora `depend_on_referenced_packages`), dodaj go jako zależność deweloperską:

```console
$ flutter pub add dev:shared_preferences_platform_interface
…
Changed 1 dependency!
```

```diff
   flutter_lints: ^6.0.0
   build_runner: ^2.17.1
   riverpod_generator: ^4.0.10
+  shared_preferences_platform_interface: ^2.4.2
 
 flutter:
   generate: true
```

Plik `test/flutter_test_config.dart` jest wykonywany przed testami każdego pliku w katalogu `test/` (mechanizm `testExecutable` z `flutter_test`, znany z [modułu 2.3 części 2](../../02-riverpod/02-aplikacja/03-sesja.md)). Ustawia pusty magazyn w pamięci przed każdym testem:

```dart
// plik: test/flutter_test_config.dart
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Wspólne dla wszystkich testów: shared_preferences w pamięci, puste
/// przed każdym testem.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  await testMain();
}
```

Testy ekranu tworzą preferencje tak jak `main` i podstawiają je w `ProviderScope`. „Ponowne uruchomienie” to nowe `SharedPreferencesWithCache` nad tym samym magazynem w pamięci. Najważniejszy test przechodzi drogę użytkownika: notatka, kliknięcie „English”, sprawdzenie tekstów, notatki, podglądu i zapisu:

```dart nocheck
    await tester.enterText(find.byType(TextField), 'Spotkanie o 10');

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('App language'), findsOneWidget);
    expect(find.text('Spotkanie o 10'), findsOneWidget);
    expect(find.text('Log note'), findsOneWidget);
    expect(find.text('Ala dodała 3 zadania'), findsOneWidget);
    expect(preferencje.getString(WybranyJezyk.klucz), 'en');
```

`getString` po `setString` nie wymaga `await`, bo pamięć podręczna zmienia się od razu.

```console
$ flutter test -j 2 test/m1_4
…
00:02 +21: All tests passed!
```

Pozostałe testy sprawdzają stan początkowy ekranu, region z systemu, zmianę listy systemu, zapis, nieznany zapisany język oraz fakty z sekcji 1, 2 i 6.

## Ćwiczenia

### Ćwiczenie 1: Brytyjczyk bez angielskiego (Przewidź wynik)

System ma listę `pl-PL, en-GB`. Użytkownik wybiera w aplikacji „English”. Jaki będzie `Localizations.localeOf` i jak `MaterialLocalizations` sformatuje 24 grudnia 2026? Potem użytkownik usuwa angielski z ustawień systemu i zostaje `pl-PL`. Co zmieni się w aplikacji?

<details>
<summary>Odpowiedź</summary>

Najpierw `en-GB` i data `24/12/2026`: `jezykAplikacji` znajduje angielski na liście systemu i bierze go razem z regionem. Po zmianie systemu `jezykiSystemuProvider` dostaje nową listę, `jezykAplikacji` nie znajduje już angielskiego i zwraca `Locale('en')`. Aplikacja zostaje po angielsku, bo to wybór użytkownika, ale `localeOf` to `en`, a data `12/24/2026`.

</details>

### Ćwiczenie 2: Odświeżanie na siłę (Znajdź błąd)

Ktoś uznał, że zmiana języka „może nie odświeżyć wszystkiego”, i owinął ekran w `KeyedSubtree` z kluczem zależnym od języka:

```dart nocheck
    return KeyedSubtree(
      // ❌ Nowy klucz po zmianie języka: nowe elementy i nowy stan.
      key: ValueKey(ref.watch(wybranyJezykProvider)),
```

Teksty zmieniają się poprawnie. Co zgłoszą użytkownicy?

<details>
<summary>Odpowiedź</summary>

Że po zmianie języka znika wszystko, co wpisali, a listy wracają na początek. Inny klucz w tym samym miejscu drzewa to dla Fluttera inny widget: stare elementy i ich obiekty `State` są usuwane, nowe tworzone od zera, łącznie z kontrolerem `TextField`. Klucz jest niepotrzebny: jak pokazała sekcja 1, każdy widget, który czyta język w `build`, przebuduje się sam.

</details>

### Ćwiczenie 3: Propozycja języka (Zadanie)

Użytkownik wybrał kiedyś polski, a dziś pierwszy znany aplikacji język jego systemu to angielski. Aplikacja chce wyświetlić baner „Twój system używa języka English. Przełączyć?”. Napisz w `lib/m1_4/cwiczenie_propozycja.dart` funkcję `propozycjaJezyka(String? wybor, List<Locale> systemowe, Iterable<Locale> obslugiwane)`, która zwraca język do zaproponowania albo `null`. Przy „jak w systemie” nie ma czego proponować.

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: lib/m1_4/cwiczenie_propozycja.dart
import 'package:material_ui/material_ui.dart';

/// Język do zaproponowania użytkownikowi, który wybrał [wybor] ręcznie,
/// a system mówi dziś innym językiem aplikacji. Null: nie ma czego proponować.
Locale? propozycjaJezyka(
  String? wybor,
  List<Locale> systemowe,
  Iterable<Locale> obslugiwane,
) {
  if (wybor == null) return null; // „jak w systemie”: system już decyduje
  final znane = {for (final jezyk in obslugiwane) jezyk.languageCode};
  for (final jezyk in systemowe) {
    if (!znane.contains(jezyk.languageCode)) continue;
    // Pierwszy znany język systemu: proponuj, jeśli inny niż wybrany.
    return jezyk.languageCode == wybor ? null : jezyk;
  }
  return null;
}
```

Funkcja patrzy tylko na pierwszy język systemu, który zna aplikacja, bo tak samo wybiera `wybierzJezyk`: języki, których aplikacja nie zna, pomija. Zwraca go z regionem, ale po przyjęciu propozycji wywołaj `ustaw(propozycja.languageCode)`: region i tak przyjdzie z systemu przez `jezykAplikacji`. W ekranie wywołasz ją z `ref.watch(wybranyJezykProvider)` i `ref.watch(jezykiSystemuProvider)`, więc baner pojawi się sam, gdy system zmieni język.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Uwagi |
|---|---|---|
| zmiana `MaterialApp.locale` | `LocalizationsResolver` → `Localizations.load` → przebudowa zależnych | stan ekranu zostaje |
| `_LocalizationsScope` | `InheritedWidget` z zasobami języka | przebudowuje tylko widgety z `Localizations.of`/`localeOf` |
| `SynchronousFuture` w `load` | nowy język w tej samej klatce | delegat asynchroniczny: stary język do końca wczytywania |
| klucz zależny od języka | nowe elementy i nowy `State` | nie rób tego |
| `SharedPreferencesWithCache.create(cacheOptions:)` | jeden odczyt, potem `get*` synchronicznie | tylko klucze z `allowList` |
| provider rzucający + `overrideWithValue` | wartość utworzona w `main` | test bez podstawienia od razu się wywróci |
| `Notifier<String?>` | wybór: kod albo `null` („jak w systemie”) | nieznany zapis → `null` |
| `WidgetsBindingObserver.didChangeLocales` | zmiana listy języków systemu | w providerze: `addObserver` w `build`, `removeObserver` w `onDispose` |
| `AppLifecycleListener` | tylko cykl życia | brak wywołania dla języków |
| `jezykAplikacji` | wybrany język z regionem z systemu | `pl-PL, en-GB` + „English” → `en_GB` |
| `RadioGroup<T>` | wartość i `onChanged` dla grupy | `groupValue` w `RadioListTile` przestarzałe od 3.35 |
| `lookupAppLocalizations(j).klucz` | tekst w języku `j` | nazwa języka w nim samym |
| `select` po kodzie języka | nazwa języka w bieżącym języku | `other{{kod}}` na nowe języki |
| `Localizations.override(context:, locale:)` | fragment drzewa w innym języku | ustawia też `Directionality`; na webie zmienia `<html lang>` |
| `MaterialApp.builder` | miejsce pod `Localizations` | tu ustaw `Intl.defaultLocale`, jeśli musisz |
| `test/flutter_test_config.dart` | `testExecutable` dla wszystkich testów | `InMemorySharedPreferencesAsync.empty()` |

## Podsumowanie

1. Zmiana języka to nowy parametr `locale`. `Localizations` wczytuje zasoby (przy delegatach synchronicznych w tej samej klatce) i przebudowuje tylko widgety, które od niego zależą. Struktura drzewa zostaje, więc stan ekranu przetrwa, o ile nie zmienisz kluczy.
2. `SharedPreferencesWithCache` utworzone przed `runApp` pozwala trzymać wybór języka w zwykłym `Notifier`, bez `AsyncValue` i bez wyścigu między `build` a `ustaw`. Kosztem jest lista kluczy w `allowList`.
3. Zapis, którego aplikacja nie rozumie (język z innej wersji), odczytuj jak „jak w systemie”, a nie jak wymuszony język.
4. Listę języków systemu na bieżąco daje provider z `WidgetsBindingObserver.didChangeLocales`. Dzięki niemu podpis „Jak w systemie” jest aktualny, a wybrany język dostaje region z systemu.
5. `Localizations.override` pokazuje fragment ekranu w innym języku, razem z kierunkiem pisma. Na webie zmienia przy tym atrybut `lang` strony.
6. `Intl.defaultLocale` ustawiaj tylko dla cudzego kodu, w `MaterialApp.builder`, z `Localizations.localeOf`. Wewnątrz `Localizations.override` wartość globalna jest nieprawdziwa, więc własny kod zawsze podaje język jawnie.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.3 Daty, liczby i tekst w języku użytkownika](03-formaty.md) · **Następny moduł:** [1.5 Arabski: pismo od prawej do lewej](05-rtl.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
