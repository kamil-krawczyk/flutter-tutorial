---
id: "2.2"
title: "Tokeny projektowe"
difficulty: "intermediate"
section: "02-motywy"
prerequisites:
  - "Anatomia motywu"
---

# 2.2 Tokeny projektowe

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Anatomia motywu](01-anatomia.md), [Proces tłumaczenia](../01-jezyki/07-proces.md) (pole `x-wartosci`)
- **Cele nauki:**
  1. Wiedzieć, czym są tokeny projektowe i dlaczego należą do motywu, a nie do stałych w kodzie
  2. Napisać własne `ThemeExtension` z `copyWith`, `lerp` i porównaniem `==`
  3. Zbudować kolory semantyczne (sukces, ostrzeżenie, informacja) dla jasnego i ciemnego motywu, dopasowane do koloru źródłowego
  4. Czytać tokeny skrótem na `BuildContext` i rozumieć, kiedy ich w motywie zabraknie
  5. Pilnować testem, że ekrany nie mają kolorów zapisanych na sztywno

---

[Moduł 2.1](01-anatomia.md) skończył się listą braków: paleta Material ma role ogólne (`primary`, `error`, `surface`), a tablica zadań potrzebuje koloru „gotowe”, koloru „zagrożone” i wspólnych odstępów między kartami. Wpisanie `Color(0xFF2E7D32)` w widgecie to kolor na sztywno: nie zmieni go ciemny motyw, kolor akcentu ani skórka z pliku.

Można też trzymać takie kolory w zwykłej klasie ze stałymi. Zmiana odbywa się wtedy w jednym miejscu, ale stała nie wie, jaki motyw jest włączony, więc ciemny wariant trzeba wybierać ręcznie w każdym widgecie, który jej używa. Wartości dołożone do motywu przechodzą przez ten sam mechanizm co reszta palety.

W tym module dodasz do motywu własne wartości przez `ThemeExtension`: kolory statusów w wersji jasnej i ciemnej, wyliczone z koloru źródłowego aplikacji, oraz odstępy i promienie zaokrągleń. Ekran „Statusy projektów” użyje ich w kartach projektów, a test przejrzy cały katalog `lib/` i nie wpuści do niego żadnego koloru zapisanego poza definicją motywu.

## 1. Tokeny projektowe

**Token projektowy** to nazwana wartość wyglądu: „kolor sukcesu”, „odstęp średni”, „promień dużego zaokrąglenia”. Projektant i programista mówią o nazwie, a konkretna wartość jest zapisana w jednym miejscu. Role `ColorScheme` i style `TextTheme` to tokeny, które Material daje od razu. Brakujące dopisujesz sam.

Gdzie je trzymać? Pierwszy pomysł to plik ze stałymi: `const odstepDuzy = 16.0;`, `const kolorSukcesu = Color(…);`. Dla odstępów to nawet działa, dopóki są zawsze takie same. Kolory statusów takie nie są:

- **zależą od motywu.** Ciemnozielony napis, czytelny na jasnym tle, na ciemnym tle znika. Stała nie wie, który motyw obowiązuje.
- **mają się zmieniać razem z resztą.** Kolor akcentu z [modułu 2.4](04-akcent.md) i skórka z [modułu 2.5](05-skorki.md) zmieniają paletę w trakcie działania. Stałej nie przeliczysz.
- **mają się płynnie przenikać.** `MaterialApp` animuje zmianę motywu ([moduł 2.3](03-animacja.md)). Wartości spoza motywu przeskakują.
- **mają działać z lokalnym `Theme`.** Fragment ekranu w innym motywie (moduł 2.1, sekcja 6) powinien dostać także inne kolory statusów.

Wszystkie cztery wymagania spełnia wartość, która jest częścią `ThemeData`. Do tego służy pole `extensions`.

## 2. `ThemeExtension`

`ThemeExtension` to klasa abstrakcyjna z `material_ui` (`theme_data.dart`) o nagłówku `abstract class ThemeExtension<T extends ThemeExtension<T>>`. Ma trzy składowe:

- `Object get type => T;`: gotowy getter, typ rozszerzenia,
- `ThemeExtension<T> copyWith();`: kopia z podmienionymi polami, do napisania,
- `ThemeExtension<T> lerp(covariant ThemeExtension<T>? other, double t);`: interpolacja z innym rozszerzeniem tej samej klasy, do napisania.

Parametr typu to sama klasa rozszerzenia: `class KoloryStatusow extends ThemeExtension<KoloryStatusow>`. Dzięki temu `type` zwraca `KoloryStatusow`, a `copyWith` i `lerp` mogą zwracać ten typ zamiast ogólnego `ThemeExtension`.

Jak to działa w `ThemeData`:

- **Zapis.** Konstruktor przyjmuje listę: `ThemeData(extensions: [a, b])`. Zamienia ją na mapę, w której kluczem jest `type`, więc w motywie może być najwyżej jedno rozszerzenie danej klasy.
- **Odczyt.** `Theme.of(context).extension<KoloryStatusow>()` to w środku `extensions[T] as T?`. Wynik może być `null`, gdy motyw rozszerzenia nie ma (sekcja 5).
- **Interpolacja.** `ThemeData.lerp(a, b, t)` dla każdego rozszerzenia z `a` woła jego `lerp` z rozszerzeniem tej samej klasy z `b` (albo z `null`, jeśli w `b` go brak). Rozszerzenie, które jest tylko w `b`, dokłada bez zmian (`_lerpThemeExtensions` w `theme_data.dart`). Z tej metody korzysta animacja motywu, więc o tym, czy kolor statusu się przenika, czy przeskakuje, decyduje twoje `lerp`.
- **Porównanie.** `ThemeData ==` porównuje mapy rozszerzeń przez `==` każdego z nich. Bez własnego `==` dwa rozszerzenia z tymi samymi kolorami są różne. Skutki pokaże [moduł 2.3](03-animacja.md), tutaj wystarczy, że każde rozszerzenie w projekcie ma `==` i `hashCode`.

`copyWith` nie jest potrzebne samemu Flutterowi. To konwencja, dzięki której zmienisz jeden token bez przepisywania pozostałych: `statusy.copyWith(sukces: …)`.

## 3. Kolory statusów

### Cztery role jednego statusu

Status na ekranie ma zwykle dwie postacie: mocny kolor (pasek postępu, ikona) i jasne tło znacznika z napisem. To dokładnie para ról z `ColorScheme`: `primary` z `onPrimary` i `primaryContainer` z `onPrimaryContainer`. Status dostaje te same cztery role, zapisane jako rekord:

```dart nocheck
typedef KolorStatusu = ({
  Color kolor,
  Color naKolorze,
  Color kontener,
  Color naKontenerze,
});
```

Rekord ma za darmo porównanie po wartościach: dwa rekordy z tymi samymi kolorami są równe (`==`) i mają ten sam `hashCode`. Przyda się to w `==` całego rozszerzenia.

Ekran potrzebuje czterech statusów: gotowe, w toku, zagrożone i zablokowane. Rozszerzenie dostaje tylko trzy z nich: `sukces`, `informacja` i `ostrzezenie`. Dla „zablokowane” paleta ma już role `error`, `onError`, `errorContainer` i `onErrorContainer`. Token, który powtarza rolę `ColorScheme`, to dwa miejsca do zmiany zamiast jednego.

### Kolory bazowe i harmonizacja

Każdy status ma kolor bazowy, zapisany raz:

```dart nocheck
const bazaSukcesu = Color(0xFF2E7D32);
const bazaOstrzezenia = Color(0xFFFFB300);
const bazaInformacji = Color(0xFF0277BD);
```

Zieleń wzięta z katalogu kolorów obok palety wyliczonej z niebieskiego źródła wygląda często na doklejoną. Pomaga **harmonizacja**: lekkie przesunięcie odcienia koloru własnego w stronę koloru źródłowego, tak żeby, według dokumentacji funkcji, kolor „został rozpoznawalny i rozpoznawalnie przesunięty w stronę koloru głównego”. W `material_ui` takiej funkcji nie ma (nie ma też metody w rodzaju `Color.harmonizeWith`). Jest w pakiecie `material_color_utilities`, tym samym, z którego `ColorScheme.fromSeed` bierze algorytm palet (moduł 2.1). `Blend.harmonize` (`blend/blend.dart`) liczy kąt obrotu jako `min(differenceDegrees * 0.5, 15.0)`, czyli obraca odcień o połowę różnicy, najwyżej o 15°, krótszą drogą po kole barw. Ton zostaje ten sam. Nasycenie też, o ile kolor o nowym odcieniu da się wyświetlić; jeśli nie, spada (amber traci w teście około 17 jednostek nasycenia).

Pakiet jest już w projekcie jako zależność pośrednia `material_ui`. Żeby go importować, dodaj go wprost:

```console
$ flutter pub add material_color_utilities
…
  material_color_utilities 0.13.0 (from transitive dependency to direct dependency) (0.13.1 available)
…
Changed 1 dependency!
```

```diff
   go_router: ^18.2.1
   http: ^1.7.0
   intl: ^0.20.3
+  material_color_utilities: ^0.13.0
   material_ui: ^1.1.0
   riverpod_annotation: ^4.0.8
   shared_preferences: ^2.5.6
```

Nowsza wersja 0.13.1 istnieje, ale nie zostanie pobrana: Flutter przypina ten pakiet w `packages/flutter/pubspec.yaml` (`material_color_utilities: 0.13.0`), więc wersję wyznacza SDK, a nie ty.

Funkcja w projekcie jest cienką nakładką, która zamienia `Color` na liczbę ARGB i z powrotem:

```dart nocheck
Color zharmonizuj(Color baza, Color zrodlo) =>
    Color(Blend.harmonize(baza.toARGB32(), zrodlo.toARGB32()));
```

Odcienie przed i po harmonizacji z kolorem źródłowym projektu (odcień 262°, niebieski):

| Status | Baza | Odcień przed | Odcień po |
|---|---|---|---|
| sukces | `#2E7D32` | 146° | 160° (zieleń w stronę morskiej) |
| ostrzeżenie | `#FFB300` | 79° | 64° (amber w stronę pomarańczu) |
| informacja | `#0277BD` | 250° | 256° (już blisko źródła: przesunięcie o połowę różnicy) |

> **Pułapka:** „krótsza droga” do niebieskiego zależy od tego, po której stronie koła stoi kolor. Dlatego baza ostrzeżenia to amber, a nie pomarańcz `#E65100` (odcień 39°). Od 39° do 262° bliżej jest przez 0° niż przez zieleń, więc harmonizacja przesunęłaby pomarańcz do 24° i zrobiła z niego czerwień `#EB4842`, nie do odróżnienia od koloru błędu. Kolor, który ma coś znaczyć, sprawdź po harmonizacji, a nie przed.

### Role z palety tonalnej

Z jednego koloru trzeba zrobić cztery role, osobno dla jasnego i ciemnego motywu, i to z dobrym kontrastem w parach. To dokładnie praca, którą `ColorScheme.fromSeed` wykonuje dla `primary` i `primaryContainer`. Wystarczy więc zbudować z koloru statusu całą paletę i wziąć z niej cztery role:

```dart nocheck
KolorStatusu kolorStatusu(Color baza, Color zrodlo, Brightness jasnosc) {
  final paleta = ColorScheme.fromSeed(
    seedColor: zharmonizuj(baza, zrodlo),
    brightness: jasnosc,
  );
  return (
    kolor: paleta.primary,
    naKolorze: paleta.onPrimary,
    kontener: paleta.primaryContainer,
    naKontenerze: paleta.onPrimaryContainer,
  );
}
```

Wariant zostaje domyślny (`tonalSpot`), więc statusy mają takie samo stonowane nasycenie jak reszta aplikacji, a tony ról są te same co w palecie aplikacji: `kolor` to ton 40 w jasnym motywie i 80 w ciemnym, kontener jasny w jasnym i ciemny w ciemnym. Oto wyniki i kontrast par liczony wzorem WCAG z modułu 2.1:

| Status | Motyw | `kolor` | `naKolorze` | `kontener` | `naKontenerze` |
|---|---|---|---|---|---|
| sukces | jasny | `#286A48` | `#FFFFFF` | `#ADF2C6` | `#075232` |
| sukces | ciemny | `#92D5AB` | `#003920` | `#075232` | `#ADF2C6` |
| ostrzeżenie | jasny | `#865318` | `#FFFFFF` | `#FFDCBE` | `#693C00` |
| ostrzeżenie | ciemny | `#FDB975` | `#4A2800` | `#693C00` | `#FFDCBE` |
| informacja | jasny | `#38608F` | `#FFFFFF` | `#D2E4FF` | `#1D4875` |

Każda para `kolor`/`naKolorze` ma kontrast powyżej 6,4, a każda para kontenera powyżej 7. Nie musisz tego pilnować ręcznie, bo krzywe kontrastu z modułu 2.1 działają tu tak samo jak w palecie aplikacji.

Informacja w jasnym motywie (`#38608F`) jest prawie taka sama jak `primary` aplikacji (`#3F5F90`), bo baza i źródło są niebieskie. Osobny token i tak ma sens: w [module 2.4](04-akcent.md) użytkownik zmieni kolor akcentu na zielony, `primary` zzielenieje, a informacja zostanie niebieska, przesunięta najwyżej o 15°.

Ręczne wpisanie dwóch zestawów kolorów (jasnego i ciemnego) też jest poprawne, jeśli projektant je dostarcza. Wyliczanie ma dwie przewagi: kontrast jest liczony za ciebie, a nowy kolor źródłowy przelicza statusy bez zmiany kodu.

## 4. Rozszerzenia w kodzie

Cały kod tokenów trafia do `lib/wspolne/tokeny.dart`, obok `motyw.dart`, bo od tego modułu korzysta z nich rama przykładów i kolejne moduły.

### `KoloryStatusow`

Fabryka `zharmonizowane` buduje trzy statusy dla podanego źródła i jasności. `lerp` interpoluje każdą z czterech ról każdego statusu przez `Color.lerp`. Gdy `other` jest `null` (drugi motyw nie ma tego rozszerzenia), zwraca siebie:

```dart nocheck
  @override
  KoloryStatusow lerp(KoloryStatusow? other, double t) {
    if (other == null) return this;
    return KoloryStatusow(
      sukces: _lerpStatusu(sukces, other.sukces, t),
      ostrzezenie: _lerpStatusu(ostrzezenie, other.ostrzezenie, t),
      informacja: _lerpStatusu(informacja, other.informacja, t),
    );
  }
```

Typ parametru w nadpisaniu to `KoloryStatusow?`, a nie `ThemeExtension<KoloryStatusow>?`. Pozwala na to słowo `covariant` w deklaracji klasy bazowej. `==` porównuje trzy rekordy, a `hashCode` składa ich skróty przez `Object.hash`.

### `Wymiary`

Odstępy i promienie są takie same w obu motywach, więc wystarczy jedna stała instancja `Wymiary.standardowe`. Skala odstępów to 4, 8 i 16 pikseli logicznych, promienie 8 i 16. Nazwy opisują miejsce na skali („mały”, „średni”), a nie zastosowanie („odstęp karty”): skala ma kilka wartości i każdy ekran wybiera z niej, zamiast dokładać swoją.

Rozszerzenie musi mieć `lerp` także dla liczb. Gdy skórka z modułu 2.5 zmieni promienie, karty płynnie zmienią kształt, a nie przeskoczą. Liczby interpoluje `lerpDouble` z `dart:ui`:

```dart nocheck
      odstepMaly: lerpDouble(odstepMaly, other.odstepMaly, t)!,
```

> **Pułapka:** `material_ui` eksportuje z `dart:ui` typy takie jak `Color` czy `Brightness`, ale nie `lerpDouble`. Bez osobnego importu kompilacja kończy się błędem:
>
> ```console
> Error: The method 'lerpDouble' isn't defined for the type 'Wymiary'.
> ```
>
> Dopisz na początku pliku `import 'dart:ui' show lerpDouble;`.

### Skrót na `BuildContext`

`Theme.of(context).extension<KoloryStatusow>()!` w każdym widgecie to dużo pisania. Rozszerzenie Darta na `BuildContext`, takie jak `context.l10n` z ramy przykładów, skraca to do `context.statusy`:

```dart nocheck
extension TokenyMotywu on BuildContext {
  KoloryStatusow get statusy => Theme.of(this).extension<KoloryStatusow>()!;
  Wymiary get wymiary => Theme.of(this).extension<Wymiary>()!;
}
```

Wykrzyknik jest celowy. Brak rozszerzenia w motywie to błąd programisty, a nie sytuacja, którą aplikacja ma obsłużyć: zapasowy kolor ukryłby błąd i ekran wyglądałby „prawie dobrze”. Skrót wywołuje `Theme.of`, więc widget, który go użył, przebuduje się po zmianie motywu, tak jak każdy inny widget zależny od `Theme`.

Utwórz `lib/wspolne/tokeny.dart`:

<details><summary>Pełny plik: <code>lib/wspolne/tokeny.dart</code> (178 linii)</summary>

```dart
// plik: lib/wspolne/tokeny.dart
import 'dart:ui' show lerpDouble;

import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';

/// Cztery role jednego statusu, na wzór primary i primaryContainer
/// w ColorScheme: kolor z treścią na nim i kontener z treścią na nim.
typedef KolorStatusu = ({
  Color kolor,
  Color naKolorze,
  Color kontener,
  Color naKontenerze,
});

/// Kolory bazowe statusów, zanim dopasuje się je do koloru źródłowego.
/// Jedyne miejsce w aplikacji, w którym są zapisane.
const bazaSukcesu = Color(0xFF2E7D32);
const bazaOstrzezenia = Color(0xFFFFB300);
const bazaInformacji = Color(0xFF0277BD);

/// [baza] z odcieniem przesuniętym w stronę [zrodlo]: o połowę różnicy
/// odcieni, najwyżej o 15°. Ton zostaje ten sam.
Color zharmonizuj(Color baza, Color zrodlo) =>
    Color(Blend.harmonize(baza.toARGB32(), zrodlo.toARGB32()));

/// Role statusu z jego własnej palety tonalnej, tym samym algorytmem,
/// którym fromSeed liczy primary i primaryContainer.
KolorStatusu kolorStatusu(Color baza, Color zrodlo, Brightness jasnosc) {
  final paleta = ColorScheme.fromSeed(
    seedColor: zharmonizuj(baza, zrodlo),
    brightness: jasnosc,
  );
  return (
    kolor: paleta.primary,
    naKolorze: paleta.onPrimary,
    kontener: paleta.primaryContainer,
    naKontenerze: paleta.onPrimaryContainer,
  );
}

KolorStatusu _lerpStatusu(KolorStatusu a, KolorStatusu b, double t) => (
  kolor: Color.lerp(a.kolor, b.kolor, t)!,
  naKolorze: Color.lerp(a.naKolorze, b.naKolorze, t)!,
  kontener: Color.lerp(a.kontener, b.kontener, t)!,
  naKontenerze: Color.lerp(a.naKontenerze, b.naKontenerze, t)!,
);

/// Kolory semantyczne, których nie ma w ColorScheme.
class KoloryStatusow extends ThemeExtension<KoloryStatusow> {
  const KoloryStatusow({
    required this.sukces,
    required this.ostrzezenie,
    required this.informacja,
  });

  /// Statusy dopasowane do koloru źródłowego motywu i jego jasności.
  factory KoloryStatusow.zharmonizowane({
    required Color zrodlo,
    required Brightness jasnosc,
  }) => KoloryStatusow(
    sukces: kolorStatusu(bazaSukcesu, zrodlo, jasnosc),
    ostrzezenie: kolorStatusu(bazaOstrzezenia, zrodlo, jasnosc),
    informacja: kolorStatusu(bazaInformacji, zrodlo, jasnosc),
  );

  final KolorStatusu sukces;
  final KolorStatusu ostrzezenie;
  final KolorStatusu informacja;

  @override
  KoloryStatusow copyWith({
    KolorStatusu? sukces,
    KolorStatusu? ostrzezenie,
    KolorStatusu? informacja,
  }) => KoloryStatusow(
    sukces: sukces ?? this.sukces,
    ostrzezenie: ostrzezenie ?? this.ostrzezenie,
    informacja: informacja ?? this.informacja,
  );

  @override
  KoloryStatusow lerp(KoloryStatusow? other, double t) {
    if (other == null) return this;
    return KoloryStatusow(
      sukces: _lerpStatusu(sukces, other.sukces, t),
      ostrzezenie: _lerpStatusu(ostrzezenie, other.ostrzezenie, t),
      informacja: _lerpStatusu(informacja, other.informacja, t),
    );
  }

  // ThemeData porównuje rozszerzenia przez == (moduł 2.3).
  @override
  bool operator ==(Object other) =>
      other is KoloryStatusow &&
      other.sukces == sukces &&
      other.ostrzezenie == ostrzezenie &&
      other.informacja == informacja;

  @override
  int get hashCode => Object.hash(sukces, ostrzezenie, informacja);
}

/// Odstępy i promienie zaokrągleń: te same w jasnym i ciemnym motywie.
class Wymiary extends ThemeExtension<Wymiary> {
  const Wymiary({
    required this.odstepMaly,
    required this.odstepSredni,
    required this.odstepDuzy,
    required this.promienMaly,
    required this.promienDuzy,
  });

  static const standardowe = Wymiary(
    odstepMaly: 4,
    odstepSredni: 8,
    odstepDuzy: 16,
    promienMaly: 8,
    promienDuzy: 16,
  );

  final double odstepMaly;
  final double odstepSredni;
  final double odstepDuzy;
  final double promienMaly;
  final double promienDuzy;

  @override
  Wymiary copyWith({
    double? odstepMaly,
    double? odstepSredni,
    double? odstepDuzy,
    double? promienMaly,
    double? promienDuzy,
  }) => Wymiary(
    odstepMaly: odstepMaly ?? this.odstepMaly,
    odstepSredni: odstepSredni ?? this.odstepSredni,
    odstepDuzy: odstepDuzy ?? this.odstepDuzy,
    promienMaly: promienMaly ?? this.promienMaly,
    promienDuzy: promienDuzy ?? this.promienDuzy,
  );

  @override
  Wymiary lerp(Wymiary? other, double t) {
    if (other == null) return this;
    return Wymiary(
      odstepMaly: lerpDouble(odstepMaly, other.odstepMaly, t)!,
      odstepSredni: lerpDouble(odstepSredni, other.odstepSredni, t)!,
      odstepDuzy: lerpDouble(odstepDuzy, other.odstepDuzy, t)!,
      promienMaly: lerpDouble(promienMaly, other.promienMaly, t)!,
      promienDuzy: lerpDouble(promienDuzy, other.promienDuzy, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Wymiary &&
      other.odstepMaly == odstepMaly &&
      other.odstepSredni == odstepSredni &&
      other.odstepDuzy == odstepDuzy &&
      other.promienMaly == promienMaly &&
      other.promienDuzy == promienDuzy;

  @override
  int get hashCode => Object.hash(
    odstepMaly,
    odstepSredni,
    odstepDuzy,
    promienMaly,
    promienDuzy,
  );
}

/// Skróty: context.statusy i context.wymiary zamiast
/// Theme.of(context).extension<…>()!.
extension TokenyMotywu on BuildContext {
  KoloryStatusow get statusy => Theme.of(this).extension<KoloryStatusow>()!;
  Wymiary get wymiary => Theme.of(this).extension<Wymiary>()!;
}
```

</details>

## 5. Motyw z tokenami

Rozszerzenia trafiają do `motyw()` w `lib/wspolne/motyw.dart`: kolory statusów dla danej jasności i wspólne wymiary. Ten sam plik pokazuje drugą stronę tokenów: motyw komponentu może brać z nich wartości. Karty dostają promień `promienDuzy` przez `cardTheme`, więc żaden ekran nie podaje kształtu karty sam.

```diff
 import 'package:material_ui/material_ui.dart';
+
+import 'tokeny.dart';
 
 /// Kolor źródłowy: Material 3 wylicza z niego całą paletę barw.
 const kolorZrodlowy = Color(0xFF3F6FB5);
 
-/// Motyw jasny i ciemny z tego samego koloru źródłowego.
+/// Motyw jasny i ciemny z tego samego koloru źródłowego, z tokenami.
 ThemeData motyw(Brightness jasnosc) => ThemeData(
   colorScheme: ColorScheme.fromSeed(
     seedColor: kolorZrodlowy,
     brightness: jasnosc,
   ),
+  // Motyw komponentu też bierze wartość z tokenu.
+  cardTheme: CardThemeData(
+    shape: RoundedRectangleBorder(
+      borderRadius: BorderRadius.circular(Wymiary.standardowe.promienDuzy),
+    ),
+  ),
+  extensions: [
+    KoloryStatusow.zharmonizowane(zrodlo: kolorZrodlowy, jasnosc: jasnosc),
+    Wymiary.standardowe,
+  ],
 );
```

<details><summary>Pełny plik po zmianach: <code>lib/wspolne/motyw.dart</code> (24 linie)</summary>

```dart
// plik: lib/wspolne/motyw.dart
import 'package:material_ui/material_ui.dart';

import 'tokeny.dart';

/// Kolor źródłowy: Material 3 wylicza z niego całą paletę barw.
const kolorZrodlowy = Color(0xFF3F6FB5);

/// Motyw jasny i ciemny z tego samego koloru źródłowego, z tokenami.
ThemeData motyw(Brightness jasnosc) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: kolorZrodlowy,
    brightness: jasnosc,
  ),
  // Motyw komponentu też bierze wartość z tokenu.
  cardTheme: CardThemeData(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Wymiary.standardowe.promienDuzy),
    ),
  ),
  extensions: [
    KoloryStatusow.zharmonizowane(zrodlo: kolorZrodlowy, jasnosc: jasnosc),
    Wymiary.standardowe,
  ],
);
```

</details>

Od teraz każdy przykład z ramą `AplikacjaPrzykladu` ma tokeny w obu motywach. Wcześniejsze ekrany ich nie czytają, więc wyglądają tak samo; zmieniły się tylko zaokrąglenia kart (16 zamiast domyślnych 12).

### Kiedy rozszerzenia brakuje

`motyw()` dodaje rozszerzenia, ale nie każdy `ThemeData` w aplikacji powstaje w `motyw()`. Lokalny motyw z [modułu 2.1](01-anatomia.md) buduje `motywZeSchematu(schemat)`, czyli nowy `ThemeData(colorScheme: …)`, a nowy `ThemeData` ma pustą mapę `extensions`. Widget, który pod takim `Theme` przeczyta `context.statusy`, rzuci wyjątek.

> **Pułapka:** `Theme(data: ThemeData(…))` w środku drzewa zastępuje motyw razem z rozszerzeniami, a nie dokłada się do niego. Karta projektu w podglądzie z modułu 2.1 kończy się błędem `Null check operator used on a null value` z linii skrótu `context.statusy`. `Theme.of(context).copyWith(…)` rozszerzenia zachowuje, bo kopiuje wszystkie pola, których nie podajesz. Jeśli budujesz nowy `ThemeData`, podaj mu `extensions` sam (ćwiczenie 3).

## 6. Ekran statusów

Ekran pokazuje cztery projekty. Każdy ma nazwę, znacznik statusu, liczbę ukończonych zadań (tekst `arbUkonczono` z ćwiczenia [modułu 1.2](../01-jezyki/02-arb.md)) i pasek postępu. Status to `enum`, którego nazwy wartości są kluczami `select` w ARB, jak `Rodzaj` w module 1.2. Funkcja `koloryStatusu` zamienia status na cztery role: trzy z tokenów, a „zablokowane” z ról `error` palety. Zwraca ten sam typ rekordu, więc karta nie wie, skąd kolory pochodzą:

```dart nocheck
  return switch (status) {
    StatusProjektu.gotowe => statusy.sukces,
    StatusProjektu.wToku => statusy.informacja,
    StatusProjektu.zagrozone => statusy.ostrzezenie,
    StatusProjektu.zablokowane => (
      kolor: schemat.error,
      naKolorze: schemat.onError,
      kontener: schemat.errorContainer,
      naKontenerze: schemat.onErrorContainer,
    ),
  };
```

Znacznik statusu bierze tło z kontenera, kolor napisu z pary kontenera, a wcięcia i zaokrąglenie z `Wymiary`:

```dart nocheck
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: wymiary.odstepSredni,
                    vertical: wymiary.odstepMaly,
                  ),
                  decoration: BoxDecoration(
                    color: kolory.kontener,
                    borderRadius: BorderRadius.circular(wymiary.promienMaly),
                  ),
```

Pasek postępu ma mocny kolor statusu na tle kontenera. Listę kart wydziela widget `ListaProjektow`, bo [moduł 2.3](03-animacja.md) pokaże ją pod przełącznikiem motywu. Utwórz `lib/m2_2/statusy.dart`:

<details><summary>Pełny plik: <code>lib/m2_2/statusy.dart</code> (149 linii)</summary>

```dart
// plik: lib/m2_2/statusy.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import '../wspolne/tokeny.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStatusow())),
  );
}

/// Status projektu. Nazwy wartości to klucze `select` w ARB.
enum StatusProjektu { gotowe, wToku, zagrozone, zablokowane }

/// Projekt na tablicy: nazwa to dane, więc się jej nie tłumaczy.
typedef Projekt = ({
  String nazwa,
  StatusProjektu status,
  int ukonczone,
  int wszystkie,
});

const projektyPrzykladowe = <Projekt>[
  (
    nazwa: 'Strona',
    status: StatusProjektu.gotowe,
    ukonczone: 12,
    wszystkie: 12,
  ),
  (
    nazwa: 'Aplikacja',
    status: StatusProjektu.wToku,
    ukonczone: 5,
    wszystkie: 9,
  ),
  (
    nazwa: 'Raport',
    status: StatusProjektu.zagrozone,
    ukonczone: 2,
    wszystkie: 7,
  ),
  (
    nazwa: 'Sklep',
    status: StatusProjektu.zablokowane,
    ukonczone: 0,
    wszystkie: 4,
  ),
];

/// Kolory statusu z motywu: trzy z tokenów, „zablokowane” z ról error.
KolorStatusu koloryStatusu(BuildContext context, StatusProjektu status) {
  final statusy = context.statusy;
  final schemat = Theme.of(context).colorScheme;
  return switch (status) {
    StatusProjektu.gotowe => statusy.sukces,
    StatusProjektu.wToku => statusy.informacja,
    StatusProjektu.zagrozone => statusy.ostrzezenie,
    StatusProjektu.zablokowane => (
      kolor: schemat.error,
      naKolorze: schemat.onError,
      kontener: schemat.errorContainer,
      naKontenerze: schemat.onErrorContainer,
    ),
  };
}

/// Projekty i ich statusy: kolory, odstępy i promienie tylko z motywu.
class EkranStatusow extends StatelessWidget {
  const EkranStatusow({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.tokenyTytul)),
      body: const ListaProjektow(),
    );
  }
}

/// Karty projektów; używa jej też moduł 2.3.
class ListaProjektow extends StatelessWidget {
  const ListaProjektow({super.key});

  @override
  Widget build(BuildContext context) {
    final wymiary = context.wymiary;
    return ListView(
      padding: EdgeInsets.all(wymiary.odstepSredni),
      children: [
        for (final projekt in projektyPrzykladowe) KartaProjektu(projekt),
      ],
    );
  }
}

class KartaProjektu extends StatelessWidget {
  const KartaProjektu(this.projekt, {super.key});

  final Projekt projekt;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final wymiary = context.wymiary;
    final tekst = Theme.of(context).textTheme;
    final kolory = koloryStatusu(context, projekt.status);
    return Card(
      child: Padding(
        padding: EdgeInsets.all(wymiary.odstepDuzy),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: wymiary.odstepSredni,
          children: [
            Row(
              spacing: wymiary.odstepSredni,
              children: [
                Expanded(child: Text(projekt.nazwa, style: tekst.titleMedium)),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: wymiary.odstepSredni,
                    vertical: wymiary.odstepMaly,
                  ),
                  decoration: BoxDecoration(
                    color: kolory.kontener,
                    borderRadius: BorderRadius.circular(wymiary.promienMaly),
                  ),
                  child: Text(
                    l10n.tokenyStatus(projekt.status.name),
                    style: tekst.labelMedium?.copyWith(
                      color: kolory.naKontenerze,
                    ),
                  ),
                ),
              ],
            ),
            Text(l10n.arbUkonczono(projekt.ukonczone, projekt.wszystkie)),
            LinearProgressIndicator(
              value: projekt.ukonczone / projekt.wszystkie,
              color: kolory.kolor,
              backgroundColor: kolory.kontener,
              borderRadius: BorderRadius.circular(wymiary.promienMaly),
            ),
          ],
        ),
      ),
    );
  }
}
```

</details>

Teksty ekranu dopisz do `lib/l10n/app_pl.arb`. `tokenyStatus` ma listę `x-wartosci` z [modułu 1.7](../01-jezyki/07-proces.md), więc skrypt `tool/sprawdz_arb.dart` wyłapie literówkę w gałęzi:

```json
  "tokenyTytul": "Statusy projektów",
  "@tokenyTytul": {"description": "Tytuł ekranu z kartami projektów i ich statusami (moduł 2.2)", "x-ekran": "EkranStatusow, pasek aplikacji"},
  "tokenyStatus": "{status, select, gotowe{Gotowe} wToku{W toku} zagrozone{Zagrożone} zablokowane{Zablokowane} other{Nieznany}}",
  "@tokenyStatus": {
    "description": "Krótka etykieta statusu projektu na kolorowym znaczniku",
    "x-ekran": "EkranStatusow, karta projektu",
    "placeholders": {"status": {"type": "String", "description": "status projektu", "x-wartosci": ["gotowe", "wToku", "zagrozone", "zablokowane"]}}
  }
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "tokenyTytul": "Project status",
  "tokenyStatus": "{status, select, gotowe{Done} wToku{In progress} zagrozone{At risk} zablokowane{Blocked} other{Unknown}}"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "tokenyTytul": "حالة المشاريع",
  "tokenyStatus": "{status, select, gotowe{مكتمل} wToku{قيد التنفيذ} zagrozone{معرّض للتأخير} zablokowane{متوقف} other{غير معروف}}"
```

Wygeneruj klasy i uruchom przykład:

```console
$ flutter gen-l10n
$ dart run tool/generuj_pseudo.dart
$ flutter run -d chrome -t lib/m2_2/statusy.dart --dart-define=JEZYK=pl
```

![Ekran „Statusy projektów” w jasnym motywie: cztery karty z zaokrągleniem 16 — Strona ze znacznikiem „Gotowe” na jasnozielonym tle i pełnym zielonym paskiem, Aplikacja z niebieskim „W toku”, Raport z pomarańczowym „Zagrożone”, Sklep z różowym „Zablokowane”; pod nazwami „Ukończono 12 z 12 zadań”, „Ukończono 5 z 9 zadań” itd.](img/m2_2_statusy.png)

Ten sam ekran po angielsku w ciemnym motywie (`--dart-define=JEZYK=en --dart-define=MOTYW=ciemny`):

![Ekran „Project status” w ciemnym motywie: znaczniki „Done”, „In progress”, „At risk” i „Blocked” na ciemnych, nasyconych tłach z jasnym napisem, paski postępu w jasnych odcieniach zieleni, błękitu i pomarańczu](img/m2_2_statusy_en_ciemny.png)

Kod ekranu jest jeden. W ciemnym motywie kontenery są ciemne, a napisy na nich jasne, tak jak `primaryContainer` w palecie aplikacji. Kolory „Blocked” pochodzą z ról `error`, a pozostałe z tokenów, i obok siebie wyglądają spójnie, bo wszystkie powstały tym samym algorytmem.

W testach ekranu warto sprawdzić tła i napisy znaczników w obu motywach (porównując je z rozszerzeniem z `motyw()`), kolor paska oraz to, że kształt karty pochodzi z `cardTheme`, a wcięcie z `Wymiary`.

## 7. Test: żadnych kolorów na sztywno

Zasada „wszystkie kolory z motywu” obowiązuje od pierwszego modułu, ale do tej pory pilnowało jej tylko oko. Wystarczy jeden `Colors.green` w widgecie, żeby ciemny motyw na tym ekranie się zepsuł (ćwiczenie 2). Test może przejrzeć kod tak samo, jak skrypt z modułu 1.7 przegląda klucze ARB: czyta każdy plik `.dart` w `lib/` i szuka trzech zapisów koloru: `Colors.x`, `Color(…)` i `Color.fromARGB(…)` (albo innego `Color.from…`). Dwa pliki są z tej zasady zwolnione, bo właśnie w nich kolory się definiuje: `motyw.dart` z kolorem źródłowym i `tokeny.dart` z kolorami bazowymi. Pomija też wygenerowane tłumaczenia i linie komentarzy.

```dart
// plik: test/m2_2/bez_kolorow_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Pliki, w których kolory się definiuje: tu wolno je zapisać.
const definicje = {'lib/wspolne/motyw.dart', 'lib/wspolne/tokeny.dart'};

/// Kolor zapisany w kodzie: Colors.x, Color(0x…), Color.fromARGB(…).
final kolorNaSztywno = RegExp(r'\bColors\.\w+|\bColor(\.from\w+)?\(');

void main() {
  test('w lib/ nie ma kolorów na sztywno poza definicjami motywu', () {
    final uwagi = <String>[];
    for (final plik in Directory('lib').listSync(recursive: true)) {
      final sciezka = plik.path;
      if (plik is! File || !sciezka.endsWith('.dart')) continue;
      if (definicje.contains(sciezka) || sciezka.startsWith('lib/l10n/')) {
        continue;
      }
      final linie = plik.readAsLinesSync();
      for (var i = 0; i < linie.length; i++) {
        final linia = linie[i].trim();
        if (linia.startsWith('//')) continue; // komentarze
        if (kolorNaSztywno.hasMatch(linia)) {
          uwagi.add('$sciezka:${i + 1}: $linia');
        }
      }
    }
    expect(uwagi, isEmpty);
  });
}
```

`Color.lerp` i `Color.alphaBlend` wzorca nie spełniają (po `Color.` nie ma `from`), więc obliczenia na kolorach z motywu są dozwolone. To wyszukiwanie tekstowe, jak `nieuzywaneKlucze` w module 1.7, a nie analiza kodu: kolor schowany w stałej w innym pakiecie przejdzie niezauważony. Dla jednego projektu to wystarcza.

```console
$ flutter test -j 2 test/m2_2
…
00:01 +14: All tests passed!
```

Test działa w każdym `flutter test`, więc `tool/ci.sh` z modułu 1.7 sprawdza go bez zmian.

## Ćwiczenia

### Ćwiczenie 1: `copyWith` czy nowy motyw? (Przewidź wynik)

Dwie wersje podglądu karty projektu w ciemnej palecie, obie wewnątrz aplikacji z `motyw(Brightness.light)`:

```dart nocheck
        builder: (context) => Theme(
          data: Theme.of(context).copyWith(colorScheme: ciemny),
          child: karta,
        ),
```

```dart nocheck
      Theme(
        data: ThemeData(colorScheme: ciemny),
        child: karta,
      ),
```

Która się zbuduje i jakie kolory statusów dostanie karta?

<details>
<summary>Odpowiedź</summary>

Pierwsza się zbuduje. `copyWith` kopiuje wszystkie pola, także `extensions`, więc karta dostanie kolory statusów z motywu aplikacji, czyli **jasne**, mimo ciemnej palety (to ten sam problem co pułapka `copyWith(colorScheme:)` z modułu 2.1: nic się nie przelicza). Druga kończy się wyjątkiem `Null check operator used on a null value`, bo nowy `ThemeData` nie ma rozszerzeń. Poprawny podgląd potrzebuje rozszerzeń zbudowanych dla ciemnej palety (ćwiczenie 3).

</details>

### Ćwiczenie 2: Szybka poprawka (Znajdź błąd)

Grafik poprosił o „bardziej zielony” znacznik „Gotowe”. Ktoś zmienił w `KartaProjektu` tło znacznika z `color: kolory.kontener` na `color: Colors.green.shade100`. W jasnym motywie wygląda dobrze. Co zgłosi test z sekcji 7, co zobaczy użytkownik w ciemnym motywie i jak to poprawić?

<details>
<summary>Odpowiedź</summary>

Test się nie powiedzie:

```console
Expected: empty
  Actual: ['lib/m2_2/statusy.dart:125: color: Colors.green.shade100,']
```

W ciemnym motywie napis znacznika ma kolor `naKontenerze` z ciemnych tokenów (`#ADF2C6`, jasna zieleń), a tło zostaje jasne. Kontrast tej pary jest mniejszy niż 1,2, czyli napisu praktycznie nie widać. Do tego zmiana dotyczy wszystkich statusów, bo znacznik jest jeden. Poprawka należy do motywu: jeśli sukces ma być bardziej zielony, zmienia się `bazaSukcesu` w `tokeny.dart` na kolor o innym odcieniu, a role jasne i ciemne przeliczą się same. Samo większe nasycenie bazy nic nie da: `tonalSpot` bierze z niej tylko odcień.

</details>

### Ćwiczenie 3: Podgląd z tokenami (Zadanie)

Napisz w `lib/m2_2/cwiczenie_podglad.dart` funkcję `motywZTokenami(ColorScheme schemat, Color zrodlo)`, która zwraca motyw z `motywZeSchematu` (moduł 2.1) uzupełniony o rozszerzenia: kolory statusów dla jasności palety i koloru źródłowego oraz standardowe wymiary. Karta projektu pod takim `Theme` ma się zbudować i dostać kontener sukcesu z ciemnych tokenów, gdy paleta jest ciemna.

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: lib/m2_2/cwiczenie_podglad.dart
import 'package:material_ui/material_ui.dart';

import '../m2_1/motyw_ze_schematu.dart';
import '../wspolne/tokeny.dart';

/// Motyw podglądu z modułu 2.1 razem z tokenami: statusy dopasowane
/// do koloru [zrodlo] i jasności palety [schemat].
ThemeData motywZTokenami(ColorScheme schemat, Color zrodlo) =>
    motywZeSchematu(schemat).copyWith(
      extensions: [
        KoloryStatusow.zharmonizowane(
          zrodlo: zrodlo,
          jasnosc: schemat.brightness,
        ),
        Wymiary.standardowe,
      ],
    );
```

Jasność bierzesz z palety (`schemat.brightness`), więc ta sama funkcja działa dla obu motywów. `copyWith(extensions:)` zastępuje całą mapę rozszerzeń, a nie dopisuje do niej, dlatego lista zawiera także `Wymiary`.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Uwagi |
|---|---|---|
| token projektowy | nazwana wartość wyglądu | role palety i style tekstu to tokeny Material, resztę dopisujesz |
| `ThemeExtension<T>` | własne wartości w `ThemeData` | `copyWith`, `lerp`; klucz w mapie to `type` (czyli `T`) |
| `ThemeData(extensions: [...])` | dodaje rozszerzenia | jedno rozszerzenie danej klasy |
| `theme.extension<T>()` | odczyt | `null`, gdy brak |
| `lerp(other, t)` | interpolacja przy przejściu motywu | `other == null` → zwróć `this` |
| `==` i `hashCode` w rozszerzeniu | porównanie motywów | `ThemeData ==` porównuje rozszerzenia |
| rekord `({Color kolor, …})` | grupa ról jednego statusu | `==` i `hashCode` za darmo |
| `Blend.harmonize(baza, zrodlo)` | odcień w stronę źródła, max 15° | `material_color_utilities`, wersję przypina Flutter |
| `ColorScheme.fromSeed(seedColor: status)` | role statusu: ton 40/80, kontener, pary `on…` | kontrast liczony za ciebie |
| `lerpDouble` | interpolacja liczb | `import 'dart:ui' show lerpDouble;` |
| `context.statusy`, `context.wymiary` | skrót do rozszerzeń | `!`: brak rozszerzenia to błąd programisty |
| `Theme(data: ThemeData(…))` | nowy motyw bez rozszerzeń | `copyWith` je zachowuje |
| test bez kolorów na sztywno | `Colors.`, `Color(`, `Color.from…` w `lib/` | poza plikami definicji motywu |

## Podsumowanie

1. Tokeny projektowe to nazwane wartości wyglądu. Te, których nie ma w `ColorScheme` i `TextTheme`, dodajesz do motywu przez `ThemeExtension`, a nie jako stałe: wtedy zależą od motywu, animują się i działają z lokalnym `Theme`.
2. Rozszerzenie ma `copyWith`, `lerp` (z obsługą `null`) oraz `==` i `hashCode`. `ThemeData.lerp` woła `lerp` każdego rozszerzenia, a `ThemeData ==` ich `==`.
3. Kolor statusu to cztery role jak `primary` i `primaryContainer`. Wylicza je `ColorScheme.fromSeed` z koloru bazowego, wcześniej przesuniętego w stronę koloru źródłowego przez `Blend.harmonize`. Harmonizacja może zmienić znaczenie koloru (pomarańcz w czerwień), więc sprawdzaj wynik.
4. Nie dubluj ról palety: „zablokowane” korzysta z `error`.
5. Skrót `context.statusy` z `!` szybko pokazuje motyw bez rozszerzeń. Nowy `ThemeData` w środku drzewa ich nie ma, `copyWith` je zachowuje.
6. Motywy komponentów też mogą brać wartości z tokenów, np. promień kart w `cardTheme`.
7. Test przeglądający `lib/` pilnuje, żeby kolory były tylko w plikach definicji motywu.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.1 Anatomia motywu](01-anatomia.md) · **Następny moduł:** [2.3 Animacja zmiany motywu](03-animacja.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
