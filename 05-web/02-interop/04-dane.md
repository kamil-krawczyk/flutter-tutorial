---
id: "2.4"
title: "Dane w przeglądarce"
difficulty: "advanced"
section: "02-interop"
prerequisites:
  - "Sieć z przeglądarki"
  - "Praca bez sieci: lokalna baza i synchronizacja"
  - "Ustawienia: język i motyw jako providery"
---

# 2.4 Dane w przeglądarce

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** [Sieć z przeglądarki](03-siec.md); z części 2 [Praca bez sieci: lokalna baza i synchronizacja](../../02-riverpod/02-aplikacja/05-offline.md) i [Ustawienia: język i motyw jako providery](../../02-riverpod/02-aplikacja/07-ustawienia.md)
- **Cele nauki:**
  1. Wiedzieć, jakie magazyny ma przeglądarka i że każdy z nich należy do jednego originu
  2. Odczytać w `localStorage`, co zapisał `shared_preferences`, i przewidzieć, które klucze zobaczy i usunie
  3. Uruchomić `drift` w przeglądarce w dwóch trybach, w IndexedDB i w OPFS, i wiedzieć, od czego zależy wybór
  4. Sprawdzić zajętość i limit danych strony oraz poprosić o ochronę przed usunięciem
  5. Wyczyścić dane witryny i testować kod korzystający z magazynów w Chrome i w maszynie wirtualnej

---

Na desktopie `shared_preferences` zapisuje plik, a `drift` otwiera plik bazy SQLite w katalogu danych aplikacji. W przeglądarce plików nie ma. Jest za to kilka magazynów, które przeglądarka przydziela stronie. Każdy ma inne API, inną trwałość i inne reguły, kto widzi dane.

Podobne wywołania nie oznaczają podobnego zachowania. `shared_preferences` działa na webie bez zmian w kodzie, ale dane należą do originu, więc ta sama aplikacja pod innym portem albo domeną startuje z pustym magazynem. Jeszcze trudniej zauważyć skutek zmiany nagłówków serwera: baza `drift` może zostać w magazynie, którego aplikacja już nie otwiera.

Ten moduł nie powtarza tego, co o `shared_preferences` i `drift` mówi część 2. Pokazuje tylko to, co dzieje się w przeglądarce. Zbudujesz ekran z trzema częściami: gwiazdkami ulubionych przepisów w `shared_preferences`, stanem magazynu przeglądarki i notatkami w bazie `drift`. Każdy wynik porównasz z tym, co zapisał Chrome.

## 1. Magazyny przeglądarki

Przeglądarka daje stronie kilka miejsc na dane:

| Magazyn | Co trzyma | API | Kto korzysta w tym module |
|---|---|---|---|
| `localStorage` | pary napis–napis | synchroniczne: `getItem`, `setItem` | `shared_preferences` |
| `sessionStorage` | pary napis–napis, tylko do zamknięcia karty | jak `localStorage` | ćwiczenie 2 |
| IndexedDB | obiekty w bazach z transakcjami | asynchroniczne, oparte na zdarzeniach | `drift` bez nagłówków COOP i COEP |
| OPFS (Origin Private File System) | prywatne pliki strony | asynchroniczne, w wątku roboczym także synchroniczne | `drift` z nagłówkami |
| ciasteczka | małe pary nazwa–wartość, wysyłane do serwera | `document.cookie`, nagłówki HTTP | [moduł 2.3](03-siec.md#7-ciasteczka-a-tokeny) |

Wszystkie należą do originu, czyli schematu, hosta i portu (z jednym wyjątkiem: ciasteczek, które dzielą porty, co pokazał moduł 2.3). Dlatego aplikacja w tej części zawsze działa pod `http://localhost:8000`: przy innym porcie widziałaby inne, puste magazyny. Ćwiczenie 2 z [modułu 0.2](../00-start/02-projekt.md#ćwiczenie-2-gdzie-są-moje-ulubione-pytanie) pokazało to na ulubionych, a ten sam moduł opisał, gdzie `flutter run -d chrome` przechowuje profil przeglądarki między uruchomieniami: w `.dart_tool/chrome-device/`.

> **Na desktopie:** te same pakiety piszą do plików. Tabela w [Riverpodzie 2.3](../../02-riverpod/02-aplikacja/03-sesja.md) zestawia, gdzie `shared_preferences` trzyma dane na macOS, w Linuksie i w przeglądarce. Żadne z tych miejsc nie jest szyfrowane.

## 2. Pakiety i pliki w `web/`

`shared_preferences` jest w projekcie od [modułu 0.2](../00-start/02-projekt.md). Dodaj `drift` z generatorem:

```console
$ flutter pub add drift drift_flutter dev:drift_dev
Resolving dependencies...
Downloading packages...
+ charcode 1.4.0
+ drift 2.36.0
+ drift_dev 2.36.0
+ drift_flutter 0.3.1
+ jni_flutter 1.1.1
  material_color_utilities 0.13.0 (0.13.1 available)
+ native_toolchain_c 0.19.7
+ path_provider 2.1.7
+ path_provider_android 2.3.2
+ path_provider_foundation 2.6.1
+ process 5.0.6
+ recase 4.1.0
+ sqlcipher_flutter_libs 0.7.0+eol
+ sqlite3 3.9.4
+ sqlite3_flutter_libs 0.6.0+eol
+ sqlparser 0.46.0
  test_api 0.7.14 (0.7.16 available)
  vector_math 2.4.3 (2.4.4 available)
+ yaml_edit 2.2.4
Changed 16 dependencies!
3 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

Rolę pakietów opisuje [Riverpod 2.5](../../02-riverpod/02-aplikacja/05-offline.md#2-pakiety). `drift` wydaje `simonbinder.eu`, na licencji MIT, z oznaczeniem `is:wasm-ready` na pub.dev; wersja 2.36.0 wyszła 9 grudnia 2026. Tym razem na liście jest też `sqlite3`, bo ten projekt, w odróżnieniu od workspace'u tablicy, nie miał go wcześniej.

Testy w Chrome (sekcja 8) importują dwa pakiety, które projekt już ma pośrednio. Reguła `depend_on_referenced_packages` wymaga, żeby importowany pakiet był wpisany w `pubspec.yaml`, więc dodaj je jako zależności deweloperskie:

```console
$ flutter pub add dev:shared_preferences_web dev:shared_preferences_platform_interface
```

Zmiany w `pubspec.yaml`:

```diff
   sdk: ^3.14.2
 
 dependencies:
+  drift: ^2.36.0
+  drift_flutter: ^0.3.1
   flutter:
     sdk: flutter
   flutter_riverpod: ^3.5.0
 …
   build_runner: ^2.17.2
   riverpod_generator: ^4.0.10
   dhttpd: ^4.3.0
+  drift_dev: ^2.36.0
+  shared_preferences_web: ^2.4.3
+  shared_preferences_platform_interface: ^2.4.2
 
 flutter:
   generate: true
```

Przeglądarka nie ma SQLite, więc `drift` uruchamia go skompilowanego do WebAssembly, w osobnym wątku. Pobierz `sqlite3.wasm` i `drift_worker.js` z wydania `drift-2.36.0` do katalogu `web/` tak samo jak w [Riverpodzie 2.5](../../02-riverpod/02-aplikacja/05-offline.md#2-pakiety). Pliki mają 758 836 i 359 033 bajtów. `flutter build web` kopiuje je do `build/web` razem z resztą katalogu `web/`, a `dhttpd` wysyła `.wasm` z typem `application/wasm`, którego wymaga przeglądarka.

## 3. Ekran laboratorium

Gotowy ekran wygląda tak, po dwóch gwiazdkach i dwóch notatkach:

![Ekran „Dane w przeglądarce”: trzy przepisy, dwa z pełną gwiazdką; stan magazynu: zajęte 27 kB z 10 737 MB, dane niechronione, klucz localStorage „ulubione”, baza drift opfsLocks; dwie notatki](img/m2_4_dane.png)

Ten zrzut pochodzi ze strony serwowanej z nagłówkami COOP i COEP. Bez nich ta sama aplikacja wybiera inny magazyn bazy i zajmuje więcej miejsca (sekcja 5):

![Ten sam ekran po angielsku, w ciemnym motywie: zajęte 100 kB, baza drift sharedIndexedDb, brakuje dedicatedWorkersInSharedWorkers i sharedArrayBuffers](img/m2_4_dane_en_ciemny.png)

Ekran składa się z trzech widgetów. Ich providery leżą w plikach `ulubione.dart`, `magazyn.dart` i `notatki.dart`, które omawiają kolejne sekcje. W samym kodzie ekranu nie ma nic nowego:

<details><summary>Pełny plik: <code>lib/m2_4/dane.dart</code> (161 linii)</summary>

```dart
// plik: lib/m2_4/dane.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/dane.dart';
import '../wspolne/aplikacja.dart';
import 'magazyn.dart';
import 'notatki.dart';
import 'ulubione.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranDanych())));
}

/// Ulubione w shared_preferences, stan magazynu i notatki w drift.
class EkranDanych extends StatelessWidget {
  const EkranDanych({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final naglowek = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.daneTytul)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.daneUlubione, style: naglowek),
          const ListaUlubionych(),
          const Divider(height: 32),
          Text(l10n.daneMagazyn, style: naglowek),
          const SizedBox(height: 8),
          const StanMagazynuWidok(),
          const Divider(height: 32),
          Text(l10n.daneNotatki, style: naglowek),
          const Notatnik(),
        ],
      ),
    );
  }
}

class ListaUlubionych extends ConsumerWidget {
  const ListaUlubionych({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final ulubione = ref.watch(ulubioneProvider).value ?? const {};
    return Column(
      children: [
        for (final przepis in przepisy)
          ListTile(
            title: Text(przepis.nazwa),
            trailing: IconButton(
              tooltip: ulubione.contains(przepis.id)
                  ? l10n.daneUsunUlubiony
                  : l10n.daneDodajUlubiony,
              isSelected: ulubione.contains(przepis.id),
              icon: const Icon(Icons.star_border),
              selectedIcon: const Icon(Icons.star),
              onPressed: () =>
                  ref.read(ulubioneProvider.notifier).przelacz(przepis.id),
            ),
          ),
      ],
    );
  }
}

class Notatnik extends ConsumerStatefulWidget {
  const Notatnik({super.key});

  @override
  ConsumerState<Notatnik> createState() => _NotatnikState();
}

class _NotatnikState extends ConsumerState<Notatnik> {
  final _tresc = TextEditingController();

  @override
  void dispose() {
    _tresc.dispose();
    super.dispose();
  }

  Future<void> _dodaj() async {
    final tresc = _tresc.text.trim();
    if (tresc.isEmpty) return;
    await ref.read(bazaProvider).dodaj(tresc);
    _tresc.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final notatki = ref.watch(tresciNotatekProvider).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _tresc,
                decoration: InputDecoration(labelText: l10n.daneNowaNotatka),
                onSubmitted: (_) => _dodaj(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(onPressed: _dodaj, child: Text(l10n.daneDodaj)),
          ],
        ),
        for (final notatka in notatki)
          ListTile(leading: const Icon(Icons.notes), title: Text(notatka)),
      ],
    );
  }
}

class StanMagazynuWidok extends ConsumerWidget {
  const StanMagazynuWidok({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final baza = ref.watch(magazynBazyProvider);
    final stan = ref.watch(stanMagazynuProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        if (stan != null) ...[
          Text(l10n.daneZajete(stan.zajete / 1e3, stan.limit / 1e6)),
          Text(stan.trwaly ? l10n.daneTrwalyTak : l10n.daneTrwalyNie),
          Text(l10n.daneKlucze(stan.klucze.join(', '))),
        ],
        Text(
          baza == null
              ? l10n.daneBazaZamknieta
              : l10n.daneBaza(baza.magazyn, baza.brakuje),
        ),
        Wrap(
          spacing: 8,
          children: [
            FilledButton.tonal(
              onPressed: () async {
                await ref.read(magazynProvider).poprosOTrwalosc();
                ref.invalidate(stanMagazynuProvider);
              },
              child: Text(l10n.daneProsba),
            ),
            OutlinedButton(
              onPressed: () => ref.invalidate(stanMagazynuProvider),
              child: Text(l10n.daneOdswiez),
            ),
          ],
        ),
      ],
    );
  }
}
```

</details>

Lista przepisów pochodzi z `lib/m1_2/dane.dart`. Zajętość przychodzi w bajtach, a ekran dzieli ją przez 1000 (kB) i limit przez milion (MB).

### Teksty

Nowe wpisy w `lib/l10n/app_pl.arb`:

```json
  "daneTytul": "Dane w przeglądarce",
  "@daneTytul": {"description": "Tytuł ekranu z danymi zapisanymi w przeglądarce (moduł 2.4)"},
  "daneUlubione": "Ulubione (shared_preferences)",
  "@daneUlubione": {"description": "Nagłówek listy ulubionych przepisów zapisanych w shared_preferences (moduł 2.4)"},
  "daneDodajUlubiony": "Dodaj do ulubionych",
  "@daneDodajUlubiony": {"description": "Podpowiedź gwiazdki przepisu spoza ulubionych (moduł 2.4)"},
  "daneUsunUlubiony": "Usuń z ulubionych",
  "@daneUsunUlubiony": {"description": "Podpowiedź gwiazdki ulubionego przepisu (moduł 2.4)"},
  "daneNotatki": "Notatki (drift)",
  "@daneNotatki": {"description": "Nagłówek notatek zapisanych w bazie drift (moduł 2.4)"},
  "daneNowaNotatka": "Nowa notatka",
  "@daneNowaNotatka": {"description": "Pole treści nowej notatki (moduł 2.4)"},
  "daneDodaj": "Dodaj",
  "@daneDodaj": {"description": "Przycisk dodania notatki (moduł 2.4)"},
  "daneMagazyn": "Magazyn przeglądarki",
  "@daneMagazyn": {"description": "Nagłówek sekcji z limitem i trwałością danych strony (moduł 2.4)"},
  "daneZajete": "Zajęte: {zajete} kB z {limit} MB",
  "@daneZajete": {"description": "Wynik navigator.storage.estimate(): zajęte w kilobajtach, limit w megabajtach (moduł 2.4)", "placeholders": {"zajete": {"type": "double", "format": "decimalPatternDigits", "optionalParameters": {"decimalDigits": 0}}, "limit": {"type": "double", "format": "decimalPatternDigits", "optionalParameters": {"decimalDigits": 0}}}},
  "daneTrwalyTak": "Dane chronione przed usunięciem: tak",
  "@daneTrwalyTak": {"description": "navigator.storage.persisted() zwrócił true (moduł 2.4)"},
  "daneTrwalyNie": "Dane chronione przed usunięciem: nie",
  "@daneTrwalyNie": {"description": "navigator.storage.persisted() zwrócił false (moduł 2.4)"},
  "daneKlucze": "Klucze localStorage: {klucze}",
  "@daneKlucze": {"description": "Lista kluczy localStorage strony (moduł 2.4)", "placeholders": {"klucze": {"type": "String"}}},
  "daneBaza": "Baza drift: {magazyn}; brakuje: {brakuje}",
  "@daneBaza": {"description": "Magazyn wybrany przez drift i brakujące funkcje przeglądarki (moduł 2.4)", "placeholders": {"magazyn": {"type": "String"}, "brakuje": {"type": "String"}}},
  "daneBazaZamknieta": "Baza drift: jeszcze nie otwarta",
  "@daneBazaZamknieta": {"description": "Baza drift nie została jeszcze otwarta (moduł 2.4)"},
  "daneProsba": "Poproś o trwałość",
  "@daneProsba": {"description": "Przycisk wywołujący navigator.storage.persist() (moduł 2.4)"},
  "daneOdswiez": "Odśwież",
  "@daneOdswiez": {"description": "Przycisk ponownego odczytu stanu magazynu (moduł 2.4)"},
  "daneWizyty": "Wizyty w tej przeglądarce: {wszystkie}, w tej karcie: {wKarcie}",
  "@daneWizyty": {"description": "Liczniki z localStorage i sessionStorage (ćwiczenie modułu 2.4)", "placeholders": {"wszystkie": {"type": "int"}, "wKarcie": {"type": "int"}}}
```

i w `lib/l10n/app_en.arb`:

```json
  "daneTytul": "Data in the browser",
  "daneUlubione": "Favourites (shared_preferences)",
  "daneDodajUlubiony": "Add to favourites",
  "daneUsunUlubiony": "Remove from favourites",
  "daneNotatki": "Notes (drift)",
  "daneNowaNotatka": "New note",
  "daneDodaj": "Add",
  "daneMagazyn": "Browser storage",
  "daneZajete": "Used: {zajete} kB of {limit} MB",
  "daneTrwalyTak": "Data protected from eviction: yes",
  "daneTrwalyNie": "Data protected from eviction: no",
  "daneKlucze": "localStorage keys: {klucze}",
  "daneBaza": "drift database: {magazyn}; missing: {brakuje}",
  "daneBazaZamknieta": "drift database: not opened yet",
  "daneProsba": "Request persistence",
  "daneOdswiez": "Refresh",
  "daneWizyty": "Visits in this browser: {wszystkie}, in this tab: {wKarcie}"
```

`daneWizyty` przyda się w ćwiczeniu 2. Po zmianach uruchom `flutter gen-l10n` i `dart run build_runner build`.

## 4. `shared_preferences` w `localStorage`

### Provider ulubionych

Ulubione to zbiór identyfikatorów przepisów. Provider czyta je przez `SharedPreferencesAsync`, tak jak ustawienia w [Riverpodzie 2.7](../../02-riverpod/02-aplikacja/07-ustawienia.md#2-providery-ustawień), i zapisuje posortowaną listę:

```dart
// plik: lib/m2_4/ulubione.dart
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'ulubione.g.dart';

/// Klucz listy ulubionych. W przeglądarce SharedPreferencesAsync używa go
/// wprost jako klucza localStorage, bez przedrostka.
const kluczUlubionych = 'ulubione';

@Riverpod(keepAlive: true)
SharedPreferencesAsync preferencje(Ref ref) => SharedPreferencesAsync();

/// Identyfikatory ulubionych przepisów.
@riverpod
class Ulubione extends _$Ulubione {
  @override
  Future<Set<String>> build() async {
    final preferencje = ref.watch(preferencjeProvider);
    return {...?await preferencje.getStringList(kluczUlubionych)};
  }

  Future<void> przelacz(String id) async {
    final ulubione = {...await future};
    if (!ulubione.remove(id)) ulubione.add(id);
    await ref
        .read(preferencjeProvider)
        .setStringList(kluczUlubionych, ulubione.toList()..sort());
    state = AsyncData(ulubione);
  }
}
```

### Co trafia do `localStorage`

Po kliknięciu dwóch gwiazdek `localStorage` strony zawiera jeden klucz. Odczytany wyrażeniem `JSON.stringify(localStorage)` w konsoli Chrome:

```
{"ulubione":"[\"risotto-z-pieczarkami\",\"zupa-dyniowa\"]"}
```

Klucz to nazwa z kodu, a wartość to lista w JSON-ie. Tak zapisuje implementacja webowa z pakietu `shared_preferences_web` 2.4.3: każdą wartość koduje `json.encode`, a klucz przekazuje bez zmian:

```dart zrodlo
    html.window.localStorage.setItem(key, _encodeValue(value));
```

Starsze API, `SharedPreferences.getInstance()`, dokleja do każdego klucza przedrostek. W tym samym pakiecie:

```dart zrodlo
  static const String _defaultPrefix = 'flutter.';
```

`preferencje.setInt('licznik', 3)` w starym API daje więc w `localStorage` klucz `flutter.licznik` z wartością `3`. `SharedPreferencesWithCache` używa pod spodem `SharedPreferencesAsync`, więc zapisuje jak ono, bez przedrostka. Aplikacja, która przechodzi ze starego API na nowe, nie zobaczy więc swoich starych danych. Pakiet ma do tego funkcję `migrateLegacySharedPreferencesToSharedPreferencesAsyncIfNecessary` w `package:shared_preferences/util/legacy_to_async_migration_util.dart`; w tym module nie była potrzebna, bo projekt nie używał wcześniej starego API.

> **Pułapka:** `localStorage` jest wspólny dla kart, ale provider trzyma w każdej karcie własną kopię zbioru. Gdy użytkownik doda jeden przepis w pierwszej karcie, a drugi w otwartej wcześniej drugiej, druga zapisze listę bez pierwszego przepisu i nadpisze jego gwiazdkę. `przelacz` w tym module przed tym nie chroni. Jeśli to ważne, czytaj listę z magazynu tuż przed zapisem i odświeżaj providera po zdarzeniu `storage`, które przeglądarka wysyła do pozostałych kart (wiązanie jak w [module 2.1](01-js-interop.md)). Dane, których nie wolno zgubić, trzymaj w bazie albo na serwerze.

### Cudze klucze

Brak przedrostka ma skutek uboczny. `localStorage` jest jeden na origin, a `SharedPreferencesAsync` uważa za swoje wszystkie klucze, których wartość jest poprawnym JSON-em. Wybór kluczy w `shared_preferences_web`:

```dart zrodlo
Iterable<String> _getAllowedKeys({
  Set<String>? allowList,
}) {
  return html.window.localStorage.keys
      .where((String key) => allowList?.contains(key) ?? true);
}
```

Odczyt potem odrzuca wartości, których nie da się zdekodować, ale usuwanie (`clear`) już nie. Test w sekcji 8 zapisuje obok siebie `cudzy` z wartością `{"a":1}` i `nie-json` z wartością `abc`. `getKeys()` zwraca `{'cudzy'}`, a po `clear()` w `localStorage` nie zostaje nic. Ćwiczenie 1 pokazuje, jak ograniczyć `clear` do własnych kluczy.

> **W przeglądarce:** `localStorage` jest synchroniczne i przechowuje tylko napisy. `SharedPreferencesAsync` ma asynchroniczne API dla zgodności z innymi platformami, ale w przeglądarce pod spodem są synchroniczne wywołania `localStorage`. Duże wartości trzymaj w IndexedDB albo w bazie, nie w preferencjach: każdy zapis koduje i zapisuje cały napis od nowa, na głównym wątku strony.

## 5. `drift` w przeglądarce

### Baza notatek

Baza ma jedną tabelę: notatki z identyfikatorem i treścią. Kod jest taki jak w Riverpodzie 2.5, z jedną zmianą: `onResult` nie wypisuje wyboru `drift` do konsoli, tylko zapisuje go w providerze `MagazynBazy`, żeby ekran mógł go pokazać:

<details><summary>Pełny plik: <code>lib/m2_4/notatki.dart</code> (67 linii)</summary>

```dart
// plik: lib/m2_4/notatki.dart
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'notatki.g.dart';

@DataClassName('Notatka')
class Notatki extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get tresc => text()();
}

@DriftDatabase(tables: [Notatki])
class BazaNotatek extends _$BazaNotatek {
  BazaNotatek(super.polaczenie);

  @override
  int get schemaVersion => 1;

  /// Treści notatek od najnowszej; nowy wynik po każdym zapisie.
  Stream<List<String>> tresci() {
    final zapytanie = select(notatki)
      ..orderBy([(n) => OrderingTerm.desc(n.id)]);
    return zapytanie.map((notatka) => notatka.tresc).watch();
  }

  Future<void> dodaj(String tresc) =>
      into(notatki).insert(NotatkiCompanion.insert(tresc: tresc));
}

/// Magazyn wybrany przez drift w przeglądarce i brakujące funkcje
/// przeglądarki; null przed otwarciem bazy.
@Riverpod(keepAlive: true)
class MagazynBazy extends _$MagazynBazy {
  @override
  ({String magazyn, String brakuje})? build() => null;

  void ustaw(String magazyn, String brakuje) =>
      state = (magazyn: magazyn, brakuje: brakuje);
}

/// Baza przepisy: w przeglądarce SQLite w WebAssembly z plików w web/.
@Riverpod(keepAlive: true)
BazaNotatek baza(Ref ref) {
  final baza = BazaNotatek(
    driftDatabase(
      name: 'przepisy',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
        onResult: (wynik) => ref
            .read(magazynBazyProvider.notifier)
            .ustaw(
              wynik.chosenImplementation.name,
              wynik.missingFeatures.map((cecha) => cecha.name).join(', '),
            ),
      ),
    ),
  );
  ref.onDispose(baza.close);
  return baza;
}

/// Typ zwracany to lista napisów, a nie wierszy Notatka: tej klasy
/// riverpod_generator nie widzi, bo generuje ją drift w tym samym kroku.
@riverpod
Stream<List<String>> tresciNotatek(Ref ref) => ref.watch(bazaProvider).tresci();
```

</details>

`chosenImplementation` to magazyn, który `drift` wybrał, a `missingFeatures` to funkcje przeglądarki, których zabrakło do lepszego. Obie wartości to enumy, więc ekran pokazuje ich `name`.

> **Pułapka:** provider listy nie może zwracać wierszy, `Stream<List<Notatka>>`. Dla providera o nazwie `notatki` z takim typem `dart run build_runner build` przerywa generowanie z błędem: „Invalid provider type: the return type of "notatki" could not be resolved.”. Klasę `Notatka` generuje `drift_dev` w tym samym przebiegu `build_runner`, więc `riverpod_generator` widzi w tym miejscu nieznany typ. Przeniesienie providera do osobnego pliku nie pomaga. Provider zwraca więc same treści, `Stream<List<String>>`; zapytanie `tresci()` przekształca wiersze przez `.map`.

> **Pułapka:** nie nazywaj też tego providera `notatki`, czyli tak jak getter tabeli w klasie bazy. Analizator zgłasza wtedy w metodach `BazaNotatek` cztery błędy, m.in.: `The argument type 'Stream<List<String>> Function(Ref)' can't be assigned to the parameter type 'ResultSetImplementation<HasResultSet, dynamic>'.`. Dart szuka nazwy najpierw w zasięgu leksykalnym: w ciele klasy, potem w bibliotece. Getter `notatki` jest odziedziczony po wygenerowanej klasie `_$BazaNotatek`, więc w zasięgu leksykalnym go nie ma, a funkcja najwyższego poziomu o tej samej nazwie jest. `select(notatki)` dostaje więc funkcję zamiast tabeli. Stąd nazwa `tresciNotatek`.

### Dwa magazyny

`drift` wybiera magazyn według tego, co umie przeglądarka, i według tego, co już w niej leży. Uruchom zbudowaną aplikację dwa razy, raz bez nagłówków i raz z nagłówkami COOP i COEP z [modułu 1.1](../01-przegladarka/01-js-czy-wasm.md#4-wielowątkowy-skwasm-nagłówki-coop-i-coep), na świeżym profilu Chrome:

```console
$ flutter build web -t lib/m2_4/dane.dart
$ dart run dhttpd --path build/web --port 8000
$ dart run dhttpd --path build/web --port 8000 --headers "Cross-Origin-Opener-Policy=same-origin;Cross-Origin-Embedder-Policy=require-corp"
```

Wyniki w Chrome, na stronach ze zrzutów z sekcji 3 (bez nagłówków jedna notatka, z nagłówkami dwie):

| | Bez nagłówków | Z COOP i COEP |
|---|---|---|
| `crossOriginIsolated` | `false` | `true` |
| `chosenImplementation` | `sharedIndexedDb` | `opfsLocks` |
| `missingFeatures` | `dedicatedWorkersInSharedWorkers, sharedArrayBuffers` | `dedicatedWorkersInSharedWorkers` |
| baza w IndexedDB (`indexedDB.databases()`) | `[{"name":"przepisy","version":1}]` | brak |
| baza w OPFS | brak | plik `drift_db/przepisy/database`, 24 576 bajtów |
| „Zajęte” na ekranie | 100 kB | 27 kB |

Komentarze przy enumie `WasmStorageImplementation` w `drift` opisują oba tryby. `sharedIndexedDb` udaje system plików na IndexedDB, w jednym wątku roboczym typu Shared Worker, wspólnym dla wszystkich kart strony. `opfsLocks` zapisuje prawdziwy plik bazy w OPFS: każda karta uruchamia dwa zwykłe wątki robocze, które zamieniają asynchroniczne API OPFS na synchroniczne przez `Atomics.wait` i `Atomics.notify`. To wymaga `SharedArrayBuffer`, a ten Chrome daje tylko stronie odizolowanej nagłówkami COOP i COEP. Preferowany tryb, `opfsShared`, wymagałby uruchamiania wątków roboczych wewnątrz Shared Workera (`dedicatedWorkersInSharedWorkers`). Według tego samego komentarza Chrome tego nie umie (https://crbug.com/1088481), stąd ta pozycja na liście braków w obu kolumnach. Porównanie wydajności trybów jest w [dokumentacji `drift`](https://drift.simonbinder.eu/platforms/web/); ten moduł go nie mierzył.

Nagłówki przy `flutter run` zależą od opcji. Narzędzie dodaje je samo dla rendererów Wasm, ze łagodniejszą wartością COEP (`web_constants.dart` w `flutter_tools`):

```dart zrodlo
const kCrossOriginIsolationHeaders = <String, String>{
  'Cross-Origin-Opener-Policy': 'same-origin',
  'Cross-Origin-Embedder-Policy': 'credentialless',
};
```

Tak wygląda to przy `flutter run -d web-server --web-port 8000` (nagłówki pokazuje `curl`, wybór `drift` widać w Chrome):

| Polecenie | Nagłówki COOP i COEP | `drift` wybrał |
|---|---|---|
| `flutter run -t lib/m2_4/dane.dart` | brak | `sharedIndexedDb` |
| `flutter run --wasm -t lib/m2_4/dane.dart` | `same-origin` i `credentialless` | `opfsLocks` |
| `flutter run --cross-origin-isolation -t lib/m2_4/dane.dart` | `same-origin` i `credentialless` | `opfsLocks` |

Opcja `--cross-origin-isolation` należy do ukrytych (widać ją w `flutter run -h -v`); z `--no-cross-origin-isolation` wyłączysz nagłówki także dla Wasm.

> **Pułapka:** po wyłączeniu nagłówków na serwerze `curl` nie pokazywał już COOP ani COEP, a strona w Chrome nadal miała `crossOriginIsolated === true` i `drift` nadal wybierał OPFS. Chrome wziął `index.html` z pamięci podręcznej: `dhttpd` wysyła `etag`, przeglądarka pyta serwer, czy plik się zmienił, i dostaje `304`. Odpowiedź `304` aktualizuje tylko nagłówki, które sama zawiera (RFC 9111, sekcja 4.3.4), więc zapamiętane COOP i COEP zostały. Dopiero wyczyszczenie pamięci podręcznej (polecenie DevTools `Network.clearBrowserCache`) dało `false`. Gdy zmieniasz nagłówki serwera, testuj na świeżym profilu albo po wyczyszczeniu pamięci podręcznej.

### Istniejąca baza wygrywa

Na Macu baza to jeden plik w znanym miejscu. W przeglądarce `drift` może trzymać bazę o tej samej nazwie w dwóch magazynach i przy każdym starcie musi zdecydować, który otworzyć. `WasmDatabase.open` w `drift` 2.36.0 tłumaczy to komentarzem:

```dart zrodlo
    // If we have an existing database in storage, we want to keep using that
    // format to avoid data loss (e.g. after a browser update that enables a
    // otherwise preferred storage implementation).
```

Sprawdź, co z tego wynika, na profilu, w którym baza powstała z nagłówkami i ma dwie notatki w OPFS:

1. Serwer bez nagłówków, pamięć podręczna wyczyszczona. `drift` wybrał `sharedIndexedDb` i pokazał pustą listę notatek. `indexedDB.databases()` zwróciło `[{"name":"przepisy","version":1}]`: powstała nowa, pusta baza. Gwiazdki zostały, bo `localStorage` od nagłówków nie zależy.
2. Z powrotem z nagłówkami. `drift` nadal wybrał `sharedIndexedDb` (na liście braków już tylko `dedicatedWorkersInSharedWorkers`) i nadal pokazał pustą listę.

Notatki nie zginęły: plik w OPFS wciąż istnieje. Aplikacja go jednak już nie otworzy. Bez nagłówków żaden tryb OPFS nie był dostępny, więc `drift` uznał, że istniejącej bazy nie ma, i założył nową w IndexedDB. Z nagłówkami istniały już dwie bazy. Wybiera je `_selectExistingDatabase`: zwraca magazyn pierwszej istniejącej bazy o tej nazwie, którą przeglądarka umie otworzyć. Baza w IndexedDB jest na liście pierwsza, bo zgłasza ją sprawdzenie w Shared Workerze, wykonywane przed sprawdzeniem w zwykłym wątku roboczym (`probe` w `drift/lib/src/web/wasm_setup.dart`).

W praktyce: zdecyduj raz, czy strona ma nagłówki COOP i COEP, i trzymaj się tego w każdym środowisku. Przełączanie `flutter run` z `--wasm` i bez niego na tym samym porcie daje ten sam efekt. Ćwiczenie 3 pyta o odwrotną kolejność.

## 6. Limity i trwałość

### Ile miejsca ma strona

Przeglądarka przydziela miejsce originowi i liczy je łącznie dla IndexedDB, OPFS, pamięci podręcznej Service Workera i innych magazynów. `navigator.storage` mówi stronie, ile zajęła i ile może. Dostęp do niego ukrywa interfejs `MagazynPrzegladarki`, żeby ekran dało się testować w maszynie wirtualnej:

```dart
// plik: lib/m2_4/magazyn.dart
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'magazyn_brak.dart' if (dart.library.js_interop) 'magazyn_web.dart';

part 'magazyn.g.dart';

/// Magazyn przeglądarki: limity, trwałość i localStorage tej strony.
abstract interface class MagazynPrzegladarki {
  /// `navigator.storage.estimate()`: zajęte bajty i limit dla originu.
  Future<({int zajete, int limit})> szacunek();

  /// `navigator.storage.persisted()`: czy dane są chronione przed usunięciem.
  Future<bool> trwaly();

  /// `navigator.storage.persist()`: prośba o ochronę; wynik to decyzja.
  Future<bool> poprosOTrwalosc();

  /// Klucze w `localStorage` tej strony, posortowane.
  List<String> kluczeLocalStorage();
}

@Riverpod(keepAlive: true)
MagazynPrzegladarki magazyn(Ref ref) => utworzMagazyn();

/// Stan magazynu do pokazania na ekranie.
typedef StanMagazynu = ({
  int zajete,
  int limit,
  bool trwaly,
  List<String> klucze,
});

@riverpod
Future<StanMagazynu> stanMagazynu(Ref ref) async {
  final magazyn = ref.watch(magazynProvider);
  final (:zajete, :limit) = await magazyn.szacunek();
  return (
    zajete: zajete,
    limit: limit,
    trwaly: await magazyn.trwaly(),
    klucze: magazyn.kluczeLocalStorage(),
  );
}
```

Implementacja webowa wywołuje trzy metody `StorageManager` z `package:web` i przelicza obietnice JavaScriptu na `Future` przez `toDart`, jak w [module 2.1](01-js-interop.md):

```dart
// plik: lib/m2_4/magazyn_web.dart
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'magazyn.dart';

MagazynPrzegladarki utworzMagazyn() => _MagazynWeb();

class _MagazynWeb implements MagazynPrzegladarki {
  web.StorageManager get _storage => web.window.navigator.storage;

  @override
  Future<({int zajete, int limit})> szacunek() async {
    final szacunek = await _storage.estimate().toDart;
    return (zajete: szacunek.usage, limit: szacunek.quota);
  }

  @override
  Future<bool> trwaly() async => (await _storage.persisted().toDart).toDart;

  @override
  Future<bool> poprosOTrwalosc() async =>
      (await _storage.persist().toDart).toDart;

  @override
  List<String> kluczeLocalStorage() {
    final magazyn = web.window.localStorage;
    return [for (var i = 0; i < magazyn.length; i++) magazyn.key(i)!]..sort();
  }
}
```

Poza przeglądarką tego API nie ma, więc druga implementacja tylko rzuca wyjątek; import warunkowy w `magazyn.dart` wybiera właściwą:

```dart
// plik: lib/m2_4/magazyn_brak.dart
import 'magazyn.dart';

/// Poza przeglądarką tego API nie ma; testy podmieniają magazynProvider.
MagazynPrzegladarki utworzMagazyn() =>
    throw UnsupportedError('Magazyn przeglądarki jest dostępny tylko na webie');
```

Ekran pokazał „Zajęte: 27 kB z 10 737 MB”. Te same dane z protokołu DevTools (`Storage.getUsageAndQuota` dla `http://localhost:8000`) wyglądały tak:

| Źródło | Zajęte | Limit |
|---|---|---|
| `navigator.storage.estimate()` w stronie | 27 175 B | 10 737 418 240 B (10 GiB) |
| `Storage.getUsageAndQuota` w DevTools | 27 175 B: `file_systems` 25 062, `indexeddb` 2113 | 296 599 420 108 B |

Zajętość się zgadza, a w rozbiciu widać plik bazy w OPFS (`file_systems`) i drobne wpisy w IndexedDB. `localStorage` w tej sumie nie ma: 25 062 + 2113 daje 27 175, choć klucz `ulubione` już istniał. Limit widziany przez stronę był równo 10 GiB, choć według DevTools Chrome przydzielał originowi prawie 30 razy więcej. Wszystkie pomiary pochodzą z Chrome bez okna, na tymczasowym profilu.

> **Tylko według dokumentacji:** według dokumentacji Chrome (web.dev, „Storage for the web”) `estimate()` celowo zaokrągla i ogranicza liczby, żeby strona nie mogła z nich odczytać ilości wolnego miejsca na dysku i rozpoznać po niej urządzenia. W pomiarze wyżej widać tylko samą różnicę; reguł zaokrąglania w kodzie Chrome moduł nie analizuje. Traktuj `estimate()` jako przybliżenie, a błąd zapisu z braku miejsca obsługuj zawsze.

### Ochrona przed usunięciem

Standard Storage (WHATWG) dzieli dane stron na „najlepszą próbę” (best-effort) i trwałe (persistent). Dane best-effort przeglądarka może usunąć sama, gdy braknie miejsca; trwałe tylko na prośbę użytkownika. `navigator.storage.persist()` prosi o tryb trwały, a `persisted()` mówi, czy go przyznano. W Chrome bez okna przycisk „Poproś o trwałość” nic nie zmienił: `persist()` zwróciło `false` i ekran nadal pokazywał „Dane chronione przed usunięciem: nie”.

> **Tylko według dokumentacji:** według dokumentacji Chrome przeglądarka nie pyta użytkownika, tylko decyduje sama i przyznaje ochronę stronom, z którymi użytkownik ma kontakt: zakładce, zainstalowanej aplikacji PWA, stronie z prawem do powiadomień. W Chrome bez okna widać tylko odmowę. Safari ma ostrzejszą regułę: według WebKit usuwa dane zapisane przez skrypt po siedmiu dniach używania przeglądarki bez kontaktu użytkownika ze stroną. Danych, które istnieją tylko w przeglądarce, nie traktuj więc jak kopii zapasowej. Kopia lokalna z [Riverpoda 2.5](../../02-riverpod/02-aplikacja/05-offline.md) trzyma niewysłane zmiany, więc aplikacji tablicy ochrona by się przydała; wróci do tego [projekt 4.1](../04-projekt/01-tablica-w-przegladarce.md).

## 7. Czyszczenie danych witryny

Dane strony może usunąć użytkownik, przeglądarka (gdy braknie miejsca) albo ty, gdy testujesz pierwsze uruchomienie. Zwykłe przeładowanie strony niczego nie usuwa: po nim gwiazdki i notatki zostały. Wszystkie magazyny originu naraz czyści polecenie protokołu DevTools:

```
Storage.clearDataForOrigin {"origin": "http://localhost:8000", "storageTypes": "all"}
```

Po nim i po przeładowaniu ekran nie miał gwiazdek ani notatek, a `localStorage` był pusty. `storageTypes` przyjmuje też listę rodzajów rozdzieloną przecinkami, np. `local_storage,indexeddb`, gdy chcesz usunąć tylko część. Polecenie możesz wysłać np. skryptem Puppeteera przez protokół DevTools.

> **Tylko według dokumentacji:** w zwykłym Chrome to samo powinien robić przycisk czyszczenia danych witryny w panelu Application narzędzi deweloperskich (Storage → Clear site data). Czy czyści dokładnie te same magazyny, sprawdź u siebie.

Profil `flutter run -d chrome` ma jeszcze jedno miejsce: kopię w `.dart_tool/chrome-device/`, odtwarzaną przy każdym uruchomieniu ([moduł 0.2](../00-start/02-projekt.md)). Usunięcie tego katalogu daje czysty profil przy następnym `flutter run`.

## 8. Testy

### Maszyna wirtualna

Test ekranu w maszynie wirtualnej podmienia wszystkie trzy magazyny: `InMemorySharedPreferencesAsync` z `shared_preferences_platform_interface` zastępuje `localStorage`, `NativeDatabase.memory()` z `package:drift/native.dart` daje bazę SQLite w pamięci, a `AtrapaMagazynu` zwraca stałe liczby:

```dart nocheck
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
```

```dart nocheck
          bazaProvider.overrideWith((ref) {
            final baza = BazaNotatek(NativeDatabase.memory());
            ref.onDispose(baza.close);
            return baza;
          }),
```

Na końcu każdego testu `rozbierz(tester)` zamienia aplikację na pusty widget i wykonuje `pump(Duration.zero)`. Bez tego każdy test ekranu kończył się błędem „A Timer is still pending even after the widget tree was disposed.”, ze stosem w `StreamQueryStore.markAsClosed`. To ta sama pułapka ze strumieniem zapytania `drift`, którą opisuje [Riverpod 2.5](../../02-riverpod/02-aplikacja/05-offline.md#baza-w-pamięci):

```dart nocheck
  Future<void> rozbierz(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  }
```

Z tych klocków złożysz testy ekranu. Komplet ma trzy: gwiazdki, notatki i stan magazynu. Ostatni sprawdza tekst „Used: 27 kB of 10,737 MB”, a po kliknięciu „Request persistence” zmianę na „Data protected from eviction: yes”:

```console
$ flutter test test/m2_4
…
00:00 +3: All tests passed!
```

### Chrome

Format kluczy, zachowanie `clear` i `navigator.storage` da się sprawdzić tylko w prawdziwej przeglądarce:

```dart
// plik: test/m2_4/fakty_test.dart
@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_web/shared_preferences_web.dart';
import 'package:strona/m2_4/magazyn_web.dart';
import 'package:web/web.dart' as web;

void main() {
  // flutter test nie rejestruje wtyczek webowych (w aplikacji robi to
  // wygenerowany web_plugin_registrant.dart), więc test robi to sam.
  // registerWith ustawia implementację starego i nowego API.
  SharedPreferencesPlugin.registerWith(null);
  final localStorage = web.window.localStorage;
  setUp(() => localStorage.clear());

  test(
    'SharedPreferencesAsync: klucz bez przedrostka, wartość w JSON-ie',
    () async {
      await SharedPreferencesAsync().setStringList('ulubione', [
        'risotto',
        'zupa',
      ]);
      expect(localStorage.getItem('ulubione'), '["risotto","zupa"]');
    },
  );

  test('SharedPreferences (stare API): przedrostek flutter.', () async {
    final preferencje = await SharedPreferences.getInstance();
    await preferencje.setInt('licznik', 3);
    expect(localStorage.getItem('flutter.licznik'), '3');
  });

  test(
    'SharedPreferencesAsync widzi i czyści cudze klucze localStorage',
    () async {
      localStorage.setItem('cudzy', '{"a":1}');
      localStorage.setItem('nie-json', 'abc');
      final preferencje = SharedPreferencesAsync();
      expect(await preferencje.getKeys(), {'cudzy'});
      await preferencje.clear();
      expect(localStorage.length, 0);
    },
  );

  test('magazyn: szacunek, trwałość, klucze', () async {
    localStorage.setItem('b', '1');
    localStorage.setItem('a', '2');
    final magazyn = utworzMagazyn();
    final (:zajete, :limit) = await magazyn.szacunek();
    expect(limit, greaterThan(zajete));
    expect(await magazyn.trwaly(), isFalse);
    expect(magazyn.kluczeLocalStorage(), ['a', 'b']);
  });
}
```

```console
$ flutter test --platform chrome test/m2_4/fakty_test.dart
…
00:00 +4: All tests passed!
$ flutter test --platform chrome --wasm test/m2_4/fakty_test.dart
…
00:00 +4: All tests passed!
```

> **Pułapka:** bez wiersza `SharedPreferencesPlugin.registerWith(null)` każdy test z preferencjami pada z „Bad state: The SharedPreferencesAsyncPlatform instance must be set.”. W aplikacji wtyczki webowe rejestruje wygenerowany plik `web_plugin_registrant.dart` w `.dart_tool`, wywoływany przed `main`. `flutter test --platform chrome` uruchamia `main` testu bez niego. `SharedPreferencesPlugin.registerWith` ustawia implementację obu API, starego i `SharedPreferencesAsync`.

> **Pułapka:** nie przekazuj do `setUp` samej metody: `setUp(localStorage.clear)`. Kompilator odrzuca taki test: „Tear-offs of external extension type interop member 'clear' are disallowed.”. Metod typów z `package:web` nie można odrywać jak zwykłych metod Darta, bo za każdą stoi wywołanie JavaScriptu, a nie funkcja Darta. Pomaga domknięcie: `setUp(() => localStorage.clear())`.

Plik `test/m2_4/fakty_test.dart` ma `@TestOn('browser')`, więc `tool/testy.sh` z [modułu 0.2](../00-start/02-projekt.md) sam uruchomi go w Chrome, a w maszynie wirtualnej pominie. Testu `drift` w Chrome moduł nie zawiera: baza potrzebuje plików z `web/` i serwera, którego strona testów nie ma.

## Ćwiczenia

### Ćwiczenie 1: Wylogowanie czyści wszystko (Przewidź wynik)

Aplikacja przy wylogowaniu wywołuje `await SharedPreferencesAsync().clear()`, żeby usunąć dane użytkownika z preferencji. Na tej samej stronie skrypt analityki trzyma w `localStorage` identyfikator odwiedzającego pod kluczem `_ga` z wartością `GA1.1.123` (napis, nie JSON), a biblioteka czatu trzyma `{"otwarty":false}` pod kluczem `czat`. Które klucze zostaną po wylogowaniu? Jak usunąć tylko ulubione?

<details>
<summary>Odpowiedź</summary>

Nie zostanie żaden. `clear` w `SharedPreferencesAsyncWeb` usuwa każdy klucz z `_getAllowedKeys`, a bez `allowList` to wszystkie klucze `localStorage`, także te, które nie są JSON-em. Test „SharedPreferencesAsync widzi i czyści cudze klucze localStorage” z sekcji 8 to potwierdza: po `clear()` `localStorage.length` to `0`. `getKeys()` przed czyszczeniem zwróciłby `czat` i własne klucze aplikacji, ale nie `_ga`, bo tej wartości nie da się zdekodować; usuwanie tego nie sprawdza.

Własne klucze wskazuje `allowList`. Pierwszy test w `test/m2_4/cwiczenia_test.dart` (rozwiązanie ćwiczenia 2) sprawdza, że po takim wywołaniu `_ga` i `czat` zostają:

```dart nocheck
await SharedPreferencesAsync().clear(allowList: {kluczUlubionych});
```

Stare API (`SharedPreferences.clear()`) usuwa tylko klucze z przedrostkiem `flutter.`, a w kodzie `clearWithParameters` stoi ostrzeżenie: „Do not use html.window.localStorage.clear() as that will remove _all_ local data”. Nowe API nie ma przedrostka, więc tej ochrony nie ma.

</details>

### Ćwiczenie 2: Licznik wizyt w dwóch kartach (Zadanie)

Napisz w `lib/m2_4/cwiczenie_sesja.dart` ekran, który przy każdym uruchomieniu strony zwiększa dwa liczniki, jeden w `localStorage`, drugi w `sessionStorage`, i pokazuje oba tekstem `daneWizyty`. Użyj samego `package:web`, bez `shared_preferences`. Przewidź, co pokaże ekran w pierwszej karcie, w drugiej karcie otwartej obok i w drugiej karcie po przeładowaniu. Dopisz test w Chrome w `test/m2_4/cwiczenia_test.dart`.

<details>
<summary>Rozwiązanie referencyjne</summary>

`policz` przyjmuje magazyn jako parametr typu `web.Storage`, więc ta sama funkcja obsłuży oba. Wartości w obu magazynach to napisy, stąd `int.parse` i interpolacja:

```dart
// plik: lib/m2_4/cwiczenie_sesja.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../wspolne/aplikacja.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranWizyt())));
}

/// Klucz licznika, ten sam w obu magazynach.
const kluczWizyt = 'wizyty';

/// Zwiększa licznik w magazynie i zwraca nową wartość.
int policz(web.Storage magazyn) {
  final wizyty = int.parse(magazyn.getItem(kluczWizyt) ?? '0') + 1;
  magazyn.setItem(kluczWizyt, '$wizyty');
  return wizyty;
}

/// Liczy uruchomienia strony w localStorage i w sessionStorage.
class EkranWizyt extends StatefulWidget {
  const EkranWizyt({super.key});

  @override
  State<EkranWizyt> createState() => _EkranWizytState();
}

class _EkranWizytState extends State<EkranWizyt> {
  final _wszystkie = policz(web.window.localStorage);
  final _wKarcie = policz(web.window.sessionStorage);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.daneTytul)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(l10n.daneWizyty(_wszystkie, _wKarcie)),
      ),
    );
  }
}
```

Pola `State` inicjalizują się raz, przy tworzeniu stanu, więc liczniki rosną raz na uruchomienie strony, a nie przy każdym `build`. Plik importuje `package:web` bez importu warunkowego: to przykład tylko dla przeglądarki, a `flutter analyze` w maszynie wirtualnej go akceptuje. Test rejestruje wtyczkę `shared_preferences`, bo pierwszy z trzech testów sprawdza odpowiedź z ćwiczenia 1:

```dart
// plik: test/m2_4/cwiczenia_test.dart
@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_web/shared_preferences_web.dart';
import 'package:strona/m2_4/cwiczenie_sesja.dart';
import 'package:strona/m2_4/ulubione.dart';
import 'package:web/web.dart' as web;

void main() {
  SharedPreferencesPlugin.registerWith(null);
  setUp(() {
    web.window.localStorage.clear();
    web.window.sessionStorage.clear();
  });

  test('ćwiczenie 1: clear z allowList zostawia cudze klucze', () async {
    final localStorage = web.window.localStorage;
    localStorage.setItem('_ga', 'GA1.1.123');
    localStorage.setItem('czat', '{"otwarty":false}');
    await SharedPreferencesAsync().setStringList(kluczUlubionych, ['zupa']);
    await SharedPreferencesAsync().clear(allowList: {kluczUlubionych});
    expect(localStorage.getItem(kluczUlubionych), isNull);
    expect(localStorage.getItem('_ga'), 'GA1.1.123');
    expect(localStorage.getItem('czat'), '{"otwarty":false}');
  });

  test('policz zwiększa licznik zapisany jako tekst', () {
    final magazyn = web.window.localStorage;
    expect(policz(magazyn), 1);
    expect(policz(magazyn), 2);
    expect(magazyn.getItem(kluczWizyt), '2');
  });

  test('localStorage i sessionStorage liczą osobno', () {
    web.window.localStorage.setItem(kluczWizyt, '5');
    expect(policz(web.window.localStorage), 6);
    expect(policz(web.window.sessionStorage), 1);
  });
}
```

```console
$ flutter test --platform chrome test/m2_4/cwiczenia_test.dart
…
00:00 +3: All tests passed!
```

W Chrome bez okna, z jednym profilem: pierwsza karta pokazała „Wizyty w tej przeglądarce: 1, w tej karcie: 1”, druga karta otwarta obok „2, w tej karcie: 1”, a druga karta po przeładowaniu „3, w tej karcie: 2”. `localStorage` jest wspólny dla wszystkich kart originu i przetrwa zamknięcie przeglądarki. `sessionStorage` ma każda karta własny i żyje, dopóki karta jest otwarta; przeładowanie go nie czyści.

</details>

### Ćwiczenie 3: Nagłówki dodane później (Pytanie)

Aplikacja działała od miesięcy bez nagłówków COOP i COEP, a użytkownicy mają w niej notatki. Wdrażasz nową wersję serwera z nagłówkami, żeby włączyć wielowątkowy Skwasm i szybszy tryb `drift`. Który magazyn wybierze `drift` u starego użytkownika, a który u nowego? Czy stary użytkownik straci notatki?

<details>
<summary>Odpowiedź</summary>

Stary użytkownik zostanie przy `sharedIndexedDb` i zachowa notatki; nowy dostanie `opfsLocks`. Tak zachował się jeden profil, na którym baza powstała bez nagłówków, a potem serwer zaczął je wysyłać: `drift` wybrał `sharedIndexedDb` i pokazał starą notatkę; na liście braków został tylko `dedicatedWorkersInSharedWorkers`. Przy pierwszej wizycie po zmianie lista zawierała też `workerError`, przy następnych już nie.

Decyduje `_selectExistingDatabase` z sekcji 5: istniejąca baza w IndexedDB jest dostępna także z nagłówkami (tryb `sharedIndexedDb` nadal działa), więc `drift` ją otwiera. `WasmDatabase.open` umie przenieść bazę z IndexedDB do OPFS, ale tylko z opcją `moveExistingIndexedDbToOpfs`, która jest domyślnie wyłączona, a `DriftWebOptions` z `drift_flutter` 0.3.1 jej nie przekazuje. Kto chce przenosić bazy, musi otworzyć ją przez `WasmDatabase.open` z `package:drift/wasm.dart` sam. Przenoszenia ten moduł nie pokazuje.

</details>

## Ściągawka

| Pojęcie / API | Co robi / kiedy |
|---|---|
| `localStorage` | napisy, synchronicznie, wspólne dla kart originu, trwałe |
| `sessionStorage` | jak `localStorage`, ale osobne dla karty i tylko do jej zamknięcia |
| `SharedPreferencesAsync` w przeglądarce | klucz bez przedrostka, wartość w JSON-ie; `getKeys` widzi cudze klucze z JSON-em |
| `SharedPreferences` (stare API) | klucze z przedrostkiem `flutter.` |
| `clear(allowList: {...})` | usuwa tylko podane klucze; bez listy cały `localStorage` |
| `web/sqlite3.wasm`, `web/drift_worker.js` | SQLite i wątek roboczy `drift`, z wydania zgodnego z `pubspec.lock` |
| `sharedIndexedDb` | tryb `drift` bez COOP i COEP: baza w IndexedDB, jeden Shared Worker |
| `opfsLocks` | tryb `drift` z COOP i COEP: plik bazy w OPFS |
| `flutter run --wasm` / `--cross-origin-isolation` | serwer deweloperski z `COOP: same-origin` i `COEP: credentialless` |
| istniejąca baza | `drift` otwiera ją zamiast lepszego trybu; zmiana nagłówków może „ukryć” dane |
| `navigator.storage.estimate()` | przybliżona zajętość i limit originu |
| `navigator.storage.persist()` / `persisted()` | prośba o ochronę przed usunięciem; decyduje przeglądarka |
| `Storage.clearDataForOrigin` | DevTools: czyści wszystkie magazyny originu |
| `SharedPreferencesPlugin.registerWith(null)` | rejestracja wtyczki w `flutter test --platform chrome` |

## Podsumowanie

1. Przeglądarka ma `localStorage`, `sessionStorage`, IndexedDB, OPFS i ciasteczka. Wszystkie poza ciasteczkami należą do jednego originu, więc inny port to inne, puste dane.
2. `SharedPreferencesAsync` zapisuje w `localStorage` klucz bez przedrostka i wartość w JSON-ie. Stare API dokleja `flutter.`. Bez przedrostka `clear()` usuwa wszystkie klucze strony, także cudze; chroni przed tym `allowList`.
3. `drift` uruchamia SQLite w WebAssembly z plików w `web/`. Bez nagłówków COOP i COEP trzyma bazę w IndexedDB (`sharedIndexedDb`), z nimi w pliku OPFS (`opfsLocks`). `flutter run --wasm` dodaje te nagłówki sam.
4. Istniejąca baza wygrywa z lepszym trybem. Zmiana nagłówków w jedną stronę zostawia starą bazę w użyciu, a w drugą może zostawić dane w magazynie, którego aplikacja już nie otwiera.
5. `navigator.storage.estimate()` podaje przybliżoną zajętość i limit, a `persist()` prosi o ochronę, o której decyduje przeglądarka. `Storage.clearDataForOrigin` czyści wszystko naraz. W testach Chrome wtyczki trzeba zarejestrować ręcznie, a w maszynie wirtualnej magazyny podmienić na implementacje w pamięci.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.3 Sieć z przeglądarki](03-siec.md) · **Następny moduł:** [3.1 Rozmiar i start](../03-wdrozenie/01-rozmiar-i-start.md) · [Spis treści](../../README.md#część-5-flutter-w-przeglądarce)
