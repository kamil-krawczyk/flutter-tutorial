---
id: "2.1"
title: "Anatomia motywu"
difficulty: "intermediate"
section: "02-motywy"
prerequisites:
  - "Języki i motywy w pigułce"
  - "Projekt jezyki_i_motywy"
---

# 2.1 Anatomia motywu

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Języki i motywy w pigułce](../00-start/01-w-pigulce.md), [Projekt jezyki_i_motywy](../00-start/02-projekt.md)
- **Cele nauki:**
  1. Rozumieć, jak `ColorScheme.fromSeed` buduje paletę: palety tonalne, tony ról i krzywe kontrastu
  2. Dobrać wariant algorytmu (`DynamicSchemeVariant`) i poziom kontrastu (`contrastLevel`) świadomie, a nie na oko
  3. Wiedzieć, skąd style tekstu biorą rozmiary i dlaczego `ThemeData.textTheme` ich nie ma
  4. Czytać domyślne style komponentów w źródłach `material_ui` i przewidzieć, która wartość wygra
  5. Pisać motywy komponentów z `WidgetStateProperty`, w tym dla wybranych stanów
  6. Używać lokalnego `Theme(data: …)` i unikać pułapki `copyWith(colorScheme: …)`

---

Motyw z jednego koloru źródłowego, role palety, style tekstu i motywy komponentów opisuje [moduł 2.1 części 1](../../01-podstawy/02-wyglad/01-motyw.md), a w [module 0.1](../00-start/01-w-pigulce.md#5-motyw-w-pigułce) masz mapę całości. Ten moduł zagląda pod spód. Zobaczysz, jak algorytm wylicza role z koloru źródłowego i co zmieniają jego warianty, skąd `Theme.of` bierze rozmiary tekstu, których nie ma w `ThemeData`, i jak przycisk wybiera kolor tła spośród trzech źródeł.

Przyda się to w chwili, gdy motyw przestaje robić to, czego oczekujesz: przycisk ma inny kolor, niż ustawiono, lokalny `Theme` gubi style, a tekst w komponencie ma nie ten rozmiar. Bez wiedzy, skąd wartość pochodzi, zostaje nadpisywanie kolejnych pól na oślep, aż wygląd zacznie się zgadzać.

Przykładem będzie ekran „Anatomia motywu”: wybierasz wariant palety i poziom kontrastu, a karta poniżej pokazuje role i komponenty w motywie zbudowanym z tych ustawień. Reszta ekranu zostaje przy motywie aplikacji.

## 1. Co jest w `ThemeData`

`ThemeData` ma kilkadziesiąt pól, ale dzielą się na kilka grup:

| Grupa | Pola | Moduł |
|---|---|---|
| paleta | `colorScheme` (45 ról), `brightness` z palety | ten (sekcja 2) |
| tekst | `textTheme`, `primaryTextTheme`, `typography` | ten (sekcja 4) |
| komponenty | `filledButtonTheme`, `cardTheme`, `appBarTheme`, `inputDecorationTheme` i dziesiątki innych | ten (sekcja 5) |
| własne wartości | `extensions` | [2.2](02-tokeny.md) |
| gęstość i platforma | `visualDensity`, `materialTapTargetSize`, `platform` | [2.6](06-dostepnosc.md) |

Konstruktor `ThemeData(colorScheme: …)` uzupełnia resztę na podstawie palety. Motywy komponentów zostawia przy tym puste (`null`): komponent, który nie znajdzie motywu, użyje własnych wartości domyślnych, wyliczonych z palety w chwili budowania. To ważne dla sekcji 5.

## 2. `ColorScheme` od środka

### Palety tonalne

`ColorScheme.fromSeed` nie miesza kolorów w RGB. Kolor źródłowy zamienia na przestrzeń HCT (odcień, nasycenie, ton), w której ton odpowiada postrzeganej jasności: kolory o tym samym tonie wyglądają na równie jasne, niezależnie od odcienia. Z koloru źródłowego powstaje pięć palet tonalnych, każda o stałym odcieniu i nasyceniu, z tonami od 0 (czerń) do 100 (biel). Dla domyślnego wariantu `tonalSpot` są to (`scheme_tonal_spot.dart` w pakiecie `material_color_utilities`):

| Paleta | Odcień | Nasycenie | Role |
|---|---|---|---|
| primary | odcień źródła | 36 | `primary`, `primaryContainer`, `primaryFixed`, … |
| secondary | odcień źródła | 16 | `secondary`, `secondaryContainer`, … |
| tertiary | odcień źródła + 60° | 24 | `tertiary`, `tertiaryContainer`, … |
| neutral | odcień źródła | 6 | `surface`, `onSurface`, `surfaceContainer…`, `inverseSurface` |
| neutral variant | odcień źródła | 8 | `onSurfaceVariant`, `outline`, `outlineVariant` |

Każda rola to „paleta + ton”. `primary` ma ton 40 w jasnej palecie i 80 w ciemnej, `onPrimary` 100 i 20 (`material_dynamic_colors.dart`). Stąd biorą się wartości z części 1: `primary` to `#3F5F90`, a nie kolor źródłowy `#3F6FB5`, bo z koloru źródłowego algorytm bierze tylko odcień, a ton i nasycenie wyznacza paleta. Tło `surface` ma odcień źródła z nasyceniem 6, dlatego jest lekko niebieskawe, a nie białe.

### Krzywe kontrastu

Ton z tabeli to punkt wyjścia. Role, które stoją na jakimś tle, mają w definicji krzywą kontrastu: `ContrastCurve(niski, normalny, średni, wysoki)`, czyli docelowy współczynnik kontrastu dla poziomów -1, 0, 0,5 i 1. Algorytm przesuwa ton roli, aż kontrast z tłem osiągnie cel albo skończy się skala. Dla `onPrimary` krzywa to `(4.5, 7, 11, 21)`, dla `outline` `(1.5, 3, 4.5, 7)`.

Oto wyniki zmierzone wzorem WCAG (ten sam, którego używają narzędzia do sprawdzania dostępności):

| `contrastLevel` | `primary` | `onPrimary` na `primary` | `outline` na `surface` |
|---|---|---|---|
| -1 | `#5675A8` | 4,57 | 2,02 |
| 0 (domyślny) | `#3F5F90` | 6,46 | 4,27 |
| 0,5 (średni) | `#113665` | 12,07 | 7,45 |
| 1 (wysoki) | `#002C5A` | 13,93 | 13,33 |

Dwie rzeczy z tej tabeli. Po pierwsze, krzywa to cel, a nie gwarancja: na poziomie 0 `onPrimary` jest już białe (ton 100), a `primary` zostaje przy tonie 40, więc kontrast kończy się na 6,46 i celu 7 algorytm nie osiąga. Na wyższych poziomach rośnie kontrast, bo `primary` ciemnieje. Po drugie, poziom kontrastu zmienia **wszystkie** role naraz, także ramki i tła, a nie tylko tekst.

> **Pułapka:** poziom -1 obniża kontrast poniżej domyślnego. `onPrimary` na `primary` ma wtedy 4,57, tuż nad progiem WCAG AA dla zwykłego tekstu (4,5), a `outline` na `surface` 2,02, mniej niż 3 wymagane dla elementów interfejsu. Używaj go tylko dla dekoracji, nigdy dla motywu całej aplikacji.

Skąd aplikacja ma wiedzieć, że użytkownik chce wyższego kontrastu, opisuje [moduł 2.6](06-dostepnosc.md).

### Warianty algorytmu

Parametr `dynamicSchemeVariant` wybiera przepis na palety. Dokumentacja wariantów jest w `color_scheme.dart` (enum `DynamicSchemeVariant`), a tabela podaje `primary` dla koloru źródłowego projektu:

| Wariant | Charakter | `primary` (jasny) |
|---|---|---|
| `tonalSpot` (domyślny) | pastelowy, małe nasycenie | `#3F5F90` |
| `fidelity` | wierny kolorowi źródłowemu, także bardzo nasyconemu | `#21569B` |
| `content` | prawie jak `fidelity`, trzecia paleta pokrewna źródłu | `#21569B` |
| `vibrant` | najwyższe nasycenie palety primary | `#005DB6` |
| `expressive` | odcień primary przesunięty względem źródła | `#3B6930` |
| `neutral` | blisko szarości | `#585E6B` |
| `monochrome` | odcienie szarości, bez nasycenia | `#000000` |
| `rainbow`, `fruitSalad` | zabawowe: `rainbow` zachowuje odcień źródła, a tła ma szare; `fruitSalad` przesuwa odcień o 50° | `#275EA7`, `#006876` |

W `fidelity` i `content` `primaryContainer` to dokładnie kolor źródłowy (`#3F6FB5`), poprawiony tylko wtedy, gdy brakowałoby mu kontrastu z tłem. To odpowiedź na problem „grafik chce koloru marki na przyciskach”: zamiast nadpisywać `primary` ręcznie, jak w części 1, możesz wybrać wariant, który kolor marki zachowuje, a kontrast liczy sam.

> **Pułapka:** `expressive` i `fruitSalad` zmieniają odcień palety primary. Przy niebieskim kolorze źródłowym `expressive` daje zielony `primary` (`#3B6930`). Jeśli marka ma konkretny kolor, te warianty są nie dla ciebie.

## 3. Ekran anatomii

Ekran trzyma dwie wartości w stanie widgetu: wariant i poziom kontrastu. Nie zapisuje ich ani nie dzieli z innymi ekranami, więc wystarczy `StatefulWidget`, bez providera. Z tych wartości i jasności bieżącego motywu w każdym `build` powstaje paleta:

```dart nocheck
    final schemat = ColorScheme.fromSeed(
      seedColor: kolorZrodlowy,
      brightness: motyw.brightness,
      dynamicSchemeVariant: _wariant,
      contrastLevel: _kontrast,
    );
```

Jasność bierze z `Theme.of(context)`, więc w ciemnym motywie aplikacji podgląd też jest ciemny. Paleta trafia do `motywZeSchematu` (sekcja 5), a ten motyw obowiązuje tylko w podglądzie:

```dart nocheck
          Theme(data: motywZeSchematu(schemat), child: const PodgladMotywu()),
```

`PodgladMotywu` to zwykły widget, który nic nie wie o ustawieniach: bierze `Theme.of(context)` i pokazuje cztery role jako próbki (tło roli, na nim tekst w kolorze pary `on…` i wartość szesnastkowa), zdanie stylem `bodyLarge` (tekst `arbDodalZadania` z [modułu 1.2](../01-jezyki/02-arb.md)) i cztery przyciski. Wartości szesnastkowe daje funkcja `szesnastkowo` z tego samego pliku. Nazwy ról i wariantów to nazwy z API, więc nie trafiają do ARB: tłumaczenie `primaryContainer` na „kontener główny” utrudniłoby znalezienie go w dokumentacji.

<details><summary>Pełny plik: <code>lib/m2_1/anatomia.dart</code> (167 linii)</summary>

```dart
// plik: lib/m2_1/anatomia.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/dziennik.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import 'motyw_ze_schematu.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranAnatomii())),
  );
}

/// Kolor jako #RRGGBB (bez krycia).
String szesnastkowo(Color kolor) =>
    '#${(kolor.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}'
        .toUpperCase();

/// Paleta z koloru źródłowego w wybranym wariancie i poziomie kontrastu
/// oraz podgląd komponentów z lokalnym motywem.
class EkranAnatomii extends StatefulWidget {
  const EkranAnatomii({super.key});

  @override
  State<EkranAnatomii> createState() => _EkranAnatomiiState();
}

class _EkranAnatomiiState extends State<EkranAnatomii> {
  var _wariant = DynamicSchemeVariant.tonalSpot;
  var _kontrast = 0.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final motyw = Theme.of(context);
    final schemat = ColorScheme.fromSeed(
      seedColor: kolorZrodlowy,
      brightness: motyw.brightness,
      dynamicSchemeVariant: _wariant,
      contrastLevel: _kontrast,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.anatomiaTytul)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownMenu<DynamicSchemeVariant>(
            label: Text(l10n.anatomiaWariant),
            initialSelection: _wariant,
            onSelected: (wariant) =>
                setState(() => _wariant = wariant ?? _wariant),
            dropdownMenuEntries: [
              // Nazwy wariantów to nazwy z API: zostają bez tłumaczenia.
              for (final wariant in DynamicSchemeVariant.values)
                DropdownMenuEntry(value: wariant, label: wariant.name),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            l10n.anatomiaKontrast(_kontrast),
            style: motyw.textTheme.titleSmall,
          ),
          Slider(
            value: _kontrast,
            min: -1,
            max: 1,
            divisions: 4,
            onChanged: (kontrast) => setState(() => _kontrast = kontrast),
          ),
          // Poniżej obowiązuje motyw zbudowany z wybranej palety.
          Theme(data: motywZeSchematu(schemat), child: const PodgladMotywu()),
        ],
      ),
    );
  }
}

/// Role palety i komponenty w motywie z najbliższego Theme.
class PodgladMotywu extends StatelessWidget {
  const PodgladMotywu({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final motyw = Theme.of(context);
    final schemat = motyw.colorScheme;
    // Pary „tło + treść na nim”. Nazwy ról to nazwy z API.
    final role = [
      ('primary', schemat.primary, schemat.onPrimary),
      (
        'primaryContainer',
        schemat.primaryContainer,
        schemat.onPrimaryContainer,
      ),
      (
        'secondaryContainer',
        schemat.secondaryContainer,
        schemat.onSecondaryContainer,
      ),
      (
        'tertiaryContainer',
        schemat.tertiaryContainer,
        schemat.onTertiaryContainer,
      ),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(l10n.anatomiaPodglad, style: motyw.textTheme.titleMedium),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (nazwa, tlo, tresc) in role)
                  Container(
                    width: 160,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: tlo,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$nazwa\n${szesnastkowo(tlo)}',
                      style: motyw.textTheme.labelMedium?.copyWith(
                        color: tresc,
                      ),
                    ),
                  ),
              ],
            ),
            Text(
              l10n.arbDodalZadania(ala.imie, ala.rodzaj.name, 3),
              style: motyw.textTheme.bodyLarge,
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: () {},
                  child: Text(l10n.anatomiaZapisz),
                ),
                FilledButton.tonal(
                  onPressed: () {},
                  child: Text(l10n.anatomiaSzkic),
                ),
                OutlinedButton(
                  onPressed: () {},
                  child: Text(l10n.anatomiaAnuluj),
                ),
                FilledButton(
                  onPressed: null,
                  child: Text(l10n.anatomiaNiedostepny),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
```

</details>

Teksty ekranu dopisz do `lib/l10n/app_pl.arb`. `anatomiaKontrast` ma parametr typu `double` z formatem `decimalPattern`, więc poziom 0,5 wyświetli się z przecinkiem po polsku, a z kropką po angielsku:

```json
  "anatomiaTytul": "Anatomia motywu",
  "@anatomiaTytul": {"description": "Tytuł ekranu z budową motywu (moduł 2.1)", "x-ekran": "EkranAnatomii, pasek aplikacji"},
  "anatomiaWariant": "Wariant palety",
  "@anatomiaWariant": {"description": "Etykieta listy wariantów algorytmu palety; wartości listy to nazwy z API i się ich nie tłumaczy", "x-ekran": "EkranAnatomii, ustawienia"},
  "anatomiaKontrast": "Poziom kontrastu: {poziom}",
  "@anatomiaKontrast": {
    "description": "Etykieta suwaka poziomu kontrastu palety, od -1 do 1",
    "x-ekran": "EkranAnatomii, ustawienia",
    "placeholders": {"poziom": {"type": "double", "format": "decimalPattern", "example": "0.5"}}
  },
  "anatomiaPodglad": "Podgląd z lokalnym motywem",
  "@anatomiaPodglad": {"description": "Nagłówek części ekranu, która ma własny motyw zbudowany z wybranych ustawień", "x-ekran": "EkranAnatomii, podgląd"},
  "anatomiaZapisz": "Zapisz",
  "@anatomiaZapisz": {"description": "Przykładowy przycisk główny w podglądzie motywu", "x-ekran": "EkranAnatomii, podgląd"},
  "anatomiaSzkic": "Szkic",
  "@anatomiaSzkic": {"description": "Przykładowy przycisk tonalny w podglądzie motywu", "x-ekran": "EkranAnatomii, podgląd"},
  "anatomiaAnuluj": "Anuluj",
  "@anatomiaAnuluj": {"description": "Przykładowy przycisk z obrysem w podglądzie motywu", "x-ekran": "EkranAnatomii, podgląd"},
  "anatomiaNiedostepny": "Niedostępny",
  "@anatomiaNiedostepny": {"description": "Przykładowy wyłączony przycisk w podglądzie motywu", "x-ekran": "EkranAnatomii, podgląd"}
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "anatomiaTytul": "Theme anatomy",
  "anatomiaWariant": "Palette variant",
  "anatomiaKontrast": "Contrast level: {poziom}",
  "anatomiaPodglad": "Preview with a local theme",
  "anatomiaZapisz": "Save",
  "anatomiaSzkic": "Draft",
  "anatomiaAnuluj": "Cancel",
  "anatomiaNiedostepny": "Unavailable"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "anatomiaTytul": "بنية السمة",
  "anatomiaWariant": "نوع لوحة الألوان",
  "anatomiaKontrast": "مستوى التباين: {poziom}",
  "anatomiaPodglad": "معاينة بسمة محلية",
  "anatomiaZapisz": "حفظ",
  "anatomiaSzkic": "مسودة",
  "anatomiaAnuluj": "إلغاء",
  "anatomiaNiedostepny": "غير متاح"
```

Wygeneruj klasy (i pamiętaj o klasach owijających z modułów 1.7 i 1.8):

```console
$ flutter gen-l10n
$ dart run tool/generuj_pseudo.dart
```

Uruchom przykład:

```console
$ flutter run -d macos -t lib/m2_1/anatomia.dart
```

![Ekran „Anatomia motywu” po polsku w jasnym motywie: lista „Wariant palety” z wartością tonalSpot, „Poziom kontrastu: 0” z suwakiem, karta „Podgląd z lokalnym motywem” z próbkami primary #3F5F90, primaryContainer, secondaryContainer i tertiaryContainer, zdanie „Ala dodała 3 zadania” i przyciski Zapisz, Szkic, Anuluj oraz wyłączony Niedostępny](img/m2_1_anatomia.png)

Przy ustawieniach domyślnych podgląd wygląda jak reszta aplikacji: `primary` to `#3F5F90`, jak w motywie z `lib/wspolne/motyw.dart`. Różnią się tylko komponenty: przycisk „Zapisz” ma zaokrąglenie 8 zamiast kształtu pigułki, a karta ramkę zamiast cienia. To motywy komponentów z sekcji 5.

Ten sam ekran po angielsku w ciemnym motywie, z wariantem `vibrant` i poziomem kontrastu 1:

![Ekran „Theme anatomy” w ciemnym motywie: lista z wartością vibrant, „Contrast level: 1”, w karcie próbki primary #EBF0FF, primaryContainer #A2C4FF, secondaryContainer #BBC1E7, tertiaryContainer #C4BCF4 i jasne przyciski z wyraźną ramką](img/m2_1_anatomia_en_ciemny.png)

W ciemnej palecie wysoki kontrast rozjaśnia role: `primary` jest prawie biały (`#EBF0FF`), a ramki karty i przycisku „Cancel” są jasne i wyraźne. Suwak i lista nad kartą zostały przy zwykłym ciemnym motywie aplikacji: lokalny `Theme` działa tylko w swoim poddrzewie.

## 4. `TextTheme`: kolory z palety, rozmiary z `Typography`

Wydrukuj w teście `ThemeData(colorScheme: …).textTheme.bodyMedium` i zobaczysz styl bez rozmiaru: `fontSize`, `height` i `letterSpacing` to `null`, są tylko kolor (`onSurface`) i krój. Rozmiary dochodzą dopiero w `Theme.of(context)`.

`ThemeData` trzyma style tekstu w dwóch częściach:

- **`textTheme`**: kolory i krój, zależne od palety i platformy (część „biała” albo „czarna” z `Typography`, przebarwiona na `onSurface`),
- **`typography`**: obiekt `Typography` z geometrią, czyli rozmiarami, interliniami i odstępami liter, w trzech zestawach: `englishLike`, `dense` i `tall`.

`Theme.of` łączy jedno z drugim (`ThemeData.localize` w `theme_data.dart`). Wybiera geometrię według `MaterialLocalizations.of(context).scriptCategory`, czyli kategorii pisma bieżącego języka. Dlatego te same style mają inne parametry w różnych językach, bez żadnego kodu po twojej stronie.

| Kategoria | Języki (przykłady) | Geometria w Material 3 |
|---|---|---|
| `englishLike` | polski, angielski | skala z tabeli niżej |
| `tall` | arabski, hindi, tajski | taka sama jak `englishLike` |
| `dense` | chiński, japoński, koreański | te same rozmiary, linia bazowa `ideographic` zamiast `alphabetic` |

Dla `ar` kategoria to `tall`, ale rozmiary i interlinie są identyczne z `englishLike`. Dokumentacja `Typography.tall2021` i `dense2021` (`typography.dart`) wyjaśnia, że specyfikacja Material 3 nie przewiduje osobnych stylów dla tych pism i zestawy są tylko dla spójności API. Arabski potrzebuje za to kroju z arabskimi glifami, o czym mówi [moduł 1.5](../01-jezyki/05-rtl.md).

Skala Material 3 (`Typography.englishLike2021`), wybrane style:

| Styl | Rozmiar | Interlinia | Grubość | Odstęp liter |
|---|---|---|---|---|
| `displayLarge` | 57 | 1,12 | w400 | -0,25 |
| `headlineSmall` | 24 | 1,33 | w400 | 0 |
| `titleLarge` | 22 | 1,27 | w400 | 0 |
| `titleMedium` | 16 | 1,5 | w500 | 0,15 |
| `bodyLarge` | 16 | 1,5 | w400 | 0,5 |
| `bodyMedium` | 14 | 1,43 | w400 | 0,25 |
| `labelLarge` | 14 | 1,43 | w500 | 0,1 |
| `labelSmall` | 11 | 1,45 | w500 | 0,5 |

Interlinia to mnożnik rozmiaru (`height`): 1,43 przy 14 daje linię wysokości 20 pikseli logicznych.

> **Na desktopie:** krój zależy od platformy, którą zgłasza `ThemeData.platform`. `Typography.material2021` daje na macOS `.AppleSystemUIFont` (systemowy San Francisco), a na Linuksie `Roboto` z zapasowymi krojami Ubuntu, Adwaita Sans, Cantarell, DejaVu Sans, Liberation Sans i Arial, czyli pierwszym, który jest zainstalowany (`typography.dart`). Na webie platformę wyznacza system, na którym działa przeglądarka. W testach platformą jest Android, więc krój to `Roboto`.

> **Pułapka:** styl tekstu w motywie komponentu wzięty z surowego `textTheme` nie ma rozmiaru. `FilledButton.styleFrom(textStyle: baza.textTheme.titleMedium)`, gdzie `baza` to `ThemeData`, daje napis bez `fontSize` i `fontWeight`: zamiast 16 i w500 wychodzi domyślne 14 i zwykła grubość. Styl z motywu nie łączy się z domyślnym `labelLarge`, tylko go zastępuje (sekcja 5). Weź styl z geometrią, np. `baza.typography.englishLike.titleMedium`, albo ustaw `textStyle` w widgecie, gdzie masz `Theme.of(context).textTheme`.

`ThemeData` ma też pole `primaryTextTheme`: style w kolorze kontrastowym do `primary`. Komponenty Material 3 prawie go nie używają, bo kolor treści biorą z pary `on…` palety.

## 5. Motywy komponentów i wartości domyślne

### Skąd przycisk bierze kolor

`FilledButton`, `OutlinedButton`, `TextButton` i `ElevatedButton` dziedziczą po `ButtonStyleButton`. Jego `build` (`button_style_button.dart`) ma trzy źródła stylu:

1. `style` podany w widgecie,
2. styl z motywu komponentu (`Theme.of(context).filledButtonTheme.style` albo najbliższy widget `FilledButtonTheme`),
3. styl domyślny z `defaultStyleOf`, w Material 3 klasa `_FilledButtonDefaultsM3` w `src/generated/filled_button_defaults_m3.g.dart`.

Kluczowy jest sposób łączenia: **dla każdej właściwości osobno** bierze pierwszą wartość różną od `null`, i to **po rozwiązaniu stanu**. Najpierw każde źródło dostaje bieżący zbiór stanów (wyłączony, pod kursorem, wciśnięty, …), dopiero potem `widget ?? motyw ?? domyślny`.

```mermaid
flowchart LR
  S["stany przycisku<br/>np. disabled, hovered"] --> W["style z widgetu<br/>.resolve(stany)"]
  W -- "null" --> T["motyw komponentu<br/>.resolve(stany)"]
  T -- "null" --> D["_FilledButtonDefaultsM3<br/>.resolve(stany)"]
  W -- "wartość" --> K["kolor tła"]
  T -- "wartość" --> K
  D --> K
```

Wartości domyślne `FilledButton` z `_FilledButtonDefaultsM3`:

| Właściwość | Wyłączony | Pozostałe stany |
|---|---|---|
| `backgroundColor` | `onSurface` z kryciem 12% | `primary` |
| `foregroundColor` | `onSurface` z kryciem 38% | `onPrimary` |
| `overlayColor` | — | `onPrimary` 10% (wciśnięty, fokus), 8% (pod kursorem) |
| `textStyle` | `Theme.of(context).textTheme.labelLarge` | to samo |
| `shape` | `StadiumBorder()` (pigułka) | to samo |
| `minimumSize` | 64 × 40 | to samo |

Te pliki są generowane z tokenów Material Design, więc gdy chcesz wiedzieć, jaki kolor ma wyłączony przycisk albo pole tekstowe z błędem, szukaj w `material_ui/lib/src/generated/` klasy `_…DefaultsM3`. Gdy porównujesz kolor w teście, pamiętaj o zaokrągleniu: 12% z 255 to krycie 31.

### `WidgetStateProperty`: wartość zależna od stanu

Właściwości `ButtonStyle` nie są kolorami, tylko `WidgetStateProperty<Color?>`: funkcjami ze zbioru stanów w wartość. Są trzy sposoby ich budowania i różnią się tym, co robią z pozostałymi, niewymienionymi stanami:

| Zapis | Wyłączony przycisk | Kiedy |
|---|---|---|
| `FilledButton.styleFrom(backgroundColor: k)` | `null`, czyli wartość domyślna | zwykle: zmieniasz kolor, stan wyłączony zostaje czytelny |
| `ButtonStyle(backgroundColor: WidgetStatePropertyAll(k))` | `k` | gdy kolor ma być ten sam w każdym stanie |
| `WidgetStateProperty.resolveWith((stany) => …)` | to, co zwrócisz; `null` oddaje głos następnemu źródłu | gdy wybierasz stany sam |

`styleFrom` buduje właściwości metodą `ButtonStyleButton.defaultColor`, która tworzy mapę `{disabled: wyłączony, any: włączony}`. Jeśli nie podasz koloru dla stanu wyłączonego, dla tego stanu wychodzi `null` i przycisk sięga po domyślne `onSurface` 12%. `WidgetStatePropertyAll` barwi także stan wyłączony.

> **Pułapka:** `WidgetStatePropertyAll(kolor)` w motywie przycisku barwi także przyciski wyłączone. Użytkownik nie odróżni wtedy przycisku nieaktywnego od aktywnego. Jeśli kolor ma dotyczyć wszystkich stanów poza wyłączonym, użyj `styleFrom`.

### Motyw z palety

Funkcja `motywZeSchematu` buduje motyw podglądu: `ThemeData(colorScheme:)` i trzy motywy komponentów. Kolory biorą z palety przekazanej w parametrze, więc zmiana wariantu czy kontrastu zmienia także ramki i tła kart.

```dart
// plik: lib/m2_1/motyw_ze_schematu.dart
import 'package:material_ui/material_ui.dart';

/// Pełny motyw z palety: ThemeData(colorScheme:) wylicza z niej style
/// tekstu i tła, a motywy komponentów biorą z niej kolory.
ThemeData motywZeSchematu(ColorScheme schemat) {
  final baza = ThemeData(colorScheme: schemat);
  return baza.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        // Ramka w kolorze primary tylko pod kursorem. Dla innych stanów
        // null: przycisk weźmie ramkę domyślną.
        side: WidgetStateProperty.resolveWith(
          (stany) => stany.contains(WidgetState.hovered)
              ? BorderSide(color: schemat.primary, width: 2)
              : null,
        ),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: schemat.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: schemat.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
    ),
  );
}
```

- **`filledButtonTheme`**: `styleFrom` z samym kształtem. Kolory zostają domyślne (`primary`/`onPrimary` i stan wyłączony), bo `styleFrom` ustawia tylko te właściwości, które dostał w argumentach.
- **`outlinedButtonTheme`**: `ButtonStyle` z `resolveWith`. Pod kursorem ramka `primary` o grubości 2, w pozostałych stanach `null`, więc przycisk bierze ramkę domyślną (`outline`, w stanie wyłączonym `onSurface` 12%, z fokusem `primary`). Gdyby funkcja zwracała dla pozostałych stanów `BorderSide(color: schemat.outline)`, przepadłoby domyślne zachowanie wyłączonego przycisku i fokusu.
- **`cardTheme`**: karta bez cienia, z ramką `outlineVariant`. Domyślna karta Material 3 (`_CardDefaultsM3`) ma cień o wysokości 1, tło `surfaceContainerLow`, zaokrąglenie 12 i margines 4.

Najedź myszą na przycisk „Anuluj”, a ramka zmieni kolor (w teście zrobi to gest z `PointerDeviceKind.mouse`). Stan `hovered` daje tylko wskaźnik myszy albo rysika: w aplikacji desktopowej i webowej zobaczysz go od razu, na samym ekranie dotykowym nigdy.

> **Na desktopie:** stany `hovered` i `focused` są na desktopie i w przeglądarce codziennością (mysz, nawigacja klawiszem Tab). Projektując motyw komponentu, sprawdź oba, a nie tylko wygląd spoczynkowy. Domyślne style Material robią to za ciebie; własne `resolveWith` z `null` dla stanów, których nie zmieniasz, tego nie psuje.

Motywy części przycisków mają też pole `variant` (np. `FilledButtonThemeData(variant: …)`) z wartościami `StyleVariant.material3` i `StyleVariant.material3Expressive`. Według dokumentacji w `theme_data.dart` obsługa Material 3 Expressive jest w budowie i wygląd przycisków z tą opcją może się zmieniać między wersjami pakietu, więc ta część jej nie używa.

## 6. `Theme.of` i lokalny `Theme`

`Theme(data: …)` w środku drzewa **zastępuje** motyw w swoim poddrzewie, a nie łączy się z motywem wyżej. Pod nim `Theme.of(context)` zwraca nowe dane (po `localize` z sekcji 4), a nad nim nic się nie zmienia. Po przesunięciu suwaka na poziom 1 widać to w obu miejscach: `primary` w podglądzie to `primary` palety z kontrastem 1, a suwak nadal widzi `#3F5F90`.

Gdy fragment ma się różnić tylko jednym szczegółem, zbuduj nowe dane z bieżących: `Theme(data: Theme.of(context).copyWith(cardTheme: …), child: …)`. Wtedy reszta motywu przechodzi bez zmian.

Lokalny `Theme` przydaje się do podglądów (jak tutaj), do ciemnego panelu w jasnej aplikacji i do fragmentów w innej palecie, np. sekcji „strefa niebezpieczna” w ustawieniach. Nie nadaje się do przełączania motywu całej aplikacji: to robota `theme`, `darkTheme` i `themeMode` w `MaterialApp`, które dodatkowo animują zmianę (o tym [moduł 2.3](03-animacja.md)).

### Pułapka `copyWith(colorScheme: …)`

`copyWith` kopiuje `ThemeData` i podmienia wskazane pola. **Niczego nie przelicza.** Konstruktor `ThemeData(colorScheme: …)` wyliczył z palety kolor tekstu, tło `Scaffold` i kilka innych pól, a `copyWith` zostawi je takie, jakie były:

| | `motyw(jasny).copyWith(colorScheme: ciemny)` | `ThemeData(colorScheme: ciemny)` |
|---|---|---|
| `brightness` | ciemny | ciemny |
| kolor `bodyMedium` | `onSurface` palety **jasnej** (ciemny tekst) | `onSurface` palety ciemnej |
| `scaffoldBackgroundColor` | `surface` palety **jasnej** | `surface` palety ciemnej |

Tabela to test „copyWith(colorScheme:) nie przelicza tekstu ani tła”. Przyciski i karty w takim motywie mają już ciemną paletę (biorą kolory z `colorScheme` w chwili budowania), a ekran i tekst są jasne. Paletę zmieniaj więc przez konstruktor `ThemeData`, a `copyWith` używaj do motywów komponentów i innych pól, które nie zależą od palety. Tak robi `motywZeSchematu`.

## 7. Czego tu brakuje

Paleta Material ma role ogólne: `primary`, `error`, `surface`. Tablica zadań potrzebuje też koloru „gotowe” dla ukończonych zadań, „zagrożone” dla przekroczonych terminów i wspólnych odstępów między kartami. `ColorScheme` nie ma na to miejsca, a wpisanie `Color(0xFF2E7D32)` w widgecie to kolor na sztywno. [Moduł 2.2](02-tokeny.md) doda do `ThemeData` własne tokeny przez `ThemeExtension`: w jasnej i ciemnej wersji, z płynnym przejściem między nimi.

## Ćwiczenia

### Ćwiczenie 1: Bez motywów komponentów (Przewidź wynik)

W `EkranAnatomii` zamieniasz `motywZeSchematu(schemat)` na `ThemeData(colorScheme: schemat)`. Co zmieni się w podglądzie, a co zostanie bez zmian?

<details>
<summary>Odpowiedź</summary>

Kolory zostają: role palety, tła próbek i kolory przycisków nadal zależą od wariantu i kontrastu, bo komponenty biorą wartości domyślne z `colorScheme` bieżącego motywu. Zmienia się wszystko, co ustawiały motywy komponentów:

- „Zapisz” i „Szkic” dostają domyślny kształt pigułki (`StadiumBorder`) zamiast zaokrąglenia 8,
- karta ma cień (wysokość 1) zamiast ramki; tło `surfaceContainerLow` i zaokrąglenie 12 zostają, bo takie są wartości domyślne,
- ramka „Anuluj” pod kursorem zostaje cienka i w kolorze `outline`.

`ThemeData(colorScheme:)` nie ma koloru w `cardTheme` (`null`: karta użyje wartości domyślnej).

</details>

### Ćwiczenie 2: Ciemny motyw z jasnym ekranem (Znajdź błąd)

Ktoś skraca budowanie ciemnego motywu:

```dart nocheck
    final zly = motyw(Brightness.light).copyWith(colorScheme: ciemny);
```

gdzie `ciemny` to `ColorScheme.fromSeed(seedColor: kolorZrodlowy, brightness: Brightness.dark)`. Przyciski wyglądają na ciemne, ale ekran jest jasny, a tekst ciemny. Dlaczego i jak to poprawić?

<details>
<summary>Odpowiedź</summary>

`copyWith` podmienia tylko `colorScheme`. Kolor tekstu w `textTheme` i `scaffoldBackgroundColor` wyliczył konstruktor dla palety jasnej i tak zostały. Przyciski są ciemne, bo kolory domyślne komponentów liczą się z `colorScheme` dopiero przy budowaniu widgetu. Poprawka: `ThemeData(colorScheme: ciemny)` albo `motyw(Brightness.dark)`.

</details>

### Ćwiczenie 3: Przycisk akcji niszczącej (Zadanie)

Napisz funkcję `stylNiszczacy(ColorScheme schemat)`, która zwraca `ButtonStyle` dla `FilledButton` przy akcjach typu „Usuń projekt”: tło w roli `error`, treść w roli `onError`. Wyłączony przycisk ma wyglądać jak każdy inny wyłączony przycisk.

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: lib/m2_1/cwiczenie_niszczacy.dart
import 'package:material_ui/material_ui.dart';

/// Styl przycisku akcji niszczącej (np. „Usuń projekt”): tło error,
/// treść onError. Stan wyłączony zostaje domyślny.
ButtonStyle stylNiszczacy(ColorScheme schemat) => FilledButton.styleFrom(
  backgroundColor: schemat.error,
  foregroundColor: schemat.onError,
);
```

`styleFrom` nie ustawia koloru stanu wyłączonego, więc wyłączony przycisk dostaje domyślne `onSurface` 12%. Z `WidgetStatePropertyAll(schemat.error)` wyłączony przycisk byłby czerwony jak aktywny.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Uwagi |
|---|---|---|
| `ColorScheme.fromSeed` | paleta z koloru źródłowego | pięć palet tonalnych w HCT, rola = paleta + ton |
| `dynamicSchemeVariant` | przepis na palety | domyślnie `tonalSpot`; `fidelity`/`content` zachowują kolor źródłowy w `primaryContainer` |
| `contrastLevel` | poziom kontrastu od -1 do 1 | 0,5 średni, 1 wysoki; zmienia wszystkie role |
| `ContrastCurve(n, 0, ś, w)` | docelowy kontrast roli z tłem | cel, nie gwarancja |
| `ThemeData.textTheme` | kolory i krój stylów | bez rozmiarów |
| `ThemeData.typography` | geometria: `englishLike`, `dense`, `tall` | w Material 3 `tall` = `englishLike` |
| `Theme.of(context)` | motyw z geometrią dla języka | `ThemeData.localize` według `scriptCategory` |
| `_…DefaultsM3` | domyślne style komponentów | `material_ui/lib/src/generated/` |
| `widget ?? motyw ?? domyślny` | wybór wartości przycisku | dla każdej właściwości osobno, po rozwiązaniu stanu |
| `styleFrom(backgroundColor:)` | kolor bez stanu wyłączonego | wyłączony zostaje domyślny |
| `WidgetStatePropertyAll` | ta sama wartość w każdym stanie | także w wyłączonym |
| `WidgetStateProperty.resolveWith` | wartość według stanów | `null` oddaje głos następnemu źródłu |
| `Theme(data: …)` | motyw poddrzewa | zastępuje, nie łączy; do zmian częściowych `Theme.of(context).copyWith` |
| `copyWith(colorScheme:)` | podmienia tylko paletę | tekst i tło ekranu zostają ze starej palety |
| `StyleVariant.material3Expressive` | Material 3 Expressive dla przycisków | w budowie |

## Podsumowanie

1. `fromSeed` buduje pięć palet tonalnych z odcienia źródła, a każda rola to ton w jednej z nich, poprawiony krzywą kontrastu względem swojego tła.
2. Wariant algorytmu decyduje o nasyceniu i odcieniach palet; `fidelity` i `content` zachowują kolor źródłowy, `expressive` i `fruitSalad` zmieniają odcień.
3. `contrastLevel` przesuwa tony wszystkich ról; poziom -1 schodzi poniżej progów dostępności.
4. `ThemeData.textTheme` ma tylko kolory i krój, a rozmiary dokłada `Theme.of` z `Typography` według pisma języka. Styl tekstu w motywie komponentu bierz z geometrią.
5. Komponent wybiera każdą właściwość osobno: najpierw `style` widgetu, potem motyw komponentu, na końcu `_…DefaultsM3`, zawsze po rozwiązaniu stanu.
6. `styleFrom` zostawia stan wyłączony domyślnym, `WidgetStatePropertyAll` nie; `resolveWith` z `null` przepuszcza wartości domyślne.
7. Lokalny `Theme` zastępuje motyw poddrzewa, a `copyWith(colorScheme:)` nie przelicza pól wyliczonych z palety.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.8 Tłumaczenia z serwera](../01-jezyki/08-z-serwera.md) · **Następny moduł:** [2.2 Tokeny projektowe](02-tokeny.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
