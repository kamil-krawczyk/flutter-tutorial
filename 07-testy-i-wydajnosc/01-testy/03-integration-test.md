---
id: "1.3"
title: "integration_test na macOS, Linuksie i w Chrome"
difficulty: "intermediate"
section: "01-testy"
prerequisites:
  - "Zaawansowane testy widgetów"
---

# 1.3 `integration_test` na macOS, Linuksie i w Chrome

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Zaawansowane testy widgetów](01-testy-widgetow.md)
- **Cele nauki:**
  1. Napisać test end-to-end z `IntegrationTestWidgetsFlutterBinding` uruchamiany na prawdziwej aplikacji
  2. Uruchomić `integration_test` na **macOS** (`flutter test integration_test/... -d macos`) i wiedzieć, jak zachowuje się okno aplikacji
  3. Znać konfigurację `test_driver/integration_test.dart` oraz wymagania dla **Chrome** (`flutter drive` + `chromedriver`) i **Linuksa** (Podman + `Xvfb`)

---

Testy widgetów z [modułu 1.1](01-testy-widgetow.md) działają w `flutter_tester`, okrojonej wersji silnika bez okna, bez karty graficznej i bez *embeddera*, czyli natywnej części aplikacji, która na danej platformie tworzy okno, odbiera zdarzenia i uruchamia silnik. Gdy chcesz mieć pewność, że cała aplikacja startuje na prawdziwym macOS, Linuksie lub w Chrome, poprawnie ładuje zasoby i reaguje na wpisywanie tekstu oraz kliknięcia, sięgasz po pakiet **`integration_test`** z SDK Fluttera.

Są błędy, których testy widgetów nie zobaczą z zasady, bo dotyczą warstwy, której w nich nie ma: natywna wtyczka bez implementacji na danej platformie, biblioteka, która nie trafiła do zbudowanej paczki, zachowanie właściwe tylko przeglądarce. Każdy z nich daje zielone testy i aplikację, która zawodzi u użytkownika. Test integracyjny uruchamia ją naprawdę, ale płaci za to czasem i wymaganiami, bo na każdej platformie potrzebuje innego otoczenia. Dlatego takich testów pisze się niewiele, dla ścieżek, których awaria byłaby najbardziej dotkliwa. W module powstaje jeden taki test, uruchamiany na macOS i na Linuksie w kontenerze, oraz konfiguracja dla Chrome.

## 1. Test end-to-end w `integration_test/`

Test integracyjny piszesz tym samym `testWidgets`, ale na początku `main()` inicjalizujesz `IntegrationTestWidgetsFlutterBinding.ensureInitialized()`. *Binding* to warstwa łącząca framework z silnikiem. Zwykłe testy widgetów dostają binding ze sztucznym zegarem, ten natomiast działa na prawdziwym urządzeniu: czas płynie naprawdę, klatki rysują się na ekranie, a wynik wraca do polecenia `flutter test`. Plik leży w katalogu `integration_test/`, nie w `test/`, więc zwykłe `flutter test` go pomija. Zamiast sprawdzać polski napis na sztywno, wyszukujemy kontrolki po typie (`TextField`, `FilledButton`, `ListTile`), dzięki czemu test przechodzi niezależnie od języka systemu gospodarza (np. w kontenerze Linuksa z `en_US`).

Zapisz jako `integration_test/katalog_e2e_test.dart`:

```dart
// plik: integration_test/katalog_e2e_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:katalog_perf/main.dart';
import 'package:katalog_perf/stan/katalog_stan.dart';
import 'package:material_ui/material_ui.dart';

/// Rysuje kolejne klatki, aż [szukany] się pojawi, najwyżej 10 sekund.
Future<void> czekajNa(WidgetTester tester, Finder szukany) async {
  final koniec = DateTime.now().add(const Duration(seconds: 10));
  while (szukany.evaluate().isEmpty) {
    if (DateTime.now().isAfter(koniec)) fail('Brak na ekranie: $szukany');
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('pełny przepływ: filtr, ulubione i raport', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: AplikacjaKatalog()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '243');
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    expect(find.byIcon(Icons.star), findsNothing);

    // Wpis 243 zostaje na liście ulubionych dopiero po kliknięciu gwiazdki.
    await tester.tap(find.byIcon(Icons.star_border));
    await tester.tap(find.byType(FilterChip));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    expect(find.byIcon(Icons.star), findsOneWidget);

    await tester.tap(find.byType(FilledButton));
    final suma = policzSumeKontrolna(4000000);
    await czekajNa(tester, find.textContaining('$suma'));
  });
}
```

Test przechodzi całą ścieżkę użytkownika: filtruje listę, oznacza wpis gwiazdką, zostawia tylko ulubione i liczy raport. Na wynik raportu czeka `czekajNa`, a nie `pumpAndSettle()`. Ta druga metoda kończy się, gdy nie ma zaplanowanych klatek, więc nie poczeka na obliczenia w tle, a w module 3.1 raport trafi do osobnego isolate'a. Pętla musi mieć limit czasu, inaczej zepsuty raport zawiesiłby test zamiast go oblać. Szukamy samej liczby, bo napis wokół niej zależy od języka systemu.

## 2. Uruchomienie na macOS

Ten wariant trwa wyraźnie dłużej niż testy widgetów, bo przed pierwszą asercją musi zbudować się cała aplikacja.

Na macOS `flutter test` z flagą `-d macos` buduje natywną aplikację macOS, uruchamia ją na chwilę i wykonuje w niej test end-to-end:

```console
$ flutter test integration_test/katalog_e2e_test.dart -d macos
00:00 +1: All tests passed!
```

> **Na desktopie:** na macOS `flutter test ... -d macos` zawsze otwiera prawdziwe okno Cocoa na aktywnym biurku na czas trwania testu (AppKit wymaga sesji graficznej). Na serwerach CI dla macOS (GitHub Actions `macos-15`) sesja graficzna jest już dostępna automatycznie.

## 3. Uruchomienie na Linuksie (Podman + Xvfb) i w Chrome (`flutter drive`)

### Linux w kontenerze Podman

Na Linuksie bez fizycznego monitora (np. w CI albo w kontenerze) testy integracyjne uruchamiasz pod wirtualnym serwerem X11 przez `xvfb-run`. Kontener do tego zbudujesz na podstawie `tool/linux.Containerfile` z [modułu 4.2 części 4](../../04-desktop/04-dystrybucja/02-linux.md#6-budowanie-w-kontenerze), doinstalowując pakiety `xvfb` i `xauth`:

```console
$ xvfb-run -a flutter test integration_test/katalog_e2e_test.dart -d linux
```

### Chrome przez `flutter drive` i `chromedriver`

W przeglądarce `flutter test -d chrome` nie obsługuje pakietu `integration_test` (kończy się komunikatem `Web devices are not supported for integration tests yet.`). Zamiast tego `flutter drive` uruchamia dwa programy: aplikację z testem w przeglądarce i **sterownik** na twoim komputerze, który czeka na wynik. Potrzebujesz więc sterownika `test_driver/integration_test.dart` oraz działającego `chromedriver` w wersji odpowiadającej zainstalowanej przeglądarce Chrome (dla Chrome 159 wymagany jest `chromedriver` 159):

```dart
// plik: test_driver/integration_test.dart
import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver();
```

Po uruchomieniu `chromedriver --port=4444` test startuje poleceniem:

```console
$ flutter drive \
    --driver=test_driver/integration_test.dart \
    --target=integration_test/katalog_e2e_test.dart \
    -d chrome --headless
```

> **Niesprawdzone:** uruchomienia `flutter drive -d chrome` z `chromedriver` 159 nie sprawdzono. W przeciwieństwie do testów na macOS i Linuksie wymaga ono pobrania `chromedriver` dopasowanego do głównej wersji Chrome (np. przez `Chrome for Testing` w CI).

## Ćwiczenia

### Ćwiczenie 1: Ile testów powinno trafić do `integration_test/`?

Dlaczego `integration_test/` zawiera zwykle kilka najważniejszych ścieżek (np. 3–10), a nie 200 przypadków brzegowych?

<details><summary>Odpowiedź</summary>

Każde uruchomienie `integration_test` wymaga pełnej kompilacji aplikacji na platformę docelową (kilkanaście–kilkadziesiąt sekund) i uruchomienia prawdziwego procesu graficznego. Przypadki brzegowe logiki, filtrowania i stanów błędów są o rząd wielkości szybsze i stabilniejsze w testach jednostkowych i widgetów.

</details>

### Ćwiczenie 2: Dlaczego `test_driver/integration_test.dart` ma tylko 3 linie?

Co robi funkcja `integrationDriver()` z pakietu `integration_test/integration_test_driver.dart`?

<details><summary>Odpowiedź</summary>

Łączy się przez protokół WebDriver (`chromedriver` na porcie 4444) z uruchomioną w przeglądarce aplikacją, odbiera raport wykonania testów z `IntegrationTestWidgetsFlutterBinding` i zwraca odpowiedni kod wyjścia (`0` lub `1`) dla konsoli i CI.

</details>

## Ściągawka

| Platforma | Polecenie | Uwagi |
|---|---|---|
| macOS | `flutter test integration_test/katalog_e2e_test.dart -d macos` | Otwiera na chwilę natywne okno Cocoa |
| Linux (headless / CI) | `xvfb-run -a flutter test integration_test/katalog_e2e_test.dart -d linux` | Wymaga `xvfb` i bibliotek GTK |
| Chrome | `chromedriver --port=4444` + `flutter drive --driver=test_driver/integration_test.dart --target=... -d chrome --headless` | Wersja `chromedriver` musi zgadzać się z wersją Chrome |

## Podsumowanie

1. `integration_test` uruchamia prawdziwą aplikację na platformie docelowej i weryfikuje pełny przepływ użytkownika.
2. Na macOS uruchamiasz `flutter test integration_test/... -d macos`, na Linuksie w CI opakowujesz je w `xvfb-run -a`, a w Chrome używasz `flutter drive` z `chromedriver`.
3. W [module 1.4](04-ci.md) połączysz formatowanie, analizę, testy i raport pokrycia w jednym skrypcie `tool/ci.sh` i workflow GitHub Actions.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.2 Golden i różnice fontów](02-golden-i-fonty.md) · **Następny moduł:** [1.4 CI i raport pokrycia](04-ci.md) · [Spis treści](../../README.md#część-7-testy-i-wydajność)
