---
id: "2.4"
title: "Kolor akcentu wybierany przez użytkownika"
difficulty: "intermediate"
section: "02-motywy"
prerequisites:
  - "Animacja zmiany motywu"
---

# 2.4 Kolor akcentu wybierany przez użytkownika

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Animacja zmiany motywu](03-animacja.md), [Anatomia motywu](01-anatomia.md) (warianty palety i `contrastLevel`), [Tokeny projektowe](02-tokeny.md)
- **Cele nauki:**
  1. Wiedzieć, które cechy wybranego koloru algorytm palety wykorzystuje w każdym wariancie
  2. Sprawdzić, czy platforma podaje aplikacji kolor akcentu systemu, i powiedzieć użytkownikowi, gdy go nie podaje
  3. Zapamiętać kolor, wariant i poziom kontrastu w synchronicznym providerze i liczyć z nich motywy tylko po zmianie
  4. Przeliczać razem z paletą własne tokeny: kolory statusów idą za kolorem i kontrastem
  5. Mierzyć kontrast par ról i ostrzegać użytkownika przed kolorem, który da słabo czytelną paletę
  6. Zbudować prosty wybór koloru (paleta i suwaki HSV) bez dodatkowych pakietów

---

Do tej pory kolor źródłowy był stałą: `kolorZrodlowy` w `lib/wspolne/motyw.dart`. Często to nie wystarcza: użytkownik chce mieć swój kolor, a firma, która kupuje aplikację dla zespołu, kolor swojej marki. Dzięki `ColorScheme.fromSeed` z [modułu 2.1](01-anatomia.md) nie musisz projektować palety dla każdego koloru, bo możesz ją policzyć w trakcie działania. Ten moduł pokazuje, co się wtedy dzieje z kolorem, który wybrał użytkownik (często nie to, czego się spodziewa), skąd wziąć kolor akcentu systemu i kiedy wybór trzeba opatrzyć ostrzeżeniem.

Naiwne rozwiązanie, czyli wstawienie wybranego koloru jako `primary`, szybko daje biały napis na jasnożółtym przycisku. Kolor od użytkownika może być dowolny, więc o czytelność musi zadbać algorytm, który dobiera do siebie całe pary ról, a aplikacja powinna umieć zauważyć przypadki, w których to nie wystarcza.

Zbudujesz ekran „Kolor akcentu”: paleta dziewięciu kolorów, okno z własnym kolorem, przełącznik koloru systemu (tam, gdzie platforma go podaje), wybór wariantu i poziomu kontrastu, ostrzeżenia i podgląd z kartami projektów z [modułu 2.2](02-tokeny.md). Wybór zapamięta provider w stylu modułów [1.4](../01-jezyki/04-przelaczanie.md) i [2.3](03-animacja.md), a zmiana koloru przeniknie się tak samo jak zmiana trybu.

## 1. Co algorytm bierze z wybranego koloru

Kolor w przestrzeni HCT, o której mówił [moduł 2.1](01-anatomia.md#palety-tonalne), ma trzy składowe: odcień (hue), nasycenie (chroma) i ton (tone). Warianty palety korzystają z nich różnie, co widać w konstruktorach schematów w pakiecie `material_color_utilities`:

| Wariant | Paleta primary | Co z koloru użytkownika zostaje |
|---|---|---|
| `tonalSpot` (domyślny) | `TonalPalette.of(sourceColorHct.hue, 36.0)` (`scheme_tonal_spot.dart`) | tylko odcień |
| `vibrant` | `TonalPalette.of(sourceColorHct.hue, 200.0)` (`scheme_vibrant.dart`) | tylko odcień |
| `fidelity` | `TonalPalette.of(sourceColorHct.hue, sourceColorHct.chroma)` (`scheme_fidelity.dart`) | odcień, nasycenie, a ton trafia do `primaryContainer` |

W `tonalSpot` nasycenie palety primary jest zawsze 36, a tony ról ustala algorytm. Jasność i nasycenie wybranego koloru nie mają więc znaczenia. Użytkownik, który zamieni niebieski `#3F6FB5` na jasnoniebieski, zobaczy prawie tę samą aplikację (ćwiczenie 1).

Gorzej z kolorami bez barwy. Szarość, biel i czerń mają w HCT nasycenie bliskie zera, ale odcień i tak mają, bo to tylko kąt wyliczony z bardzo małych liczb. Szary `#757575` ma odcień 209°, czyli morski. `tonalSpot` weźmie ten odcień i doda mu nasycenie 36:

| Kolor | Odcień | Nasycenie | `primary` w `tonalSpot` | w `vibrant` | w `fidelity` |
|---|---|---|---|---|---|
| `#757575` (szary) | 209° | 1,8 | `#006874` (morski) | `#006874` | `#5C5C5D` (szary) |

> **Pułapka:** użytkownik wybiera szary akcent, a dostaje morską aplikację. To nie błąd Fluttera, tylko zasada wariantów `tonalSpot` i `vibrant`: z koloru biorą sam odcień. Szarą paletę daje `fidelity` (zachowuje nasycenie) albo `monochrome`.

Ekran tego modułu nie zmienia wariantu za plecami użytkownika, tylko ostrzega. Kolor uznaje za „prawie bez barwy”, gdy nasycenie HCT jest mniejsze niż 8. Próg jest umowny: wszystkie kolory palety ekranu poza szarym mają nasycenie powyżej 40, a szarości i biel poniżej 3.

## 2. Kolor akcentu systemu

macOS pozwala wybrać kolor akcentu w ustawieniach systemu, a środowiska Linuksa coraz częściej też. Aplikacja, która go przejmuje, wygląda „jak u siebie”. Czy Flutter go podaje? To zależy od platformy, a odpowiedź jest w źródłach embedderów.

- **macOS:** embedder wysyła frameworkowi ustawienia w `onSettingsChanged` (`shell/platform/darwin/macos/framework/Source/FlutterEngine.mm`), a wiadomość ma trzy pola: `platformBrightness`, `textScaleFactor` i `alwaysUse24HourFormat`. Koloru akcentu w niej nie ma i nie ma go nigdzie indziej w kodzie embeddera macOS.
- **Linux:** embedder czyta sześć ustawień (`kAllSettings` w `shell/platform/linux/fl_settings_portal.cc`): `clock-format`, `color-scheme`, `enable-animations`, `gtk-theme`, `high-contrast` i `text-scaling-factor`. Koloru akcentu wśród nich nie ma.
- **Web:** `dart:ui` ma klasę `SystemColor` z paletami `SystemColor.light` i `SystemColor.dark`, a w nich m.in. `accentColor`. Dokumentacja klasy zastrzega: „As of the current release, system colors are supported on web only”. Na innych platformach `SystemColor.platformProvidesSystemColors` zwraca `false`, a odczyt koloru rzuca `UnsupportedError`.

Na webie silnik wstawia na chwilę do strony element z tłem w kolorze systemowym CSS (`AccentColor`, `Canvas`, `ButtonFace` i inne) i odczytuje, co policzyła przeglądarka (`system_color_palette_detector.dart` w silniku webowym). Robi to raz, przy pierwszym odczycie palety, bo `SystemColor.light` to pole statyczne. Dwie konsekwencje:

- kolor nie zmieni się w trakcie działania aplikacji, nawet jeśli użytkownik zmieni go w systemie; zobaczy zmianę po odświeżeniu strony,
- wartość pochodzi od przeglądarki, a nie wprost z systemu. Zrzuty w tej części pochodzą z headless Chrome (Chrome bez interfejsu), który podaje `#0075FF` w obu paletach, jasnej i ciemnej. To wartość, którą wybrała przeglądarka, a nie kolor z ustawień systemu.

> **Na desktopie:** kolor akcentu systemu na macOS i Linuksie jest dla aplikacji Fluttera niedostępny bez własnej wtyczki z kodem natywnym. Ekran tego modułu pokazuje wtedy informację zamiast przełącznika, zamiast udawać, że coś przejął.

`ThemeData` ma jeszcze parametr `useSystemColors`. Według dokumentacji w `theme_data.dart` przy `true` kolory systemowe zastępują część motywu: `secondary` i `onSecondary` dostają `AccentColor` i `AccentColorText`, `surface` i `onSurface` kolory `Canvas` i `CanvasText`, a przyciski kolory `ButtonFace`, `ButtonText` i `ButtonBorder`. To narzędzie dla trybu wysokiego kontrastu z wymuszonymi kolorami (dokumentacja `SystemColor` wspomina tryb wysokiego kontrastu Windows), a nie dla akcentu: nie przelicza palety, tylko podmienia pojedyncze role przez `copyWith`, z wadami opisanymi w [module 2.1](01-anatomia.md#pułapka-copywithcolorscheme-). Poza webem nic nie robi. Ten moduł używa koloru akcentu inaczej: jako koloru źródłowego dla `fromSeed`.

## 3. Wybór w providerze

### Kolory i zapis koloru

Paleta ekranu i funkcja, która czyta kolor zapisany jako tekst `#RRGGBB`, to jedyne miejsca w tym module, w których kolor jest zapisany w kodzie. Dlatego trafiają do osobnego pliku, który test z [modułu 2.2](02-tokeny.md#7-test-żadnych-kolorów-na-sztywno) zwalnia z zakazu, tak jak `motyw.dart` i `tokeny.dart`:

```diff
 import 'package:flutter_test/flutter_test.dart';
 
 /// Pliki, w których kolory się definiuje: tu wolno je zapisać.
-const definicje = {'lib/wspolne/motyw.dart', 'lib/wspolne/tokeny.dart'};
+const definicje = {
+  'lib/wspolne/motyw.dart',
+  'lib/wspolne/tokeny.dart',
+  'lib/m2_4/paleta.dart',
+};
 
 /// Kolor zapisany w kodzie: Colors.x, Color(0x…), Color.fromARGB(…).
 final kolorNaSztywno = RegExp(r'\bColors\.\w+|\bColor(\.from\w+)?\(');
```

Klucze mapy to nazwy kolorów, a nie same kolory. Posłużą jako wartości `select` w komunikacie ARB, z którego ekran weźmie nazwę koloru dla podpowiedzi i czytnika ekranu. Pierwszy kolor to `kolorZrodlowy` z `motyw.dart`, więc domyślny akcent jest w palecie. Utwórz `lib/m2_4/paleta.dart`:

```dart
// plik: lib/m2_4/paleta.dart
import 'package:material_ui/material_ui.dart';

import '../wspolne/motyw.dart';

/// Kolory akcentu do wyboru na ekranie. Klucze to wartości `select`
/// w komunikacie akcentKolor (nazwy kolorów dla czytników ekranu).
const paletaAkcentow = <String, Color>{
  'niebieski': kolorZrodlowy,
  'turkusowy': Color(0xFF00897B),
  'zielony': Color(0xFF43A047),
  'zolty': Color(0xFFFBC02D),
  'pomaranczowy': Color(0xFFF57C00),
  'czerwony': Color(0xFFD32F2F),
  'rozowy': Color(0xFFD81B60),
  'fioletowy': Color(0xFF7E57C2),
  'szary': Color(0xFF757575),
};

/// Kolor z zapisu #RRGGBB; null, gdy zapis jest niepoprawny.
Color? kolorZTekstu(String tekst) {
  final dopasowanie = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(tekst);
  if (dopasowanie == null) return null;
  return Color(0xFF000000 | int.parse(dopasowanie.group(1)!, radix: 16));
}
```

`Color(0xFF000000 | …)` dokłada pełne krycie, bo zapis `#RRGGBB` go nie ma. Zapis odwrotny, z koloru na tekst, już istnieje: to `szesnastkowo` z [modułu 2.1](01-anatomia.md#3-ekran-anatomii).

### Provider akcentu

Ustawienia palety to trzy wartości: kolor, wariant i poziom kontrastu. Trzymamy je w jednym rekordzie, bo zawsze są potrzebne razem:

```dart nocheck
typedef Akcent = ({
  Color? kolor,
  DynamicSchemeVariant wariant,
  double kontrast,
});
```

Kolor `null` oznacza „kolor akcentu systemu”. Tak jak język `null` w [module 1.4](../01-jezyki/04-przelaczanie.md#wybór-użytkownika) oznaczał „jak w systemie”, a zapis tej wartości to osobny tekst (`system`), odróżniony od braku zapisu.

Notifier jest taki jak `WybranyMotyw` z [modułu 2.3](03-animacja.md#provider): synchroniczny `build` czyta `SharedPreferencesWithCache` przez `preferencjeProvider` z modułu 1.4, a metody `ustaw…` najpierw zmieniają stan, potem zapisują. Nowe są dwie rzeczy:

- **Trzy klucze.** Każde ustawienie ma własny klucz, a zbiór `klucze` pozwala dopisać je wszystkie do `allowList` jednym wyrażeniem `...WybranyAkcent.klucze`.
- **Lista dozwolonych wartości.** Ekran oferuje trzy warianty i trzy poziomy kontrastu. `build` przyjmuje z zapisu tylko je, a każdą inną wartość (inny wariant z nowszej wersji, poziom 0,3 wpisany ręcznie, kolor w złym formacie) zamienia na wartość początkową. To ta sama zasada co w modułach 1.4 i 2.3, test `nieznane zapisy: wartości początkowe`.

```dart nocheck
    return (
      kolor: kolor == kolorSystemuZapis
          ? null
          : kolorZTekstu(kolor ?? '') ?? kolorZrodlowy,
      wariant: wariantyAkcentu.contains(wariant)
          ? wariant!
          : DynamicSchemeVariant.tonalSpot,
      kontrast: poziomyKontrastu.contains(kontrast) ? kontrast! : 0,
    );
```

Rekord nie ma `copyWith`, więc metody `ustaw…` budują nowy rekord z dwóch starych pól i jednego nowego.

Ten sam plik ma dwa małe providery. `kolorSystemu` to kolor akcentu systemu z sekcji 2 albo `null`. Bierze kolor z palety jasnej, bo kolor źródłowy jest jeden dla obu motywów. Jako provider ma jeszcze jedną zaletę: w testach można go podstawić i sprawdzić zachowanie ekranu „jak na webie”.

```dart nocheck
Color? kolorSystemu(Ref ref) {
  if (!SystemColor.platformProvidesSystemColors) return null;
  return SystemColor.light.accentColor.value;
}
```

`SystemColor` jest w `dart:ui`, a `material_ui` go nie eksportuje, stąd import `import 'dart:ui' show SystemColor;`. `zrodloAkcentu` rozstrzyga, jaki kolor trafi do algorytmu: wybrany, a przy wyborze „systemowy” kolor systemu, a gdy platforma go nie podaje, kolor projektu. Utwórz `lib/m2_4/wybrany_akcent.dart`:

<details><summary>Pełny plik: <code>lib/m2_4/wybrany_akcent.dart</code> (93 linie)</summary>

```dart
// plik: lib/m2_4/wybrany_akcent.dart
import 'dart:ui' show SystemColor;

import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_4/preferencje.dart';
import '../m2_1/anatomia.dart' show szesnastkowo;
import '../wspolne/motyw.dart';
import 'paleta.dart';

part 'wybrany_akcent.g.dart';

/// Ustawienia palety. Kolor null oznacza „kolor akcentu systemu”.
typedef Akcent = ({
  Color? kolor,
  DynamicSchemeVariant wariant,
  double kontrast,
});

/// Warianty i poziomy kontrastu, które użytkownik może wybrać.
const wariantyAkcentu = [
  DynamicSchemeVariant.tonalSpot,
  DynamicSchemeVariant.vibrant,
  DynamicSchemeVariant.fidelity,
];
const poziomyKontrastu = [0.0, 0.5, 1.0];

/// Zapisana wartość „kolor systemu”.
const kolorSystemuZapis = 'system';

/// Kolor, wariant i kontrast palety wybrane przez użytkownika.
@Riverpod(keepAlive: true)
class WybranyAkcent extends _$WybranyAkcent {
  static const kluczKoloru = 'akcent.kolor';
  static const kluczWariantu = 'akcent.wariant';
  static const kluczKontrastu = 'akcent.kontrast';
  static const klucze = {kluczKoloru, kluczWariantu, kluczKontrastu};

  @override
  Akcent build() {
    final zapis = ref.watch(preferencjeProvider);
    final kolor = zapis.getString(kluczKoloru);
    final wariant = DynamicSchemeVariant.values
        .asNameMap()[zapis.getString(kluczWariantu)];
    final kontrast = zapis.getDouble(kluczKontrastu);
    // Wartość, której ta wersja nie zna, daje wartość początkową.
    return (
      kolor: kolor == kolorSystemuZapis
          ? null
          : kolorZTekstu(kolor ?? '') ?? kolorZrodlowy,
      wariant: wariantyAkcentu.contains(wariant)
          ? wariant!
          : DynamicSchemeVariant.tonalSpot,
      kontrast: poziomyKontrastu.contains(kontrast) ? kontrast! : 0,
    );
  }

  Future<void> ustawKolor(Color? kolor) async {
    state = (kolor: kolor, wariant: state.wariant, kontrast: state.kontrast);
    await ref
        .read(preferencjeProvider)
        .setString(
          kluczKoloru,
          kolor == null ? kolorSystemuZapis : szesnastkowo(kolor),
        );
  }

  Future<void> ustawWariant(DynamicSchemeVariant wariant) async {
    state = (kolor: state.kolor, wariant: wariant, kontrast: state.kontrast);
    await ref.read(preferencjeProvider).setString(kluczWariantu, wariant.name);
  }

  Future<void> ustawKontrast(double kontrast) async {
    state = (kolor: state.kolor, wariant: state.wariant, kontrast: kontrast);
    await ref.read(preferencjeProvider).setDouble(kluczKontrastu, kontrast);
  }
}

/// Kolor akcentu systemu albo null, gdy platforma go nie udostępnia.
/// We Flutterze 3.50 udostępnia go tylko web (systemowy kolor CSS
/// AccentColor), odczytany raz, przy pierwszym użyciu.
@Riverpod(keepAlive: true)
Color? kolorSystemu(Ref ref) {
  if (!SystemColor.platformProvidesSystemColors) return null;
  return SystemColor.light.accentColor.value;
}

/// Kolor źródłowy palety: wybrany, systemowy albo kolor projektu.
@riverpod
Color zrodloAkcentu(Ref ref) =>
    ref.watch(wybranyAkcentProvider).kolor ??
    ref.watch(kolorSystemuProvider) ??
    kolorZrodlowy;
```

</details>

## 4. Motyw z akcentu

### `motyw()` z parametrami

Funkcja `motyw()` z `lib/wspolne/motyw.dart` dostaje trzy parametry nazwane z wartościami domyślnymi. Wszystkie wcześniejsze wywołania `motyw(Brightness.light)` dają ten sam motyw co dotąd:

```diff
 /// Kolor źródłowy: Material 3 wylicza z niego całą paletę barw.
 const kolorZrodlowy = Color(0xFF3F6FB5);
 
-/// Motyw jasny i ciemny z tego samego koloru źródłowego, z tokenami.
-ThemeData motyw(Brightness jasnosc) => ThemeData(
+/// Motyw jasny i ciemny z koloru źródłowego, z tokenami. Bez parametrów
+/// nazwanych: kolor źródłowy projektu, wariant tonalSpot, kontrast 0.
+ThemeData motyw(
+  Brightness jasnosc, {
+  Color zrodlo = kolorZrodlowy,
+  DynamicSchemeVariant wariant = DynamicSchemeVariant.tonalSpot,
+  double kontrast = 0,
+}) => ThemeData(
   colorScheme: ColorScheme.fromSeed(
-    seedColor: kolorZrodlowy,
+    seedColor: zrodlo,
     brightness: jasnosc,
+    dynamicSchemeVariant: wariant,
+    contrastLevel: kontrast,
   ),
   // Motyw komponentu też bierze wartość z tokenu.
   cardTheme: CardThemeData(
 …
     ),
   ),
   extensions: [
-    KoloryStatusow.zharmonizowane(zrodlo: kolorZrodlowy, jasnosc: jasnosc),
+    KoloryStatusow.zharmonizowane(
+      zrodlo: zrodlo,
+      jasnosc: jasnosc,
+      kontrast: kontrast,
+    ),
     Wymiary.standardowe,
   ],
 );
```

<details><summary>Pełny plik po zmianach: <code>lib/wspolne/motyw.dart</code> (36 linii)</summary>

```dart
// plik: lib/wspolne/motyw.dart
import 'package:material_ui/material_ui.dart';

import 'tokeny.dart';

/// Kolor źródłowy: Material 3 wylicza z niego całą paletę barw.
const kolorZrodlowy = Color(0xFF3F6FB5);

/// Motyw jasny i ciemny z koloru źródłowego, z tokenami. Bez parametrów
/// nazwanych: kolor źródłowy projektu, wariant tonalSpot, kontrast 0.
ThemeData motyw(
  Brightness jasnosc, {
  Color zrodlo = kolorZrodlowy,
  DynamicSchemeVariant wariant = DynamicSchemeVariant.tonalSpot,
  double kontrast = 0,
}) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: zrodlo,
    brightness: jasnosc,
    dynamicSchemeVariant: wariant,
    contrastLevel: kontrast,
  ),
  // Motyw komponentu też bierze wartość z tokenu.
  cardTheme: CardThemeData(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Wymiary.standardowe.promienDuzy),
    ),
  ),
  extensions: [
    KoloryStatusow.zharmonizowane(
      zrodlo: zrodlo,
      jasnosc: jasnosc,
      kontrast: kontrast,
    ),
    Wymiary.standardowe,
  ],
);
```

</details>

Kolor źródłowy trafia też do `KoloryStatusow.zharmonizowane`, więc po zmianie akcentu statusy przesuną odcień w stronę nowego koloru, jak zapowiadał [moduł 2.2](02-tokeny.md#role-z-palety-tonalnej). Brakowało jednego: poziomu kontrastu. Użytkownik, który wybrał wysoki kontrast, powinien go dostać także w znacznikach statusów, a nie tylko w przyciskach. `kolorStatusu` i `zharmonizowane` dostają więc parametr `kontrast` i przekazują go do `fromSeed`:

```diff
     Color(Blend.harmonize(baza.toARGB32(), zrodlo.toARGB32()));
 
 /// Role statusu z jego własnej palety tonalnej, tym samym algorytmem,
-/// którym fromSeed liczy primary i primaryContainer.
-KolorStatusu kolorStatusu(Color baza, Color zrodlo, Brightness jasnosc) {
+/// którym fromSeed liczy primary i primaryContainer, z tym samym
+/// poziomem kontrastu co paleta aplikacji.
+KolorStatusu kolorStatusu(
+  Color baza,
+  Color zrodlo,
+  Brightness jasnosc, {
+  double kontrast = 0,
+}) {
   final paleta = ColorScheme.fromSeed(
     seedColor: zharmonizuj(baza, zrodlo),
     brightness: jasnosc,
+    contrastLevel: kontrast,
   );
   return (
     kolor: paleta.primary,
 …
     required this.informacja,
   });
 
-  /// Statusy dopasowane do koloru źródłowego motywu i jego jasności.
+  /// Statusy dopasowane do koloru źródłowego motywu, jego jasności
+  /// i poziomu kontrastu.
   factory KoloryStatusow.zharmonizowane({
     required Color zrodlo,
     required Brightness jasnosc,
+    double kontrast = 0,
   }) => KoloryStatusow(
-    sukces: kolorStatusu(bazaSukcesu, zrodlo, jasnosc),
-    ostrzezenie: kolorStatusu(bazaOstrzezenia, zrodlo, jasnosc),
-    informacja: kolorStatusu(bazaInformacji, zrodlo, jasnosc),
+    sukces: kolorStatusu(bazaSukcesu, zrodlo, jasnosc, kontrast: kontrast),
+    ostrzezenie: kolorStatusu(
+      bazaOstrzezenia,
+      zrodlo,
+      jasnosc,
+      kontrast: kontrast,
+    ),
+    informacja: kolorStatusu(
+      bazaInformacji,
+      zrodlo,
+      jasnosc,
+      kontrast: kontrast,
+    ),
   );
 
   final KolorStatusu sukces;
```

Wariant palety do statusów celowo nie trafia. Statusy mają znaczenie („gotowe”, „zagrożone”) i powinny wyglądać tak samo, czy użytkownik wybrał paletę stonowaną, czy żywą. W `fidelity` z szarym akcentem cała aplikacja byłaby szara, a zieleń „gotowe” zostaje zielenią.

<details><summary>Pełny plik po zmianach: <code>lib/wspolne/tokeny.dart</code> (197 linii)</summary>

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
/// którym fromSeed liczy primary i primaryContainer, z tym samym
/// poziomem kontrastu co paleta aplikacji.
KolorStatusu kolorStatusu(
  Color baza,
  Color zrodlo,
  Brightness jasnosc, {
  double kontrast = 0,
}) {
  final paleta = ColorScheme.fromSeed(
    seedColor: zharmonizuj(baza, zrodlo),
    brightness: jasnosc,
    contrastLevel: kontrast,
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

  /// Statusy dopasowane do koloru źródłowego motywu, jego jasności
  /// i poziomu kontrastu.
  factory KoloryStatusow.zharmonizowane({
    required Color zrodlo,
    required Brightness jasnosc,
    double kontrast = 0,
  }) => KoloryStatusow(
    sukces: kolorStatusu(bazaSukcesu, zrodlo, jasnosc, kontrast: kontrast),
    ostrzezenie: kolorStatusu(
      bazaOstrzezenia,
      zrodlo,
      jasnosc,
      kontrast: kontrast,
    ),
    informacja: kolorStatusu(
      bazaInformacji,
      zrodlo,
      jasnosc,
      kontrast: kontrast,
    ),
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

### Motywy w providerze, rama z providera

W [module 2.3](03-animacja.md#przejście-którego-nie-było) rama budowała motywy w `build`, a sekcja o wydajności zapowiedziała, że przy częstych przebudowach warto liczyć je w providerze. Teraz jest ku temu dodatkowy powód: `motyw()` liczy cztery palety (aplikacji i trzech statusów) dla każdej jasności, a rama przebudowuje się po zmianie języka czy trybu, które akcentu nie zmieniają. Provider `motywyAkcentu` liczy oba motywy raz i oddaje je jako rekord. Riverpod przechowuje wynik, dopóki nie zmieni się nic, co provider obserwuje: dwa odczyty dają ten sam obiekt, a zmiana koloru nowy.

```dart nocheck
Motywy motywyAkcentu(Ref ref) {
  final zrodlo = ref.watch(zrodloAkcentuProvider);
  final akcent = ref.watch(wybranyAkcentProvider);
  ThemeData dla(Brightness jasnosc) => motyw(
    jasnosc,
    zrodlo: zrodlo,
    wariant: akcent.wariant,
    kontrast: akcent.kontrast,
  );
  return (jasny: dla(Brightness.light), ciemny: dla(Brightness.dark));
}
```

Rama `AplikacjaAkcentu` różni się od `AplikacjaMotywu` z modułu 2.3 tylko źródłem motywów. Ma też opcjonalny parametr `motywy`: dowolny provider, który daje parę motywów. [Moduł 2.5](05-skorki.md) poda w nim motywy ze skórki i nie będzie potrzebował nowej ramy. Utwórz `lib/m2_4/aplikacja_akcentu.dart`:

<details><summary>Pełny plik: <code>lib/m2_4/aplikacja_akcentu.dart</code> (62 linie)</summary>

```dart
// plik: lib/m2_4/aplikacja_akcentu.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/app_localizations.dart';
import '../m1_4/jezyk.dart';
import '../m2_3/aplikacja_motywu.dart' show czasPrzejscia;
import '../m2_3/tryb_motywu.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/pseudo.dart';
import '../wspolne/wybor_jezyka.dart';
import 'wybrany_akcent.dart';

part 'aplikacja_akcentu.g.dart';

/// Para motywów dla MaterialApp.
typedef Motywy = ({ThemeData jasny, ThemeData ciemny});

/// Motywy z wybranego akcentu. Liczone raz na zmianę ustawień,
/// a nie przy każdej przebudowie ramy.
@riverpod
Motywy motywyAkcentu(Ref ref) {
  final zrodlo = ref.watch(zrodloAkcentuProvider);
  final akcent = ref.watch(wybranyAkcentProvider);
  ThemeData dla(Brightness jasnosc) => motyw(
    jasnosc,
    zrodlo: zrodlo,
    wariant: akcent.wariant,
    kontrast: akcent.kontrast,
  );
  return (jasny: dla(Brightness.light), ciemny: dla(Brightness.dark));
}

/// Rama przykładów: język, tryb i motywy z providerów.
class AplikacjaAkcentu extends ConsumerWidget {
  const AplikacjaAkcentu({super.key, required this.ekran, this.motywy});

  final Widget ekran;

  /// Skąd wziąć motywy; domyślnie z akcentu (moduł 2.5 podaje skórkę).
  final ProviderListenable<Motywy>? motywy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wybrane = ref.watch(motywy ?? motywyAkcentuProvider);
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.tytulAplikacji,
      theme: wybrane.jasny,
      darkTheme: wybrane.ciemny,
      themeMode: ref.watch(wybranyMotywProvider),
      themeAnimationDuration: czasPrzejscia,
      themeAnimationCurve: Curves.easeInOut,
      localizationsDelegates: delegatyTekstow,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: ref.watch(jezykAplikacjiProvider),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
      home: ekran,
    );
  }
}
```

</details>

Uruchom generator (`dart run build_runner build`). Zmiana akcentu to dla `MaterialApp` zwykła zmiana motywu, więc kolory przenikają się przez 400 ms z krzywą `easeInOut`, a tokeny razem z nimi, dzięki `lerp` z modułu 2.2. Nic do tego nie trzeba dopisywać.

## 5. Kontrast: kiedy ostrzec

`fromSeed` pilnuje kontrastu par ról krzywymi z [modułu 2.1](01-anatomia.md#krzywe-kontrastu), więc dowolny kolor daje zwykle czytelną paletę. „Zwykle”, bo krzywa to cel, a nie gwarancja. Ekran może to sprawdzić tym samym wzorem WCAG, którego używały testy modułów 2.1 i 2.2. Funkcja `kontrast` przechodzi z testu do kodu aplikacji, a obok niej trafiają:

- **`paryTekstu`**: pięć par ról, w których pierwsza rola jest tekstem na drugiej. Para `primary / surface` to tekst w kolorze `primary` na tle ekranu: napis `TextButton`, link, ikona.
- **`slabeKontrasty`**: pary poniżej 4,5:1, czyli progu WCAG 2 dla zwykłego tekstu (poziom AA), od najsłabszej.
- **`bezBarwy`**: kolor z nasyceniem HCT poniżej 8 (sekcja 1).

Warunek w `if` kolekcji używa wzorca `case final k when k < progKontrastu`: wylicza kontrast raz, wiąże go ze zmienną i od razu sprawdza. Utwórz `lib/m2_4/kontrast.dart`:

```dart
// plik: lib/m2_4/kontrast.dart
import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';

/// Współczynnik kontrastu WCAG dwóch kolorów (1–21).
double kontrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
}

/// Minimalny kontrast zwykłego tekstu według WCAG 2 (poziom AA).
const progKontrastu = 4.5;

/// Para ról „treść na tle”. Nazwa to nazwy ról z API.
typedef ParaRol = ({String nazwa, Color tresc, Color tlo});

/// Pary palety, w których rola pierwsza jest tekstem na drugiej.
List<ParaRol> paryTekstu(ColorScheme s) => [
  (nazwa: 'onPrimary / primary', tresc: s.onPrimary, tlo: s.primary),
  (
    nazwa: 'onPrimaryContainer / primaryContainer',
    tresc: s.onPrimaryContainer,
    tlo: s.primaryContainer,
  ),
  (
    nazwa: 'onSecondaryContainer / secondaryContainer',
    tresc: s.onSecondaryContainer,
    tlo: s.secondaryContainer,
  ),
  (nazwa: 'primary / surface', tresc: s.primary, tlo: s.surface),
  (nazwa: 'onSurface / surface', tresc: s.onSurface, tlo: s.surface),
];

/// Pary poniżej progu WCAG AA z ich kontrastem, od najsłabszej.
List<(ParaRol, double)> slabeKontrasty(ColorScheme s) {
  final slabe = [
    for (final para in paryTekstu(s))
      if (kontrast(para.tresc, para.tlo) case final k when k < progKontrastu)
        (para, k),
  ];
  return slabe..sort((a, b) => a.$2.compareTo(b.$2));
}

/// Kolor prawie bez barwy (szarość, biel, czerń): jego odcień nic
/// nie znaczy, a tonalSpot i vibrant wezmą z niego tylko odcień.
bool bezBarwy(Color kolor) => Hct.fromInt(kolor.toARGB32()).chroma < 8;
```

Jak często paleta z `fromSeed` spada poniżej progu? Dla 9 kolorów palety × 3 warianty × 3 poziomy kontrastu × 2 jasności nie ma żadnej słabej pary. Problem pojawia się przy kolorach własnych, bardzo jasnych i nasyconych, w wariancie `fidelity`. Przykład z miętowym `#33FFDD`:

| Wariant | Motyw | Kontrast | Najsłabsza para |
|---|---|---|---|
| `fidelity` | ciemny | 0 | `onPrimaryContainer / primaryContainer`: 4,47 |
| `fidelity` | ciemny | 0,5 | brak słabych par |
| `fidelity` | jasny | 0 | brak słabych par |
| `tonalSpot` | ciemny | 0 | brak słabych par |

`fidelity` kładzie kolor użytkownika prawie bez zmian do `primaryContainer` (`#30FDDC`), a ten jest tak jasny, że nawet najciemniejszy ton z palety primary osiąga z nim tylko 4,47. To mało (próg to 4,5), ale ekran powinien to powiedzieć, a nie ukryć: przy kontraście średnim problem znika.

> **Pułapka:** nie licz kontrastu względem koloru, który wybrał użytkownik, tylko względem ról palety, które trafią na ekran. W `tonalSpot` kolor `#33FFDD` w ogóle się nie pojawia (`primaryContainer` to `#005144` w ciemnym motywie), więc ostrzeżenie „jasny kolor, słaby kontrast z białym tekstem” byłoby fałszywe. `slabeKontrasty` dostaje gotowy `ColorScheme`.

## 6. Ekran akcentu

### Własny kolor bez pakietów

Wybór dowolnego koloru wymaga okna z suwakami. Pakiety z gotowymi próbnikami istnieją, ale do akcentu wystarczy prosty wybór w HSV (odcień, nasycenie, jasność), bo i tak liczy się głównie odcień. Flutter ma do tego klasę `HSVColor` (`painting/colors.dart`) z metodami `withHue`, `withSaturation`, `withValue` i `toColor`. Okno trzyma kolor w stanie widgetu (to stan lokalny, `setState` wystarcza), a po zatwierdzeniu zwraca go przez `Navigator.pop`.

Napisów przycisków okna nie ma w ARB. „Anuluj” i „OK” to teksty Materiala, dostępne w każdym języku z `GlobalMaterialLocalizations`: `MaterialLocalizations.of(context).cancelButtonLabel` i `okButtonLabel`. Próbka w oknie pokazuje dokładnie wybrany kolor, a nie żadną rolę palety, więc jej `color: kolor` to jedno z niewielu miejsc, w których kolor nie pochodzi z motywu. Wolno, bo to dane wpisane przez użytkownika, a nie kolor zapisany w kodzie. Utwórz `lib/m2_4/wlasny_kolor.dart`:

<details><summary>Pełny plik: <code>lib/m2_4/wlasny_kolor.dart</code> (79 linii)</summary>

```dart
// plik: lib/m2_4/wlasny_kolor.dart
import 'package:material_ui/material_ui.dart';

import '../m2_1/anatomia.dart' show szesnastkowo;
import '../wspolne/aplikacja.dart';
import '../wspolne/tokeny.dart';

/// Okno wyboru własnego koloru: odcień, nasycenie i jasność (HSV).
/// Zwraca wybrany kolor albo null po anulowaniu.
Future<Color?> wybierzWlasnyKolor(BuildContext context, Color poczatkowy) =>
    showDialog<Color>(
      context: context,
      builder: (context) => _WlasnyKolor(HSVColor.fromColor(poczatkowy)),
    );

class _WlasnyKolor extends StatefulWidget {
  const _WlasnyKolor(this.poczatkowy);

  final HSVColor poczatkowy;

  @override
  State<_WlasnyKolor> createState() => _WlasnyKolorState();
}

class _WlasnyKolorState extends State<_WlasnyKolor> {
  late var _hsv = widget.poczatkowy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final teksty = MaterialLocalizations.of(context);
    final wymiary = context.wymiary;
    final kolor = _hsv.toColor();
    return AlertDialog(
      title: Text(l10n.akcentDialogTytul),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Próbka pokazuje dokładnie wybrany kolor, a nie rolę palety.
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: kolor,
              borderRadius: BorderRadius.circular(wymiary.promienMaly),
            ),
          ),
          SizedBox(height: wymiary.odstepSredni),
          Text(szesnastkowo(kolor), textAlign: TextAlign.center),
          Text(l10n.akcentOdcien),
          Slider(
            value: _hsv.hue,
            max: 360,
            onChanged: (v) => setState(() => _hsv = _hsv.withHue(v)),
          ),
          Text(l10n.akcentNasycenie),
          Slider(
            value: _hsv.saturation,
            onChanged: (v) => setState(() => _hsv = _hsv.withSaturation(v)),
          ),
          Text(l10n.akcentJasnosc),
          Slider(
            value: _hsv.value,
            onChanged: (v) => setState(() => _hsv = _hsv.withValue(v)),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(teksty.cancelButtonLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, kolor),
          child: Text(teksty.okButtonLabel),
        ),
      ],
    );
  }
}
```

</details>

### Ekran

Ekran składa się z pięciu części:

1. **Próbki palety** w `Wrap`, jako widgety `Probka`: koło z kolorem, a wokół obwódka `onSurface` (wybrana) albo `outlineVariant`. Zaznaczenia nie da się pokazać znakiem na próbce, bo jego kolor musiałby kontrastować z dowolnym kolorem użytkownika, a motyw takiej roli nie ma; obwódka leży na tle ekranu, z którym `onSurface` kontrastuje zawsze. `Tooltip` z nazwą koloru (`akcentKolor`) jest też etykietą dla czytnika ekranu. Kolor spoza palety dostaje własną próbkę z podpowiedzią „Własny kolor #RRGGBB”. Obok jest przycisk otwierający okno z suwakami.
2. **Kolor systemu.** Gdy `kolorSystemuProvider` ma wartość, `SwitchListTile` z jego wartością szesnastkową. Wyłączenie przełącznika zapisuje ten sam kolor jako wybrany, więc wygląd się nie zmienia. Gdy nie ma, zdanie z wyjaśnieniem.
3. **Wariant i kontrast** jako dwa `SegmentedButton`. Nazwy wariantów są tu przetłumaczone („Stonowany”, „Żywy”, „Wierny”), inaczej niż na ekranie z modułu 2.1. Tamten ekran był narzędziem programisty, a ten jest ustawieniem dla użytkownika, który nazw z API nie zna.
4. **Ostrzeżenia**, widget `Ostrzezenia`: kolor bez barwy (poza wariantem `fidelity`) i każda słaba para w jasnym albo ciemnym motywie. Sprawdza oba motywy, bo wybór dotyczy obu. Ramka ma kolory tokenu `ostrzezenie` z modułu 2.2, więc sama też przelicza się po zmianie akcentu.
5. **Podgląd**: trzy przyciski i karty projektów (`KartaProjektu` z modułu 2.2).

Nazwę poziomu kontrastu dla komunikatu `select` daje funkcja `nazwaKontrastu`: wyrażenie `switch` po wartościach `double` (0,5 to `sredni`, 1 to `wysoki`, reszta `standardowy`). Ostrzeżenia zbiera jedna lista z `if` i zagnieżdżonymi `for`. Komunikat o kontraście dostaje nazwę motywu, nazwy ról (z API, bez tłumaczenia), wynik i próg:

```dart nocheck
    final komunikaty = [
      if (akcent.wariant != DynamicSchemeVariant.fidelity &&
          bezBarwy(ref.watch(zrodloAkcentuProvider)))
        l10n.akcentBezBarwy,
      for (final (nazwa, motyw) in [
        ('jasny', motywy.jasny),
        ('ciemny', motywy.ciemny),
      ])
        for (final (para, wartosc) in slabeKontrasty(motyw.colorScheme))
          l10n.akcentSlabyKontrast(nazwa, para.nazwa, wartosc, progKontrastu),
    ];
```

`main` dopisuje trzy nowe klucze do `allowList`, rozwijając zbiór `WybranyAkcent.klucze`. Utwórz `lib/m2_4/akcent.dart`:

<details><summary>Pełny plik: <code>lib/m2_4/akcent.dart</code> (259 linii)</summary>

```dart
// plik: lib/m2_4/akcent.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m1_4/jezyk.dart';
import '../m1_4/preferencje.dart';
import '../m2_1/anatomia.dart' show szesnastkowo;
import '../m2_2/statusy.dart';
import '../m2_3/tryb_motywu.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/tokeny.dart';
import 'aplikacja_akcentu.dart';
import 'kontrast.dart';
import 'paleta.dart';
import 'wlasny_kolor.dart';
import 'wybrany_akcent.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {
        WybranyJezyk.klucz,
        WybranyMotyw.klucz,
        ...WybranyAkcent.klucze,
      },
    ),
  );
  runApp(
    ProviderScope(
      overrides: [preferencjeProvider.overrideWithValue(preferencje)],
      child: const AplikacjaAkcentu(ekran: EkranAkcentu()),
    ),
  );
}

/// Nazwa poziomu kontrastu: wartość `select` w komunikacie ARB.
String nazwaKontrastu(double poziom) => switch (poziom) {
  0.5 => 'sredni',
  1.0 => 'wysoki',
  _ => 'standardowy',
};

/// Wybór koloru akcentu, wariantu i kontrastu z podglądem.
class EkranAkcentu extends ConsumerWidget {
  const EkranAkcentu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final wymiary = context.wymiary;
    final tekst = Theme.of(context).textTheme;
    final akcent = ref.watch(wybranyAkcentProvider);
    final systemowy = ref.watch(kolorSystemuProvider);
    WybranyAkcent ustawienia() => ref.read(wybranyAkcentProvider.notifier);
    // Kolor spoza palety dostaje własną próbkę.
    final wlasny = paletaAkcentow.containsValue(akcent.kolor)
        ? null
        : akcent.kolor;
    final odstep = SizedBox(height: wymiary.odstepDuzy);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.akcentTytul)),
      body: ListView(
        padding: EdgeInsets.all(wymiary.odstepDuzy),
        children: [
          Text(l10n.akcentKolory, style: tekst.titleMedium),
          SizedBox(height: wymiary.odstepSredni),
          Wrap(
            spacing: wymiary.odstepSredni,
            runSpacing: wymiary.odstepSredni,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final MapEntry(key: nazwa, value: kolor)
                  in paletaAkcentow.entries)
                Probka(
                  kolor: kolor,
                  opis: l10n.akcentKolor(nazwa),
                  wybrana: akcent.kolor == kolor,
                  onTap: () => ustawienia().ustawKolor(kolor),
                ),
              if (wlasny != null)
                Probka(
                  kolor: wlasny,
                  opis: l10n.akcentWlasnyKolor(szesnastkowo(wlasny)),
                  wybrana: true,
                ),
              OutlinedButton.icon(
                onPressed: () async {
                  final zrodlo = ref.read(zrodloAkcentuProvider);
                  final kolor = await wybierzWlasnyKolor(context, zrodlo);
                  if (kolor != null) await ustawienia().ustawKolor(kolor);
                },
                icon: const Icon(Icons.colorize),
                label: Text(l10n.akcentWlasny),
              ),
            ],
          ),
          if (systemowy != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.akcentSystem),
              subtitle: Text(szesnastkowo(systemowy)),
              value: akcent.kolor == null,
              // Wyłączenie zostawia ten sam kolor, już jako wybrany.
              onChanged: (z) => ustawienia().ustawKolor(z ? null : systemowy),
            )
          else ...[
            SizedBox(height: wymiary.odstepSredni),
            Text(l10n.akcentSystemBrak, style: tekst.bodySmall),
          ],
          odstep,
          Text(l10n.akcentWariant, style: tekst.titleMedium),
          SizedBox(height: wymiary.odstepSredni),
          SegmentedButton<DynamicSchemeVariant>(
            segments: [
              for (final wariant in wariantyAkcentu)
                ButtonSegment(
                  value: wariant,
                  label: Text(l10n.akcentNazwaWariantu(wariant.name)),
                ),
            ],
            selected: {akcent.wariant},
            onSelectionChanged: (w) => ustawienia().ustawWariant(w.single),
          ),
          odstep,
          Text(l10n.akcentKontrast, style: tekst.titleMedium),
          SizedBox(height: wymiary.odstepSredni),
          SegmentedButton<double>(
            segments: [
              for (final poziom in poziomyKontrastu)
                ButtonSegment(
                  value: poziom,
                  label: Text(l10n.akcentPoziom(nazwaKontrastu(poziom))),
                ),
            ],
            selected: {akcent.kontrast},
            onSelectionChanged: (k) => ustawienia().ustawKontrast(k.single),
          ),
          odstep,
          const Ostrzezenia(),
          Text(l10n.akcentPodglad, style: tekst.titleMedium),
          SizedBox(height: wymiary.odstepSredni),
          Wrap(
            spacing: wymiary.odstepSredni,
            runSpacing: wymiary.odstepSredni,
            children: [
              FilledButton(onPressed: () {}, child: Text(l10n.anatomiaZapisz)),
              FilledButton.tonal(
                onPressed: () {},
                child: Text(l10n.anatomiaSzkic),
              ),
              OutlinedButton(
                onPressed: () {},
                child: Text(l10n.anatomiaAnuluj),
              ),
            ],
          ),
          SizedBox(height: wymiary.odstepSredni),
          for (final projekt in projektyPrzykladowe) KartaProjektu(projekt),
        ],
      ),
    );
  }
}

/// Okrągła próbka koloru; wybrana ma grubszą obwódkę.
class Probka extends StatelessWidget {
  const Probka({
    super.key,
    required this.kolor,
    required this.opis,
    required this.wybrana,
    this.onTap,
  });

  final Color kolor;
  final String opis;
  final bool wybrana;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final schemat = Theme.of(context).colorScheme;
    return Tooltip(
      message: opis,
      child: Semantics(
        button: true,
        selected: wybrana,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: kolor,
              shape: BoxShape.circle,
              border: Border.all(
                color: wybrana ? schemat.onSurface : schemat.outlineVariant,
                width: wybrana ? 3 : 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ostrzeżenia o kolorze bez barwy i o słabym kontraście palety.
class Ostrzezenia extends ConsumerWidget {
  const Ostrzezenia({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final wymiary = context.wymiary;
    final kolory = context.statusy.ostrzezenie;
    final akcent = ref.watch(wybranyAkcentProvider);
    final motywy = ref.watch(motywyAkcentuProvider);
    final komunikaty = [
      if (akcent.wariant != DynamicSchemeVariant.fidelity &&
          bezBarwy(ref.watch(zrodloAkcentuProvider)))
        l10n.akcentBezBarwy,
      for (final (nazwa, motyw) in [
        ('jasny', motywy.jasny),
        ('ciemny', motywy.ciemny),
      ])
        for (final (para, wartosc) in slabeKontrasty(motyw.colorScheme))
          l10n.akcentSlabyKontrast(nazwa, para.nazwa, wartosc, progKontrastu),
    ];
    if (komunikaty.isEmpty) return const SizedBox.shrink();
    final styl = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: kolory.naKontenerze);
    return Container(
      margin: EdgeInsets.only(bottom: wymiary.odstepDuzy),
      padding: EdgeInsets.all(wymiary.odstepSredni),
      decoration: BoxDecoration(
        color: kolory.kontener,
        borderRadius: BorderRadius.circular(wymiary.promienMaly),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: wymiary.odstepSredni,
        children: [
          Icon(Icons.warning_amber, color: kolory.naKontenerze),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: wymiary.odstepMaly,
              children: [for (final k in komunikaty) Text(k, style: styl)],
            ),
          ),
        ],
      ),
    );
  }
}
```

</details>

### Teksty

Wynik kontrastu ma format `decimalPatternDigits` z parametrem `decimalDigits: 2`, czyli zawsze dwie cyfry po przecinku: „4,47” po polsku, „4.47” po angielsku. Próg ma zwykłe `decimalPattern`, które pomija zbędne zera: „4,5”. Trzy komunikaty to `select` z listą `x-wartosci` z [modułu 1.7](../01-jezyki/07-proces.md). Dopisz do `lib/l10n/app_pl.arb`:

```json
  "akcentTytul": "Kolor akcentu",
  "@akcentTytul": {"description": "Tytuł ekranu wyboru koloru akcentu (moduł 2.4)", "x-ekran": "EkranAkcentu, pasek aplikacji"},
  "akcentKolory": "Kolor",
  "@akcentKolory": {"description": "Nagłówek sekcji z próbkami kolorów", "x-ekran": "EkranAkcentu"},
  "akcentKolor": "{nazwa, select, niebieski{Niebieski} turkusowy{Turkusowy} zielony{Zielony} zolty{Żółty} pomaranczowy{Pomarańczowy} czerwony{Czerwony} rozowy{Różowy} fioletowy{Fioletowy} szary{Szary} other{Kolor}}",
  "@akcentKolor": {
    "description": "Nazwa koloru próbki: podpowiedź po najechaniu i etykieta dla czytnika ekranu",
    "x-ekran": "EkranAkcentu, próbki kolorów",
    "placeholders": {"nazwa": {"type": "String", "x-wartosci": ["niebieski", "turkusowy", "zielony", "zolty", "pomaranczowy", "czerwony", "rozowy", "fioletowy", "szary"]}}
  },
  "akcentWlasnyKolor": "Własny kolor {kod}",
  "@akcentWlasnyKolor": {
    "description": "Podpowiedź próbki z kolorem spoza palety; kod to zapis szesnastkowy",
    "x-ekran": "EkranAkcentu, próbki kolorów",
    "placeholders": {"kod": {"type": "String", "example": "#3F6FB5"}}
  },
  "akcentWlasny": "Własny…",
  "@akcentWlasny": {"description": "Przycisk otwierający okno wyboru własnego koloru", "x-ekran": "EkranAkcentu, próbki kolorów"},
  "akcentSystem": "Kolor akcentu systemu",
  "@akcentSystem": {"description": "Przełącznik: używaj koloru akcentu z systemu lub przeglądarki", "x-ekran": "EkranAkcentu"},
  "akcentSystemBrak": "Ta platforma nie udostępnia aplikacji koloru akcentu systemu.",
  "@akcentSystemBrak": {"description": "Informacja zamiast przełącznika, gdy system nie podaje koloru akcentu", "x-ekran": "EkranAkcentu"},
  "akcentWariant": "Wariant palety",
  "@akcentWariant": {"description": "Nagłówek wyboru wariantu algorytmu palety", "x-ekran": "EkranAkcentu"},
  "akcentNazwaWariantu": "{wariant, select, tonalSpot{Stonowany} vibrant{Żywy} fidelity{Wierny} other{Inny}}",
  "@akcentNazwaWariantu": {
    "description": "Krótka nazwa wariantu palety na przycisku segmentowym; Wierny = paleta wierna wybranemu kolorowi",
    "x-ekran": "EkranAkcentu, wariant",
    "placeholders": {"wariant": {"type": "String", "x-wartosci": ["tonalSpot", "vibrant", "fidelity"]}}
  },
  "akcentKontrast": "Kontrast",
  "@akcentKontrast": {"description": "Nagłówek wyboru poziomu kontrastu palety", "x-ekran": "EkranAkcentu"},
  "akcentPoziom": "{poziom, select, standardowy{Standardowy} sredni{Średni} wysoki{Wysoki} other{Inny}}",
  "@akcentPoziom": {
    "description": "Nazwa poziomu kontrastu na przycisku segmentowym",
    "x-ekran": "EkranAkcentu, kontrast",
    "placeholders": {"poziom": {"type": "String", "x-wartosci": ["standardowy", "sredni", "wysoki"]}}
  },
  "akcentBezBarwy": "Ten kolor jest prawie szary. Wybrany wariant weźmie z niego tylko odcień, więc paleta wyjdzie kolorowa. Dla szarej palety wybierz wariant „Wierny”.",
  "@akcentBezBarwy": {"description": "Ostrzeżenie, gdy wybrany kolor prawie nie ma barwy, a wariant palety go zabarwi", "x-ekran": "EkranAkcentu, ostrzeżenia"},
  "akcentSlabyKontrast": "Słaby kontrast w {motyw, select, jasny{jasnym} ciemny{ciemnym} other{tym}} motywie: {para} ma {wartosc}:1, zalecane co najmniej {prog}:1.",
  "@akcentSlabyKontrast": {
    "description": "Ostrzeżenie o parze ról palety z kontrastem poniżej progu WCAG; para to nazwy ról z API (nie tłumacz)",
    "x-ekran": "EkranAkcentu, ostrzeżenia",
    "placeholders": {
      "motyw": {"type": "String", "x-wartosci": ["jasny", "ciemny"]},
      "para": {"type": "String", "example": "onPrimary / primary"},
      "wartosc": {"type": "double", "format": "decimalPatternDigits", "optionalParameters": {"decimalDigits": 2}, "example": "4.47"},
      "prog": {"type": "double", "format": "decimalPattern", "example": "4.5"}
    }
  },
  "akcentPodglad": "Podgląd",
  "@akcentPodglad": {"description": "Nagłówek części ekranu z przyciskami i kartami w wybranej palecie", "x-ekran": "EkranAkcentu"},
  "akcentDialogTytul": "Własny kolor",
  "@akcentDialogTytul": {"description": "Tytuł okna wyboru własnego koloru", "x-ekran": "okno Własny kolor"},
  "akcentOdcien": "Odcień",
  "@akcentOdcien": {"description": "Etykieta suwaka odcienia (0–360°)", "x-ekran": "okno Własny kolor"},
  "akcentNasycenie": "Nasycenie",
  "@akcentNasycenie": {"description": "Etykieta suwaka nasycenia koloru", "x-ekran": "okno Własny kolor"},
  "akcentJasnosc": "Jasność",
  "@akcentJasnosc": {"description": "Etykieta suwaka jasności koloru", "x-ekran": "okno Własny kolor"}
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "akcentTytul": "Accent color",
  "akcentKolory": "Color",
  "akcentKolor": "{nazwa, select, niebieski{Blue} turkusowy{Teal} zielony{Green} zolty{Yellow} pomaranczowy{Orange} czerwony{Red} rozowy{Pink} fioletowy{Purple} szary{Gray} other{Color}}",
  "akcentWlasnyKolor": "Custom color {kod}",
  "akcentWlasny": "Custom…",
  "akcentSystem": "System accent color",
  "akcentSystemBrak": "This platform does not give apps the system accent color.",
  "akcentWariant": "Palette variant",
  "akcentNazwaWariantu": "{wariant, select, tonalSpot{Muted} vibrant{Vibrant} fidelity{Faithful} other{Other}}",
  "akcentKontrast": "Contrast",
  "akcentPoziom": "{poziom, select, standardowy{Standard} sredni{Medium} wysoki{High} other{Other}}",
  "akcentBezBarwy": "This color is almost gray. The selected variant only takes its hue, so the palette will come out colorful. For a gray palette, choose the “Faithful” variant.",
  "akcentSlabyKontrast": "Low contrast in the {motyw, select, jasny{light} ciemny{dark} other{current}} theme: {para} is {wartosc}:1, at least {prog}:1 is recommended.",
  "akcentPodglad": "Preview",
  "akcentDialogTytul": "Custom color",
  "akcentOdcien": "Hue",
  "akcentNasycenie": "Saturation",
  "akcentJasnosc": "Brightness"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "akcentTytul": "لون التمييز",
  "akcentKolory": "اللون",
  "akcentKolor": "{nazwa, select, niebieski{أزرق} turkusowy{فيروزي} zielony{أخضر} zolty{أصفر} pomaranczowy{برتقالي} czerwony{أحمر} rozowy{وردي} fioletowy{بنفسجي} szary{رمادي} other{لون}}",
  "akcentWlasnyKolor": "لون مخصص {kod}",
  "akcentWlasny": "مخصص…",
  "akcentSystem": "لون التمييز في النظام",
  "akcentSystemBrak": "لا يتيح هذا النظام للتطبيقات لون التمييز الخاص به.",
  "akcentWariant": "نوع لوحة الألوان",
  "akcentNazwaWariantu": "{wariant, select, tonalSpot{هادئ} vibrant{زاهٍ} fidelity{مطابق} other{آخر}}",
  "akcentKontrast": "التباين",
  "akcentPoziom": "{poziom, select, standardowy{عادي} sredni{متوسط} wysoki{عالٍ} other{آخر}}",
  "akcentBezBarwy": "هذا اللون رمادي تقريبًا. النوع المختار يأخذ منه درجة اللون فقط، لذلك ستخرج اللوحة ملوّنة. للحصول على لوحة رمادية اختر النوع «مطابق».",
  "akcentSlabyKontrast": "تباين ضعيف في السمة {motyw, select, jasny{الفاتحة} ciemny{الداكنة} other{الحالية}}: {para} نسبته {wartosc}:1، والموصى به {prog}:1 على الأقل.",
  "akcentPodglad": "معاينة",
  "akcentDialogTytul": "لون مخصص",
  "akcentOdcien": "درجة اللون",
  "akcentNasycenie": "التشبع",
  "akcentJasnosc": "السطوع"
```

Wygeneruj klasy i providery, potem uruchom przykład:

```console
$ flutter gen-l10n
$ dart run tool/generuj_pseudo.dart
$ dart run build_runner build
$ flutter run -d chrome -t lib/m2_4/akcent.dart --dart-define=JEZYK=pl
```

Wybierz zieloną próbkę:

![Ekran „Kolor akcentu” w jasnym motywie z zieloną paletą: rząd dziewięciu kolorowych kół z obwódką wokół zielonego i przycisk „Własny…”, przełącznik „Kolor akcentu systemu” z wartością #0075FF, wybrane segmenty „Stonowany” i „Standardowy”, podgląd z zielonym przyciskiem „Zapisz” i kartami projektów ze znacznikami Gotowe, W toku, Zagrożone, Zablokowane](img/m2_4_akcent.png)

Cała aplikacja, łącznie z tłem i segmentami, dostała zielonkawy odcień, a statusy przesunęły się w stronę zieleni: baza informacji („W toku”, odcień 250°) obraca się teraz o 15° w stronę odcienia zieleni (146°), a nie niebieskiego (262°). W przeglądarce widać przełącznik koloru systemu z wartością `#0075FF`, którą podaje headless Chrome (sekcja 2). Ten sam przykład uruchomiony na macOS pokaże w tym miejscu zdanie „Ta platforma nie udostępnia aplikacji koloru akcentu systemu.”.

Ten sam ekran po angielsku w ciemnym motywie, z własnym kolorem `#33FFDD` i wariantem „Faithful”:

![Ekran „Accent color” w ciemnym motywie: za próbką szarości dodatkowe miętowe koło z obwódką, wybrane segmenty „Faithful” i „Standard”, pod nimi żółtobrązowa ramka z ikoną ostrzeżenia i tekstem „Low contrast in the dark theme: onPrimaryContainer / primaryContainer is 4.47:1, at least 4.5:1 is recommended.”, niżej biały przycisk „Save”, ciemnozielony „Draft” i karty projektów](img/m2_4_akcent_en_ciemny.png)

Ostrzeżenie dotyczy ciemnego motywu i pary z sekcji 5. Przycisk „Save” jest biały. W ciemnej palecie `primaryContainer` ma być co najmniej o 10 tonów ciemniejszy od `primary` (`ToneDeltaPair` w definicji roli `primary`, `material_dynamic_colors.dart`). W `fidelity` kontener ma ton koloru użytkownika, prawie 90, więc dla `primary` zostaje ton 100, czyli biel. Kliknij „Medium”: ostrzeżenie znika.

### Testy

Kolor systemu w teście podstawia `kolorSystemuProvider.overrideWithValue`, więc zachowanie „jak na webie” sprawdzisz bez przeglądarki. Oprócz wyboru próbki przetestuj start z zapisanymi i nieznanymi wartościami oraz oba ostrzeżenia. Suwak w oknie test przesuwa przez wywołanie jego `onChanged`, bo przeciągnięcie do konkretnej wartości zależy od szerokości suwaka:

```dart nocheck
    tester.widget<Slider>(find.byType(Slider).first).onChanged!(120);
```

```console
$ flutter test -j 2 test/m2_4
…
00:01 +20: All tests passed!
```

## Ćwiczenia

### Ćwiczenie 1: Jaśniejszy niebieski (Przewidź wynik)

Użytkownikowi kolor projektu `#3F6FB5` wydaje się za ciemny. Wybiera w oknie własnego koloru jasnoniebieski `#A9C7FF`, przy wariancie „Stonowany”. Jak zmieni się `primary` w jasnym motywie? A gdyby wybrał wariant „Wierny”?

<details>
<summary>Odpowiedź</summary>

W wariancie „Stonowany” prawie nic się nie zmieni: `primary` to `#405F90` zamiast `#3F5F90`. Oba kolory mają odcień różniący się o mniej niż 1°, a `tonalSpot` bierze z koloru tylko odcień, nasycenie ustala na 36, a ton roli na 40 (sekcja 1). Aplikacja się nie rozjaśni. W wariancie „Wierny” kolor użytkownika trafi do `primaryContainer` (`#A9C7FF`), więc zobaczy go w kontenerach, np. w tle przycisku tonalnego czy wybranego segmentu. Jeśli użytkownik chce „jaśniejszej aplikacji”, właściwą odpowiedzią jest raczej tryb jasny i ciemny, a nie kolor akcentu.

</details>

### Ćwiczenie 2: Akcent na skróty (Znajdź błąd)

Ktoś zamiast przeliczać paletę podmienia tylko jedną rolę:

```dart nocheck
    final zly = ColorScheme.fromSeed(seedColor: kolorZrodlowy)
        .copyWith(primary: zolty);
```

gdzie `zolty` to żółty z palety (`#FBC02D`). Przycisk „Zapisz” jest żółty, jak chciał użytkownik. Co jest nie tak i co pokaże funkcja `slabeKontrasty`?

<details>
<summary>Odpowiedź</summary>

`copyWith` niczego nie przelicza (moduł 2.1). `onPrimary` zostaje białe, dobrane do niebieskiego `primary`, więc biały napis na żółtym przycisku ma kontrast 1,66:1, nieczytelny. `slabeKontrasty` zwraca dwie pary: `primary / surface` (żółty tekst przycisków tekstowych i ikon na jasnym tle) i `onPrimary / primary`. Reszta palety (`primaryContainer`, `secondary`, tła) zostaje niebieska, więc aplikacja ma żółte przyciski w niebieskiej oprawie. `ColorScheme.fromSeed(seedColor: zolty)` daje paletę bez słabych par.

</details>

### Ćwiczenie 3: Najniższy czytelny kontrast (Zadanie)

Zamiast samego ostrzeżenia ekran mógłby zaproponować poziom kontrastu, który usuwa problem. Napisz w `lib/m2_4/cwiczenie_kontrast.dart` funkcję `najnizszyCzytelnyKontrast(Color zrodlo, DynamicSchemeVariant wariant)`, która zwraca najniższy poziom z `poziomyKontrastu`, przy którym palety jasna i ciemna nie mają słabych par, albo `null`, gdy nie wystarcza żaden.

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: lib/m2_4/cwiczenie_kontrast.dart
import 'package:material_ui/material_ui.dart';

import 'kontrast.dart';
import 'wybrany_akcent.dart';

/// Najniższy poziom z [poziomyKontrastu], przy którym paleta z koloru
/// [zrodlo] w wariancie [wariant] nie ma słabych par w żadnym motywie.
/// Null, gdy nie wystarcza żaden.
double? najnizszyCzytelnyKontrast(Color zrodlo, DynamicSchemeVariant wariant) {
  for (final poziom in poziomyKontrastu) {
    final czytelny = Brightness.values.every(
      (jasnosc) => slabeKontrasty(
        ColorScheme.fromSeed(
          seedColor: zrodlo,
          brightness: jasnosc,
          dynamicSchemeVariant: wariant,
          contrastLevel: poziom,
        ),
      ).isEmpty,
    );
    if (czytelny) return poziom;
  }
  return null;
}
```

`Brightness.values.every` sprawdza obie jasności, a pętla po `poziomyKontrastu` idzie od najniższego, więc pierwszy czytelny poziom jest najniższy. Dla `#33FFDD` w wariancie `fidelity` funkcja zwraca 0,5, dla koloru projektu i dla `#33FFDD` w `tonalSpot` zwraca 0. Na ekranie możesz pokazać pod ostrzeżeniem przycisk „Ustaw kontrast: Średni”, który woła `ustawKontrast` z tym wynikiem.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Uwagi |
|---|---|---|
| `tonalSpot`, `vibrant` | paleta z odcienia koloru | nasycenie i jasność wybranego koloru bez znaczenia |
| `fidelity` | paleta z odcienia i nasycenia | kolor użytkownika w `primaryContainer` |
| kolor bez barwy | nasycenie HCT bliskie 0 | w `tonalSpot` daje kolor z przypadkowym odcieniem (szary → morski) |
| `SystemColor.platformProvidesSystemColors` | czy platforma podaje kolory systemowe | Flutter 3.50: tylko web |
| `SystemColor.light.accentColor.value` | kolor akcentu (CSS `AccentColor`) | odczytany raz; headless Chrome: `#0075FF` |
| macOS, Linux | koloru akcentu nie wysyłają | `FlutterEngine.mm`, `fl_settings_portal.cc` |
| `ThemeData(useSystemColors: true)` | podmienia role kolorami systemowymi | dla wysokiego kontrastu, nie dla akcentu |
| rekord `Akcent` | kolor, wariant, kontrast | kolor `null` = kolor systemu, zapis `system` |
| `...WybranyAkcent.klucze` | wszystkie klucze w `allowList` | jeden zbiór, mniej pomyłek |
| `motyw(j, zrodlo:, wariant:, kontrast:)` | motyw z akcentu | bez parametrów jak dotąd |
| `zharmonizowane(kontrast:)` | statusy z poziomem kontrastu | wariant palety do statusów nie trafia |
| provider `motywyAkcentu` | oba motywy liczone raz | rama obserwuje provider zamiast budować motywy |
| `slabeKontrasty(schemat)` | pary ról poniżej 4,5:1 | licz na gotowej palecie, nie na kolorze użytkownika |
| `HSVColor` | kolor jako odcień, nasycenie, jasność | `withHue`, `toColor` |
| `cancelButtonLabel`, `okButtonLabel` | teksty przycisków z Materiala | bez kluczy w ARB |
| `decimalPatternDigits` + `decimalDigits` | stała liczba miejsc po przecinku | „4,47” / „4.47” |

## Podsumowanie

1. Kolor wybrany przez użytkownika to kolor źródłowy dla `ColorScheme.fromSeed`. Warianty `tonalSpot` i `vibrant` biorą z niego tylko odcień, więc jasność koloru nie ma znaczenia, a szarość zamienia się w kolor. `fidelity` zachowuje też nasycenie i kładzie kolor do `primaryContainer`.
2. Kolor akcentu systemu dostaje we Flutterze 3.50 tylko aplikacja webowa, przez `SystemColor`, raz, i to w wersji, którą poda przeglądarka. Embeddery macOS i Linuksa go nie wysyłają, więc ekran o tym informuje.
3. Kolor, wariant i kontrast trzyma synchroniczny `Notifier` z trzema kluczami preferencji; wartości, których ta wersja nie oferuje, dają wartości początkowe.
4. Motywy liczy provider, raz na zmianę ustawień. Zmiana akcentu przenika się jak każda zmiana motywu, a statusy z modułu 2.2 przeliczają się razem z paletą, także z poziomem kontrastu.
5. `fromSeed` zwykle zapewnia czytelne pary ról, ale nie zawsze: kontrast mierz na gotowej palecie i ostrzegaj, gdy spada poniżej 4,5:1. Podmiana jednej roli przez `copyWith` psuje kontrast prawie zawsze.
6. Prosty wybór koloru to paleta próbek i suwaki `HSVColor`; teksty przycisków okna dają `MaterialLocalizations`.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.3 Animacja zmiany motywu](03-animacja.md) · **Następny moduł:** [2.5 Skórki z pliku](05-skorki.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
