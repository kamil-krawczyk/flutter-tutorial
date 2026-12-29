---
id: "2.6"
title: "Dostępność wyglądu"
difficulty: "intermediate"
section: "02-motywy"
prerequisites:
  - "Skórki z pliku"
---

# 2.6 Dostępność wyglądu

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Skórki z pliku](05-skorki.md), [Kolor akcentu wybierany przez użytkownika](04-akcent.md) (kontrast WCAG), [Animacja zmiany motywu](03-animacja.md#5-ograniczanie-animacji) (ograniczanie ruchu)
- **Cele nauki:**
  1. Wiedzieć, które ustawienia dostępności system przekazuje aplikacji na macOS, Linuksie i webie
  2. Skalować tekst przez `TextScaler` i ograniczać skalę tylko tam, gdzie ta sama treść jest też pokazana w pełnym rozmiarze
  3. Dać motywy wysokiego kontrastu przez `highContrastTheme` i `highContrastDarkTheme` oraz własne przełączniki ponad ustawieniami systemu
  4. Zadbać o rozmiar celów kliknięcia i o fokus z klawiatury widoczny w każdej skórce
  5. Sprawdzać testami układ przy tekście 200% oraz kontrast, etykiety i cele kliknięcia przez Guideline API, we wszystkich skórkach, jasnościach i językach

---

Motyw z poprzednich modułów jest czytelny dla kogoś, kto dobrze widzi i używa myszy. Ten moduł dotyczy pozostałych: osoby, która powiększa tekst do 200%, potrzebuje mocniejszego kontrastu, czyta łatwiej pogrubiony krój albo przechodzi po aplikacji klawiszem Tab. Wszystkie te potrzeby dotyczą wyglądu, więc należą do motywu i do ramy aplikacji, a nie do poszczególnych ekranów.

Te braki trudno zauważyć samemu, bo wymagają ustawień, których na co dzień się nie włącza. Ekran, który przy zwykłym tekście wygląda dobrze, przy dwukrotnym może mieć ucięte etykiety i przyciski wypchnięte poza okno, a osoba korzystająca z klawiatury nie widzi, gdzie jest.

Zbudujesz ekran „Dostępność wyglądu”: wybór rozmiaru tekstu, przełączniki wysokiego kontrastu i pogrubienia, porównanie tego, co zgłasza system, z tym, czego używa aplikacja, i podgląd z przyciskami oraz kafelkami postępu projektów. Rama z [modułu 2.5](05-skorki.md) dostaje motywy wysokiego kontrastu i widoczny fokus, a testy sprawdzają każdą skórkę w trzech językach.

## 1. Co zgłasza system

Flutter dostaje ustawienia dostępności od embeddera, czyli warstwy, która łączy silnik z systemem. Każdy embedder przekazuje co innego, a w drzewie widgetów wszystko ląduje w `MediaQuery`:

| Ustawienie | API we Flutterze | macOS | Linux (GNOME) | Web |
|---|---|---|---|---|
| rozmiar tekstu | `MediaQuery.textScalerOf` | zawsze 1,0 | `text-scaling-factor` | rozmiar czcionki elementu `<html>` / 16 px |
| wysoki kontrast | `MediaQuery.highContrastOf` | nigdy | `high-contrast` przez portal XDG | `(forced-colors: active)` |
| pogrubiony tekst | `MediaQuery.boldTextOf` | nigdy | nigdy | nigdy |
| ograniczenie ruchu | `MediaQuery.disableAnimationsOf` | nigdy | `enable-animations` | `(prefers-reduced-motion: reduce)` |

Skąd to wiadomo:

- **macOS:** `FlutterEngine.mm` wysyła w `onSettingsChanged` na sztywno `@"textScaleFactor" : @1.0` z komentarzem `TODO` i odnośnikiem do zgłoszenia flutter/flutter#32006. Flag dostępności (kontrast, pogrubienie, ruch) embedder macOS w ogóle nie ustawia: w `shell/platform/darwin/macos` nie ma do nich odwołań.
- **Linux:** `fl_settings_portal.cc` czyta przez portal XDG klucze `org.gnome.desktop.interface text-scaling-factor` i `org.gnome.desktop.a11y.interface high-contrast`, a `fl_settings_handler.cc` zamienia je na skalę tekstu i flagę `kFlutterAccessibilityFeatureHighContrast`. Bez portalu (`fl_settings_new` w `fl_settings.cc`) embedder czyta ustawienia GNOME bezpośrednio, ale wtedy wysoki kontrast zawsze jest wyłączony. Flagi pogrubienia embedder Linuksa nie zna.
- **Web:** `findBrowserTextScaleFactor` w `lib/web_ui/lib/src/engine/platform_dispatcher.dart` dzieli obliczony rozmiar czcionki elementu `<html>` przez 16. Domyślny rozmiar czcionki ustawia użytkownik w przeglądarce, a może go też zmienić arkusz stylów strony. Zmiana w trakcie działania dociera do aplikacji od razu. Wysoki kontrast silnik ustawia, gdy pasuje zapytanie `(forced-colors: active)` (tryb wymuszonych kolorów, np. motywy kontrastowe Windows). Pogrubienia web nie ustawia.

Dokumentacja `MediaQueryData.highContrast` mówi, że flaga jest ustawiana „only … on iOS devices running iOS 13+ and Android devices running API 34+”. Źródła embeddera Linuksa i silnika webowego pokazują, że to już nieaktualne. Wniosek dla aplikacji desktopowej i webowej jest jednak ten sam: na macOS system nie powie aplikacji nic, a na pozostałych platformach powie część. Dlatego ekran z tego modułu daje użytkownikowi **własne ustawienia w aplikacji**. Kontrast i pogrubienie mogą tylko dołożyć do tego, co zgłasza system, a wybrana skala tekstu zastępuje systemową.

> **Na webie:** zmianę skali zobaczysz bez zmieniania ustawień przeglądarki. W konsoli narzędzi dla programistów wpisz `document.documentElement.style.fontSize = '32px'`, a aplikacja przejdzie na tekst 200%.

## 2. Skalowanie tekstu

### `TextScaler` zamiast `textScaleFactor`

Od Fluttera 3.16 skalę tekstu opisuje obiekt `TextScaler`, a pole `MediaQueryData.textScaleFactor` jest przestarzałe. Powód: na Androidzie 14 skala jest nieliniowa. Małe teksty rosną bardziej niż duże, więc przy ustawieniu 200% tekst 14 px dostaje inny mnożnik niż nagłówek 32 px. Jedna liczba tego nie opisze, a metoda `scale(rozmiar)` tak.

Na desktopie i webie skala jest liniowa. `PlatformDispatcher.scaleFontSize` potrafi skalować nieliniowo tylko z identyfikatorem konfiguracji (`configurationId`), a ten wysyła wyłącznie embedder Androida. Silnik webowy liczy po prostu `fontSize * textScaleFactor`. Mimo to w kodzie używaj `TextScaler`: ten sam widget może kiedyś trafić na telefon.

Kilka zachowań, które łatwo sprawdzić w teście:

- `MediaQuery.textScalerOf(context)` zwraca `SystemTextScaler`, który bez ustawienia wypisuje się jako `SystemTextScaler (no scaling)`, a w teście z `textScaleFactorTestValue = 2` jako `SystemTextScaler (2.0x)`. `scale(14)` daje wtedy 28.
- `clamp(maxScaleFactor: 1.5)` ogranicza skalę: `scale(14)` daje 21.
- `Icon` **nie** rośnie z tekstem: przy skali 2,0 ma nadal 24 × 24. Rośnie dopiero w poddrzewie z `IconThemeData(applyTextScaling: true)`, wtedy ma 48 × 48.

### Kiedy wolno ograniczyć skalę

`MediaQuery.withClampedTextScaling(maxScaleFactor: …)` ogranicza skalę w poddrzewie, a `MediaQuery.withNoTextScaling` ją wyłącza. Kusi, żeby owinąć tak cały ekran i mieć spokój z układem. Nie rób tego: kryterium 1.4.4 WCAG wymaga, żeby tekst dało się powiększyć do 200% bez utraty treści i funkcji. Użytkownik, który ustawił 200%, nie przeczyta tekstu w rozmiarze 130%.

Ograniczenie ma sens tylko wtedy, gdy ta sama informacja jest na ekranie także w pełnym rozmiarze, a element ma stały rozmiar z powodów graficznych. Tak robi sam Flutter:

- `AppBar` ogranicza tytuł do skali 1,34 (`_kMaxTitleTextScaleFactor` w `app_bar.dart`, z komentarzem „to keep the visual hierarchy the same even with larger font sizes”);
- `NavigationBar` ogranicza etykiety do 1,3 (`navigation_bar.dart`), a selektory dat i godzin swoje pola (`date_picker.dart`, `time_picker.dart`).

W tym module tak samo działa kafelek postępu: liczba ukończonych zadań w kole o średnicy 64 px rośnie najwyżej o 30%, a pełne zdanie „Ukończono 5 z 9 zadań” pod kołem rośnie bez ograniczeń (sekcja 7).

## 3. Ustawienia w aplikacji

Wybór użytkownika to trzy wartości: skala tekstu (albo „jak w systemie”), wysoki kontrast i pogrubienie. Provider wzoruje się na providerach z modułów 2.3–2.5: odczyt w `build` z `preferencjeProvider`, najpierw `state`, potem zapis. Skala `null` znaczy „jak w systemie”, więc przy tym wyborze klucz znika z zapisu. Skala spoza listy, np. zapisana przez inną wersję aplikacji, też daje `null`:

```dart nocheck
class UstawieniaDostepnosci extends _$UstawieniaDostepnosci {
  static const kluczSkali = 'dostepnosc.skalaTekstu';
  static const kluczKontrastu = 'dostepnosc.wysokiKontrast';
  static const kluczPogrubienia = 'dostepnosc.pogrubienie';
  static const klucze = {kluczSkali, kluczKontrastu, kluczPogrubienia};

  @override
  Dostepnosc build() {
    final zapis = ref.watch(preferencjeProvider);
    final skala = zapis.getDouble(kluczSkali);
    return (
      // Skala spoza listy (np. z innej wersji aplikacji): jak w systemie.
      skalaTekstu: skaleTekstu.contains(skala) ? skala : null,
      wysokiKontrast: zapis.getBool(kluczKontrastu) ?? false,
      pogrubienie: zapis.getBool(kluczPogrubienia) ?? false,
    );
  }
```

Wybór trafia do ramy jako zmienione `MediaQueryData`. Funkcja `zUstawieniami` łączy dane z systemu z wyborem w aplikacji. Wysoki kontrast i pogrubienie łączy przez „lub”: aplikacja może je włączyć, ale nie wyłączy tego, o co prosi system. Wybrana skala zastępuje systemową:

```dart nocheck
MediaQueryData zUstawieniami(MediaQueryData system, Dostepnosc wybor) =>
    system.copyWith(
      textScaler: switch (wybor.skalaTekstu) {
        null => system.textScaler,
        final skala => TextScaler.linear(skala),
      },
      highContrast: system.highContrast || wybor.wysokiKontrast,
      boldText: system.boldText || wybor.pogrubienie,
    );
```

Skala wybrana w aplikacji jest liniowa. Na Androidzie zastąpiłaby więc nieliniową skalę systemu; dlatego „jak w systemie” to wartość domyślna, a nie 100%. Nowe klucze preferencji trafiają do listy `allowList` w `main()` i w testach, jak klucze z poprzednich modułów.

<details><summary>Pełny plik: <code>lib/m2_6/ustawienia_dostepnosci.dart</code> (81 linii)</summary>

```dart
// plik: lib/m2_6/ustawienia_dostepnosci.dart
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_4/preferencje.dart';

part 'ustawienia_dostepnosci.g.dart';

/// Wygląd wybrany w aplikacji. Skala tekstu null: jak w systemie.
typedef Dostepnosc = ({
  double? skalaTekstu,
  bool wysokiKontrast,
  bool pogrubienie,
});

/// Skale tekstu do wyboru; null to „jak w systemie”.
const skaleTekstu = [null, 1.0, 1.5, 2.0];

/// Rozmiar tekstu, kontrast i pogrubienie ustawione w aplikacji.
@Riverpod(keepAlive: true)
class UstawieniaDostepnosci extends _$UstawieniaDostepnosci {
  static const kluczSkali = 'dostepnosc.skalaTekstu';
  static const kluczKontrastu = 'dostepnosc.wysokiKontrast';
  static const kluczPogrubienia = 'dostepnosc.pogrubienie';
  static const klucze = {kluczSkali, kluczKontrastu, kluczPogrubienia};

  @override
  Dostepnosc build() {
    final zapis = ref.watch(preferencjeProvider);
    final skala = zapis.getDouble(kluczSkali);
    return (
      // Skala spoza listy (np. z innej wersji aplikacji): jak w systemie.
      skalaTekstu: skaleTekstu.contains(skala) ? skala : null,
      wysokiKontrast: zapis.getBool(kluczKontrastu) ?? false,
      pogrubienie: zapis.getBool(kluczPogrubienia) ?? false,
    );
  }

  Future<void> ustawSkale(double? skala) async {
    state = (
      skalaTekstu: skala,
      wysokiKontrast: state.wysokiKontrast,
      pogrubienie: state.pogrubienie,
    );
    final zapis = ref.read(preferencjeProvider);
    if (skala == null) {
      await zapis.remove(kluczSkali);
    } else {
      await zapis.setDouble(kluczSkali, skala);
    }
  }

  Future<void> ustawKontrast(bool wlaczony) async {
    state = (
      skalaTekstu: state.skalaTekstu,
      wysokiKontrast: wlaczony,
      pogrubienie: state.pogrubienie,
    );
    await ref.read(preferencjeProvider).setBool(kluczKontrastu, wlaczony);
  }

  Future<void> ustawPogrubienie(bool wlaczone) async {
    state = (
      skalaTekstu: state.skalaTekstu,
      wysokiKontrast: state.wysokiKontrast,
      pogrubienie: wlaczone,
    );
    await ref.read(preferencjeProvider).setBool(kluczPogrubienia, wlaczone);
  }
}

/// Dane z systemu uzupełnione o wybór w aplikacji. Aplikacja może tylko
/// dołożyć: wysoki kontrast i pogrubienie, o które prosi system, zostają.
MediaQueryData zUstawieniami(MediaQueryData system, Dostepnosc wybor) =>
    system.copyWith(
      textScaler: switch (wybor.skalaTekstu) {
        null => system.textScaler,
        final skala => TextScaler.linear(skala),
      },
      highContrast: system.highContrast || wybor.wysokiKontrast,
      boldText: system.boldText || wybor.pogrubienie,
    );
```

</details>

## 4. Wysoki kontrast

### Jak `MaterialApp` wybiera motyw

`MaterialApp` ma cztery motywy: `theme`, `darkTheme`, `highContrastTheme` i `highContrastDarkTheme`. Wybiera z nich na podstawie `themeMode`, jasności systemu i `MediaQuery.highContrastOf` (metoda `_themeBuilder` w `app.dart`):

1. tryb ciemny, wysoki kontrast i jest `highContrastDarkTheme` → `highContrastDarkTheme`;
2. tryb ciemny i jest `darkTheme` → `darkTheme`;
3. wysoki kontrast i jest `highContrastTheme` → `highContrastTheme`;
4. w pozostałych przypadkach → `theme`.

Kolejność ma skutek, który łatwo przeoczyć: jeśli podasz tylko `highContrastTheme`, w trybie ciemnym przy wysokim kontraście dostaniesz zwykły `darkTheme`, bez kontrastu (ćwiczenie 1).

### Skąd wziąć motyw wysokiego kontrastu

Nie trzeba projektować palety od nowa. `ColorScheme.fromSeed` ma parametr `contrastLevel` z [modułu 2.1](01-anatomia.md#krzywe-kontrastu): przy 1,0 algorytm dobiera tony ról tak, żeby pary spełniały wyższe progi. Ten sam pomysł wykorzystało ćwiczenie 3 [modułu 2.5](05-skorki.md#ćwiczenie-3-skórka-wysokiego-kontrastu-zadanie), gdzie skórka wysokiego kontrastu była osobnym plikiem. Tu wysoki kontrast działa z **każdą** skórką: provider bierze paletę skórki (albo akcent użytkownika) i buduje drugą parę motywów z `kontrast: 1.0`:

```dart nocheck
@riverpod
MotywyDostepnosci motywyDostepnosci(Ref ref) {
  final skorka = ref.watch(aktywnaSkorkaProvider);
  final akcent = ref.watch(wybranyAkcentProvider);
  final paleta =
      skorka.paleta ??
      (
        kolor: ref.watch(zrodloAkcentuProvider),
        wariant: akcent.wariant,
        kontrast: akcent.kontrast,
      );
  final kontrastowa = (
    kolor: paleta.kolor,
    wariant: paleta.wariant,
    kontrast: 1.0,
  );
```

W motywie kontrastowym każda para z `paryTekstu` ([moduł 2.4](04-akcent.md#5-kontrast-kiedy-ostrzec)) ma wyższy współczynnik niż w zwykłym, w obu jasnościach.

> **Na webie:** w trybie wymuszonych kolorów przeglądarka sama podmienia kolory zwykłych stron, ale Flutter rysuje na płótnie i z tej podmiany nie korzysta. Aplikacja dostaje tylko flagę `highContrast` i sama wybiera motyw. Kolory systemowe może podstawić `ThemeData(useSystemColors: true)` z [modułu 2.4](04-akcent.md#2-kolor-akcentu-systemu), z wadami opisanymi tam przy tym parametrze.

### Własny przełącznik nad `MaterialApp`

Żeby przełącznik w aplikacji działał jak ustawienie systemu, rama wstawia `MediaQuery` z `zUstawieniami` **nad** `MaterialApp`. `MaterialApp` czyta wtedy wysoki kontrast z tych danych i sam wybiera `highContrastTheme`, a wszystkie ekrany widzą wybraną skalę i pogrubienie:

```dart nocheck
    return MediaQuery(
      // Nad MaterialApp: z tych danych wybiera on motyw, a ekrany
      // biorą z nich skalę tekstu i pogrubienie.
      data: zUstawieniami(
        MediaQuery.of(context),
        ref.watch(ustawieniaDostepnosciProvider),
      ),
      child: MaterialApp(
        onGenerateTitle: (context) => context.l10n.tytulAplikacji,
        theme: motywy.zwykle.jasny,
        darkTheme: motywy.zwykle.ciemny,
        highContrastTheme: motywy.kontrastowe.jasny,
        highContrastDarkTheme: motywy.kontrastowe.ciemny,
```

`MediaQuery.of(context)` działa nad `MaterialApp`, bo `MediaQuery` wstawia widget `View` (moduł 2.3). Dokumentacja `highContrast` ostrzega: „Changing this value manually in a MediaQuery override will not automatically trigger a theme change in MaterialApp”. To prawda dla `MediaQuery` **pod** `MaterialApp`, bo motyw jest już wtedy wybrany. Nad `MaterialApp` zmiana działa.

## 5. Pogrubiony tekst i ograniczenie ruchu

Gdy `MediaQuery.boldTextOf(context)` jest `true`, widget `Text` dokłada do stylu `FontWeight.bold` (metoda `build` w `text.dart`). Robią to też `EditableText` i `Slider`, ale nie `RichText`. Jeśli piszesz własny widget, który rysuje tekst przez `RichText` albo `TextPainter`, sprawdź flagę sam.

Żaden embedder desktopowy ani web nie ustawia tej flagi (sekcja 1), więc bez przełącznika w aplikacji użytkownik desktopu z niej nie skorzysta. Przełącznik „Pogrubiony tekst” ustawia `boldText` w `zUstawieniami`, więc działa na każdy `Text` na ekranie.

Ograniczenie ruchu omawia sekcja [Ograniczanie animacji](03-animacja.md#5-ograniczanie-animacji) w module 2.3: animacje oparte na `AnimationController` skracają się same do 5%, a tam, gdzie ruch pochodzi z innego źródła, czytasz `MediaQuery.disableAnimationsOf`. Ten moduł nie dodaje własnego przełącznika ruchu, bo przejście motywu i tak trwa jedną klatkę, gdy system o to prosi.

## 6. Cele kliknięcia i fokus

### Rozmiar celu zależy od platformy i gęstości

Material ma dwa ustawienia, które zmieniają rozmiar kontrolek: `visualDensity` (gęstość, omówiona przy skórkach w [module 2.5](05-skorki.md)) i `materialTapTargetSize`. Oba mają wartości domyślne zależne od `ThemeData.platform`: na Androidzie i iOS gęstość standardowa i cele dopełnione do 48 px (`padded`), na macOS, Linuksie i Windows gęstość kompaktowa i cele bez dopełnienia (`shrinkWrap`). Zmierzone rozmiary:

| Kontrolka | Android | macOS i Linux |
|---|---|---|
| `FilledButton` (wysokość) | 48 | 32 |
| `IconButton` | 48 × 48 | 40 × 40 |
| `Checkbox` | 48 × 48 | 40 × 40 |

Gęstość zmniejsza też dopełnienie: przycisk liczy minimalny cel jako 48 plus przesunięcie gęstości (`button_style_button.dart`), a każdy stopień gęstości to 4 px. Skórka „kompaktowa” z modułu 2.5 ma `VisualDensity.compact` (−2), więc nawet na Androidzie cel przycisku ma 40 px wysokości. Na ekranie dotykowym to za mało.

Ile to „wystarczająco”? Wytyczne Androida mówią o 48 × 48, iOS o 44 × 44, a WCAG 2.2 w kryterium 2.5.8 (poziom AA) o co najmniej 24 × 24 px, także dla myszy. Testy w sekcji 8 sprawdzają oba progi: 24 × 24 na desktopie dla wszystkich skórek i 48 × 48 na Androidzie dla skórek bez gęstości kompaktowej.

### Fokus, którego nie widać

Kto używa klawiatury, musi widzieć, gdzie jest fokus (kryterium WCAG 2.4.7). Po naciśnięciu Tab `FocusManager` przechodzi z trybu `touch` w `traditional` i przyciski pokazują stan `focused`. W Material 3 ten stan to jednak tylko nakładka o kryciu 10%: `onPrimary` na `FilledButton`, `primary` na `TextButton` i `OutlinedButton` (`filled_button_defaults_m3.g.dart` i sąsiednie pliki). Kontrast między przyciskiem z fokusem i bez niego wynosi w obu jasnościach poniżej 1,3:1. Kryterium 1.4.11 wymaga dla elementów niebędących tekstem 3:1.

Rama dokłada więc do motywów przycisków obrys 2 px w kolorze `onSurface`, tylko w stanie `focused`. `BorderSide.strokeAlignOutside` rysuje go na zewnątrz krawędzi, więc przycisk nie zmienia rozmiaru, a obrys leży na tle ekranu, gdzie `onSurface` ma największy kontrast. `ButtonStyle.merge` zachowuje pozostałe pola stylu ze skórki, np. kształt przycisków:

```dart nocheck
ThemeData zWidocznymFokusem(ThemeData motyw) {
  final obrys = ButtonStyle(
    side: WidgetStateProperty.resolveWith(
      (stany) => stany.contains(WidgetState.focused)
          ? BorderSide(
              color: motyw.colorScheme.onSurface,
              width: 2,
              strokeAlign: BorderSide.strokeAlignOutside,
            )
          : null, // pozostałe stany: ramka z motywu albo domyślna
    ),
  );
```

Dla `OutlinedButton` obrys z fokusem zastępuje zwykłą ramkę, a poza fokusem `null` oznacza ramkę domyślną. Funkcja trafia do providera motywów, więc dotyczy każdej skórki, obu jasności i motywów kontrastowych.

![Ekran dostępności po angielsku w ciemnym motywie wysokiego kontrastu, tekst 150%: fokus z klawiatury na przycisku Draft widoczny jako jasny obrys](img/m2_6_fokus_ciemny.png)

<details><summary>Pełny plik: <code>lib/m2_6/aplikacja_dostepnosci.dart</code> (122 linie)</summary>

```dart
// plik: lib/m2_6/aplikacja_dostepnosci.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/app_localizations.dart';
import '../m1_4/jezyk.dart';
import '../m2_3/aplikacja_motywu.dart' show czasPrzejscia;
import '../m2_3/tryb_motywu.dart';
import '../m2_4/aplikacja_akcentu.dart';
import '../m2_4/wybrany_akcent.dart';
import '../m2_5/motyw_skorki.dart';
import '../m2_5/wybrana_skorka.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/pseudo.dart';
import '../wspolne/wybor_jezyka.dart';
import 'ustawienia_dostepnosci.dart';

part 'aplikacja_dostepnosci.g.dart';

/// Motyw z wyraźnym fokusem przycisków: obrys 2 piksele na zewnątrz
/// krawędzi w kolorze onSurface, widoczny na każdym tle ekranu.
ThemeData zWidocznymFokusem(ThemeData motyw) {
  final obrys = ButtonStyle(
    side: WidgetStateProperty.resolveWith(
      (stany) => stany.contains(WidgetState.focused)
          ? BorderSide(
              color: motyw.colorScheme.onSurface,
              width: 2,
              strokeAlign: BorderSide.strokeAlignOutside,
            )
          : null, // pozostałe stany: ramka z motywu albo domyślna
    ),
  );
  // merge: pola obrysu wygrywają, resztę (np. kształt ze skórki) zachowuje.
  return motyw.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: obrys.merge(motyw.filledButtonTheme.style),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: obrys.merge(motyw.outlinedButtonTheme.style),
    ),
    textButtonTheme: TextButtonThemeData(
      style: obrys.merge(motyw.textButtonTheme.style),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: obrys.merge(motyw.iconButtonTheme.style),
    ),
  );
}

/// Motywy zwykłe i motywy wysokiego kontrastu.
typedef MotywyDostepnosci = ({Motywy zwykle, Motywy kontrastowe});

/// Motywy ze skórki (moduł 2.5) z widocznym fokusem. Wysoki kontrast to
/// ta sama skórka i ten sam kolor z poziomem kontrastu 1.
@riverpod
MotywyDostepnosci motywyDostepnosci(Ref ref) {
  final skorka = ref.watch(aktywnaSkorkaProvider);
  final akcent = ref.watch(wybranyAkcentProvider);
  final paleta =
      skorka.paleta ??
      (
        kolor: ref.watch(zrodloAkcentuProvider),
        wariant: akcent.wariant,
        kontrast: akcent.kontrast,
      );
  final kontrastowa = (
    kolor: paleta.kolor,
    wariant: paleta.wariant,
    kontrast: 1.0,
  );
  ThemeData dla(Brightness jasnosc, {required bool wysoki}) =>
      zWidocznymFokusem(
        motywSkorki(skorka, wysoki ? kontrastowa : paleta, jasnosc),
      );
  return (
    zwykle: (
      jasny: dla(Brightness.light, wysoki: false),
      ciemny: dla(Brightness.dark, wysoki: false),
    ),
    kontrastowe: (
      jasny: dla(Brightness.light, wysoki: true),
      ciemny: dla(Brightness.dark, wysoki: true),
    ),
  );
}

/// Rama przykładów z ustawieniami dostępności nad MaterialApp.
class AplikacjaDostepnosci extends ConsumerWidget {
  const AplikacjaDostepnosci({super.key, required this.ekran});

  final Widget ekran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motywy = ref.watch(motywyDostepnosciProvider);
    return MediaQuery(
      // Nad MaterialApp: z tych danych wybiera on motyw, a ekrany
      // biorą z nich skalę tekstu i pogrubienie.
      data: zUstawieniami(
        MediaQuery.of(context),
        ref.watch(ustawieniaDostepnosciProvider),
      ),
      child: MaterialApp(
        onGenerateTitle: (context) => context.l10n.tytulAplikacji,
        theme: motywy.zwykle.jasny,
        darkTheme: motywy.zwykle.ciemny,
        highContrastTheme: motywy.kontrastowe.jasny,
        highContrastDarkTheme: motywy.kontrastowe.ciemny,
        themeMode: ref.watch(wybranyMotywProvider),
        themeAnimationDuration: czasPrzejscia,
        themeAnimationCurve: Curves.easeInOut,
        localizationsDelegates: delegatyTekstow,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: ref.watch(jezykAplikacjiProvider),
        localeListResolutionCallback: wybierzJezyk,
        debugShowCheckedModeBanner: false,
        home: ekran,
      ),
    );
  }
}
```

</details>

## 7. Ekran dostępności

Ekran ma trzy części. Na górze wybór skali (`RadioGroup` z czterema opcjami: „Jak w systemie” i procenty sformatowane przez `NumberFormat.percentPattern` w języku formatów z [modułu 1.3](../01-jezyki/03-formaty.md)) i dwa przełączniki. W środku porównanie: dla każdego ustawienia wartość zgłoszona przez system (z `View.of(context).platformDispatcher`, czyli sprzed zmian ramy) i wartość, której używa aplikacja (z `MediaQuery`). Skalę aplikacji ekran odczytuje jako `textScaler.scale(100) / 100`, bo `TextScaler` nie musi być liniowy. Na dole podgląd: trzy przyciski z [modułu 2.1](01-anatomia.md) i kafelki postępu projektów z [modułu 2.2](02-tokeny.md).

Kafelek ma stałą szerokość, ale jego wysokość wynika z treści: `Column` bez `SizedBox(height: …)` rośnie razem z tekstem, a `Wrap` przenosi kafelki do kolejnego wiersza. Koło ma stałą średnicę, więc liczba w środku jest ograniczona przez `withClampedTextScaling`, a `ExcludeSemantics` ukrywa ją przed czytnikiem ekranu, bo to samo mówi zdanie pod kołem:

```dart nocheck
                    // Liczba w kole o stałej średnicy rośnie najwyżej o 30%.
                    // Tę samą informację niesie pełny tekst pod kołem,
                    // więc czytnik ekranu liczbę pomija.
                    ExcludeSemantics(
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.3,
                        child: Text(
                          liczba.format(projekt.ukonczone),
                          style: tekst.titleMedium,
                        ),
                      ),
                    ),
```

Semantyka reszty ekranu powstaje sama: `RadioListTile` i `SwitchListTile` łączą kontrolkę z tytułem w jeden węzeł z etykietą, a `CircularProgressIndicator` z wartością ma rolę paska postępu z wartością 0–100. Wszystkie etykiety pochodzą z ARB, więc czytnik ekranu dostaje je w języku aplikacji. Jak przekazać język fragmentu w innym języku, opisuje [moduł 1.6](../01-jezyki/06-web.md#semantyka-fragmentu-w-innym-języku).

<details><summary>Pełny plik: <code>lib/m2_6/dostepnosc.dart</code> (222 linie)</summary>

```dart
// plik: lib/m2_6/dostepnosc.dart
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m1_3/jezyk_formatow.dart';
import '../m1_4/jezyk.dart';
import '../m1_4/preferencje.dart';
import '../m2_2/statusy.dart';
import '../m2_3/tryb_motywu.dart';
import '../m2_4/wybrany_akcent.dart';
import '../m2_5/wybrana_skorka.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/tokeny.dart';
import 'aplikacja_dostepnosci.dart';
import 'ustawienia_dostepnosci.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {
        WybranyJezyk.klucz,
        WybranyMotyw.klucz,
        ...WybranyAkcent.klucze,
        WybranaSkorka.klucz,
        SkorkaZAdresu.klucz,
        ...UstawieniaDostepnosci.klucze,
      },
    ),
  );
  final wbudowane = await wczytajWbudowane(rootBundle);
  runApp(
    ProviderScope(
      overrides: [
        preferencjeProvider.overrideWithValue(preferencje),
        wbudowaneSkorkiProvider.overrideWithValue(wbudowane),
      ],
      child: const AplikacjaDostepnosci(ekran: EkranDostepnosci()),
    ),
  );
}

/// Ustawienia wyglądu dla dostępności i podgląd.
class EkranDostepnosci extends ConsumerWidget {
  const EkranDostepnosci({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final wymiary = context.wymiary;
    final tekst = Theme.of(context).textTheme;
    final ustawienia = ref.watch(ustawieniaDostepnosciProvider);
    UstawieniaDostepnosci zmien() =>
        ref.read(ustawieniaDostepnosciProvider.notifier);
    final procent = NumberFormat.percentPattern(context.jezykFormatow);
    String takNie(bool wartosc) =>
        l10n.dostepnoscTakNie(wartosc ? 'tak' : 'nie');
    // Co zgłasza system (przed zmianami ramy) i czego używa aplikacja.
    final system = View.of(context).platformDispatcher;
    final aplikacja = MediaQuery.of(context);
    final odstep = SizedBox(height: wymiary.odstepDuzy);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.dostepnoscTytul)),
      body: ListView(
        padding: EdgeInsets.all(wymiary.odstepDuzy),
        children: [
          Text(l10n.dostepnoscRozmiarTekstu, style: tekst.titleMedium),
          RadioGroup<double?>(
            groupValue: ustawienia.skalaTekstu,
            onChanged: (skala) => zmien().ustawSkale(skala),
            child: Column(
              children: [
                for (final skala in skaleTekstu)
                  RadioListTile<double?>(
                    contentPadding: EdgeInsets.zero,
                    value: skala,
                    title: Text(switch (skala) {
                      null => l10n.dostepnoscJakWSystemie,
                      final s => procent.format(s),
                    }),
                  ),
              ],
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.dostepnoscWysokiKontrast),
            subtitle: Text(l10n.dostepnoscWysokiKontrastOpis),
            value: ustawienia.wysokiKontrast,
            onChanged: (wlaczony) => zmien().ustawKontrast(wlaczony),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.dostepnoscPogrubienie),
            value: ustawienia.pogrubienie,
            onChanged: (wlaczone) => zmien().ustawPogrubienie(wlaczone),
          ),
          odstep,
          Text(l10n.dostepnoscStan, style: tekst.titleMedium),
          for (final (nazwa, wSystemie, wAplikacji) in [
            (
              l10n.dostepnoscRozmiarTekstu,
              procent.format(system.textScaleFactor),
              // TextScaler nie musi być liniowy: pytamy o skalę 100 pikseli.
              procent.format(aplikacja.textScaler.scale(100) / 100),
            ),
            (
              l10n.dostepnoscWysokiKontrast,
              takNie(system.accessibilityFeatures.highContrast),
              takNie(aplikacja.highContrast),
            ),
            (
              l10n.dostepnoscPogrubienie,
              takNie(system.accessibilityFeatures.boldText),
              takNie(aplikacja.boldText),
            ),
          ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(nazwa),
              subtitle: Text(l10n.dostepnoscPorownanie(wSystemie, wAplikacji)),
            ),
          odstep,
          Text(l10n.dostepnoscPodglad, style: tekst.titleMedium),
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
          Wrap(
            spacing: wymiary.odstepSredni,
            runSpacing: wymiary.odstepSredni,
            children: [
              for (final projekt in projektyPrzykladowe)
                KafelekPostepu(projekt),
            ],
          ),
        ],
      ),
    );
  }
}

/// Kafelek projektu: koło postępu z liczbą ukończonych zadań, nazwa
/// i opis. Wysokość zależy od treści, więc tekst może rosnąć.
class KafelekPostepu extends StatelessWidget {
  const KafelekPostepu(this.projekt, {super.key});

  final Projekt projekt;

  @override
  Widget build(BuildContext context) {
    final wymiary = context.wymiary;
    final tekst = Theme.of(context).textTheme;
    final kolory = koloryStatusu(context, projekt.status);
    final liczba = NumberFormat.decimalPattern(context.jezykFormatow);
    return SizedBox(
      width: 160,
      child: Card(
        child: Padding(
          padding: EdgeInsets.all(wymiary.odstepDuzy),
          child: Column(
            spacing: wymiary.odstepSredni,
            children: [
              SizedBox.square(
                dimension: 64,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: projekt.ukonczone / projekt.wszystkie,
                        color: kolory.kolor,
                        backgroundColor: kolory.kontener,
                      ),
                    ),
                    // Liczba w kole o stałej średnicy rośnie najwyżej o 30%.
                    // Tę samą informację niesie pełny tekst pod kołem,
                    // więc czytnik ekranu liczbę pomija.
                    ExcludeSemantics(
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.3,
                        child: Text(
                          liczba.format(projekt.ukonczone),
                          style: tekst.titleMedium,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                projekt.nazwa,
                style: tekst.titleSmall,
                textAlign: TextAlign.center,
              ),
              Text(
                context.l10n.arbUkonczono(projekt.ukonczone, projekt.wszystkie),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```

</details>

### Teksty

Dziesięć kluczy z przedrostkiem `dostepnosc`. `dostepnoscTakNie` to `select` z wartościami `tak` i `nie` (opisanymi w `x-wartosci`), a `dostepnoscPorownanie` dostaje dwie gotowe wartości, procent albo stan. Dopisz do `lib/l10n/app_pl.arb`:

```json
  "dostepnoscTytul": "Dostępność wyglądu",
  "@dostepnoscTytul": {"description": "Tytuł ekranu z ustawieniami tekstu i kontrastu (moduł 2.6)", "x-ekran": "EkranDostepnosci, pasek aplikacji"},
  "dostepnoscRozmiarTekstu": "Rozmiar tekstu",
  "@dostepnoscRozmiarTekstu": {"description": "Nagłówek wyboru skali tekstu; także nazwa wiersza w części porównującej ustawienia", "x-ekran": "EkranDostepnosci"},
  "dostepnoscJakWSystemie": "Jak w systemie",
  "@dostepnoscJakWSystemie": {"description": "Opcja rozmiaru tekstu: aplikacja używa skali ustawionej w systemie", "x-ekran": "EkranDostepnosci, rozmiar tekstu"},
  "dostepnoscWysokiKontrast": "Wysoki kontrast",
  "@dostepnoscWysokiKontrast": {"description": "Przełącznik motywu o wyższym kontraście kolorów", "x-ekran": "EkranDostepnosci"},
  "dostepnoscWysokiKontrastOpis": "Ciemniejszy tekst i wyraźniejsze krawędzie. Włączony także wtedy, gdy wysoki kontrast zgłasza system.",
  "@dostepnoscWysokiKontrastOpis": {"description": "Podpis przełącznika wysokiego kontrastu", "x-ekran": "EkranDostepnosci, pod przełącznikiem"},
  "dostepnoscPogrubienie": "Pogrubiony tekst",
  "@dostepnoscPogrubienie": {"description": "Przełącznik grubszego kroju w całej aplikacji; także nazwa wiersza w części porównującej ustawienia", "x-ekran": "EkranDostepnosci"},
  "dostepnoscStan": "System i aplikacja",
  "@dostepnoscStan": {"description": "Nagłówek części, która porównuje ustawienia zgłoszone przez system z tymi, których używa aplikacja", "x-ekran": "EkranDostepnosci"},
  "dostepnoscPorownanie": "System: {wSystemie} · aplikacja: {wAplikacji}",
  "@dostepnoscPorownanie": {
    "description": "Wartość ustawienia zgłoszona przez system i wartość, której używa aplikacja; obie są już sformatowane (procent albo tak/nie)",
    "x-ekran": "EkranDostepnosci, system i aplikacja",
    "placeholders": {
      "wSystemie": {"type": "String", "example": "100%"},
      "wAplikacji": {"type": "String", "example": "150%"}
    }
  },
  "dostepnoscTakNie": "{wartosc, select, tak{włączony} other{wyłączony}}",
  "@dostepnoscTakNie": {
    "description": "Stan ustawienia wysokiego kontrastu albo pogrubienia",
    "x-ekran": "EkranDostepnosci, system i aplikacja",
    "placeholders": {
      "wartosc": {"type": "String", "x-wartosci": ["tak", "nie"]}
    }
  },
  "dostepnoscPodglad": "Podgląd",
  "@dostepnoscPodglad": {"description": "Nagłówek części ekranu z przykładowymi przyciskami i kafelkami projektów", "x-ekran": "EkranDostepnosci"}
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "dostepnoscTytul": "Visual accessibility",
  "dostepnoscRozmiarTekstu": "Text size",
  "dostepnoscJakWSystemie": "System default",
  "dostepnoscWysokiKontrast": "High contrast",
  "dostepnoscWysokiKontrastOpis": "Darker text and clearer edges. Also on when the system asks for high contrast.",
  "dostepnoscPogrubienie": "Bold text",
  "dostepnoscStan": "System and app",
  "dostepnoscPorownanie": "System: {wSystemie} · app: {wAplikacji}",
  "dostepnoscTakNie": "{wartosc, select, tak{on} other{off}}",
  "dostepnoscPodglad": "Preview"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "dostepnoscTytul": "إمكانية الوصول في المظهر",
  "dostepnoscRozmiarTekstu": "حجم النص",
  "dostepnoscJakWSystemie": "مثل النظام",
  "dostepnoscWysokiKontrast": "تباين عالٍ",
  "dostepnoscWysokiKontrastOpis": "نص أغمق وحواف أوضح. يُفعَّل أيضًا عندما يطلب النظام تباينًا عاليًا.",
  "dostepnoscPogrubienie": "نص عريض",
  "dostepnoscStan": "النظام والتطبيق",
  "dostepnoscPorownanie": "النظام: {wSystemie} · التطبيق: {wAplikacji}",
  "dostepnoscTakNie": "{wartosc, select, tak{مفعَّل} other{غير مفعَّل}}",
  "dostepnoscPodglad": "معاينة"
```

Potem jak zawsze `flutter gen-l10n` i `dart run tool/generuj_pseudo.dart`, a dla nowych providerów `dart run build_runner build`.

### Uruchomienie

```console
$ flutter run -d chrome -t lib/m2_6/dostepnosc.dart
```

Włącz wysoki kontrast i zmień rozmiar czcionki strony z konsoli przeglądarki (sekcja 1). Porównanie pokazuje „System: 200% · aplikacja: 200%” i „System: wyłączony · aplikacja: włączony”. Treść ma tekst dwa razy większy, a tytuł na pasku tylko o jedną trzecią: to ograniczenie `AppBar` z sekcji 2.

![Ekran dostępności po polsku, jasny motyw wysokiego kontrastu, skala czcionki przeglądarki 200%: treść dwukrotnie powiększona, tytuł na pasku mniejszy](img/m2_6_tekst_200.png)

## 8. Testy

### Pomocnicze funkcje

`test/m2_6/pomocnicze.dart` uruchamia ekran w wybranym języku, skórce, trybie motywu i rozmiarze okna. Skórkę i tryb zapisuje w preferencjach przed `pumpWidget`, jak użytkownik, który wybrał je wcześniej. Dwie funkcje są nowe. `ucieteTeksty` zbiera teksty treści, które nie zmieściły się w limicie linii:

```dart nocheck
List<String> ucieteTeksty(WidgetTester tester) {
  final teksty = find.descendant(
    of: find.byType(ListView),
    matching: find.byType(RichText),
  );
  return [
    for (final akapit in tester.renderObjectList<RenderParagraph>(teksty))
      if (akapit.didExceedMaxLines) akapit.text.toPlainText(),
  ];
}
```

Przepełniony `Column` zgłasza błąd, ale tekst ucięty wielokropkiem (`overflow: TextOverflow.ellipsis` albo `maxLines`) nie zgłasza niczego. Dla użytkownika to ta sama utrata treści, więc test musi szukać jej sam: `RenderParagraph.didExceedMaxLines` mówi, czy akapit się zmieścił. Pasek aplikacji jest pominięty, bo jego tytuł Flutter ogranicza celowo.

`przejrzyjEkran` przewija listę od góry do końca po 300 px i przy każdym kroku zbiera wyjątki (`tester.takeException`) i ucięte teksty. Bez przewijania test widziałby tylko część ekranu, bo `ListView` buduje tylko widoczne elementy.

<details><summary>Pełny plik: <code>test/m2_6/pomocnicze.dart</code> (105 linii)</summary>

```dart
// plik: test/m2_6/pomocnicze.dart
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_4/jezyk.dart';
import 'package:jezyki_i_motywy/m1_4/preferencje.dart';
import 'package:jezyki_i_motywy/m2_3/tryb_motywu.dart';
import 'package:jezyki_i_motywy/m2_4/wybrany_akcent.dart';
import 'package:jezyki_i_motywy/m2_5/wybrana_skorka.dart';
import 'package:jezyki_i_motywy/m2_6/aplikacja_dostepnosci.dart';
import 'package:jezyki_i_motywy/m2_6/dostepnosc.dart';
import 'package:jezyki_i_motywy/m2_6/ustawienia_dostepnosci.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m2_5/pomocnicze.dart';

export '../m2_5/pomocnicze.dart' show wbudowane, wczytajSkorkiRaz;

/// Preferencje jak w main() modułu 2.6.
Future<SharedPreferencesWithCache> preferencjeDostepnosci() =>
    SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {
          WybranyJezyk.klucz,
          WybranyMotyw.klucz,
          ...WybranyAkcent.klucze,
          WybranaSkorka.klucz,
          SkorkaZAdresu.klucz,
          ...UstawieniaDostepnosci.klucze,
        },
      ),
    );

/// Uruchamia ekran dostępności w danym języku, skórce i trybie motywu.
Future<SharedPreferencesWithCache> uruchom(
  WidgetTester tester, {
  String jezyk = 'pl',
  String skorka = 'domyslna',
  ThemeMode tryb = ThemeMode.light,
  Size rozmiar = const Size(800, 1600),
  SharedPreferencesWithCache? preferencje,
}) async {
  tester.platformDispatcher.localesTestValue = [Locale(jezyk)];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  tester.view.physicalSize = rozmiar;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final zapis = preferencje ?? await preferencjeDostepnosci();
  await zapis.setString(WybranaSkorka.klucz, skorka);
  await zapis.setString(WybranyMotyw.klucz, tryb.name);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencjeProvider.overrideWithValue(zapis),
        wbudowaneSkorkiProvider.overrideWithValue(wbudowane),
      ],
      child: const AplikacjaDostepnosci(ekran: EkranDostepnosci()),
    ),
  );
  await tester.pumpAndSettle();
  return zapis;
}

/// Kontekst ekranu: motyw i MediaQuery, które on widzi.
BuildContext ekran(WidgetTester tester) =>
    tester.element(find.byType(EkranDostepnosci));

/// Motywy z providera, z którego korzysta rama.
MotywyDostepnosci motywy(WidgetTester tester) =>
    ProviderScope.containerOf(ekran(tester)).read(motywyDostepnosciProvider);

/// Teksty w treści ekranu (bez paska aplikacji) ucięte wielokropkiem
/// albo limitem linii.
List<String> ucieteTeksty(WidgetTester tester) {
  final teksty = find.descendant(
    of: find.byType(ListView),
    matching: find.byType(RichText),
  );
  return [
    for (final akapit in tester.renderObjectList<RenderParagraph>(teksty))
      if (akapit.didExceedMaxLines) akapit.text.toPlainText(),
  ];
}

/// Paleta motywu, który widzi ekran.
ColorScheme schemat(WidgetTester tester) => Theme.of(ekran(tester)).colorScheme;

/// Przewija listę ekranu od góry do końca i przy każdym kroku zbiera
/// wyjątki oraz ucięte teksty. Lista buduje tylko widoczne elementy.
Future<({List<Object> wyjatki, Set<String> uciete})> przejrzyjEkran(
  WidgetTester tester,
) async {
  final wyjatki = <Object>[];
  final uciete = <String>{};
  final lista = find.byType(Scrollable).first;
  while (true) {
    if (tester.takeException() case final wyjatek?) wyjatki.add(wyjatek);
    uciete.addAll(ucieteTeksty(tester));
    final pozycja = tester.state<ScrollableState>(lista).position;
    if (pozycja.pixels >= pozycja.maxScrollExtent) break;
    await tester.drag(lista, const Offset(0, -300));
    await tester.pumpAndSettle();
  }
  return (wyjatki: wyjatki, uciete: uciete);
}
```

</details>

### Tekst 200% w każdej skórce i języku

Test uruchamia ekran dla trzech skórek, trzech języków i dwóch rozmiarów okna (800 × 600 i 400 × 800), ze skalą 2,0 z systemu:

```dart nocheck
            tester.platformDispatcher.textScaleFactorTestValue = 2;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
            await uruchom(
              tester,
              jezyk: jezyk,
              skorka: skorka,
              rozmiar: rozmiar,
            );
            final wynik = await przejrzyjEkran(tester);
            expect(wynik.wyjatki, isEmpty);
            expect(wynik.uciete, isEmpty);
```

Testy rysują tekst czcionką testową `FlutterTest`, w której każdy znak jest kwadratem o boku równym rozmiarowi czcionki ([moduł 1.7](../01-jezyki/07-proces.md)). Tekst w niej jest więc szerszy niż w Roboto i testy szerokości są pesymistyczne: co mieści się w czcionce testowej, w zwykłym kroju tekstowym prawie zawsze też się zmieści (znaki szersze niż kwadrat to rzadkość). Działa to też w drugą stronę: ten sam pomiar dla ekranów z modułów 2.2–2.5 przy oknie 400 px wykazuje ucięte tytuły pasków i etykietę pola „Adres pliku JSON (https)” już przy skali 1,0, bo w czcionce testowej nie mieszczą się w ogóle.

### Kontrast, etykiety i cele kliknięcia

`meetsGuideline` sprawdza drzewo semantyki i wyrenderowany obraz według gotowych wytycznych. Pokazał je już [moduł 3.2 części 2](../../02-riverpod/03-testy/02-testy-widgetow.md); tu ważne jest, że w tym projekcie działają dla każdej kombinacji wyglądu. Testy przechodzą przez trzy skórki, dwie jasności, zwykły i wysoki kontrast oraz trzy języki, czyli 36 testów:

```dart nocheck
              await expectLater(tester, meetsGuideline(textContrastGuideline));
              await expectLater(
                tester,
                meetsGuideline(labeledTapTargetGuideline),
              );
```

Co sprawdzają gotowe wytyczne (`accessibility.dart` w `flutter_test`):

| Wytyczna | Sprawdza | Próg |
|---|---|---|
| `textContrastGuideline` | kontrast każdego tekstu z tłem, na podstawie pikseli zrzutu | 4,5:1; duży tekst (od 18 px albo od 14 px pogrubiony) 3:1 |
| `labeledTapTargetGuideline` | czy każdy element z akcją dotknięcia ma etykietę | |
| `androidTapTargetGuideline` | rozmiar celów z akcją dotknięcia | 48 × 48 |
| `iOSTapTargetGuideline` | jak wyżej | 44 × 44 |
| `MinimumTapTargetGuideline(size:, link:)` | jak wyżej, własny rozmiar | dowolny |

`textContrastGuideline` jest dla dużego tekstu łagodniejsza niż WCAG. Norma podaje progi 18 i 14 w punktach, czyli około 24 i 18,7 px, a Flutter porównuje je z pikselami logicznymi. Tekst 20 px z kontrastem 3,5:1 przejdzie więc test, a WCAG AA nie spełni.

Wytyczna rozmiaru pomija węzły ukryte, linki i elementy przycięte krawędzią ekranu albo przewijanej listy. Próg WCAG 24 × 24 to własna instancja `MinimumTapTargetGuideline`, a desktopowe rozmiary kontrolek daje wariant `TargetPlatformVariant.desktop()`, który uruchamia test z `debugDefaultTargetPlatformOverride` ustawionym kolejno na macOS, Linuksa i Windows:

```dart nocheck
    for (final skorka in skorki) {
      testWidgets('cele kliknięcia co najmniej 24×24: $skorka', (tester) async {
        final semantyka = tester.ensureSemantics();
        await uruchom(tester, skorka: skorka);
        await expectLater(tester, meetsGuideline(celKlikniecia24));
        semantyka.dispose();
      }, variant: TargetPlatformVariant.desktop());
    }
```

Test z `androidTapTargetGuideline` obejmuje tylko skórki „domyślna” i „marka”. Dla skórki kompaktowej kończy się błędem:

```text
Expected: Tappable objects should be at least Size(48.0, 48.0)
  Actual: <Instance of 'WidgetTester'>
   Which: SemanticsNode#31(Rect.fromLTRB(0.0, 0.0, 132.6, 40.0), actions: [focus, tap], flags:
```

To nie jest błąd testu, tylko ta sama obserwacja co w sekcji 6: gęstość kompaktowa nie nadaje się na ekran dotykowy.

### Fokus i motywy

Fokus testuje się tak jak używa go użytkownik: test naciska Tab, aż fokus trafi na przycisk „Zapisz”, i sprawdza obrys w `Material` przycisku dla każdej skórki i jasności: szerokość 2 i kontrast z `surface` powyżej 3:1. Zostaje reszta ramy: wybrana skala i powrót do systemowej, wybór `highContrastTheme` z przełącznika i z systemu (`FakeAccessibilityFeatures(highContrast: true)` w `accessibilityFeaturesTestValue`), start z zapisanymi ustawieniami.

> **Pułapka:** `expect(Theme.of(ekran), motywy.kontrastowe.jasny)` nie przechodzi nawet wtedy, gdy `MaterialApp` wybrał właściwy motyw: `Expected: ThemeData:<ThemeData#1877b>`, `Actual: ThemeData:<ThemeData#b8b15>`. `Theme.of` zwraca kopię motywu z typografią dopasowaną do pisma języka (`ThemeData.localize`), a podczas przejścia motywów nawet obiekt pośredni. Porównuj palety: `Theme.of(ekran).colorScheme` z `motywy.kontrastowe.jasny.colorScheme` (funkcja `schemat` w pomocniczych).

```console
$ flutter test -j 2 test/m2_6
00:03 +96: All tests passed!
```

## Ćwiczenia

### Ćwiczenie 1: Ciemny i kontrastowy (Przewidź wynik)

Aplikacja ma `theme`, `darkTheme` i `highContrastTheme`, ale nie ma `highContrastDarkTheme`. Użytkownik ma ciemny motyw i włączony wysoki kontrast. Który motyw dostanie ekran?

<details><summary>Odpowiedź</summary>

Zwykły `darkTheme`, bez wysokiego kontrastu. `_themeBuilder` w `app.dart` sprawdza najpierw tryb ciemny: `highContrastDarkTheme` jest `null`, więc wybiera `darkTheme`, i do `highContrastTheme` już nie dochodzi. Jasny motyw kontrastowy w ciemnym trybie byłby zresztą równie złym wyborem. Wniosek: motywy kontrastowe podawaj zawsze parami, jak `motywyDostepnosci`.

</details>

### Ćwiczenie 2: Kafelek o stałej wysokości (Znajdź błąd)

Kafelek z pliku `lib/m2_6/cwiczenie_kafelek.dart` wygląda dobrze przy zwykłym tekście. Co się stanie przy skali 200% i jak to naprawić?

```dart
// plik: lib/m2_6/cwiczenie_kafelek.dart
import 'package:material_ui/material_ui.dart';

import '../m2_2/statusy.dart';
import '../wspolne/tokeny.dart';

/// Ćwiczenie 2: kafelek, który przy powiększonym tekście się psuje.
class KafelekZBledem extends StatelessWidget {
  const KafelekZBledem(this.projekt, {super.key});

  final Projekt projekt;

  @override
  Widget build(BuildContext context) {
    final wymiary = context.wymiary;
    return SizedBox(
      width: 160,
      height: 120,
      child: Card(
        child: Padding(
          padding: EdgeInsets.all(wymiary.odstepDuzy),
          child: Column(
            spacing: wymiary.odstepSredni,
            children: [
              Text(
                projekt.nazwa,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              LinearProgressIndicator(
                value: projekt.ukonczone / projekt.wszystkie,
              ),
              Text('${projekt.ukonczone}/${projekt.wszystkie}'),
            ],
          ),
        ),
      ),
    );
  }
}
```

<details><summary>Odpowiedź</summary>

`SizedBox(height: 120)` ustala wysokość, a dwa teksty przy skali 2,0 potrzebują więcej miejsca. `Column` się przepełnia i w trybie debug rysuje żółto-czarny pas, a test dostaje błąd:

```text
A RenderFlex overflowed by 100 pixels on the bottom.
```

Usuń `height`: wysokość kafelka wynika wtedy z treści, jak w `KafelekPostepu`. Gdyby stała wysokość była konieczna (np. kafelki w siatce o równych wierszach), treść musiałaby się przewijać albo układ musiałby zmienić liczbę kolumn, ale nie wolno ograniczyć skali całego kafelka. Druga drobniejsza wada: `'${projekt.ukonczone}/${projekt.wszystkie}'` to tekst sklejony w kodzie, którego nie przetłumaczysz ani nie przeczyta poprawnie czytnik ekranu; `KafelekPostepu` używa `arbUkonczono`.

</details>

### Ćwiczenie 3: Ikony rosną z tekstem (Zadanie)

Przycisk z ikoną i tekstem przy skali 200% ma duży tekst i małą ikonę. Napisz `ThemeData zIkonamiRosnacymi(ThemeData motyw)` w `lib/m2_6/cwiczenie_ikony.dart`, po której ikony rosną razem z tekstem. Test: ikona w `Scaffold` przy skali 2,0 ma 48 × 48.

<details><summary>Rozwiązanie referencyjne</summary>

```dart
// plik: lib/m2_6/cwiczenie_ikony.dart
import 'package:material_ui/material_ui.dart';

/// Ćwiczenie 3: ikony rosną razem z tekstem.
ThemeData zIkonamiRosnacymi(ThemeData motyw) => motyw.copyWith(
  iconTheme: motyw.iconTheme.copyWith(applyTextScaling: true),
  primaryIconTheme: motyw.primaryIconTheme.copyWith(applyTextScaling: true),
);
```

`applyTextScaling` w `IconThemeData` mówi ikonie, żeby rozmiar przepuściła przez `MediaQuery.textScalerOf`. `copyWith` zachowuje kolor i rozmiar z motywu. Zastanów się, gdzie tego nie chcesz: ikona w przycisku o stałym rozmiarze, np. `IconButton` na pasku aplikacji, nie ma miejsca, żeby urosnąć.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Uwagi |
|---|---|---|
| `MediaQuery.textScalerOf` | skala tekstu | `textScaleFactor` przestarzałe od 3.16 |
| `TextScaler.scale(rozmiar)` | rozmiar po skalowaniu | nieliniowe tylko na Androidzie 14+ |
| `TextScaler.linear(x)` | stała skala | wybór w aplikacji |
| `withClampedTextScaling` | ogranicza skalę w poddrzewie | tylko gdy treść jest też w pełnym rozmiarze |
| `IconThemeData(applyTextScaling: true)` | ikony rosną z tekstem | domyślnie nie rosną |
| `highContrastTheme`, `highContrastDarkTheme` | motywy przy `highContrast` | podawaj parą |
| `contrastLevel: 1.0` | paleta wysokiego kontrastu z tego samego koloru | moduł 2.1 |
| `MediaQuery` nad `MaterialApp` | własne ustawienia jak systemowe | pod `MaterialApp` za późno na wybór motywu |
| `MediaQuery.boldTextOf` | prośba o pogrubienie | `Text` sam, `RichText` nie |
| macOS | skala zawsze 1,0, bez flag | `FlutterEngine.mm` |
| Linux | skala, kontrast, ruch z GNOME | przez portal XDG |
| web | skala z `<html>`, kontrast z `forced-colors` | pogrubienia brak |
| `visualDensity`, `materialTapTargetSize` | rozmiar kontrolek i celów | desktop: kompaktowo i bez dopełnienia |
| `BorderSide.strokeAlignOutside` | obrys na zewnątrz | widoczny fokus bez zmiany rozmiaru |
| `RenderParagraph.didExceedMaxLines` | tekst ucięty | ucięcie nie zgłasza błędu |
| `textScaleFactorTestValue` | skala w teście | `clearTextScaleFactorTestValue` |
| `accessibilityFeaturesTestValue` | flagi w teście | `FakeAccessibilityFeatures` |
| `meetsGuideline(…)` | wytyczne dostępności | potrzebuje `ensureSemantics` |
| `MinimumTapTargetGuideline` | własny minimalny cel | WCAG 2.5.8: 24 × 24 |
| `TargetPlatformVariant.desktop()` | test dla macOS, Linuksa i Windows | rozmiary jak na desktopie |

## Podsumowanie

1. Na macOS system nie przekazuje Flutterowi ani skali tekstu, ani flag dostępności; Linux przekazuje skalę, kontrast i ruch, web skalę, kontrast i ruch. Pogrubienia nie przekazuje żaden z nich. Dlatego aplikacja ma własne ustawienia: kontrast i pogrubienie dokładają do systemowych, a skala tekstu zastępuje systemową.
2. Skalę tekstu opisuje `TextScaler`. Ograniczaj ją tylko tam, gdzie ta sama treść jest też w pełnym rozmiarze, jak Flutter w tytule `AppBar`. Ikony rosną z tekstem tylko z `applyTextScaling`.
3. Motywy wysokiego kontrastu to ta sama paleta z `contrastLevel` 1,0, podana parą jako `highContrastTheme` i `highContrastDarkTheme`. Przełącznik w aplikacji działa przez `MediaQuery` nad `MaterialApp`.
4. Rozmiar celów zależy od platformy i gęstości; gęstość kompaktowa nie nadaje się na ekran dotykowy. Domyślny fokus Material 3 jest prawie niewidoczny, więc motyw dostaje obrys 2 px w kolorze `onSurface`.
5. Testy uruchamiają ekran przy tekście 200% i szukają zarówno błędów układu, jak i uciętych tekstów, a Guideline API sprawdza kontrast, etykiety i cele w każdej skórce, jasności i języku.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.5 Skórki z pliku](05-skorki.md) · **Następny moduł:** [2.7 Testy golden](07-golden.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
