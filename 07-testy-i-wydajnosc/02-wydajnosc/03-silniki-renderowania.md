---
id: "2.3"
title: "Silniki renderowania: Impeller, Skia, CanvasKit i Skwasm"
difficulty: "intermediate"
section: "02-wydajnosc"
prerequisites:
  - "Klatka i zacięcia"
  - "JavaScript czy WebAssembly"
---

# 2.3 Silniki renderowania: Impeller, Skia, CanvasKit i Skwasm

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Klatka i zacięcia](02-klatka-i-zaciecia.md); z [części 5](../../README.md#część-5-flutter-w-przeglądarce) moduł [JavaScript czy WebAssembly](../../05-web/01-przegladarka/01-js-czy-wasm.md) oraz [Rozmiar i start](../../05-web/03-wdrozenie/01-rozmiar-i-start.md)
- **Cele nauki:**
  1. Rozróżniać renderery używane przez Fluttera 3.50 na macOS, Linuksie i w Chrome (**Impeller**, **CanvasKit**, **Skwasm**) i wiedzieć, jaką rolę gra w nich biblioteka **Skia**
  2. Wiedzieć, dlaczego Impeller eliminuje zacięcia przy pierwszej kompilacji shaderów (shader compilation jank), a na co uważać na Linuksie i w przeglądarce
  3. Interpretować realne pomiary rozmiaru, czasu pierwszej klatki i płynności przewijania między CanvasKit a Skwasm w Chrome

---

Ta sama aplikacja `katalog_perf` działa na trzech platformach z różnymi silnikami rasteryzacji. Kiedy w DevTools widzisz skok `rasterDuration`, przyczyna zależy od tego, **jaki silnik rysuje klatkę**.

Kilka pojęć przed tabelą. **Rasteryzacja** to zamiana opisu („prostokąt z cieniem, na nim napis”) na piksele. **Shader** to mały program wykonywany przez kartę graficzną, który liczy kolor pikseli. Zanim karta go użyje, sterownik musi go skompilować. Jeśli dzieje się to w trakcie animacji, klatka się spóźnia: to właśnie *shader compilation jank*. **Skia** to biblioteka grafiki 2D Google'a, poprzedni renderer Fluttera, która tworzy shadery w miarę potrzeb. **Impeller** to renderer napisany dla Fluttera z zamkniętym, znanym z góry zestawem shaderów.

| Platforma | Domyślny silnik (Flutter 3.50) | API GPU | Co widać w pomiarach |
|---|---|---|---|
| **macOS** | **Impeller** | Metal | Wszystkie shadery kompilowane z góry podczas buildu — brak zacięć przy pierwszym otwarciu animacji lub cienia |
| **Linux** (GTK) | **Impeller** | OpenGL / OpenGLES | Ten sam renderer co na macOS, inne API; w kontenerze Xvfb (`softpipe`) rasteryzacja idzie programowo po CPU |
| **Chrome (JS)** | **CanvasKit** | WebGL | Większa paczka (`canvaskit.wasm` 5,46 MB + `main.dart.js` 2,93 MB), jeden wątek główny |
| **Chrome (`--wasm`)** | **Skwasm** | WebGL | Mniejsza paczka (`skwasm.wasm` 3,61 MB + `main.dart.wasm` 2,26 MB), szybszy start; z COOP/COEP rysowanie w osobnym Web Workerze |

CanvasKit i Skwasm to nie osobne renderery od zera, tylko Skia skompilowana do WebAssembly. Różnią się sposobem połączenia z kodem Darta: CanvasKit współpracuje z aplikacją skompilowaną do JavaScriptu, Skwasm z aplikacją skompilowaną przez `--wasm`. Na desktopie Skii nie usunięto do końca: Impellera można jeszcze wyłączyć (macOS: `FLTEnableImpeller` ustawione na `false` w `Info.plist`; Linux: `fl_dart_project_set_enable_impeller(project, FALSE)` w kodzie runnera), co przydaje się, gdy chcesz sprawdzić, czy błąd w rysowaniu pochodzi z renderera.

## 1. Pomiar `katalog_perf` w Chrome (Skwasm) i na macOS (Impeller)

Zbudowanie `katalog_perf` poleceniami `flutter build macos --profile` oraz `flutter build web --wasm --no-web-resources-cdn` daje konkretne liczby (Mac Apple Silicon, Chrome 159 headless, lokalny serwer bez kompresji):

- **macOS (`--profile`, Impeller):** paczka `katalog_perf.app` zajmuje **64,9 MB** (AOT arm64 + silnik Impeller/Metal).
- **Chrome — rozmiary niekompresowane:**
  - ścieżka JS + CanvasKit: `main.dart.js` **2 933 164 B** + `chromium/canvaskit.wasm` **5 463 539 B**;
  - ścieżka `--wasm` + Skwasm: `main.dart.wasm` **2 261 585 B** + `skwasm.wasm` **3 612 593 B** (ponad 2,5 MB mniej przed kompresją).
- **Chrome Skwasm (mediana 3 przebiegów przez DevTools):**
  - pierwsza klatka na zimno: **159 ms** (`FCP`: 164 ms), przesłane **6,17 MB** (12 plików);
  - pierwsza klatka na ciepło (z pamięci podręcznej): **93 ms**;
  - przewijanie listy 500 wpisów: **60,0 kl./s**, mediana klatki **16,7 ms**, p95 **16,7 ms**, **0** długich klatek.

Szczegółowe porównanie CanvasKit vs Skwasm z kompresją gzip/brotli i dławieniem CPU×6 znajdziesz w [module 1.1 części 5](../../05-web/01-przegladarka/01-js-czy-wasm.md).

## 2. Co oznacza to w praktyce dla optymalizacji

1. **Impeller na macOS** usuwa klasyczne przycięcia pierwszego rysowania shaderów (np. pierwsze rozwinięcie cienia czy efektu rozmycia), ale dziesiątki niepotrzebnych `saveLayer` (`Opacity`) w każdej klatce nadal kosztują.
2. **Na Linuksie** też działa Impeller, przez OpenGL lub OpenGL ES. Shadery na Metalu są skompilowane już przy budowaniu, natomiast na OpenGL sterownik kompiluje gotowe źródła w czasie działania, więc nie zakładaj identycznego zachowania jak na Macu i mierz na obu. W kontenerach CI na `Xvfb` ze sterownikiem `softpipe` rasteryzację wykonuje procesor, dlatego testy tam sprawdzają działanie i goldeny, a nie docelową płynność.
3. **Skwasm w Chrome** zyskuje najwięcej przy włączonych nagłówkach `COOP: same-origin` i `COEP: require-corp` (lub `credentialless`), bo przenosi rasteryzację na osobny Web Worker — pamiętaj jednak o wpływie tych nagłówków na `drift` ([web 2.4](../../05-web/02-interop/04-dane.md)). `COOP` i `COEP` to nagłówki HTTP, które odcinają stronę od innych okien i obcych zasobów bez wyraźnej zgody. Przeglądarka pozwala dopiero wtedy na współdzielenie pamięci między wątkami, którego Skwasm potrzebuje.

## Ćwiczenia

### Ćwiczenie 1: Dlaczego nie mierzymy FPS w kontenerze Podman na Xvfb?

Jeśli uruchomisz aplikację linuksową w kontenerze Podmana na `Xvfb` z `LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=softpipe`, dlaczego pomiar czasu klatki nie mówi nic o wydajności na komputerze z kartą graficzną?

<details><summary>Odpowiedź</summary>

`softpipe` to programowa implementacja OpenGL, która rysuje na procesorze, bez udziału GPU. Czas rasteryzacji bywa wtedy wielokrotnie dłuższy i zależy od CPU, więc nie da się go przeliczyć na wynik z kartą graficzną. Kontener z Xvfb służy do testów funkcjonalnych, budowania paczek i testów golden, a nie do benchmarków FPS.

</details>

### Ćwiczenie 2: Kiedy Skwasm działa jednowątkowo?

Co wypisuje Chrome w konsoli, gdy serwujesz build `--wasm` bez nagłówków `Cross-Origin-Opener-Policy` i `Cross-Origin-Embedder-Policy`?

<details><summary>Odpowiedź</summary>

Skwasm działa wtedy w trybie jednowątkowym (bez Web Workera) i loguje ostrzeżenie: `Flutter Web: Skwasm uses multi-threading and web workers for better performance, but your page needs to be cross-origin isolated to support multi-threading. Skwasm will run in single-threaded mode.`

</details>

## Ściągawka

| Silnik | Platforma | Najważniejsza cecha |
|---|---|---|
| Impeller | macOS (domyślnie) | Prekompilowane shadery Metal, brak zacięć pierwszego rysowania |
| Impeller | Linux (GTK, domyślnie) | OpenGL/OpenGLES; uwaga na brak GPU w Xvfb |
| CanvasKit | Chrome (build JS) | Zgodny ze starszymi przeglądarkami, większy plik `.wasm` |
| Skwasm | Chrome (build `--wasm`) | Mniejszy plik `.wasm`, szybszy start, opcjonalny wątek Web Worker (COOP/COEP) |

## Podsumowanie

1. Ten sam kod Fluttera 3.50 trafia na różne silniki graficzne: Impellera (macOS i Linux) oraz CanvasKit albo Skwasm (Chrome), czyli Skię skompilowaną do WebAssembly.
2. W `katalog_perf` przejście na `--wasm` (Skwasm) zmniejsza paczkę o ponad 2,5 MB przed kompresją i daje start na zimno w 159 ms (93 ms na ciepło).
3. Zawsze mierz wydajność na docelowej platformie z prawdziwym GPU — nigdy na programowym sterowniku `softpipe` w kontenerze.
4. W [module 2.4](04-pamiec.md) zajmiesz się pamięcią i automatycznym wykrywaniem wycieków za pomocą `leak_tracker`.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.2 Klatka i zacięcia](02-klatka-i-zaciecia.md) · **Następny moduł:** [2.4 Pamięć i leak_tracker](04-pamiec.md) · [Spis treści](../../README.md#część-7-testy-i-wydajność)
