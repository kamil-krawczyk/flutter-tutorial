---
id: "3.2"
title: "Shadery FragmentProgram"
difficulty: "advanced"
section: "03-rysowanie"
prerequisites:
  - "CustomPainter: rysowanie na płótnie"
---

# 3.2 Shadery `FragmentProgram`

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** [CustomPainter: rysowanie na płótnie](01-custom-painter.md)
- **Cele nauki:**
  1. Napisać shader fragmentów GLSL zgodny z `flutter/runtime_effect.glsl` i zadeklarować go w `pubspec.yaml`
  2. Przekazywać uniformy z motywu (`Color.r/.g/.b/.a`) oraz czas animacji do `FragmentShader` i poprawnie wywoływać `shader.dispose()`
  3. Zrozumieć różnice w kompilacji i wykonaniu shaderów między macOS (Impeller / Metal) a przeglądarką Chrome (CanvasKit i Skwasm)
  4. Przetestować ładowanie i sterowanie animacją shadera w teście widgetów

---

`CustomPainter` rysuje kształty wektorowe — linie, ścieżki, koła. Gdy jednak chcesz obliczyć kolor **każdego piksela** osobno (miękkie fale, proceduralny szum, załamanie światła, rozmycie kierunkowe), pętla po pikselach na procesorze (CPU) nie zmieści się w 16,6 ms na klatkę. Od tego jest karta graficzna (GPU) i **shadery fragmentów** (`FragmentProgram` z `dart:ui`). Shader fragmentu to funkcja uruchamiana osobno dla każdego piksela, równolegle dla tysięcy naraz: dostaje swoje współrzędne i zwraca kolor. Nie zna wyników dla sąsiednich pikseli ani tego, co policzyła w poprzedniej klatce.

Po shader sięga się rzadko. Gradient, rozmycie czy cień mają gotowe odpowiedniki, tańsze w utrzymaniu, bo nie wymagają drugiego języka. Własny program dla GPU opłaca się wtedy, gdy efektu nie da się złożyć z kształtów, a ma się zmieniać w każdej klatce. Trudność leży mniej w samym GLSL, a bardziej na styku z Dartem: dane przechodzą jako ponumerowane liczby, zamiana kolejności nie daje błędu kompilacji, a zasób po stronie silnika trzeba zwolnić ręcznie.

Flutter kompiluje twój plik `.frag` w czasie budowania (narzędziem `impellerc` wewnątrz SDK) do formatu odpowiedniego dla docelowego silnika graficznego:
- na **macOS** (Impeller) shader trafia do kodu Metal (MSL),
- w **Chrome** (zarówno w buildzie JavaScript z CanvasKit, jak i w buildzie `--wasm` ze Skwasm) shader jest tłumaczony do SkSL / GLSL dla WebGL.

Piszesz więc jeden plik GLSL, a kod Darta jest na obu platformach ten sam.

## 1. Klucze tłumaczeń i deklaracja w `pubspec.yaml`

Dopisz klucze z prefiksem `shadery` do trzech plików ARB.

Dopisz do `lib/l10n/app_pl.arb`:

```json
  "shaderyTytul": "Shader GLSL (FragmentProgram)",
  "@shaderyTytul": {
    "description": "Tytuł ekranu z shaderem w module 3.2"
  },
  "shaderyBlad": "Nie udało się załadować shadera.",
  "@shaderyBlad": {
    "description": "Komunikat błędu ładowania FragmentProgram"
  },
  "shaderyWstrzymaj": "Wstrzymaj falę",
  "@shaderyWstrzymaj": {
    "description": "Przycisk zatrzymujący animację shadera"
  },
  "shaderyWznow": "Wznów falę",
  "@shaderyWznow": {
    "description": "Przycisk wznawiający animację shadera"
  }
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "shaderyTytul": "GLSL Shader (FragmentProgram)",
  "shaderyBlad": "Failed to load the shader.",
  "shaderyWstrzymaj": "Pause wave",
  "shaderyWznow": "Resume wave"
```

Dopisz do `lib/l10n/app_ar.arb`:

```json
  "shaderyTytul": "مظلل GLSL (FragmentProgram)",
  "shaderyBlad": "تعذر تحميل المظلل.",
  "shaderyWstrzymaj": "إيقاف الموجة",
  "shaderyWznow": "استئناف الموجة"
```

```console
$ flutter gen-l10n
```

W `pubspec.yaml` dodaj sekcję `shaders:` w bloku `flutter:`, żeby narzędzie budujące skompilowało plik `shaders/fala.frag` i dołączyło go do zasobów aplikacji:

```yaml
flutter:
  uses-material-design: true
  generate: true
  shaders:
    - shaders/fala.frag
```

## 2. Jak to działa: własny shader GLSL

Plik `shaders/fala.frag` korzysta z dyrektywy `#include <flutter/runtime_effect.glsl>`, która dostarcza funkcję `FlutterFragCoord()` zwracającą współrzędne aktualnego piksela w jednostkach płótna.

**Uniform** to wartość przekazywana z Darta, jednakowa dla wszystkich pikseli w jednym rysowaniu: rozmiar, czas, kolory. Sam shader liczy niewiele. `uv` to położenie piksela przeskalowane do zakresu od 0 do 1, więc wzór nie zależy od rozmiaru okna. `sin` i `cos` dają fale w zakresie od −1 do 1, a `* 0.5 + 0.5` przesuwa je do 0–1. Ich ważona suma steruje funkcją `mix`, która miesza dwa kolory, i to dodanie `uCzas` sprawia, że fale się poruszają.

Dwie reguły, o których łatwo zapomnieć:
1. **Kolejność uniformów wyznacza indeksy `setFloat`:** `vec2 uRozmiar` zajmuje sloty `0` i `1`, `float uCzas` zajmuje slot `2`, `vec4 uKolorA` zajmuje `3..6`, a `vec4 uKolorB` — `7..10`. Zamiana kolejności w pliku `.frag` psuje więc kod Darta bez żadnego błędu kompilacji. Flutter 3.50 ma też dostęp po nazwie (`shader.getUniformFloat('uCzas').set(...)`, `getUniformVec2`), bezpieczniejszy przy większej liczbie uniformów; ta część zostaje przy indeksach.
2. **Premultiplied alpha na wyjściu:** Flutter oczekuje, że `fragColor` ma kanały RGB pomnożone przez kanał alfa (`vec4(kolor.rgb * kolor.a, kolor.a)`). Dla kolorów w pełni kryjących (`a == 1.0`) nie robi to różnicy, ale dla półprzezroczystych kolorów z motywu brak mnożenia powoduje ciemne obwódki i błędy mieszania.

Zapisz shader jako `shaders/fala.frag`:

```glsl
// plik: shaders/fala.frag
#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uRozmiar;
uniform float uCzas;
uniform vec4 uKolorA;
uniform vec4 uKolorB;

out vec4 fragColor;

void main() {
  vec2 uv = FlutterFragCoord().xy / uRozmiar;
  float fala1 = sin(uv.x * 6.28318 + uCzas * 2.0) * 0.5 + 0.5;
  float fala2 = cos((uv.y * 4.0 - uv.x * 2.0) + uCzas * 1.0) * 0.5 + 0.5;
  float mieszanka = clamp(0.55 * fala1 + 0.45 * fala2, 0.0, 1.0);
  vec4 kolor = mix(uKolorA, uKolorB, mieszanka);
  fragColor = vec4(kolor.rgb * kolor.a, kolor.a);
}
```

## 3. Uniformy z motywu i `FragmentProgram` w Darcie

W `lib/m3_2/shader.dart` ładujemy skompilowany shader raz w `initState` przez `ui.FragmentProgram.fromAsset('shaders/fala.frag')`, tworzymy jedną instancję `FragmentShader` i zwalniamy ją w `dispose()` stanu. W `MalarzShadera` przekazujemy `AnimationController` do `super(repaint: czas)` (jak w ćwiczeniu 1 z [modułu 3.1](01-custom-painter.md)), więc animacja shadera nie wywołuje `build` w każdej klatce. Kontroler działa w pętli (`repeat()`), o ile system nie prosi o ograniczenie ruchu, a jego wartość od 0 do 1 pomnożona przez `2π` trafia do `uCzas`. Ładowanie jest asynchroniczne, więc ekran ma trzy stany (błąd, wskaźnik postępu, gotowy shader), a po `await` sprawdza `mounted`, bo użytkownik mógł już go zamknąć.

We Flutterze 3.50 składowe `Color.r`, `Color.g`, `Color.b` i `Color.a` są już liczbami zmiennoprzecinkowymi w przedziale `0.0..1.0`, więc trafiają prosto do `setFloat` bez dzielenia przez `255.0`.

Fragment metody `paint`:

```dart nocheck
  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, czas.value * 6.283185)
      ..setFloat(3, kolorA.r)
      ..setFloat(4, kolorA.g)
      ..setFloat(5, kolorA.b)
      ..setFloat(6, kolorA.a)
      ..setFloat(7, kolorB.r)
      ..setFloat(8, kolorB.g)
      ..setFloat(9, kolorB.b)
      ..setFloat(10, kolorB.a);

    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }
```

> **Pułapka:** nie wywołuj `shader.dispose()` natychmiast po `canvas.drawRect(...)` wewnątrz `paint()`. W buildzie JavaScript (CanvasKit) `drawRect` zapisuje polecenie do listy rysowania, więc natychmiastowe `dispose()` zwalnia uchwyt shadera przed rasteryzacją i na ekranie pojawia się pusty prostokąt (w buildzie `--wasm` ze Skwasm ten błąd bywa ukryty). Utwórz `FragmentShader` raz w `State` i zwolnij go w `State.dispose()`.

> **Pułapka:** `uCzas` co 6 sekund wraca z `2π` do zera, dlatego obie fale mnożą go przez liczbę całkowitą (`2.0` i `1.0`). Przy mnożniku takim jak `1.4` fala nie wraca do punktu wyjścia i w chwili powrotu widocznie przeskakuje. Druga rzecz do rozważenia przed wdrożeniem: działający shader wymusza nową klatkę przy każdym odświeżeniu ekranu, także gdy użytkownik nic nie robi, a to zużywa baterię laptopa.

<details><summary>Pełny plik: <code>lib/m3_2/shader.dart</code> (162 linie)</summary>

```dart
// plik: lib/m3_2/shader.dart
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

void main() => runApp(
  const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranShadera())),
);

class MalarzShadera extends CustomPainter {
  MalarzShadera({
    required this.shader,
    required this.czas,
    required this.kolorA,
    required this.kolorB,
  }) : super(repaint: czas);

  final ui.FragmentShader shader;
  final Animation<double> czas;
  final Color kolorA;
  final Color kolorB;

  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, czas.value * 6.283185)
      ..setFloat(3, kolorA.r)
      ..setFloat(4, kolorA.g)
      ..setFloat(5, kolorA.b)
      ..setFloat(6, kolorA.a)
      ..setFloat(7, kolorB.r)
      ..setFloat(8, kolorB.g)
      ..setFloat(9, kolorB.b)
      ..setFloat(10, kolorB.a);

    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant MalarzShadera oldDelegate) =>
      oldDelegate.shader != shader ||
      oldDelegate.kolorA != kolorA ||
      oldDelegate.kolorB != kolorB;
}

class EkranShadera extends StatefulWidget {
  const EkranShadera({super.key});

  @override
  State<EkranShadera> createState() => _EkranShaderaState();
}

class _EkranShaderaState extends State<EkranShadera>
    with SingleTickerProviderStateMixin {
  late final AnimationController _kontroler = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );
  ui.FragmentShader? _shader;
  bool _blad = false;
  bool _uruchomiono = false;

  @override
  void initState() {
    super.initState();
    _zaladujShader();
  }

  Future<void> _zaladujShader() async {
    try {
      final program = await ui.FragmentProgram.fromAsset('shaders/fala.frag');
      final shader = program.fragmentShader();
      if (!mounted) {
        shader.dispose();
        return;
      }
      setState(() => _shader = shader);
    } catch (_) {
      if (mounted) setState(() => _blad = true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_uruchomiono) {
      _uruchomiono = true;
      if (!MediaQuery.disableAnimationsOf(context)) {
        _kontroler.repeat();
      }
    }
  }

  @override
  void dispose() {
    _shader?.dispose();
    _kontroler.dispose();
    super.dispose();
  }

  void _przelacz() {
    if (_kontroler.isAnimating) {
      _kontroler.stop();
    } else {
      _kontroler.repeat();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kolory = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.shaderyTytul)),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: _blad
                    ? Center(child: Text(l10n.shaderyBlad))
                    : _shader == null
                    ? const Center(child: CircularProgressIndicator())
                    : RepaintBoundary(
                        child: CustomPaint(
                          painter: MalarzShadera(
                            shader: _shader!,
                            czas: _kontroler,
                            kolorA: kolory.primaryContainer,
                            kolorB: kolory.tertiaryContainer,
                          ),
                        ),
                      ),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton.tonal(
                onPressed: _przelacz,
                child: Text(
                  _kontroler.isAnimating
                      ? l10n.shaderyWstrzymaj
                      : l10n.shaderyWznow,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

</details>

W `State` zwróć uwagę na dwa zabezpieczenia. Animacja startuje w `didChangeDependencies`, bo dopiero tam można czytać `MediaQuery`. Ta metoda uruchamia się jednak ponownie po każdej zmianie zależności, więc flaga `_uruchomiono` pilnuje, żeby np. zmiana motywu nie wznowiła fali, którą użytkownik wstrzymał. Druga sprawa to zamknięcie ekranu w trakcie ładowania: wtedy `mounted` ma wartość `false`, `setState` byłoby błędem, a świeżo utworzony shader trzeba od razu zwolnić, bo `dispose()` stanu już się wykonało i nie zrobi tego za nas.

## 4. macOS (Impeller) a Chrome (CanvasKit i Skwasm)

Ten sam kod kompiluje się i rysuje poprawnie na wszystkich trzech ścieżkach:
- **`flutter build macos --debug -t lib/m3_2/shader.dart`** — Impeller kompiluje `fala.frag` do Metal;
- **`flutter build web -t lib/m3_2/shader.dart`** — build JS (CanvasKit);
- **`flutter build web --wasm -t lib/m3_2/shader.dart`** — build WebAssembly (Skwasm).

Porównanie zrzutów z Chrome: po lewej (jasny, pl) build JavaScript (CanvasKit), po prawej (ciemny, en) build `--wasm` (Skwasm). W obu wariantach `FragmentProgram` działa tak samo i pobiera kolory z aktualnego `ColorScheme`:

![Shader FragmentProgram w Chrome (build JS / CanvasKit, jasny motyw)](img/m3_2_shader_js.png)

![Shader FragmentProgram w Chrome (build Wasm / Skwasm, ciemny motyw)](img/m3_2_shader_wasm_ciemny.png)

## 5. Test widgetów dla shadera

Test nie ocenia, jak fala wygląda, tylko czy shader się ładuje i czy sterowanie nim działa.

W `test/m3_2/shader_test.dart` uruchamiamy `EkranShadera` z włączonym `disableAnimations: true` (dzięki czemu `pumpAndSettle()` nie zablokuje się na zapętlonym `repeat()`) i sprawdzamy, że shader się wczytał, a przycisk przełącza się między „Wznów falę” i „Wstrzymaj falę”:

```dart
// plik: test/m3_2/shader_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interfejs/m3_2/shader.dart';
import 'package:interfejs/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('shader ładuje się i pozwala wstrzymać oraz wznowić falę', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      const ProviderScope(
        child: AplikacjaPrzykladu(
          ekran: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: EkranShadera(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nie udało się załadować shadera.'), findsNothing);
    expect(find.text('Shader GLSL (FragmentProgram)'), findsOneWidget);
    expect(find.text('Wznów falę'), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);

    await tester.tap(find.text('Wznów falę'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Wstrzymaj falę'), findsOneWidget);

    await tester.tap(find.text('Wstrzymaj falę'));
    await tester.pump();
    expect(find.text('Wznów falę'), findsOneWidget);
  });
}
```

Po wznowieniu test używa `pump` z czasem 200 ms zamiast `pumpAndSettle()`, bo kontroler chodzi w pętli i nowe klatki nigdy by się nie skończyły. Napis na przycisku zależy od `isAnimating`, więc te asercje pilnują `_przelacz` i `setState`.

Wczytania shadera pilnuje asercja zaraz po `pumpAndSettle()`: komunikatu o błędzie nie ma. Pozostałe asercje by tego nie wyłapały, bo po błędnej ścieżce w `fromAsset` tytuł i przycisk nadal są na miejscu, a `find.byType(CustomPaint)` z `findsWidgets` zadowala się dowolnym `CustomPaint` w drzewie.

```console
$ flutter analyze
No issues found!
$ flutter test -j 2 test/m3_2/shader_test.dart
00:00 +1: All tests passed!
```

## Ćwiczenia

### Ćwiczenie 1: Indeksy uniformów przy dodaniu `float uSkala`

Załóżmy, że w `shaders/fala.frag` między `uCzas` a `uKolorA` dochodzi `uniform float uSkala;`. Jakie indeksy w `setFloat(...)` zajmą wtedy `uKolorA` i `uKolorB`?

<details><summary>Odpowiedź</summary>

`uRozmiar` nadal zajmuje `0, 1`, `uCzas` zajmuje `2`, nowe `uSkala` zajmuje `3`, więc `uKolorA` przesuwa się na `4, 5, 6, 7`, a `uKolorB` na `8, 9, 10, 11`. Każdy błąd w indeksie (lub pominięcie slotu) powoduje ciche przekłamanie kolorów albo błąd zakresu w czasie wykonania.

</details>

### Ćwiczenie 2: Dlaczego `shaders:` w `pubspec.yaml`, a nie `assets:`?

Co się stanie, jeśli wpiszesz `shaders/fala.frag` w sekcji `assets:` zamiast `shaders:` w `pubspec.yaml`?

<details><summary>Odpowiedź</summary>

Flutter skopiuje surowy tekst GLSL jako zwykły plik bez kompilacji przez `impellerc`. Wywołanie `FragmentProgram.fromAsset('shaders/fala.frag')` rzuci wtedy wyjątek w czasie wykonania, bo silnik oczekuje skompilowanego pakietu binarnego (IPLR), a nie surowego kodu źródłowego GLSL.

</details>

## Ściągawka

| Element | Zastosowanie |
|---|---|
| `shaders: - shaders/plik.frag` w `pubspec.yaml` | Kompilacja GLSL podczas buildu przez `impellerc` |
| `#include <flutter/runtime_effect.glsl>` | Nagłówek Fluttera dostarczający `FlutterFragCoord()` |
| `FragmentProgram.fromAsset(...)` | Asynchroniczne załadowanie skompilowanego programu shadera |
| `program.fragmentShader()` + `setFloat(i, v)` | Utworzenie instancji shadera i ustawienie uniformów w kolejności deklaracji |
| `shader.dispose()` | Obowiązkowe zwolnienie zasobu w `State.dispose()`, nie w `paint()` |
| `vec4(kolor.rgb * kolor.a, kolor.a)` | Premultiplied alpha wymagane przez silnik graficzny Fluttera |

## Podsumowanie

1. Shadery fragmentów (`FragmentProgram`) przenoszą obliczenia pikselowe z CPU na GPU i działają z jednego pliku GLSL zarówno na macOS (Impeller), jak i w Chrome (CanvasKit oraz Skwasm / `--wasm`).
2. Kolory z motywu przekazujesz bezpośrednio przez `Color.r/.g/.b/.a` do `setFloat`, pamiętając o premultiplied alpha w `fragColor`.
3. Zawsze zwalniaj `FragmentShader` przez `dispose()` i przekazuj animację czasu do `super(repaint: ...)` w `CustomPainter`.
4. W [module 3.3](03-render-object.md) zejdziesz do najniższej warstwy układu i malowania w Darcie — napiszesz własny `RenderObject` z obsługą kierunku RTL.

<!-- nawigacja -->

---

**Poprzedni moduł:** [3.1 CustomPainter: rysowanie na płótnie](01-custom-painter.md) · **Następny moduł:** [3.3 Własny RenderObject](03-render-object.md) · [Spis treści](../../README.md#część-6-zaawansowany-interfejs)
