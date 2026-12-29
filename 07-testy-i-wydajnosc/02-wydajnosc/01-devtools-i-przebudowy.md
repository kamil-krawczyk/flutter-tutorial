---
id: "2.1"
title: "DevTools i przebudowy"
difficulty: "intermediate"
section: "02-wydajnosc"
prerequisites:
  - "CI i raport pokrycia"
  - "Provider i ref: watch, read, listen"
---

# 2.1 DevTools i przebudowy

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [CI i raport pokrycia](../01-testy/04-ci.md); z [części 2](../../README.md#część-2-stan-aplikacji-z-riverpodem) moduł [Provider i ref: watch, read, listen](../../02-riverpod/01-podstawy/01-provider-i-ref.md)
- **Cele nauki:**
  1. Włączyć licznik przebudów w Flutter DevTools („Count widget builds”) oraz flagę `debugPrintRebuildDirtyWidgets`
  2. Wykryć zbyt szerokie `ref.watch(katalogProvider)` w `EkranKatalogu`
  3. Ograniczyć liczbę przebudów za pomocą `ref.watch(katalogProvider.select(...))` i udowodnić różnicę testem automatycznym

---

Kiedy użytkownik klika przycisk „Policz raport” albo zmienia jedno pole stanu w `katalog_perf`, aplikacja nie powinna przebudowywać paska wyszukiwania, filtra ulubionych i wszystkich widocznych wierszy listy, jeśli ich dane się nie zmieniły.

*Przebudowa* to ponowne wywołanie `build()`. Flutter porównuje potem nowe widgety ze starymi i przerabia tylko te elementy, które się różnią, więc jedno wywołanie jest tanie. Kosztuje kaskada: przebudowa widgetu wysoko w drzewie wywołuje `build()` wszystkich jego potomków, poza tymi, które są dokładnie tym samym obiektem co poprzednio (np. `const`). W Riverpodzie o tym, kto się przebuduje, decyduje `ref.watch`: widget, który je wywołał, subskrybuje provider i buduje się od nowa po każdej zmianie jego wartości.

Typowe reakcje na „coś się za często przebudowuje” to dopisywanie `const` na oślep albo zignorowanie sprawy, bo na komputerze autora nic się nie zacina. Obie omijają pytanie, ile razy i dlaczego widget faktycznie się buduje, a na nie da się odpowiedzieć liczbą.

W `lib/ui/ekran_katalogu.dart` zostawiliśmy celowy problem #1:

```dart nocheck
    final stan = ref.watch(katalogProvider);
```

To pojedyncze wywołanie na samym szczycie `EkranKatalogu` sprawia, że cały ekran przebudowuje się po **każdej** zmianie dowolnego pola `StanKatalogu` — nawet pola `licznikOdswiezen`, którego ekran w ogóle nie wyświetla.

## 1. Jak mierzyć przebudowy: DevTools i testy

Masz trzy sposoby, żeby zobaczyć, co się przebudowuje:
1. **Flutter DevTools → Performance → Rebuild Stats** — po włączeniu opcji **Count widget builds** (tryb debug) pokazuje, ile razy zbudował się każdy widget.
2. **Flaga `debugPrintRebuildDirtyWidgets = true`** (z `package:flutter/widgets.dart`, tylko w trybie debug) — wypisuje w konsoli każdy przebudowywany widget w każdej klatce.
3. **Automatyczny test regresji liczby przebudów** — najpewniejszy w CI, bo pilnuje, żeby przyszła zmiana nie przywróciła szerokiego `ref.watch`.

## 2. Dowód liczbowy: `ref.watch` kontra `ref.watch(...select(...))`

W `test/przebudowy_test.dart` stawiamy obok siebie dwa widgety `Consumer` czytające wyłącznie `tylkoUlubione`: pierwszy używa szerokiego `ref.watch(katalogProvider)`, drugi — `ref.watch(katalogProvider.select((s) => s.tylkoUlubione))`. Następnie pięć razy zmieniamy niezwiązane pole `licznikOdswiezen`.

`select` działa tak: po każdej zmianie stanu Riverpod wywołuje podaną funkcję, porównuje jej wynik z poprzednim i powiadamia widget tylko wtedy, gdy są różne. Funkcja wybierająca powinna więc być tania. Test potrzebuje trzech rzeczy, które w aplikacji masz zapewnione. `ProviderContainer` przechowuje stan providerów; tworzymy go ręcznie, żeby z testu wywoływać metody notifiera. `UncontrolledProviderScope` wstawia ten gotowy kontener do drzewa. `Directionality` jest potrzebne, bo `Text` musi znać kierunek pisma, a nie ma tu `MaterialApp`, które by go dostarczyło. Liczniki rosną w funkcjach `builder`, więc liczą dokładnie przebudowy:

```dart
// plik: test/przebudowy_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_perf/stan/katalog_stan.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('select ogranicza przebudowy przy zmianie innego pola stanu', (
    tester,
  ) async {
    var przebudowySzerokie = 0;
    var przebudowySelect = 0;

    final kontener = ProviderContainer();
    addTearDown(kontener.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: kontener,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              Consumer(
                builder: (context, ref, _) {
                  przebudowySzerokie++;
                  final stan = ref.watch(katalogProvider);
                  return Text('${stan.tylkoUlubione}');
                },
              ),
              Consumer(
                builder: (context, ref, _) {
                  przebudowySelect++;
                  final ulubione = ref.watch(
                    katalogProvider.select((s) => s.tylkoUlubione),
                  );
                  return Text('$ulubione');
                },
              ),
            ],
          ),
        ),
      ),
    );

    expect(przebudowySzerokie, 1);
    expect(przebudowySelect, 1);

    for (var i = 0; i < 5; i++) {
      kontener.read(katalogProvider.notifier).zwiekszLicznikOdswiezen();
      await tester.pump();
    }

    // Szerokie ref.watch przebudowało się 6 razy, a select pozostał na 1.
    expect(przebudowySzerokie, 6);
    expect(przebudowySelect, 1);
  });
}
```

Wynik:
- szerokie `ref.watch(katalogProvider)` — **6 przebudów** (1 początkowa + 5 niepotrzebnych),
- `ref.watch(katalogProvider.select((s) => s.tylkoUlubione))` — **1 przebudowa** (0 niepotrzebnych).

```console
$ flutter test -j 2 test/przebudowy_test.dart
00:00 +1: All tests passed!
```

> **Pułapka:** `select` porównuje poprzednią i nową wybraną wartość operatorem `==`. Jeśli w `select((s) => s.przefiltrowane)` zwracasz nową instancję `List` przy każdym wywołaniu gettera, `List` w Darcie porównuje referencje (`identical`), więc `select` i tak zawsze uzna, że wartość się zmieniła. Wybieraj w `select` wartości skalarne (`bool`, `int`, `String`), obiekty z nadpisanym `==` albo wydziel osobny `Provider` dla przefiltrowanej listy.

## Ćwiczenia

### Ćwiczenie 1: Kiedy `ref.watch` jest nieszkodliwe?

Czy każda przebudowa małego `StatelessWidget` z jednym `Text` jest problemem wydajnościowym?

<details><summary>Odpowiedź</summary>

Nie — metoda `build()` w Darcie jest bardzo szybka, o ile dotyczy małego liścia drzewa. Problemem są zbędne przebudowy wysoko w drzewie (np. całego `Scaffold` z `ListView` i dziesiątkami kafelków) albo w każdej klatce animacji (60–120 razy na sekundę).

</details>

### Ćwiczenie 2: Jak podzielić `EkranKatalogu`?

Jakie trzy niezależne podwidgety warto wydzielić z `EkranKatalogu`, aby każda część słuchała przez `select` tylko swoich danych?

<details><summary>Odpowiedź</summary>

1. Pasek wyszukiwania i filtr ulubionych (słucha tylko `tylkoUlubione`),
2. Pasek statusu z wynikiem raportu (słucha tylko `wynikRaportu` i `czasRaportuMs` oraz liczby widocznych wpisów),
3. Sama lista wpisów (słucha przefiltrowanej listy). W [projekcie 3.1](../03-projekt/01-od-zaciecia-do-plynnosci.md) wdrożysz taki podział.

</details>

## Ściągawka

| Narzędzie / wzorzec | Zastosowanie |
|---|---|
| DevTools → Performance → Rebuild Stats | Wizualna inspekcja gorących miejsc w drzewie widgetów |
| `ref.watch(p.select((s) => s.pole))` | Przebudowa tylko wtedy, gdy zmieniło się konkretne pole (`==`) |
| Test z licznikiem przebudów w `Consumer` | Automatyczna ochrona przed regresją przebudów w CI |

## Podsumowanie

1. Szerokie `ref.watch` wysoko w drzewie przebudowuje całe poddrzewo przy zmianie dowolnego pola stanu.
2. `ref.watch(...select(...))` zawęża subskrypcję do jednego pola i eliminuje zbędne wywołania `build()` (w naszym teście z 6 do 1).
3. Pamiętaj, by w `select` zwracać wartości z poprawnym `==`, a nie za każdym razem nową listę.
4. W [module 2.2](02-klatka-i-zaciecia.md) zmierzysz czas samych klatek (`FrameTiming`) i zobaczysz koszt `Opacity`, `saveLayer`, `const` i `RepaintBoundary`.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.4 CI i raport pokrycia](../01-testy/04-ci.md) · **Następny moduł:** [2.2 Klatka i zacięcia](02-klatka-i-zaciecia.md) · [Spis treści](../../README.md#część-7-testy-i-wydajność)
