---
id: "3.1"
title: "Rozmiar i start"
difficulty: "advanced"
section: "03-wdrozenie"
prerequisites:
  - "Dane w przeglądarce"
  - "JavaScript czy WebAssembly"
  - "Języki na webie"
---

# 3.1 Rozmiar i start

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** [Dane w przeglądarce](../02-interop/04-dane.md), [JavaScript czy WebAssembly](../01-przegladarka/01-js-czy-wasm.md); z części 3 [Języki na webie](../../03-jezyki-i-motywy/01-jezyki/06-web.md)
- **Cele nauki:**
  1. Wiedzieć, które pliki pobiera przeglądarka przed pierwszą klatką i na które z nich masz wpływ
  2. Wydzielić rzadko używany ekran do osobnego pliku przez `deferred as` i `loadLibrary`, obsłużyć błąd pobierania i zmierzyć zysk
  3. Sprawdzić przez `--dump-info`, które pakiety zajmują miejsce w `main.dart.js`
  4. Rozumieć przycinanie czcionek ikon i jego pułapkę z ikoną wybieraną w trakcie działania
  5. Odczytać stos wywołań z buildu release dzięki mapie źródeł
  6. Zbudować ekran ładowania w `index.html` i `flutter_bootstrap.js` z kolorami motywu i tekstami z ARB, i zmierzyć, co zmienia

---

Zanim Flutter narysuje pierwszą klatkę, przeglądarka musi pobrać kilka megabajtów: program w `main.dart.js` albo `main.dart.wasm`, silnik graficzny i czcionki. Do tego czasu użytkownik patrzy na pustą stronę. [Moduł 1.1](../01-przegladarka/01-js-czy-wasm.md) porównał kompilatory i pokazał, że wybór WebAssembly skraca start. Ten moduł zajmuje się resztą: co możesz zmniejszyć we własnym programie, jak sprawdzić, co w nim siedzi, i co pokazać użytkownikowi, zanim wszystko przyjdzie.

Odchudzanie na wyczucie, czyli usuwanie pakietów, które wyglądają na ciężkie, rzadko daje dużo. Ekran, którego prawie nikt nie otwiera, i tak trafia do głównego pliku, jeśli prowadzi do niego zwykły import, a bez pomiaru nie wiadomo, ile z bajtów to twój kod i jego zależności, a ile silnik, na którego rozmiar masz ograniczony wpływ.

Przykładem jest lista przepisów z przyciskiem, który otwiera ekran danych z [modułu 2.4](../02-interop/04-dane.md). Ten ekran ciągnie za sobą `drift` i `sqlite3`, a większość użytkowników go nie otworzy. Wydzielisz go do osobnego pliku, zmierzysz zysk, sprawdzisz, co przeniósł kompilator, a na koniec dodasz ekran ładowania i zobaczysz, jak zmienia metryki startu.

## 1. Co przeglądarka pobiera na starcie

Zbuduj przykład tego modułu (kod w sekcji 2) z opcją `--no-web-resources-cdn`. Jak w [module 1.1](../01-przegladarka/01-js-czy-wasm.md#3-pomiar-startu-i-klatek), CanvasKit i czcionka Roboto trafiają wtedy do `build/web`, więc pomiar nie zależy od serwerów Google:

```console
$ flutter build web -t lib/m3_1/start.dart --no-web-resources-cdn
```

Chrome otwierający tę stronę pobrał przed pierwszą klatką dwanaście plików. Rozmiary w bajtach, tak jak leżą w `build/web`:

| Plik | Rozmiar | Skąd się wziął |
|---|---|---|
| `index.html` | 4 183 | `web/index.html` |
| `flutter_bootstrap.js` | 15 968 | `web/flutter_bootstrap.js` z wstawionym loaderem |
| `kuchnia.js` | 1 015 | `web/kuchnia.js` ([moduł 2.1](../02-interop/01-js-interop.md)) |
| `manifest.json`, `favicon.png`, `icons/Icon-192.png` | 908, 917, 5 292 | `web/` |
| `main.dart.js` | 2 658 946 | twój program, framework i silnik webowy |
| `canvaskit/chromium/canvaskit.js` | 86 270 | CanvasKit |
| `canvaskit/chromium/canvaskit.wasm` | 5 463 539 | CanvasKit |
| `assets/FontManifest.json` | 158 | lista czcionek |
| `assets/fonts/MaterialIcons-Regular.otf` | 1 560 | ikony, przycięte (sekcja 4) |
| `assets/fonts/fallback/Roboto-Regular.ttf` | 171 676 | czcionka zapasowa |

Dwa pliki dominują: CanvasKit (5,5 MB) i `main.dart.js` (2,7 MB). Na CanvasKit nie masz wpływu poza wyborem renderera: wariant WebAssembly ze Skwasm jest o jedną trzecią mniejszy ([moduł 1.1](../01-przegladarka/01-js-czy-wasm.md#ile-to-waży)). Na `main.dart.js` masz wpływ: to kod, który importujesz. Reszta to kilkaset kilobajtów.

Skrypt pomiarowy z modułu 1.1 policzył, że pierwsza wizyta przesłała 8 413 778 bajtów, razem z nagłówkami. Przeładowanie strony przesłało tyle samo. `tool/serwer.dart` z [modułu 1.2](../01-przegladarka/02-adres.md) nie kompresuje plików i nie wysyła żadnych nagłówków, po których przeglądarka mogłaby sprawdzić, czy jej kopia jest aktualna (`Last-Modified`, `ETag`), więc każde przeładowanie pobiera wszystko od nowa. Kompresję i pamięć podręczną dostanie serwer w [module 3.2](02-pwa-i-serwer.md). Ten moduł zajmuje się samymi plikami.

## 2. Odroczone ładowanie: `deferred as` i `loadLibrary`

Dart pozwala zaimportować bibliotekę z dopiskiem `deferred as prefiks`. Kod takiej biblioteki nie jest dostępny od razu: najpierw trzeba wywołać `prefiks.loadLibrary()`, które zwraca `Future`. dart2js wykorzystuje to do podziału programu. Kod używany tylko przez odroczoną bibliotekę trafia do osobnego pliku, który przeglądarka pobiera dopiero przy `loadLibrary()`.

[Moduł 1.6 części 3](../../03-jezyki-i-motywy/01-jezyki/06-web.md#4-odroczone-ładowanie-tłumaczeń) sprawdził ten mechanizm na tłumaczeniach i wyszło, że się nie opłaca: części językowe są małe, a każdy użytkownik i tak pobiera jedną z nich. Odroczenie ma sens w odwrotnej sytuacji: duży kawałek programu, którego większość użytkowników nie potrzebuje. Ekran danych z modułu 2.4 pasuje do tego opisu.

### Ekran z biblioteki odroczonej

Widget `Odroczony` dostaje dwie funkcje. `zaladuj` pobiera kod (w praktyce to `loadLibrary`), a `buduj` tworzy ekran, gdy kod już jest. Do tego czasu `FutureBuilder` pokazuje kółko postępu. Pobieranie może się nie udać, na przykład gdy użytkownik stracił sieć, więc widget pokazuje wtedy błąd i przycisk ponowienia, który wywołuje `zaladuj` jeszcze raz:

```dart
// plik: lib/m3_1/odroczony.dart
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

/// Ekran z biblioteki odroczonej: najpierw pobiera jej kod (`zaladuj`,
/// czyli `loadLibrary`), potem buduje ekran (`buduj`). Gdy pobieranie
/// się nie uda, pokazuje błąd i przycisk ponowienia.
class Odroczony extends StatefulWidget {
  const Odroczony({super.key, required this.zaladuj, required this.buduj});

  final Future<void> Function() zaladuj;
  final WidgetBuilder buduj;

  @override
  State<Odroczony> createState() => _OdroczonyState();
}

class _OdroczonyState extends State<Odroczony> {
  late Future<void> _ladowanie = widget.zaladuj();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _ladowanie,
      builder: (context, stan) {
        if (stan.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (stan.hasError) {
          final l10n = context.l10n;
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 16,
                children: [
                  Text(l10n.rozmiarBladPobierania),
                  FilledButton(
                    onPressed: () => setState(() {
                      _ladowanie = widget.zaladuj();
                    }),
                    child: Text(l10n.rozmiarPonow),
                  ),
                ],
              ),
            ),
          );
        }
        return widget.buduj(context);
      },
    );
  }
}
```

> **Jak czytać kod.** Pełne pliki zaczynają się komentarzem `// plik: …` ze ścieżką w projekcie; w samym pliku tego komentarza nie ma. Zmiany w plikach, które już istnieją, pokazuje blok `diff`: linie z `+` dopisujesz, z `-` usuwasz, a `…` oznacza pominięty fragment bez zmian.

`late` przy polu `_ladowanie` sprawia, że `zaladuj` wywoła się przy pierwszym odczycie pola, czyli w pierwszym `build`, a nie przy każdym. Gdyby `future: widget.zaladuj()` stało w `build`, każda przebudowa zaczynałaby pobieranie od nowa.

> **Pułapka:** krótszy zapis przycisku, `setState(() => _ladowanie = widget.zaladuj())`, wygląda niewinnie, ale test ponowienia (sekcja 2, „Testy”) pada wtedy z asercją „setState() callback argument returned a Future.”. Funkcja strzałkowa zwraca wartość wyrażenia, a wartością przypisania jest przypisany `Future`. `setState` w trybie debug sprawdza, czy funkcja nie zwróciła `Future`, bo to zwykle znak, że ktoś zrobił w niej pracę asynchroniczną. Nawiasy klamrowe sprawiają, że funkcja nic nie zwraca.

Ekran startowy to lista przepisów z [modułu 1.2](../01-przegladarka/02-adres.md) i przycisk w pasku aplikacji. Ekran danych z modułu 2.4 jest importowany z `deferred as laboratorium`:

```dart
// plik: lib/m3_1/start.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/dane.dart';
import '../m2_4/dane.dart' deferred as laboratorium;
import '../wspolne/aplikacja.dart';
import 'odroczony.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartu())));
}

/// Lista przepisów. Ekran danych z modułu 2.4 (drift, shared_preferences)
/// leży w bibliotece odroczonej: jego kod przeglądarka pobiera dopiero
/// po kliknięciu przycisku.
class EkranStartu extends StatelessWidget {
  const EkranStartu({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tytulAplikacji),
        actions: [
          IconButton(
            tooltip: l10n.rozmiarDane,
            icon: const Icon(Icons.storage),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => Odroczony(
                  zaladuj: laboratorium.loadLibrary,
                  buduj: (context) => laboratorium.EkranDanych(),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        children: [
          for (final przepis in przepisy)
            ListTile(
              title: Text(przepis.nazwa),
              subtitle: Text(l10n.adresMinuty(przepis.minuty)),
            ),
        ],
      ),
    );
  }
}
```

`laboratorium.EkranDanych()` stoi bez `const`, choć konstruktor jest stały. Z `const` analizator zgłasza błąd „Deferred classes can't be created with 'const'.”: stała musi istnieć od startu programu, a klasa przyjdzie dopiero z częścią. `laboratorium.loadLibrary` jest przekazane bez nawiasów, jako funkcja; kompilator na to pozwala. Gdy używasz `go_router` ([podstawy 4.2](../../01-podstawy/04-nawigacja/02-go-router.md)), ten sam `Odroczony` stawiasz w `builder` trasy.

### Teksty

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "rozmiarDane": "Dane w przeglądarce",
  "@rozmiarDane": {"description": "Podpowiedź przycisku otwierającego ekran danych z biblioteki odroczonej (moduł 3.1)"},
  "rozmiarBladPobierania": "Nie udało się pobrać tej części aplikacji.",
  "@rozmiarBladPobierania": {"description": "Błąd loadLibrary: część aplikacji nie przyszła z serwera (moduł 3.1)"},
  "rozmiarPonow": "Spróbuj ponownie",
  "@rozmiarPonow": {"description": "Przycisk ponownego pobrania części aplikacji (moduł 3.1)"},
  "rozmiarLadowaniePobieranie": "Pobieranie aplikacji…",
  "@rozmiarLadowaniePobieranie": {"description": "Ekran ładowania w index.html przed pobraniem programu; kopiowany do index.html, test pilnuje zgodności (moduł 3.1)"},
  "rozmiarLadowanieStart": "Uruchamianie…",
  "@rozmiarLadowanieStart": {"description": "Ekran ładowania w index.html po pobraniu programu, do pierwszej klatki; kopiowany do index.html (moduł 3.1)"},
  "rozmiarNajszybszy": "Najszybszy przepis do {minuty} min",
  "@rozmiarNajszybszy": {"description": "Przycisk przykładu z celowym błędem do odczytu przez mapę źródeł (moduł 3.1)", "placeholders": {"minuty": {"type": "int"}}}
```

i do `lib/l10n/app_en.arb`:

```json
  "rozmiarDane": "Data in the browser",
  "rozmiarBladPobierania": "Could not download this part of the app.",
  "rozmiarPonow": "Try again",
  "rozmiarLadowaniePobieranie": "Downloading the app…",
  "rozmiarLadowanieStart": "Starting…",
  "rozmiarNajszybszy": "Fastest recipe up to {minuty} min"
```

Klucze `rozmiarLadowanie…` przydadzą się w sekcji 6, a `rozmiarNajszybszy` w sekcji 5. Po zmianach uruchom `flutter gen-l10n`.

### Jak to działa: części programu

Po buildzie w `build/web` obok `main.dart.js` leży `main.dart.js_1.part.js`. Mapę części kompilator zapisuje w samym `main.dart.js`:

```console
$ grep -o 'deferredLibraryParts:{[^}]*}' build/web/main.dart.js
deferredLibraryParts:{laboratorium:[0]}
$ grep -o 'deferredPartUris:\[[^]]*\]' build/web/main.dart.js
deferredPartUris:["main.dart.js_1.part.js"]
```

Biblioteka `laboratorium` potrzebuje jednej części o indeksie 0, czyli pliku `main.dart.js_1.part.js`. Po kliknięciu przycisku Chrome pobrał właśnie ten plik i nic więcej. (Plików `drift_worker.js` i `sqlite3.wasm` nie widać w tej liście, bo pobiera je wątek roboczy `drift`, a nie strona.)

### Ile to daje

Ten sam ekran startowy zbudowany raz ze zwykłym importem, a raz z odroczonym. Rozmiary w bajtach, w nawiasie po `gzip -9`:

| Plik | Zwykły import | `deferred as` |
|---|---|---|
| `main.dart.js` | 3 178 684 (915 530) | 2 658 946 (758 344) |
| `main.dart.js_1.part.js` | | 532 801 (167 367) |

Na starcie przeglądarka pobiera o 519 738 bajtów mniej (po kompresji o 157 KB). Oba pliki razem są o 13 063 bajty większe od jednego: to koszt podziału, czyli kod ładujący części i powtórzone opisy typów.

Czas do pierwszej klatki zmierzył skrypt z [modułu 1.1](../01-przegladarka/01-js-czy-wasm.md#jak-mierzyć-zdarzenie-pierwszej-klatki) (mediana, pamięć podręczna wyczyszczona, serwer `tool/serwer.dart` bez kompresji, Mac z Apple Silicon, Chrome 159 bez okna). Drugi wiersz to sieć ograniczona przez DevTools do 10 Mb/s (`Network.emulateNetworkConditions`, 1 250 000 B/s, opóźnienie 40 ms):

| Sieć | Zwykły import | `deferred as` |
|---|---|---|
| bez ograniczeń (5 powtórzeń) | 276 ms | 255 ms |
| 10 Mb/s (3 powtórzenia) | 7458 ms | 7047 ms |

Lokalnie różnica ginie w szumie. Przy 10 Mb/s wynosi 0,4 s, czyli mniej więcej tyle, ile trwa przesłanie pół megabajta. Siedem sekund to wynik bez kompresji. `gzip` zmniejsza oba największe pliki mniej więcej trzykrotnie (tabela w module 1.1), więc z serwerem z kompresją z modułu 3.2 maleją i czas startu, i zysk z odroczenia. Pamiętaj też, że koszt nie znika, tylko się przesuwa: użytkownik, który otworzy ekran danych, czeka na drugi plik po kliknięciu.

### Gdy część nie przyjdzie

Sprawdź, co się dzieje, gdy plik części jest niedostępny. W tej próbie Puppeteer przerywa każde zapytanie o `part.js`, a potem klika przycisk. Konsola Chrome:

```console
[zablokowane] main.dart.js_1.part.js
[konsola] Failed to load resource: net::ERR_FAILED
[zablokowane] main.dart.js_1.part.js?dart2jsRetry=1
[konsola] Failed to load resource: net::ERR_FAILED
[zablokowane] main.dart.js_1.part.js?dart2jsRetry=2
[konsola] Failed to load resource: net::ERR_FAILED
[zablokowane] main.dart.js_1.part.js?dart2jsRetry=3
[konsola] Failed to load resource: net::ERR_FAILED
```

dart2js sam ponawia pobieranie trzy razy, za każdym razem z parametrem `dart2jsRetry` w adresie. Dopiero po czwartej porażce `loadLibrary()` kończy się błędem `DeferredLoadException`, a `Odroczony` pokazuje komunikat „Nie udało się pobrać tej części aplikacji.” z przyciskiem „Spróbuj ponownie”. Po odblokowaniu sieci przycisk pobrał część i otworzył ekran danych. Ponowienie działa, bo po ostatniej porażce runtime dart2js zapomina nieudane pobieranie (`_loadHunk` w `js_helper.dart`):

```dart zrodlo
      _addEvent(part: hunkName, event: 'downloadFailure', loadId: loadId);
      _loadingLibraries[hunkName] = null;
```

Kolejne `loadLibrary()` zaczyna więc od nowa, zamiast zwrócić zapamiętany błąd.

> **Pułapka:** przycisk ponowienia nie pomoże w karcie otwartej przed wdrożeniem nowej wersji. Pliki części mają stałe nazwy, więc stary program pobierze część z nowego buildu. dart2js porównuje jej skrót z oczekiwanym (`isHunkLoaded` w `js_helper.dart`) i przy niezgodności zgłasza ten sam `DeferredLoadException`, za każdym razem. Wyjściem jest tylko przeładowanie strony, więc po drugiej nieudanej próbie warto je zaproponować. Wynika to z kodu runtime, a nie z próby z prawdziwym wdrożeniem.

### WebAssembly

Build `--wasm` domyślnie nie dzieli programu: `main.dart.wasm` zawiera także kod biblioteki odroczonej, a `loadLibrary()` niczego nie pobiera. Podział włącza ukryta opcja `--enable-wasm-deferred-loading` (widać ją dopiero w `flutter build web -h -v`):

```console
$ flutter build web --wasm --enable-wasm-deferred-loading -t lib/m3_1/start.dart
```

| Plik (build `--wasm`) | Bez opcji | Z `--enable-wasm-deferred-loading` |
|---|---|---|
| `main.dart.wasm` | 2 509 621 (928 288) | 2 245 261 (808 825) |
| `main.dart_module1.wasm` | | 628 018 (243 443) |
| `main.dart_module2.wasm` | | 8 399 |

Chrome pobrał `main.dart_module1.wasm` po kliknięciu przycisku, a `main.dart_module2.wasm` w tym scenariuszu wcale. Na starcie program jest o 264 360 bajtów mniejszy, ale moduły razem są większe od jednego modułu o 372 057 bajtów, czyli dużo bardziej niż w JavaScripcie. Build z tą opcją zawiera też wariant JavaScript z częściami, jak w tabeli wyżej, dla przeglądarek bez WebAssembly.

### Testy

W maszynie wirtualnej Darta biblioteka odroczona jest częścią programu, a `loadLibrary()` kończy się w następnym obiegu pętli zdarzeń ([moduł 1.6 części 3](../../03-jezyki-i-motywy/01-jezyki/06-web.md#co-zmienia-się-w-kodzie)). Test ekranu startowego klika więc przycisk i czeka `pumpAndSettle`; to wystarcza, żeby pojawił się ekran danych (z bazą w pamięci i atrapą magazynu jak w module 2.4). Ważniejsze są dwa testy samego `Odroczony` z własną funkcją `zaladuj`: kółko przed końcem pobierania, a przy błędzie komunikat i ponowienie. Błąd udaje wyjątek z SDK:

```dart nocheck
          zaladuj: () async {
            if (++proby == 1) throw DeferredLoadException('brak sieci');
          },
```

```console
$ flutter test test/m3_1/start_test.dart
…
00:00 +3: All tests passed!
```

## 3. Co zajmuje miejsce: `--dump-info`

Odroczenie zabrało z `main.dart.js` ponad pół megabajta, choć sam kod ekranu danych z modułu 2.4 to kilkaset linii. Kompilator przeniósł wszystko, czego używa tylko ta biblioteka. Listę pokaże raport kompilatora. Ukryta opcja `--dump-info` (też tylko w `-h -v`) każe dart2js zapisać obok programu plik `main.dart.js.info.json` z rozmiarem każdej klasy, funkcji i pola oraz z plikiem, do którego trafiły:

```console
$ flutter build web --dump-info -t lib/m3_1/start.dart
```

Plik ma 68 890 598 bajtów, więc czyta go mały skrypt w Darcie. Każdy element najwyższego poziomu (klasę, funkcję, pole) dopisuje do pakietu, z którego pochodzi, i do pliku wyniku (`outputUnit`), a potem wypisuje największe pakiety w każdym pliku:

```dart
// plik: tool/rozmiar.dart
// Co zajmuje miejsce w main.dart.js: pakiety w każdym pliku wyniku.
// Plik .info.json powstaje przy flutter build web --dump-info.
// Użycie: dart run tool/rozmiar.dart build/web/main.dart.js.info.json [ile=8]
import 'dart:convert';
import 'dart:io';

void main(List<String> argumenty) {
  final info =
      jsonDecode(File(argumenty[0]).readAsStringSync()) as Map<String, dynamic>;
  final ile = int.parse(argumenty.elementAtOrNull(1) ?? '8');
  final elementy = info['elements'] as Map<String, dynamic>;

  // Rozmiar każdego elementu najwyższego poziomu (klasy, funkcji, pola)
  // dopisany do pakietu jego biblioteki i do pliku, w którym wylądował.
  final rozmiary = <String, Map<String, int>>{};
  for (final biblioteka in (elementy['library'] as Map).values) {
    final pakiet = nazwaPakietu(biblioteka['canonicalUri'] as String);
    for (final String id in biblioteka['children']) {
      final rodzaj = id.substring(0, id.indexOf('/'));
      final element = elementy[rodzaj]?[id.substring(rodzaj.length + 1)];
      if (element == null) continue;
      final plik = rozmiary.putIfAbsent(
        element['outputUnit'] as String,
        () => {},
      );
      plik[pakiet] = (plik[pakiet] ?? 0) + (element['size'] as int);
    }
  }

  for (final plik in info['outputUnits'] as List) {
    stdout.writeln('${plik['filename']}: ${plik['size']} B');
    final pakiety = (rozmiary[plik['id']] ?? {}).entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final MapEntry(:key, :value) in pakiety.take(ile)) {
      stdout.writeln('  ${value.toString().padLeft(9)}  $key');
    }
  }
}

/// package:drift/src/x.dart → package:drift, dart:core → dart:core,
/// a pliki spoza pakietów (punkt wejścia z .dart_tool) → (inne).
String nazwaPakietu(String adres) {
  if (adres.startsWith('package:') || adres.startsWith('dart:')) {
    return adres.split('/').first;
  }
  return '(inne)';
}
```

```console
$ dart run tool/rozmiar.dart build/web/main.dart.js.info.json
main.dart.js_1.part.js: 532801 B
     147944  package:flutter
      71883  package:drift
      69998  package:material_ui
      45958  package:sqlite3
      32155  package:riverpod
      20319  package:cupertino_ui
      10084  package:strona
       8636  package:path
main.dart.js: 2659019 B
     647541  package:flutter
     566618  dart:_engine
     256853  package:material_ui
      53554  package:cupertino_ui
      52811  dart:core
      34937  package:flutter_localizations
      33727  dart:ui
      32142  dart:_js_helper
```

Co z tego wynika:

- **Część to nie tylko `drift`.** `drift` i `sqlite3` to razem 118 KB. Prawie 150 KB to framework Fluttera, a 70 KB widgety Material: ekran danych jako jedyny ma pole tekstowe, więc razem z nim poszła edycja tekstu (w raporcie `TextField`, `_TextFieldState` i `EditableTextState`, ta ostatnia ma 36 516 bajtów, wszystkie w `outputUnit/1`). Większość Riverpoda też jest w części (32 KB z 42 KB), bo ekran startowy używa tylko `ProviderScope`.
- **Silnik webowy to jedna piąta programu.** `dart:_engine` (566 KB) to silnik z [modułu 0.1](../00-start/01-w-pigulce.md), skompilowany razem z twoim kodem. Nie da się go odroczyć.
- **`cupertino_ui` jest w programie, choć przykład używa tylko Material.** `material_ui` zależy od niego (adaptacyjne widgety i lokalizacje), więc i tak trafia do wyniku.

Sumy pakietów są mniejsze od rozmiarów plików: reszta to runtime dart2js, stałe i opisy typów, których skrypt nie przypisuje do pakietów. Rozmiar `main.dart.js` w raporcie (2 659 019) różni się o kilkadziesiąt bajtów od buildu z sekcji 1, bo ten build pobiera CanvasKit z CDN, a tamten z własnego serwera. Według opisu opcja dotyczy tylko kompilatora JavaScript.

## 4. Ikony i czcionki

Każdy build release wypisuje linię o czcionce ikon:

```console
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 1560 bytes (99.9% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
```

Pełna czcionka Material Icons ma 1,6 MB, a do `build/web` trafia tylko kilka znaków, których aplikacja używa. Skąd narzędzie wie, których? Kompilator zapisuje do pliku `recorded_uses_js.json` (i `recorded_uses_wasm.json` dla `--wasm`) każde stałe wystąpienie `IconData` w programie, razem z kodem znaku i rodziną czcionki. `IconTreeShaker` w `flutter_tools` zbiera z niego kody i wycina z czcionki resztę. Przycina tylko czcionki ikon: rodziny, których dotyczy jakieś zapisane `IconData`, oraz dwie znane z nazwy:

```dart zrodlo
  static const Map<String, int> _kKnownIconFontFallbackCodePoints = <String, int>{
    'MaterialIcons': 57415, // 0xe047, Icons.add
    'packages/cupertino_icons/CupertinoIcons': 62418, // 0xf3d2, CupertinoIcons.chevron_left
  };
```

Te dwie rodziny narzędzie przycina nawet wtedy, gdy nie znalazło w nich żadnej ikony: zostawia wtedy jeden znak (`Icons.add`), żeby nie wysyłać całej czcionki. Co z tego wynika dla ikon wybieranych w trakcie działania, pokazuje ćwiczenie 1.

Zwykłych czcionek tekstu Flutter nie przycina. Czcionka zapasowa Roboto z `--no-web-resources-cdn` ma 171 676 bajtów w formacie TTF; z serwera Google przychodzi jako WOFF2 (63 498 bajtów przesłanych w [module 1.1](../01-przegladarka/01-js-czy-wasm.md)). Własne czcionki z `pubspec.yaml` trafiają do buildu w całości, więc warto dodawać tylko potrzebne grubości. Czcionki dla innych pism i pracę bez dostępu do serwerów Google opisuje [moduł 1.6 części 3](../../03-jezyki-i-motywy/01-jezyki/06-web.md#5-bez-dostępu-do-serwerów-google).

## 5. Mapy źródeł: `--source-maps`

To nie zmniejsza rozmiaru, ale dotyczy każdego buildu release: dart2js zmienia nazwy klas i funkcji na krótkie (`a4k`, `fI`), żeby program był mniejszy. Błąd na produkcji wygląda wtedy tak. Przykład z celowym błędem: przycisk szuka najszybszego przepisu do 20 minut, a takiego nie ma, więc `reduce` na pustej liście rzuca `StateError`:

```dart
// plik: lib/m3_1/blad.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/dane.dart';
import '../wspolne/aplikacja.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranBledu())));
}

/// Najkrótszy przepis spośród tych, które trwają najwyżej [minuty].
/// Błąd celowy: gdy żaden nie pasuje, reduce rzuca StateError.
Przepis najszybszy(int minuty) => przepisy
    .where((przepis) => przepis.minuty <= minuty)
    .reduce((a, b) => a.minuty <= b.minuty ? a : b);

/// Przycisk, który w buildzie release kończy się błędem w konsoli.
class EkranBledu extends StatelessWidget {
  const EkranBledu({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tytulAplikacji)),
      body: Center(
        child: FilledButton(
          onPressed: () =>
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(najszybszy(20).nazwa))),
          child: Text(l10n.rozmiarNajszybszy(20)),
        ),
      ),
    );
  }
}
```

Build release, kliknięcie przycisku i konsola Chrome:

```console
Bad state: No element
at Object.f (http://localhost:8800/main.dart.js:3859:20)
    at aW.a4k (http://localhost:8800/main.dart.js:34912:19)
    at Object.aAo (http://localhost:8800/main.dart.js:21212:48)
    at Up.$0 (http://localhost:8800/main.dart.js:64030:60)
    at wG.Jh (http://localhost:8800/main.dart.js:61144:14)
    at tear_off.<anonymous> (http://localhost:8800/main.dart.js:4010:79)
    at fI.Jx (http://localhost:8800/main.dart.js:38846:9)
    at fI.cP (http://localhost:8800/main.dart.js:38851:21)
    at fI.Jk (http://localhost:8800/main.dart.js:39014:14)
    at fI.Cj (http://localhost:8800/main.dart.js:38988:3)
```

Komunikat jest czytelny, stos nie. Opcja `--source-maps` każe zapisać mapę źródeł: plik, który dla każdego miejsca w `main.dart.js` podaje plik, linię i nazwę w Darcie.

```console
$ flutter build web --source-maps -t lib/m3_1/blad.dart
$ tail -c 40 build/web/main.dart.js
)
//# sourceMappingURL=main.dart.js.map
```

Mapa `main.dart.js.map` ma 1 902 770 bajtów (program 2 296 907), a ostatnia linia programu wskazuje ją przeglądarce. Chrome ją rozpoznaje: zdarzenie `Debugger.scriptParsed` protokołu DevTools dla `main.dart.js` ma `sourceMapURL=main.dart.js.map`. Z tej mapy korzystają narzędzia deweloperskie, gdy pokazują pliki Darta zamiast `main.dart.js`. Bez flagi ostatniej linii nie ma, a mapa nie powstaje.

> **Pułapka:** ścieżki plików w mapie nie pasują do `build/web`. Plik `lib/m3_1/blad.dart` jest zapisany jako `../../../lib/m3_1/blad.dart`, pakiety z pub.dev jako `../../../../../../.pub-cache/hosted/pub.dev/…` (liczba `..` zależy od położenia projektu), a framework jako pełna ścieżka instalacji Fluttera (`/opt/homebrew/share/flutter/packages/flutter/lib/src/gestures/tap.dart`). dart2js zapisuje mapę w katalogu roboczym `.dart_tool/flutter_build/<skrót>/` i liczy ścieżki od niego, a `flutter build` kopiuje ją do `build/web` bez zmian. Mapa nie zawiera treści plików (nie ma pola `sourcesContent`), więc nie zdradza kodu, ale zdradza nazwy plików i układ katalogów na komputerze, na którym zbudowano aplikację. Nie wystawiaj jej publicznie razem z buildem, tylko zachowaj obok, do odczytywania stosów.

Odczytaniem stosu zajmie się mały skrypt z trzema pakietami zespołu Darta (wydawca `tools.dart.dev`, licencja BSD-3-Clause): `source_maps` czyta mapę, `stack_trace` parsuje stos w formacie Chrome, a `source_map_stack_trace` łączy jedno z drugim. Dodaj je jako zależności deweloperskie:

```console
$ flutter pub add dev:source_map_stack_trace dev:source_maps dev:stack_trace
…
+ source_map_stack_trace 2.1.2
+ source_maps 0.10.14
  stack_trace 1.12.2 (from transitive dependency to dev dependency)
…
```

```diff
   drift_dev: ^2.36.0
   shared_preferences_web: ^2.4.3
   shared_preferences_platform_interface: ^2.4.2
+  source_map_stack_trace: ^2.1.2
+  source_maps: ^0.10.14
+  stack_trace: ^1.12.2
 
 flutter:
   generate: true
```

`source_map_stack_trace` 2.1.2 wyszło w sierpniu 2024; ten sam pakiet tłumaczy stosy w `dart test` uruchamianym w przeglądarce. Skrypt rozwiązuje ścieżki z mapy względem katalogu, w którym zapisał ją dart2js (pułapka wyżej), a potem zamienia je na adresy `package:` według `.dart_tool/package_config.json`:

```dart
// plik: tool/stos.dart
// Tłumaczy stos wywołań z buildu release (main.dart.js) na pliki i linie
// Darta, korzystając z mapy źródeł z flutter build web --source-maps.
// Użycie: dart run tool/stos.dart build/web/main.dart.js.map < stos.txt
// stos.txt to linie „at …” skopiowane z konsoli Chrome.
import 'dart:convert';
import 'dart:io';

import 'package:source_map_stack_trace/source_map_stack_trace.dart';
import 'package:source_maps/source_maps.dart';
import 'package:stack_trace/stack_trace.dart';

Future<void> main(List<String> argumenty) async {
  final plikMapy = File(argumenty.single);
  // Ścieżki plików w mapie są względne wobec katalogu, w którym dart2js ją
  // zapisał (.dart_tool/flutter_build/<skrót>/), a nie wobec build/web.
  final mapa = parse(
    plikMapy.readAsStringSync(),
    mapUrl: Directory.current.uri.resolve('.dart_tool/flutter_build/x/'),
  );
  final tekst = await stdin.transform(utf8.decoder).join();
  final ramki = [
    for (final linia in const LineSplitter().convert(tekst))
      if (linia.trim().startsWith('at ')) Frame.parseV8('    ${linia.trim()}'),
  ];
  final stos = mapStackTrace(
    mapa,
    Trace(ramki),
    minified: true,
    packageMap: katalogiPakietow(),
    sdkRoot: Uri.parse('org-dartlang-sdk:///dart-sdk'),
  );
  stdout.write(stos);
}

/// Katalog lib/ każdego pakietu według .dart_tool/package_config.json,
/// żeby ścieżki plików z mapy zamienić na adresy package:.
Map<String, Uri> katalogiPakietow() {
  final plik = File('.dart_tool/package_config.json').absolute;
  final konfiguracja = jsonDecode(plik.readAsStringSync()) as Map;
  return {
    for (final pakiet in konfiguracja['packages'] as List)
      pakiet['name'] as String: plik.uri
          .resolve(katalog(pakiet['rootUri'] as String))
          .resolve(pakiet['packageUri'] as String),
  };
}

/// Adres katalogu kończy się ukośnikiem, inaczej resolve zgubi ostatni człon.
String katalog(String adres) => adres.endsWith('/') ? adres : '$adres/';
```

Zapisz linie stosu z konsoli do pliku `stos.txt` i przepuść je przez skrypt:

```console
$ dart run tool/stos.dart build/web/main.dart.js.map < stos.txt
dart:_internal/js_runtime/lib/js_helper.dart 1376:19  wrapException
dart:core/iterable.dart 395:7                         Iterable.reduce
package:strona/m3_1/blad.dart 15:6                    najszybszy
package:strona/m3_1/blad.dart 30:56                   EkranBledu.build.<anonymous function>
package:material_ui/src/ink_well.dart 1281:14         _InkResponseState.handleTap
dart:_internal/js_runtime/lib/js_helper.dart 2635:9   Closure.cspForwardCall
package:flutter/src/gestures/recognizer.dart 362:16   GestureRecognizer.invokeCallback
package:flutter/src/gestures/recognizer.dart 343:6    GestureRecognizer.invokeCallback[function-entry$2]
package:flutter/src/gestures/tap.dart 758:11          TapGestureRecognizer.handleTapUp
package:flutter/src/gestures/tap.dart 383:5           BaseTapGestureRecognizer._checkUp
```

Linia 15 pliku `blad.dart` to `.reduce(`, a linia 30 kolumna 56 to wywołanie `najszybszy(20)` w `onPressed`. Mapa pasuje tylko do buildu, z którego pochodzi: każda zmiana kodu przesuwa linie w `main.dart.js`. Dlatego w prawdziwym wdrożeniu mapę archiwizuje się razem z każdą wersją.

## 6. Ekran ładowania

Do pierwszej klatki strona jest pusta: `index.html` nie ma żadnej treści, a Flutter rysuje na płótnie dopiero po pobraniu i uruchomieniu wszystkiego z sekcji 1. Przy wolnym łączu to kilka sekund białego ekranu, po których użytkownik może uznać, że strona nie działa. Rozwiązaniem jest zwykły HTML w `index.html`, widoczny od pierwszych bajtów strony i usuwany, gdy Flutter narysuje pierwszą klatkę.

Dwie zasady tego tutorialu utrudniają sprawę: żadnych kolorów ani tekstów wpisanych na sztywno. Motyw i ARB istnieją jednak dopiero w Darcie, a ekran ładowania musi działać, zanim Dart się uruchomi. Dlatego wartości w `index.html` są kopiami, a test pilnuje, żeby były zgodne z oryginałem.

### Strona: HTML i CSS

Do `web/index.html` dochodzą trzy rzeczy. Styl ekranu ładowania z kolorami w zmiennych CSS, osobno dla motywu jasnego i ciemnego (`prefers-color-scheme`, to samo zapytanie, które Flutter czyta przy `ThemeMode.system`). Element `#ladowanie` z kółkiem i akapitem na tekst. I teksty w obu językach, w bloku `<script type="application/json">`: przeglądarka go nie wykonuje, to tylko dane, które odczyta bootstrap:

```diff
       #wydruk { display: block; }
     }
   </style>
+
+  <!-- Ekran ładowania (moduł 3.1): widać go od pierwszego bajtu strony do
+       pierwszej klatki Fluttera. Kolory to barwy motywu z lib/wspolne/motyw.dart
+       (surface, primary, onSurfaceVariant), jasne i ciemne; test
+       test/m3_1/ladowanie_test.dart pilnuje, żeby się zgadzały. -->
+  <style>
+    :root { --tlo: #f9f9ff; --akcent: #3f5f90; --tekst: #43474e; }
+    @media (prefers-color-scheme: dark) {
+      :root { --tlo: #111318; --akcent: #a9c7ff; --tekst: #c4c6cf; }
+    }
+    #ladowanie {
+      position: fixed; inset: 0;
+      display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 16px;
+      background: var(--tlo); color: var(--tekst); font: 16px system-ui, sans-serif;
+    }
+    #ladowanie .kolko {
+      width: 36px; height: 36px; border-radius: 50%;
+      border: 4px solid transparent; border-top-color: var(--akcent);
+      animation: obrot 1s linear infinite;
+    }
+    @keyframes obrot { to { transform: rotate(360deg); } }
+  </style>
 </head>
 <body>
+  <div id="ladowanie" role="status">
+    <div class="kolko"></div>
+    <p id="ladowanie-tekst"></p>
+  </div>
+  <!-- Teksty ekranu ładowania: kopia kluczy rozmiarLadowanie* z lib/l10n/app_*.arb.
+       ARB przydaje się dopiero po starcie Darta, więc tu są powtórzone;
+       test test/m3_1/ladowanie_test.dart porównuje je z ARB. -->
+  <script type="application/json" id="teksty-ladowania">
+    {
+      "pl": {"pobieranie": "Pobieranie aplikacji…", "start": "Uruchamianie…"},
+      "en": {"pobieranie": "Downloading the app…", "start": "Starting…"}
+    }
+  </script>
   <!--
     You can customize the "flutter_bootstrap.js" script.
     This is useful to provide a custom configuration to the Flutter loader
```

Kolory to trzy barwy schematu z `lib/wspolne/motyw.dart`: `surface` (tło `Scaffold`, więc między ekranem ładowania a aplikacją nie mignie inny kolor), `primary` na kółko i `onSurfaceVariant` na tekst. To wartości, które `ColorScheme.fromSeed` liczy z `kolorZrodlowy` (najprościej wypisać je jednorazowym testem); zgodności pilnuje test opisany niżej. Wymiary kółka (36 px, linia 4 px) i kolor `primary` to domyślne wartości `CircularProgressIndicator` z `material_ui`.

<details><summary>Pełny plik po zmianach: <code>web/index.html</code> (106 linii)</summary>

```html
<!-- plik: web/index.html -->
<!DOCTYPE html>
<html>
<head>
  <!--
    If you are serving your web app in a path other than the root, change the
    href value below to reflect the base path you are serving from.

    The path provided below has to start and end with a slash "/" in order for
    it to work correctly.

    For more details:
    * https://developer.mozilla.org/en-US/docs/Web/HTML/Element/base

    This is a placeholder for base href that will be replaced by the value of
    the `--base-href` argument provided to `flutter build`.
  -->
  <base href="$FLUTTER_BASE_HREF">

  <meta charset="UTF-8">
  <meta content="IE=Edge" http-equiv="X-UA-Compatible">
  <meta name="description" content="A new Flutter project.">

  <!--
    Uncomment the tag below to lay the app out underneath the parts of the
    screen that the device obstructs, such as a display cutout, the rounded
    corners of the screen, or a home indicator.

    Without it, the browser keeps the app clear of them, and `SafeArea` and
    `MediaQuery.paddingOf` report no padding. With it, the app covers the whole
    screen, and it is up to the app to keep its own content out of the way,
    which is what `SafeArea` is for.
  -->
  <!-- <meta name="viewport" content="width=device-width, initial-scale=1.0, viewport-fit=cover"> -->

  <!-- iOS meta tags & icons -->
  <meta name="mobile-web-app-capable" content="yes">
  <meta name="apple-mobile-web-app-status-bar-style" content="black">
  <meta name="apple-mobile-web-app-title" content="strona">
  <link rel="apple-touch-icon" href="icons/Icon-192.png">

  <!-- Favicon -->
  <link rel="icon" type="image/png" href="favicon.png"/>

  <title>strona</title>
  <link rel="manifest" href="manifest.json">

  <!-- Wydruk listy zakupów (moduł 2.1): na papier idzie tylko element #wydruk,
       który aplikacja wstawia przed window.print(). Na ekranie jest ukryty. -->
  <style>
    #wydruk { display: none; }
    @media print {
      body:has(#wydruk) > :not(#wydruk) { display: none !important; }
      #wydruk { display: block; }
    }
  </style>

  <!-- Ekran ładowania (moduł 3.1): widać go od pierwszego bajtu strony do
       pierwszej klatki Fluttera. Kolory to barwy motywu z lib/wspolne/motyw.dart
       (surface, primary, onSurfaceVariant), jasne i ciemne; test
       test/m3_1/ladowanie_test.dart pilnuje, żeby się zgadzały. -->
  <style>
    :root { --tlo: #f9f9ff; --akcent: #3f5f90; --tekst: #43474e; }
    @media (prefers-color-scheme: dark) {
      :root { --tlo: #111318; --akcent: #a9c7ff; --tekst: #c4c6cf; }
    }
    #ladowanie {
      position: fixed; inset: 0;
      display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 16px;
      background: var(--tlo); color: var(--tekst); font: 16px system-ui, sans-serif;
    }
    #ladowanie .kolko {
      width: 36px; height: 36px; border-radius: 50%;
      border: 4px solid transparent; border-top-color: var(--akcent);
      animation: obrot 1s linear infinite;
    }
    @keyframes obrot { to { transform: rotate(360deg); } }
  </style>
</head>
<body>
  <div id="ladowanie" role="status">
    <div class="kolko"></div>
    <p id="ladowanie-tekst"></p>
  </div>
  <!-- Teksty ekranu ładowania: kopia kluczy rozmiarLadowanie* z lib/l10n/app_*.arb.
       ARB przydaje się dopiero po starcie Darta, więc tu są powtórzone;
       test test/m3_1/ladowanie_test.dart porównuje je z ARB. -->
  <script type="application/json" id="teksty-ladowania">
    {
      "pl": {"pobieranie": "Pobieranie aplikacji…", "start": "Uruchamianie…"},
      "en": {"pobieranie": "Downloading the app…", "start": "Starting…"}
    }
  </script>
  <!--
    You can customize the "flutter_bootstrap.js" script.
    This is useful to provide a custom configuration to the Flutter loader
    or to give the user feedback during the initialization process.

    For more details:
    * https://docs.flutter.dev/platform-integration/web/initialization
  -->
  <!-- Skrypt strony, z którego korzysta aplikacja (moduł 2.1). Bez async:
       wczyta się i wykona przed startem Fluttera. -->
  <script src="kuchnia.js"></script>
  <script src="flutter_bootstrap.js" async></script>
</body>
</html>
```

</details>

### Bootstrap: etapy startu

`web/flutter_bootstrap.js` już ma własne `onEntrypointLoaded` z [modułu 2.2](../02-interop/02-html-i-osadzanie.md#konfiguracja-silnika-hostelement). Ekran ładowania korzysta z niego, zamiast dodawać drugie. Etapy startu wyglądają tak:

1. Przeglądarka wykonuje bootstrap. Ekran pokazuje „Pobieranie aplikacji…”.
2. `_flutter.loader.load` wybiera wariant buildu i od razu zaczyna pobierać jednocześnie silnik graficzny i program. W `loader.js` wywołanie `loadCanvasKit` stoi przed `entrypointLoader.load`.
3. Gdy `main.dart.js` się wykona, loader wywołuje `onEntrypointLoaded`. Ekran pokazuje „Uruchamianie…”, a `initializeEngine` czeka na silnik graficzny.
4. Silnik rysuje pierwszą klatkę i wysyła do okna zdarzenie `flutter-first-frame` ([moduł 1.1](../01-przegladarka/01-js-czy-wasm.md#jak-mierzyć-zdarzenie-pierwszej-klatki)). Bootstrap usuwa wtedy `#ladowanie`.

Język wybiera ta sama reguła co `wybierzJezyk` z ramy przykładów: pierwszy język z `navigator.languages`, który aplikacja zna, a gdy żaden nie pasuje, angielski (`preferred-supported-locales: [en]` w `l10n.yaml`). Strony osadzające z modułu 2.2 nie mają ani `#ladowanie`, ani tekstów, więc każdy krok sprawdza, czy element istnieje:

```diff
   ...osadzenie.config,
 };
 
+// Ekran ładowania z index.html (moduł 3.1). Strony osadzające go nie mają,
+// więc każdy krok sprawdza, czy elementy istnieją.
+const teksty = JSON.parse(
+  document.getElementById('teksty-ladowania')?.textContent ?? '{}',
+);
+// Język jak w aplikacji (lib/wspolne/wybor_jezyka.dart): pierwszy znany
+// z listy języków przeglądarki, a gdy żaden nie pasuje, angielski.
+const jezyk =
+  navigator.languages.map((j) => j.split('-')[0]).find((j) => j in teksty) ??
+  'en';
+const pokazEtap = (etap) => {
+  const akapit = document.getElementById('ladowanie-tekst');
+  if (akapit && teksty[jezyk]) {
+    akapit.textContent = teksty[jezyk][etap];
+    akapit.lang = jezyk;
+  }
+};
+pokazEtap('pobieranie');
+// Silnik wysyła to zdarzenie, gdy narysuje pierwszą klatkę.
+window.addEventListener(
+  'flutter-first-frame',
+  () => document.getElementById('ladowanie')?.remove(),
+  { once: true },
+);
+
 _flutter.loader.load({
   config,
   onEntrypointLoaded: async (engineInitializer) => {
+    // Program pobrany; teraz start silnika i aplikacji.
+    pokazEtap('start');
     const appRunner = await engineInitializer.initializeEngine(config);
     const app = await appRunner.runApp();
     osadzenie.poStarcie?.(app);
```

<details><summary>Pełny plik po zmianach: <code>web/flutter_bootstrap.js</code> (56 linii)</summary>

```js
// plik: web/flutter_bootstrap.js
{{flutter_js}}
{{flutter_build_config}}

// Wariant buildu można wybrać w adresie strony:
//   ?renderer=canvaskit  JavaScript (dart2js + CanvasKit)
//   ?renderer=skwasm     WebAssembly (dart2wasm + Skwasm)
// Bez parametru loader bierze pierwszy wariant z listy builds,
// który ta przeglądarka obsłuży.
const renderer = new URLSearchParams(window.location.search).get('renderer');

// Strona, która osadza aplikację (moduł 2.2), może przed tym skryptem
// ustawić window.osadzenie = { config: {...}, poStarcie(app) {...} }.
// index.html tego nie robi, więc dla niego nic się nie zmienia.
const osadzenie = window.osadzenie ?? {};
const config = {
  renderer: renderer ?? undefined,
  // Konsola wyjaśni, dlaczego loader pominął wcześniejsze warianty.
  verboseBuildSelection: true,
  ...osadzenie.config,
};

// Ekran ładowania z index.html (moduł 3.1). Strony osadzające go nie mają,
// więc każdy krok sprawdza, czy elementy istnieją.
const teksty = JSON.parse(
  document.getElementById('teksty-ladowania')?.textContent ?? '{}',
);
// Język jak w aplikacji (lib/wspolne/wybor_jezyka.dart): pierwszy znany
// z listy języków przeglądarki, a gdy żaden nie pasuje, angielski.
const jezyk =
  navigator.languages.map((j) => j.split('-')[0]).find((j) => j in teksty) ??
  'en';
const pokazEtap = (etap) => {
  const akapit = document.getElementById('ladowanie-tekst');
  if (akapit && teksty[jezyk]) {
    akapit.textContent = teksty[jezyk][etap];
    akapit.lang = jezyk;
  }
};
pokazEtap('pobieranie');
// Silnik wysyła to zdarzenie, gdy narysuje pierwszą klatkę.
window.addEventListener(
  'flutter-first-frame',
  () => document.getElementById('ladowanie')?.remove(),
  { once: true },
);

_flutter.loader.load({
  config,
  onEntrypointLoaded: async (engineInitializer) => {
    // Program pobrany; teraz start silnika i aplikacji.
    pokazEtap('start');
    const appRunner = await engineInitializer.initializeEngine(config);
    const app = await appRunner.runApp();
    osadzenie.poStarcie?.(app);
  },
});
```

</details>

Zrzuty pochodzą z Chrome z siecią ograniczoną do 10 Mb/s. Po 1,2 s, po polsku, w motywie jasnym, trwa pobieranie:

![Ekran ładowania: na jasnym tle niebieski łuk kółka postępu i tekst „Pobieranie aplikacji…”](img/m3_1_ladowanie.png)

Po 5,2 s, po angielsku, w motywie ciemnym. `main.dart.js` przyszedł po 4,5 s, a CanvasKit jeszcze się pobiera, więc trwa etap uruchamiania:

![Ten sam ekran w motywie ciemnym: jasnoniebieski łuk na ciemnym tle i tekst „Starting…”](img/m3_1_ladowanie_en_ciemny.png)

Po pierwszej klatce `document.getElementById('ladowanie')` zwraca `null`. Tak samo w trybie debug (`flutter run -d web-server`): bootstrap z dart2js i DDC działa tak samo. Strony `przepis.html` i `widoki.html` z modułu 2.2, zbudowane z `lib/m2_2/osadzanie.dart`, startują bez zmian i bez błędów w konsoli.

### Test zgodności z motywem i ARB

Test czyta `web/index.html` jako tekst. Pierwszy przypadek wyciąga oba bloki `:root` i porównuje kolory z barwami motywu jasnego i ciemnego; drugi wyciąga JSON z tekstami i porównuje go z tłumaczeniami wczytanymi przez `AppLocalizations.delegate`. Plik ma `@TestOn('vm')`, bo czyta plik z dysku przez `dart:io`:

```dart
// plik: test/m3_1/ladowanie_test.dart
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/l10n/app_localizations.dart';
import 'package:strona/wspolne/motyw.dart';

/// Kolor jako #rrggbb, tak jak w CSS.
String css(Color kolor) =>
    '#${(kolor.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

void main() {
  // flutter test uruchamia testy w katalogu projektu.
  final html = File('web/index.html').readAsStringSync();

  test('kolory ekranu ładowania to barwy motywu', () {
    final bloki = RegExp(
      r':root \{ --tlo: (#\w{6}); --akcent: (#\w{6}); --tekst: (#\w{6}); \}',
    ).allMatches(html).toList();
    expect(bloki, hasLength(2), reason: 'blok jasny i ciemny');
    for (final (i, jasnosc) in [Brightness.light, Brightness.dark].indexed) {
      final barwy = motyw(jasnosc).colorScheme;
      expect(
        [bloki[i][1], bloki[i][2], bloki[i][3]],
        [css(barwy.surface), css(barwy.primary), css(barwy.onSurfaceVariant)],
        reason: '$jasnosc',
      );
    }
  });

  test('teksty ekranu ładowania to teksty z ARB', () async {
    final json = RegExp(
      r'<script type="application/json" id="teksty-ladowania">(.*?)</script>',
      dotAll: true,
    ).firstMatch(html)![1]!;
    final teksty = jsonDecode(json) as Map<String, dynamic>;
    expect(teksty.keys, ['pl', 'en']);
    for (final jezyk in teksty.keys) {
      final l10n = await AppLocalizations.delegate.load(Locale(jezyk));
      expect(teksty[jezyk], {
        'pobieranie': l10n.rozmiarLadowaniePobieranie,
        'start': l10n.rozmiarLadowanieStart,
      }, reason: jezyk);
    }
  });
}
```

Po zmianie koloru akcentu w `index.html` o jedną jednostkę test od razu wskazuje różnicę:

```console
$ flutter test test/m3_1/ladowanie_test.dart
…
  Expected: ['#f9f9ff', '#3f5f90', '#43474e']
    Actual: ['#f9f9ff', '#3f5f91', '#43474e']
     Which: at location [1] is '#3f5f91' instead of '#3f5f90'
…
00:00 +1 -1: Some tests failed.
```

To samo dzieje się po zmianie koloru źródłowego w `motyw.dart` albo tekstu w ARB bez poprawienia `index.html`: test przypomni o kopii.

## 7. Co zmienił ekran ładowania: pomiary

Te same warunki co w sekcji 2: mediana, wyczyszczona pamięć podręczna, `tool/serwer.dart`, Chrome bez okna. Build z ekranem ładowania porównany z identycznym buildem z plikami `web/` sprzed tego modułu. Obok pierwszej klatki dwie metryki, którymi przeglądarka i narzędzia w rodzaju Lighthouse oceniają szybkość strony: FCP (First Contentful Paint, pierwsze narysowanie treści) i LCP (Largest Contentful Paint, narysowanie największego elementu treści). Skrypt pomiarowy czyta je przez `PerformanceObserver`:

| Wariant | FCP | Pierwsza klatka | LCP |
|---|---|---|---|
| bez ekranu ładowania, bez ograniczeń sieci | 244 ms | 242 ms | brak |
| z ekranem ładowania, bez ograniczeń sieci | 36 ms | 255 ms | 36 ms (`P#ladowanie-tekst`) |
| bez ekranu ładowania, 10 Mb/s | 7036 ms | 7033 ms | brak |
| z ekranem ładowania, 10 Mb/s | 144 ms | 7052 ms | 144 ms (`P#ladowanie-tekst`) |

Ekran ładowania nie przyspiesza aplikacji: pierwsza klatka przychodzi w tym samym czasie, różnice mieszczą się w szumie pomiaru. Zmienia to, co widzi użytkownik. Bez niego pierwszą treścią jest pierwsza klatka Fluttera (płótno też liczy się do FCP), więc przy wolnym łączu przez 7 sekund strona jest pusta. Z nim coś widać po 144 ms. (Każdy wiersz to osobna seria pomiarów; między seriami wyniki różnią się o kilkadziesiąt milisekund, stąd np. 7052 ms tu i 7047 ms w sekcji 2.)

Kolumna LCP pokazuje, jak łatwo te metryki źle odczytać. Bez ekranu ładowania Chrome nie zgłosił żadnego kandydata LCP: płótno nie jest elementem, który ta metryka bierze pod uwagę. Z ekranem ładowania LCP to akapit „Pobieranie aplikacji…”, narysowany po ułamku sekundy. Narzędzia, które oceniają stronę po FCP i LCP, ocenią więc aplikację Fluttera z ekranem ładowania bardzo dobrze, choć użytkownik czeka na nią tyle samo. O szybkości aplikacji mówi tylko pierwsza klatka; FCP mówi, jak długo użytkownik patrzy na pustą stronę.

Wszystkie liczby wyżej pochodzą z protokołu DevTools, a nie z raportu Lighthouse.

## Ćwiczenia

### Ćwiczenie 1: Ikona z danych (Przewidź wynik)

Serwer przepisów zaczął zwracać kod ikony kategorii, na przykład `0xe532` (`Icons.restaurant`). Kod listy tworzy z niego ikonę: `Icon(IconData(przepis.kodIkony, fontFamily: 'MaterialIcons'))`. W `flutter run` ikony wyglądają dobrze. Co zobaczysz w buildzie release? Czy `flutter build web` cię ostrzeże? Popraw kod tak, żeby ikony działały, w `lib/m3_1/cwiczenie_ikony.dart`.

<details>
<summary>Odpowiedź</summary>

Ikon nie będzie widać, a build przejdzie bez błędu. Na małej aplikacji, która bierze kod ikony z parametru adresu, `flutter build web` wypisał zwykłą linię „Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 1004 bytes”, a w Chrome w miejscu ikony była pusta przestrzeń. Konsola pokazała tylko „Could not find a set of Noto fonts to display all missing characters.”: silnik szukał brakującego znaku w czcionkach zapasowych.

Powód opisuje sekcja 4. `IconData(kod, …)` z kodem znanym dopiero w trakcie działania nie jest stałą, więc kompilator nie zapisuje go w `recorded_uses_js.json`. Narzędzie nie znalazło żadnej ikony Material, więc przycięło czcionkę do jednego znaku, `Icons.add` (w logu `-v`: „using codepoints 57415”). Kod `IconTreeShaker` ma komunikat „This application cannot tree shake icons fonts. It has non-constant instances of IconData.”, ale w tym przykładzie się nie pojawił. Build z `--no-tree-shake-icons` pokazał ikonę, kosztem całej czcionki (1,6 MB).

Lepsze rozwiązanie: dane mówią, jaka to kategoria, a kod zamienia kategorię na stałą ikonę. Każda gałąź `switch` to stała z `Icons`, więc kompilator ją zapisze:

```dart
// plik: lib/m3_1/cwiczenie_ikony.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/dane.dart';
import '../wspolne/aplikacja.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranKategorii())),
  );
}

/// Kategoria przepisu, tak jak mogłaby przyjść z serwera.
const kategorie = {
  'zupa-dyniowa': 'zupa',
  'placki-z-cukinii': 'danie',
  'risotto-z-pieczarkami': 'danie',
};

/// Ikona kategorii. Każda gałąź to stała z Icons, więc build widzi,
/// których znaków potrzebuje, i zostawia je w przyciętej czcionce.
IconData ikonaKategorii(String? kategoria) => switch (kategoria) {
  'zupa' => Icons.soup_kitchen,
  'deser' => Icons.cake,
  _ => Icons.restaurant,
};

class EkranKategorii extends StatelessWidget {
  const EkranKategorii({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.tytulAplikacji)),
      body: ListView(
        children: [
          for (final przepis in przepisy)
            ListTile(
              leading: Icon(ikonaKategorii(kategorie[przepis.id])),
              title: Text(przepis.nazwa),
            ),
        ],
      ),
    );
  }
}
```

Build release tego przykładu wypisał „reducing it from 1645184 to 1748 bytes”, a zrzut pokazał ikonę zupy i dwie ikony sztućców. Test sprawdza wybór ikon w maszynie wirtualnej:

```dart
// plik: test/m3_1/cwiczenia_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/m3_1/cwiczenie_ikony.dart';
import 'package:strona/wspolne/aplikacja.dart';

void main() {
  test('ikonaKategorii zwraca stałe z Icons', () {
    expect(ikonaKategorii('zupa'), Icons.soup_kitchen);
    expect(ikonaKategorii('deser'), Icons.cake);
    expect(ikonaKategorii(null), Icons.restaurant);
  });

  testWidgets('każdy przepis ma ikonę swojej kategorii', (tester) async {
    await tester.pumpWidget(const AplikacjaPrzykladu(ekran: EkranKategorii()));
    expect(find.byIcon(Icons.soup_kitchen), findsOneWidget);
    expect(find.byIcon(Icons.restaurant), findsNWidgets(2));
  });
}
```

```console
$ flutter test test/m3_1/cwiczenia_test.dart
…
00:00 +2: All tests passed!
```

</details>

### Ćwiczenie 2: Program nie przyszedł (Przewidź wynik)

Serwer po wdrożeniu nie ma pliku `main.dart.js` (ktoś zapomniał go skopiować). Co zobaczy użytkownik strony z ekranem ładowania z sekcji 6? Co pokaże konsola? Jak bootstrap mógłby to zauważyć?

<details>
<summary>Odpowiedź</summary>

Kółko i tekst „Pobieranie aplikacji…” (po angielsku „Downloading the app…”) bez końca. W próbie z Puppeteerem, który przerywał zapytanie o `main.dart.js`, po 4 sekundach tekst się nie zmienił, `<flutter-view>` nie powstał, a konsola miała jedną linię „Failed to load resource: net::ERR_FAILED”, bez błędu strony. Etap „Uruchamianie…” nigdy nie nastąpił, bo `onEntrypointLoaded` wywołuje dopiero wykonany program.

Loader z wywołaniem zwrotnym `onEntrypointLoaded` tylko wstawia znacznik `<script>` i nie nasłuchuje jego błędu (`_loadJSEntrypoint` w `entrypoint_loader.js`). Błąd wczytania skryptu nie wypływa jednak do `window` jak zwykłe zdarzenie, ale da się go złapać w fazie przechwytywania. Nasłuch dodany przed skryptami strony:

```js
window.__bledy = [];
addEventListener('error', e => __bledy.push(e.target.tagName + ' ' + e.target.src), true);
```

zapisał `SCRIPT http://localhost:8800/main.dart.js`. Bootstrap mógłby w takim nasłuchu podmienić tekst na komunikat z prośbą o odświeżenie strony (kolejny klucz ARB i kolejny wpis w teście z sekcji 6). Projekt tej części tego nie robi.

</details>

### Ćwiczenie 3: Odroczony import i skrót w nazwach (Pytanie)

`flutter build web -h` opisuje opcję `--web-content-hash`, która dopisuje do nazw plików skrót zawartości, żeby przeglądarka po wdrożeniu nie brała starych plików z pamięci podręcznej (więcej w [module 3.2](02-pwa-i-serwer.md)). Co się stanie, gdy zbudujesz z nią przykład z sekcji 2? Dlaczego?

<details>
<summary>Odpowiedź</summary>

Build się nie uda:

```console
$ flutter build web --web-content-hash -t lib/m3_1/start.dart
Target dart2js failed: Error: "--web-content-hash" does not yet support deferred imports: deferred part files keep unhashed names and can be served stale from the browser cache alongside a new entrypoint. Remove the deferred imports or build without "--web-content-hash".
…
Error: Failed to compile application for the Web.
```

Komunikat sam podaje powód. `main.dart.js` dostałby nazwę ze skrótem, ale części dalej nazywałyby się `main.dart.js_1.part.js`, a ich adresy są wpisane w programie (`deferredPartUris`). Po wdrożeniu nowa wersja programu mogłaby dostać z pamięci podręcznej starą część i wykonać niepasujący kod. Narzędzie sprawdza to po kompilacji (`_checkNoDeferredParts` w `build_system/targets/web.dart`). To samo dotyczy `--enable-wasm-deferred-loading`, które z `--web-content-hash` jest odrzucane już przy starcie polecenia. Wybierasz więc jedno z dwóch: odroczone ładowanie albo nazwy ze skrótem. Moduł 3.2 wybiera nazwy ze skrótem dla aplikacji bez odroczonych importów.

</details>

## Ściągawka

| Pojęcie / API | Co robi / kiedy |
|---|---|
| `import '…' deferred as x` | biblioteka w osobnym pliku (`main.dart.js_N.part.js`), dostępna po `x.loadLibrary()` |
| `x.loadLibrary()` | pobiera część; dart2js ponawia 3 razy (`?dart2jsRetry=N`), potem `DeferredLoadException`; kolejne wywołanie próbuje od nowa |
| stałe z biblioteki odroczonej | niedozwolone: `x.Ekran()` bez `const` |
| `--enable-wasm-deferred-loading` | ukryta; dzieli też `main.dart.wasm` na moduły |
| `--dump-info` | ukryta; `main.dart.js.info.json` z rozmiarem i plikiem każdego elementu |
| przycinanie ikon | tylko stałe `IconData`; ikona z kodem z danych znika bez błędu buildu |
| `--no-tree-shake-icons` | cała czcionka ikon (1,6 MB) |
| `--source-maps` | `main.dart.js.map` i komentarz `sourceMappingURL`; ścieżki względem `.dart_tool/flutter_build/<skrót>/` |
| `source_map_stack_trace` | tłumaczy stos z konsoli na pliki i linie Darta |
| ekran ładowania | HTML w `index.html`, etapy w `onEntrypointLoaded`, usunięcie po `flutter-first-frame` |
| `--web-content-hash` | niezgodne z odroczonymi importami |
| FCP, LCP | mierzą ekran ładowania, nie aplikację; płótno nie jest kandydatem LCP |

## Podsumowanie

1. Przed pierwszą klatką przeglądarka pobiera głównie silnik graficzny i `main.dart.js`. Na silnik wpływasz wyborem renderera, na program tym, co importujesz.
2. `deferred as` i `loadLibrary` przenoszą do osobnego pliku wszystko, czego używa tylko odroczona biblioteka, także framework i widgety. Ekran danych z `drift` zabrał z `main.dart.js` pół megabajta i 0,4 s przy 10 Mb/s. Błąd pobierania trzeba obsłużyć; ponowne `loadLibrary` próbuje od nowa.
3. `--dump-info` i krótki skrypt pokazują, które pakiety zajmują miejsce w każdym pliku. Silnik webowy to jedna piąta programu i zostaje na starcie.
4. Flutter przycina tylko czcionki ikon i tylko na podstawie stałych `IconData`. Ikona wybierana w trakcie działania znika z buildu release bez ostrzeżenia.
5. Mapa źródeł z `--source-maps` pozwala odczytać stos z produkcji, ale ma ścieżki z komputera budującego; przechowuj ją obok buildu. Ekran ładowania z kolorami motywu i tekstami z ARB, pilnowanymi testem, skraca czas pustej strony z 7 s do 144 ms przy wolnym łączu, choć sama aplikacja startuje tak samo.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.4 Dane w przeglądarce](../02-interop/04-dane.md) · **Następny moduł:** [3.2 PWA i serwer](02-pwa-i-serwer.md) · [Spis treści](../../README.md#część-5-flutter-w-przeglądarce)
