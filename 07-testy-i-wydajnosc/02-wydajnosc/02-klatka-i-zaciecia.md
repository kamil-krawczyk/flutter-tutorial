---
id: "2.2"
title: "Klatka i zacięcia"
difficulty: "intermediate"
section: "02-wydajnosc"
prerequisites:
  - "DevTools i przebudowy"
---

# 2.2 Klatka i zacięcia

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [DevTools i przebudowy](01-devtools-i-przebudowy.md)
- **Cele nauki:**
  1. Zbierać rzeczywiste czasy `buildDuration` i `rasterDuration` z `SchedulerBinding.instance.addTimingsCallback`
  2. Rozpoznawać kosztowne efekty graficzne wymuszające `saveLayer` (`Opacity`, `BackdropFilter`, przycinanie z `Clip.antiAliasWithSaveLayer`) i zastępować `Opacity` przezroczystością kolorów
  3. Świadomie stosować `const` i `RepaintBoundary` na elementach animowanych i listach
  4. Uruchamiać aplikację w trybie `profile` (`flutter run --profile`) do wiarygodnych pomiarów

---

Z [modułu 0.1](../00-start/01-w-pigulce.md) wiesz już, że klatka na monitorze 60 Hz musi zmieścić się w **16,67 ms** (a na ekranie 120 Hz w **8,33 ms**). Zanim zaczniesz cokolwiek optymalizować, musisz umieć zmierzyć, ile trwa faza `build` (wątek UI) i faza `raster` (GPU) oraz ile klatek przekracza budżet.

Bez liczb optymalizacja jest zgadywaniem. „Przewijanie trochę szarpie” może oznaczać, że co dwudziesta klatka trwa za długo, a średnia i tak wygląda dobrze, bo pozostałe są szybkie. Może też oznaczać drogi `build`, drogą rasteryzację albo jednorazowe zacięcie przy starcie, a każde z nich leczy się inaczej. Dlatego najpierw zbierasz czasy z podziałem na oba wątki i patrzysz na najgorsze klatki, nie na przeciętne. Potem przychodzą trzy częste środki razem z mechanizmem, który za nimi stoi: dlaczego przezroczystość potrafi być droga, co daje `const` i co wydziela `RepaintBoundary`. Na końcu jest pomiar w działającej aplikacji.

## 1. Zbieranie czasów klatek przez `FrameTiming`

Flutter udostępnia surowe czasy każdej wyrenderowanej klatki w `SchedulerBinding.instance.addTimingsCallback`. Każdy obiekt `FrameTiming` zawiera `buildDuration` (praca wątku UI) i `rasterDuration` (praca wątku rasteryzacji). Silnik nie woła funkcji po każdej klatce, tylko dostarcza pomiary paczkami: w `release` mniej więcej co sekundę, w `debug` i `profile` co około 100 ms, żeby sam pomiar nie zakłócał tego, co mierzy.

W `lib/narzedzia/pomiar_klatek.dart` piszemy lekki `ZbieraczKlatek`, który gromadzi próbki i wylicza medianę, 95. percentyl (p95) oraz liczbę klatek przekraczających 16,67 ms (`16667 µs`). Percentyl to wartość, poniżej której mieści się dany odsetek pomiarów: mediana (p50) pokazuje typową klatkę, a p95 tę, od której gorsze jest tylko 5%. Pole `_aktywny` pilnuje, żeby dwukrotne `start()` nie dodało drugiego słuchacza i nie liczyło każdej klatki podwójnie:

```dart
// plik: lib/narzedzia/pomiar_klatek.dart
import 'package:flutter/scheduler.dart';

/// Zbiera czasy klatek z [SchedulerBinding] i wylicza podstawowe percentyle.
class ZbieraczKlatek {
  final List<int> _buildUs = [];
  final List<int> _rasterUs = [];
  bool _aktywny = false;

  void start() {
    if (_aktywny) return;
    _aktywny = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  void stop() {
    if (!_aktywny) return;
    _aktywny = false;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  void _onTimings(List<FrameTiming> klatki) {
    for (final k in klatki) {
      dodajProbke(
        k.buildDuration.inMicroseconds,
        k.rasterDuration.inMicroseconds,
      );
    }
  }

  void dodajProbke(int buildMikrosekundy, int rasterMikrosekundy) {
    _buildUs.add(buildMikrosekundy);
    _rasterUs.add(rasterMikrosekundy);
  }

  int get liczbaKlatek => _buildUs.length;

  int get zaciecia60Hz {
    var ile = 0;
    for (var i = 0; i < _buildUs.length; i++) {
      if (_buildUs[i] > 16667 || _rasterUs[i] > 16667) ile++;
    }
    return ile;
  }

  double get medianaBuildMs => _percentyl(_buildUs, 0.5) / 1000.0;
  double get p95BuildMs => _percentyl(_buildUs, 0.95) / 1000.0;
  double get medianaRasterMs => _percentyl(_rasterUs, 0.5) / 1000.0;
  double get p95RasterMs => _percentyl(_rasterUs, 0.95) / 1000.0;

  static int _percentyl(List<int> wartosci, double p) {
    if (wartosci.isEmpty) return 0;
    final posortowane = [...wartosci]..sort();
    final indeks = ((posortowane.length - 1) * p).round();
    return posortowane[indeks];
  }
}
```

Obliczenia są oddzielone od źródła danych: `_onTimings` tylko przekłada `FrameTiming` na dwie liczby i woła `dodajProbke`. Dzięki temu test jednostkowy może podać własne próbki, bez uruchamiania silnika. `test/klatki_test.dart` sprawdza tak medianę, p95 i licznik zacięć:

```dart
// plik: test/klatki_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_perf/narzedzia/pomiar_klatek.dart';

void main() {
  test(
    'ZbieraczKlatek wylicza medianę, p95 i liczbę zacięć powyżej 16,67 ms',
    () {
      final zbieracz = ZbieraczKlatek()
        ..dodajProbke(2000, 3000)
        ..dodajProbke(4000, 5000)
        ..dodajProbke(6000, 7000)
        ..dodajProbke(8000, 9000)
        ..dodajProbke(22000, 12000);

      expect(zbieracz.liczbaKlatek, 5);
      expect(zbieracz.zaciecia60Hz, 1);
      expect(zbieracz.medianaBuildMs, closeTo(6.0, 0.01));
      expect(zbieracz.p95BuildMs, closeTo(22.0, 0.01));
      expect(zbieracz.medianaRasterMs, closeTo(7.0, 0.01));
    },
  );
}
```

## 2. Kosztowne efekty (`saveLayer`), `const` i `RepaintBoundary`

Niektórych efektów nie da się narysować wprost. Żeby cały wiersz był w 92% widoczny, nie wystarczy ustawić każdemu elementowi alfy 0,92: tam, gdzie elementy na siebie nachodzą, spod górnego prześwitywałby dolny. Silnik musi więc najpierw złożyć wiersz w całości z pełnym kryciem, a dopiero potem całość uczynić przezroczystą.

W `lib/ui/ekran_katalogu.dart` celowo owinęliśmy każdy wiersz listy w `Opacity(opacity: wpis.czasMs > 16 ? 1.0 : 0.92, child: ListTile(...))`. Co robi `Opacity` przy wartości różnej od `0.0` i `1.0`?
- Nakazuje silnikowi graficznemu wywołać **`Canvas.saveLayer`**: utworzyć tymczasowy bufor poza ekranem (offscreen texture), narysować w nim całe dziecko (`ListTile`, awatar, tekst, przycisk), a potem skopiować bufor z powrotem z alfą `0.92`.
- Przy przewijaniu listy oznacza to w każdej klatce osobną warstwę dla każdego widocznego wiersza z czasem do 16 ms (przy `1.0` warstwa nie powstaje). Silnik potrafi czasem pominąć bufor, gdy elementy dziecka na siebie nie nachodzą, ale nie licz na to przy złożonym wierszu; sprawdź czas rasteryzacji.
- Zamiast `Opacity` na całym wierszu nadaj kolorowi tła lub tekstu niższą alfę (`kolory.onSurface.withValues(alpha: 0.85)`), co nie wymaga żadnego `saveLayer`.

Dwa pozostałe środki:
- **`const`** na statycznych widgetach (`const SizedBox(...)`, `const OutlineInputBorder()`, stałe ikony) sprawia, że Flutter rozpoznaje ten sam obiekt po referencji (`identical(oldWidget, newWidget)`) i pomija przebudowę całego poddrzewa.
- **`RepaintBoundary`** wydziela szybko zmieniający się element (np. animowany wskaźnik lub `CustomPaint`) na osobną warstwę, dzięki czemu jego przerysowanie nie brudzi reszty ekranu.

## 3. Pomiar w trybie `profile`

Na macOS zbudujesz i uruchomisz aplikację w trybie `profile` poleceniem:

```console
$ flutter build macos --profile
$ flutter run -d macos --profile
```

`ZbieraczKlatek` sam się nie włączy, bo nigdzie w aplikacji nie jest używany. Na czas pomiaru podmień `main` w `lib/main.dart` i dodaj dwa importy:

```dart nocheck
// tymczasowo w lib/main.dart, na czas pomiaru
import 'dart:async';

import 'narzedzia/pomiar_klatek.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final zbieracz = ZbieraczKlatek()..start();
  Timer.periodic(const Duration(seconds: 5), (_) {
    debugPrint(
      'klatek: ${zbieracz.liczbaKlatek}, '
      'build p95: ${zbieracz.p95BuildMs.toStringAsFixed(1)} ms, '
      'raster p95: ${zbieracz.p95RasterMs.toStringAsFixed(1)} ms, '
      'ponad 16,67 ms: ${zbieracz.zaciecia60Hz}',
    );
  });
  runApp(const ProviderScope(child: AplikacjaKatalog()));
}
```

`WidgetsFlutterBinding.ensureInitialized()` musi stać na początku, bo `SchedulerBinding.instance` istnieje dopiero po inicjalizacji bindingu, a zwykle robi to `runApp`. Co pięć sekund w terminalu pojawi się jedna linia z wynikami od startu. Pierwsze klatki obejmują uruchomienie aplikacji (w naszej próbie jedna rasteryzowała się ponad 200 ms), więc przy kilku klatkach p95 pokazuje właśnie je. Przewiń listę długo, tak żeby zebrać kilkaset klatek, i dopiero wtedy czytaj wynik.

W karcie **Performance** w DevTools możesz wyłączyć **Render Opacity layers** i powtórzyć ten sam ruch: jeśli `rasterDuration` wyraźnie spadnie, winne są warstwy `Opacity`. **Highlight Repaints** (w inspektorze, tryb debug) pokazuje kolorową ramką obszary, które się przerysowują.

Ta część nie podaje czasów klatek przed usunięciem `Opacity` i po nim, bo zależą one od sprzętu. Zmierz je u siebie: uruchom `ZbieraczKlatek` w trybie `profile`, przewiń listę tym samym ruchem kilka razy i zapisz wyniki, zanim zaczniesz poprawiać. Bez tego nie dowiesz się, czy poprawka coś dała.

## Ćwiczenia

### Ćwiczenie 1: Dlaczego p95 jest ważniejsze niż średnia czasu klatki?

Jeśli 95 klatek trwa 3 ms, a 5 klatek trwa 45 ms, średnia wynosi 5,1 ms (wygląda dobrze), a mimo to użytkownik widzi wyraźne szarpanie. Co pokaże p95 i `zaciecia60Hz`?

<details><summary>Odpowiedź</summary>

`zaciecia60Hz` zgłosi 5 przekroczeń budżetu 16,67 ms, ale `p95` pokaże 3 ms. Dokładnie 95% klatek jest szybkich, więc 95. percentyl trafia w ostatnią z nich. Skok do 45 ms widać dopiero w p99. Percentyle ukrywają mniej niż średnia, lecz każdy z nich też coś pomija. Dlatego obok **p95 i p99** zawsze podawaj liczbę klatek powyżej progu 16,67 ms (lub 8,33 ms). `ZbieraczKlatek` liczy tylko medianę i p95; p99 dodasz getterami wywołującymi `_percentyl` z argumentem `0.99`.

</details>

### Ćwiczenie 2: Czy `RepaintBoundary` warto dodać na każdym `Text`?

Dlaczego nie owijamy każdego pojedynczego widgetu w `RepaintBoundary`?

<details><summary>Odpowiedź</summary>

Każdy `RepaintBoundary` tworzy własną warstwę, którą trzeba przechowywać i składać z innymi w fazie kompozycji. Stosuj go wyłącznie wokół obszarów, które przerysowują się znacznie częściej niż otoczenie (animacje, `CustomPaint`, przewijane wiersze — `ListView.builder` ma zresztą `addRepaintBoundaries: true` włączone domyślnie!).

</details>

## Ściągawka

| Narzędzie / zasada | Zastosowanie |
|---|---|
| `SchedulerBinding.instance.addTimingsCallback` | Zbieranie `buildDuration` i `rasterDuration` każdej klatki |
| `flutter run -d macos --profile` | Wiarygodny pomiar klatek w trybie AOT z DevTools |
| Unikanie `Opacity` na złożonych drzewach | Eliminacja kosztownego `saveLayer` (zastąp `Color.withValues(alpha: ...)`) |
| `const` | Pominięcie przebudowy niezmiennych poddrzew |
| `RepaintBoundary` | Izolacja często malowanych obszarów na osobną warstwę |

## Podsumowanie

1. Czasy klatek mierz w trybie `profile` przez DevTools lub `FrameTiming`, patrząc na p95, p99 i liczbę klatek powyżej 16,67 ms.
2. `Opacity` wokół złożonych widgetów wymusza `saveLayer` — wszędzie tam, gdzie się da, zastępuj je przezroczystością kolorów.
3. `const` i rozsądnie umieszczony `RepaintBoundary` ograniczają pracę zarówno wątku UI, jak i rasteryzera.
4. W [module 2.3](03-silniki-renderowania.md) porównasz silniki renderowania: Impellera na macOS i Linuksie oraz CanvasKit i Skwasm w Chrome.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.1 DevTools i przebudowy](01-devtools-i-przebudowy.md) · **Następny moduł:** [2.3 Silniki renderowania](03-silniki-renderowania.md) · [Spis treści](../../README.md#część-7-testy-i-wydajność)
