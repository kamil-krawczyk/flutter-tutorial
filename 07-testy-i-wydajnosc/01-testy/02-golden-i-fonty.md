---
id: "1.2"
title: "Golden i różnice fontów"
difficulty: "intermediate"
section: "01-testy"
prerequisites:
  - "Zaawansowane testy widgetów"
  - "Testy golden"
---

# 1.2 Golden i różnice fontów

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Zaawansowane testy widgetów](01-testy-widgetow.md); z [części 3](../../README.md#część-3-języki-i-motywy) moduł [Testy golden](../../03-jezyki-i-motywy/02-motywy/07-golden.md)
- **Cele nauki:**
  1. Rozumieć, dlaczego testy golden generowane na macOS różnią się od uruchamianych na Linuksie (subpikselowe wygładzanie czcionek, font testowy `FlutterTest`)
  2. Zastosować własny `LocalFileComparator` z niewielkim, świadomym progiem tolerancji różnic pikseli
  3. Wiedzieć, kiedy użyć `FontLoader` w testach, kiedy pomijać goldeny poza jedną platformą (`skip: !Platform.isMacOS`), a kiedy uruchamiać je w kontenerze Linuksa

---

Podstawy testów golden dla kombinacji język × motyw znasz już z [modułu 2.7 części 3](../../03-jezyki-i-motywy/02-motywy/07-golden.md) — tutaj nie powtarzamy tamtego wprowadzenia, lecz skupiamy się na trzech problemach, które wychodzą, gdy goldeny uruchamia cały zespół i CI: **font testowy**, **minimalne różnice między systemami** oraz **kontrolowana tolerancja różnic**.

Scenariusz jest typowy. Wzorce powstają na Macu jednej osoby, testy u niej przechodzą, a w CI na Linuksie ten sam commit jest czerwony, choć nikt nie ruszał wyglądu. Pierwsza reakcja to zwykle ponowne wygenerowanie wzorców, po którym test pada u autora, albo wyłączenie testu „do wyjaśnienia”. Obie drogi kończą się tym, że nikt nie ogląda obrazów różnic i prawdziwa regresja przechodzi razem z szumem. Trzeba więc wiedzieć, skąd biorą się różnice, które nie są błędem, i świadomie zdecydować, ile z nich przepuścić. Każdy próg ma cenę, bo to, co mieści się w tolerancji, przestaje być pilnowane.

## 1. Dlaczego teksty w goldenach to prostokąty i skąd biorą się różnice 0,2%

Przypomnijmy mechanikę. `matchesGoldenFile` renderuje wskazany widget do obrazu i porównuje go z plikiem PNG zapisanym obok testu. Plik powstaje, gdy uruchomisz testy z `--update-goldens`, trafia do repozytorium i od tej chwili jest definicją „tak ma wyglądać”. Test nie ocenia, czy ekran jest ładny, tylko czy się nie zmienił.

W domyślnym środowisku `flutter test` Flutter nie ładuje systemowych fontów Roboto ani San Francisco — w ich miejsce podstawia czcionkę testową **`FlutterTest`**, w której znaki są prostokątami (dokumentacja SDK i starsze materiały nazywają ją jeszcze `Ahem`, od poprzedniej czcionki testowej, która różni się położeniem linii bazowej). Dzięki temu test golden sprawdza układ, łamanie wierszy i przepełnienia bez zależności od fontów systemu. Jeśli chcesz na wzorcach widzieć prawdziwe glify (np. do weryfikacji typografii), ładujesz plik `.ttf` z zasobów w `setUpAll` przez `FontLoader('Roboto')..addFont(rootBundle.load(...))..load()`.

Nawet przy tym samym foncie rasteryzacja tekstu i zaokrąglonych krawędzi na macOS (CoreGraphics / Skia macOS) i na Linuksie (FreeType) potrafi różnić się o **0,2–0,6% pikseli** (tyle pokazał pomiar w kontenerze z [modułu 2.7 części 3](../../03-jezyki-i-motywy/02-motywy/07-golden.md#6-różne-systemy-różne-piksele)). Masz dwa wyjścia:
1. **Jeden system wzorców** — np. generowanie i sprawdzanie goldenów w kontenerze Linuksa (w CI i lokalnie przez Podmana) albo jawne `skip: !Platform.isMacOS` dla wzorców macOS. Druga wersja ma lukę: jeśli CI działa na Linuksie, jak w [module 1.4](04-ci.md), golden nigdy się tam nie wykona i regresję zobaczy tylko osoba, która puści testy na Macu.
2. **Własny `LocalFileComparator` z niskim progiem tolerancji** (np. `0.01` = 1% pikseli) dla drobnych różnic antyaliasingu przy zachowaniu wykrywania większych regresji układu i kolorów.

## 2. `PorownywaczZTolerancja` w praktyce

W `test/golden_tolerancja_test.dart` dziedziczymy po `LocalFileComparator` i podmieniamy globalne `goldenFileComparator` na czas testu (z obowiązkowym przywróceniem poprzedniego w `addTearDown`).

Porównywacz dostaje bajty świeżo wyrenderowanego obrazu i nazwę wzorca. `compareLists` porównuje oba obrazy piksel po pikselu i zwraca `diffPercent`, czyli ułamek różnych pikseli (`0.01` to 1%). Są trzy wyjścia: obrazy identyczne (`passed`), różnica mieszcząca się w progu (zwracamy `true`) albo większa. W ostatnim przypadku `generateFailureOutput` zapisuje w katalogu `test/failures/` wzorzec, nowy obraz i obrazy różnic, a wyjątek zawiera procent i ścieżkę. Od tych plików zaczynaj diagnozę. Argument `Uri` w konstruktorze wskazuje plik testu, bo ścieżki wzorców są liczone od jego katalogu.

```dart
// plik: test/golden_tolerancja_test.dart
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_perf/main.dart';
import 'package:material_ui/material_ui.dart';

/// Porównywacz goldenów z jawnym progiem tolerancji różnic pikseli (np. 1%).
class PorownywaczZTolerancja extends LocalFileComparator {
  PorownywaczZTolerancja(super.testFile, {required this.prog});

  final double prog;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final wynik = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (!wynik.passed && wynik.diffPercent <= prog) {
      return true;
    }
    if (!wynik.passed) {
      final blad = await generateFailureOutput(wynik, golden, basedir);
      throw FlutterError(blad);
    }
    return wynik.passed;
  }
}

void main() {
  testWidgets('golden ekranu katalogu z progiem tolerancji 1% (macOS)', (
    tester,
  ) async {
    final poprzedni = goldenFileComparator;
    goldenFileComparator = PorownywaczZTolerancja(
      Uri.parse('test/golden_tolerancja_test.dart'),
      prog: 0.01,
    );
    addTearDown(() => goldenFileComparator = poprzedni);

    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(const ProviderScope(child: AplikacjaKatalog()));
    await expectLater(
      find.byType(AplikacjaKatalog),
      matchesGoldenFile('goldeny/katalog_pl.png'),
    );
  }, skip: !Platform.isMacOS);
}
```

Wygenerowanie wzorca i jego weryfikacja:

```console
$ flutter test --update-goldens -j 2 test/golden_tolerancja_test.dart
00:00 +1: All tests passed!
$ flutter test -j 2 test/golden_tolerancja_test.dart
00:00 +1: All tests passed!
```

> **Pułapka:** nie ustawiaj zbyt wysokiego progu tolerancji (np. `0.10` = 10%). Na ekranie 800 × 600 zniknięcie całego przycisku albo zmiana koloru małej ikony często zmienia mniej niż 2% pikseli — zbyt duży próg sprawi, że test golden przestanie wyłapywać prawdziwe błędy. Antyaliasing mieści się w `0.005–0.01` (0,5%–1%), ale i to kosztuje: 1% ekranu 800 × 600 to kwadrat o boku ok. 69 pikseli logicznych (sam PNG ma 2400 × 1800, bo testowy `devicePixelRatio` to 3,0), więc zniknięcie ikony 24 × 24 przejdzie niezauważone. Dla małych elementów rób osobne goldeny samego widgetu albo trzymaj się pierwszego wyjścia, czyli jednego systemu wzorców i zerowej tolerancji.

## Ćwiczenia

### Ćwiczenie 1: Dlaczego przywracamy `goldenFileComparator` w `addTearDown`?

Co się stanie w zestawie testów, jeśli jeden plik podmieni globalną zmienną `goldenFileComparator` bez `addTearDown(() => goldenFileComparator = poprzedni)`?

<details><summary>Odpowiedź</summary>

Wszystkie kolejne testy golden uruchomione w tym samym procesie odziedziczą nowy porównywacz (z jego progiem tolerancji i katalogiem `basedir`), co może prowadzić do błędnych ścieżek plików wzorcowych albo nieoczekiwanego przepuszczania różnic w innych testach.

</details>

### Ćwiczenie 2: Kiedy aktualizować wzorce?

Kiedy wolno uruchomić `flutter test --update-goldens`, a kiedy nie wolno?

<details><summary>Odpowiedź</summary>

Wzorce aktualizujesz wyłącznie po **świadomej, zamierzonej** zmianie wyglądu (nowy element, zmiana motywu, poprawka marginesów) i po obejrzeniu wygenerowanego pliku PNG w diffie. Nigdy nie uruchamiaj `--update-goldens` automatycznie w CI ani „żeby test przestał świecić na czerwono” bez sprawdzenia przyczyny różnicy.

</details>

## Ściągawka

| Narzędzie / praktyka | Zastosowanie |
|---|---|
| `LocalFileComparator` | Bazowy porównywacz plików golden w `flutter_test` |
| `GoldenFileComparator.compareLists` + `wynik.diffPercent <= prog` | Kontrolowany próg tolerancji (0,5%–1%) na antyaliasing |
| `FontLoader` | Załadowanie prawdziwego fontu `.ttf` w testach zamiast domyślnego `FlutterTest` |
| `flutter test --update-goldens` | Świadoma aktualizacja plików wzorcowych |
| `skip: !Platform.isMacOS` lub kontener `flutter-golden` | Eliminacja fałszywych alarmów między macOS a Linuksem |

## Podsumowanie

1. Różnice rzędu 0,2–0,6% pikseli między macOS a Linuksem wynikają z wygładzania fontów i krawędzi, nie z błędu w aplikacji.
2. Własny `LocalFileComparator` z niskim progiem (`<= 0.01`) przepuszcza różnice antyaliasingu, ale także zmiany mniejsze niż próg, np. zniknięcie małej ikony.
3. Przywracaj poprzedni `goldenFileComparator` w `addTearDown` i obejrzyj zmieniony plik PNG przed zacommitowaniem.
4. W [module 1.3](03-integration-test.md) przejdziesz na szczyt piramidy testów: `integration_test` uruchamiane na prawdziwej aplikacji na macOS, Linuksie i w Chrome.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.1 Zaawansowane testy widgetów](01-testy-widgetow.md) · **Następny moduł:** [1.3 integration_test na macOS, Linuksie i w Chrome](03-integration-test.md) · [Spis treści](../../README.md#część-7-testy-i-wydajność)
