---
id: "2.5"
title: "Isolate'y w aplikacji"
difficulty: "intermediate"
section: "02-wydajnosc"
prerequisites:
  - "Klatka i zacięcia"
  - "FFI i biblioteka C"
  - "JavaScript czy WebAssembly"
---

# 2.5 Isolate'y w aplikacji

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Klatka i zacięcia](02-klatka-i-zaciecia.md); z [części 4](../../README.md#część-4-flutter-na-desktopie-macos-i-linux) moduł [FFI](../../04-desktop/03-natywne/02-ffi.md); z [części 5](../../README.md#część-5-flutter-w-przeglądarce) moduł [JavaScript czy WebAssembly](../../05-web/01-przegladarka/01-js-czy-wasm.md)
- **Cele nauki:**
  1. Przenieść ciężkie obliczenia CPU z wątku UI do osobnego isolate'a przez `compute` lub `Isolate.run`
  2. Znać praktyczną różnicę między `Isolate.run` a `compute` w aplikacjach wieloplatformowych (macOS/Linux kontra Chrome)
  3. Unikać błędu przechwytywania `this` ze `State` lub `BuildContext` w domknięciu wysyłanym do isolate'a

---

W `katalog_perf` przycisk „Policz raport” uruchamia funkcję `policzSumeKontrolna(4000000)` **synchronicznie** na wątku UI. Dopóki pętla nie skończy, Flutter nie wyrysuje kolejnej klatki: animacje stają w miejscu, przewijanie zamarza, a kliknięcia czekają w kolejce.

Samo `async` tu nie pomoże. `Future` odkłada wykonanie kodu na później, ale wykonuje go ten sam wątek, więc pętla nadal zajmie go w całości.

Rozwiązaniem na macOS i Linuksie jest uruchomienie obliczenia w osobnym **isolacie** (własny wątek z własną stertą pamięci). Isolate'y nie współdzielą obiektów, tylko wymieniają wiadomości: argumenty są kopiowane do nowego isolate'a, a wynik `Isolate.run` wraca bez kopiowania, bo kończący się isolate oddaje swoją pamięć. Ponieważ o FFI w osobnym isolacie mówi już [desktop 3.2](../../04-desktop/03-natywne/02-ffi.md), a o ograniczeniach przeglądarki [web 1.1](../../05-web/01-przegladarka/01-js-czy-wasm.md), tutaj skupiamy się na praktycznym wyborze API w kodzie współdzielonym między desktopem a Chrome.

Isolate nie jest jednak darmowy. Trzeba go uruchomić, przekazać mu argumenty i odebrać wynik, więc przy bardzo krótkiej pracy narzut przewyższa zysk. Sięgaj po niego, gdy pomiar pokazuje, że obliczenie zabiera zauważalną część budżetu klatki.

## 1. `Isolate.run` kontra `compute` na desktopie i w Chrome

| Funkcja | macOS i Linux | Google Chrome (JS i Wasm) | Kiedy wybrać |
|---|---|---|---|
| `Isolate.run(() => ...)` (`dart:isolate`) | uruchamia prawdziwy osobny isolate | **rzuca `UnsupportedError`** | kod wyłącznie desktopowy lub serwerowy |
| `compute(funkcja, argument)` (`package:flutter/foundation.dart`) | deleguje do `Isolate.run` (prawdziwy osobny isolate) | wykonuje `funkcja(argument)` w głównym wątku (bez wyjątku) | kod współdzielony desktop + web |

Dlatego w `lib/narzedzia/obliczenia.dart` (który ma działać zarówno na macOS/Linuksie, jak i w Chrome) wybieramy **`compute`** z funkcją najwyższego poziomu `policzSumeKontrolna`, czyli zadeklarowaną poza klasami, która nie ma dostępu do żadnego obiektu poza swoimi argumentami:

```dart
// plik: lib/narzedzia/obliczenia.dart
import 'package:flutter/foundation.dart';

import '../stan/katalog_stan.dart';

/// Przenosi ciężkie obliczenie do osobnego isolate'a na macOS/Linuksie
/// (a w przeglądarce bezpiecznie wykonuje je w głównym wątku).
Future<int> policzRaportWTle(int iteracje) =>
    compute(policzSumeKontrolna, iteracje);
```

Test w `test/isolate_test.dart` weryfikuje, że wynik obliczony w osobnym isolacie jest taki sam jak w wersji synchronicznej. To zwykłe `test`, nie `testWidgets`: sztuczny zegar testów widgetów nie obsłużyłby wiadomości z prawdziwego isolate'a bez `tester.runAsync`. Test sprawdza tylko wynik, nie to, że obliczenie odbyło się poza wątkiem UI.

```dart
// plik: test/isolate_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_perf/narzedzia/obliczenia.dart';
import 'package:katalog_perf/stan/katalog_stan.dart';

void main() {
  test(
    'policzRaportWTle zwraca ten sam wynik co wersja synchroniczna',
    () async {
      const iteracje = 500000;
      final oczekiwana = policzSumeKontrolna(iteracje);
      final wynik = await policzRaportWTle(iteracje);
      expect(wynik, oczekiwana);
    },
  );
}
```

```console
$ flutter test -j 2 test/isolate_test.dart
00:00 +1: All tests passed!
```

> **Pułapka:** przekazanie do `Isolate.run` lub `compute` domknięcia z wewnątrz `State`, które przypadkiem odwołuje się do `this`, `context` albo `ref`, kończy się błędem czasu wykonania `Illegal argument in isolate message: object is unsendable` (ten sam komunikat pokazuje [desktop 3.2](../../04-desktop/03-natywne/02-ffi.md)). Funkcja uruchamiana w tle powinna być **funkcją najwyższego poziomu** albo metodą `static`, przyjmującą wyłącznie proste dane (`int`, `String`, listy, mapy, niezmienne modele).

> **W przeglądarce:** `compute` na webie chroni przed wyjątkiem `UnsupportedError`, ale nadal działa w głównym wątku przeglądarki. Jego webowa wersja robi tylko `await null` i od razu wywołuje funkcję, bez oddania klatki, więc nawet wskaźnik postępu włączony tuż przed `compute` nie zdąży się narysować. Jeśli aplikacja webowa musi wykonywać wielosekundowe obliczenia bez zamrażania karty, potrzebujesz Web Workera po stronie JavaScriptu przez `dart:js_interop` ([web 2.1](../../05-web/02-interop/01-js-interop.md)).

## Ćwiczenia

### Ćwiczenie 1: Kiedy NIE warto tworzyć isolate'a?

Czy warto przenosić do `compute` sortowanie listy 30 elementów, które trwa 0,05 ms?

<details><summary>Odpowiedź</summary>

Nie. Samo uruchomienie isolate'a zajęło w naszym pomiarze ok. 0,04 ms (mediana z 200 wywołań pustego `Isolate.run`, AOT, Apple Silicon), czyli prawie tyle, ile całe sortowanie. Do tego dochodzi kopiowanie danych wejściowych, które rośnie z ich rozmiarem i odbywa się na wątku UI, oraz kod, który staje się asynchroniczny. Isolate opłaca się przy zadaniach, które zajmują zauważalną część budżetu klatki (np. parsowanie dużego JSON-a, szyfrowanie, przetwarzanie obrazu, agregacja dziesiątek tysięcy rekordów).

</details>

### Ćwiczenie 2: Jak połączyć `compute` z nieblokującym UI?

Co jeszcze warto zmienić w `EkranKatalogu` po przeniesieniu `policzRaport` do `Future<int> policzRaportWTle`, żeby użytkownik widział, że obliczenie trwa?

<details><summary>Odpowiedź</summary>

Zapisz w stanie flagę `trwaObliczanie` (lub użyj `AsyncValue` z Riverpoda), zablokuj przycisk „Policz raport” na czas trwania `Future` i pokaż mały wskaźnik postępu. W [projekcie 3.1](../03-projekt/01-od-zaciecia-do-plynnosci.md) wdrożysz asynchroniczne wywołanie w `KatalogNotifier`, ale bez flagi i wskaźnika; dopisz je samodzielnie.

</details>

## Ściągawka

| API | Zachowanie |
|---|---|
| `compute(fn, arg)` | Osobny isolate na macOS/Linuksie; główny wątek bez błędu w Chrome |
| `Isolate.run(() => ...)` | Osobny isolate na desktopie; `UnsupportedError` w przeglądarce |
| Funkcja najwyższego poziomu / `static` | Chroni przed przypadkowym przechwyceniem `this` / `BuildContext` |

## Podsumowanie

1. Ciężka praca CPU na wątku UI zamraża klatki — na macOS i Linuksie przenoś ją do osobnego isolate'a.
2. W kodzie współdzielonym z Chrome używaj `compute` (zamiast gołego `Isolate.run`), pamiętając, że na webie nadal działa ono w głównym wątku.
3. Funkcje wysyłane do isolate'a pisz jako funkcje najwyższego poziomu z prostymi argumentami.
4. W [projekcie końcowym 3.1](../03-projekt/01-od-zaciecia-do-plynnosci.md) połączysz wszystkie techniki z działu 2 i krok po kroku zoptymalizujesz `katalog_perf`, potwierdzając każdą zmianę pomiarem.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.4 Pamięć i leak_tracker](04-pamiec.md) · **Następny moduł:** [3.1 Projekt: od zacinającej się aplikacji do płynnej](../03-projekt/01-od-zaciecia-do-plynnosci.md) · [Spis treści](../../README.md#część-7-testy-i-wydajność)
