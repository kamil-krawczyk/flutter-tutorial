---
id: "1.2"
title: "Adresy i zachowanie przeglądarki"
difficulty: "intermediate"
section: "01-przegladarka"
prerequisites:
  - "JavaScript czy WebAssembly"
  - "Nawigacja z adresami: go_router"
  - "Języki na webie"
---

# 1.2 Adresy i zachowanie przeglądarki

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [JavaScript czy WebAssembly](01-js-czy-wasm.md); z części 1 [Nawigacja z adresami: go_router](../../01-podstawy/04-nawigacja/02-go-router.md); z części 3 [Języki na webie](../../03-jezyki-i-motywy/01-jezyki/06-web.md)
- **Cele nauki:**
  1. Zbudować stronę z przepisami, w której każdy przepis ma własny adres, i sprawdzić Wstecz, Dalej i odświeżenie w Chrome
  2. Wystawić build serwerem, który dla adresów aplikacji oddaje `index.html`, także w podkatalogu z `--base-href`
  3. Ustawiać tytuł karty dla każdego ekranu tak, żeby był poprawny także po powrocie
  4. Znać zachowania przeglądarki, których oczekuje użytkownik: link otwierany w nowej karcie, prawy klik, zaznaczanie i kopiowanie, Cmd+F, powiększenie, przewijanie klawiaturą
  5. Wiedzieć, co z takiej strony widzi wyszukiwarka, i znać alternatywy

---

Strona z przepisami ma sens tylko wtedy, gdy przepis da się komuś wysłać. Link `http://localhost:8001/przepis/zupa-dyniowa` musi otworzyć zupę dyniową u odbiorcy, przetrwać odświeżenie strony i działać z przyciskami Wstecz i Dalej. Użytkownik przeglądarki oczekuje też rzeczy, o których aplikacja na desktopie nie musi myśleć: kliknięcie z Cmd otwiera link w nowej karcie, prawy klik pokazuje menu linku, a tekst przepisu da się zaznaczyć, skopiować i znaleźć przez Cmd+F.

Aplikacja Fluttera nie dostaje tych zachowań za darmo, bo dla przeglądarki jest przede wszystkim płótnem, na którym nie ma linków ani akapitów. Każde z nich trzeba włączyć osobno, a braki nie wychodzą, dopóki klikasz po aplikacji od strony głównej: ujawnia je dopiero ktoś, kto otworzy link do konkretnego przepisu, odświeży stronę albo spróbuje skopiować składniki.

Router `go_router` i strategię adresów bez krzyżyka znasz z [modułu 4.2 części 1](../../01-podstawy/04-nawigacja/02-go-router.md#6-adresy-w-przeglądarce-i-serwer). Tam odświeżenie strony skończyło się błędem 404 serwera. Tutaj zbudujesz małą stronę z przepisami, napiszesz serwer, który ten problem rozwiązuje, i sprawdzisz w Chrome każde z tych zachowań.

## 1. Strona z przepisami pod własnymi adresami

### Pakiety

Funkcja `usePathUrlStrategy` pochodzi z `flutter_web_plugins`, który jest częścią SDK, ale trzeba go dopisać do zależności ([podstawy 4.2](../../01-podstawy/04-nawigacja/02-go-router.md#6-adresy-w-przeglądarce-i-serwer)). Drugi pakiet, `url_launcher`, daje widget `Link`, który na webie robi z widgetu prawdziwy link (sekcja 5):

```console
$ flutter pub add url_launcher
…
+ url_launcher 6.3.3
…
+ url_launcher_web 2.4.3
…
Changed 8 dependencies!
$ flutter pub add flutter_web_plugins --sdk=flutter
…
Changed 1 dependency!
```

`url_launcher` to pakiet zespołu Fluttera (wydawca `flutter.dev`), licencja BSD-3-Clause, źródła w repozytorium `flutter/packages`. Wersja 6.3.3 jest najnowsza i ma na pub.dev znacznik „WASM ready” (`is:wasm-ready`). Implementację webową dostarcza `url_launcher_web` 2.4.3, który korzysta z `package:web` i `dart:js_interop`; `flutter build web` przykładu z tego modułu drukuje „Wasm dry run succeeded” ([moduł 1.1, sekcja 7](01-js-czy-wasm.md#7-zgodność-z-webassembly-darthtml-a-packageweb)).

```diff
   flutter:
     sdk: flutter
   flutter_riverpod: ^3.5.0
+  flutter_web_plugins:
+    sdk: flutter
   go_router: ^18.2.1
   intl: ^0.20.3
   material_ui: ^1.1.0
   riverpod_annotation: ^4.0.8
   shared_preferences: ^2.5.6
+  url_launcher: ^6.3.3
 
 dev_dependencies:
   flutter_test:
```

### Dane i trasy

Przepisy to stała lista w `lib/m1_2/dane.dart`. To treść strony, a nie teksty interfejsu, więc nie ma jej w ARB; prawdziwa strona pobrałaby ją z serwera. Każdy przepis ma identyfikator `id`, który trafia do adresu:

<details><summary>Pełny plik: <code>lib/m1_2/dane.dart</code> (63 linie)</summary>

```dart
// plik: lib/m1_2/dane.dart
/// Przepis na stronie: identyfikator z adresu, nazwa, czas i treść.
class Przepis {
  const Przepis({
    required this.id,
    required this.nazwa,
    required this.minuty,
    required this.skladniki,
    required this.kroki,
  });

  /// Fragment adresu: `/przepis/<id>`.
  final String id;
  final String nazwa;
  final int minuty;
  final List<String> skladniki;
  final List<String> kroki;
}

/// Kilka przepisów na przykład. To treść strony, nie teksty interfejsu,
/// więc nie ma jej w ARB (prawdziwa strona pobrałaby ją z serwera).
const przepisy = [
  Przepis(
    id: 'zupa-dyniowa',
    nazwa: 'Zupa dyniowa',
    minuty: 40,
    skladniki: ['1 kg dyni', '1 cebula', '2 marchewki', '1 l bulionu'],
    kroki: [
      'Pokrój warzywa w kostkę.',
      'Zalej bulionem i gotuj 25 minut.',
      'Zmiksuj na gładko i dopraw.',
    ],
  ),
  Przepis(
    id: 'placki-z-cukinii',
    nazwa: 'Placki z cukinii',
    minuty: 30,
    skladniki: ['2 cukinie', '2 jajka', '4 łyżki mąki', 'sól i pieprz'],
    kroki: [
      'Zetrzyj cukinię i odciśnij wodę.',
      'Wymieszaj z jajkami i mąką.',
      'Smaż małe placki z obu stron.',
    ],
  ),
  Przepis(
    id: 'risotto-z-pieczarkami',
    nazwa: 'Risotto z pieczarkami',
    minuty: 45,
    skladniki: ['300 g ryżu arborio', '400 g pieczarek', '1 l bulionu'],
    kroki: [
      'Podsmaż pieczarki i odłóż.',
      'Praż ryż, dolewaj bulion po chochli.',
      'Na koniec dodaj pieczarki.',
    ],
  ),
];

/// Przepis o danym identyfikatorze albo null, gdy adres jest zły.
Przepis? znajdzPrzepis(String id) {
  for (final przepis in przepisy) {
    if (przepis.id == id) return przepis;
  }
  return null;
}
```

</details>

Trasy są dwie. Przepis jest trasą podrzędną listy, więc wejście z linku na `/przepis/zupa-dyniowa` buduje stos „lista, a nad nią przepis” i strzałka w pasku aplikacji wraca do listy. `errorBuilder` obsługuje adresy, których router nie zna (`/kontakt`), a `EkranPrzepisu` adres ze złym identyfikatorem (`/przepis/pizza`). Parametr `poczatek` przyda się w testach:

```dart
// plik: lib/m1_2/router.dart
import 'package:go_router/go_router.dart';

import 'ekrany.dart';

/// Trasy strony z przepisami: lista pod `/` i przepis pod `/przepis/<id>`.
/// Przepis jest trasą podrzędną listy, więc wejście wprost na jego adres
/// buduje pod nim listę, a strzałka w pasku aplikacji do niej wraca.
GoRouter utworzRouter({String poczatek = '/'}) => GoRouter(
  initialLocation: poczatek,
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const EkranListy(),
      routes: [
        GoRoute(
          path: 'przepis/:id',
          builder: (context, state) =>
              EkranPrzepisu(id: state.pathParameters['id']!),
        ),
      ],
    ),
  ],
  errorBuilder: (context, state) => EkranBrakuStrony(adres: state.uri.path),
);
```

Punkt wejścia wywołuje `usePathUrlStrategy` przed `runApp`, jak w podstawach. `AplikacjaAdresow` to rama przykładów z [modułu 0.2](../00-start/02-projekt.md#3-tłumaczenia-i-rama-przykładów) w wersji z routerem: te same motywy, języki i wymuszanie przez `--dart-define`. Opcjonalne włączenie semantyki omówi sekcja 5:

```dart
// plik: lib/m1_2/adresy.dart
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/wybor_jezyka.dart';
import 'router.dart';

void main() {
  // Adresy bez krzyżyka: /przepis/zupa-dyniowa zamiast /#/przepis/zupa-dyniowa.
  usePathUrlStrategy();
  runApp(ProviderScope(child: AplikacjaAdresow(router: utworzRouter())));
  // --dart-define=SEMANTYKA=true: tekst w DOM od startu, więc Cmd+F
  // przeglądarki go znajdzie (sekcja 5 wyjaśnia, co to kosztuje).
  if (const bool.fromEnvironment('SEMANTYKA')) {
    SemanticsBinding.instance.ensureSemantics();
  }
}

/// Ta sama konfiguracja co AplikacjaPrzykladu, ale z routerem.
/// onGenerateTitle daje tytuł zapasowy; dokładny tytuł ustawia każda strona.
class AplikacjaAdresow extends StatelessWidget {
  const AplikacjaAdresow({super.key, required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      routerConfig: router,
      onGenerateTitle: (context) => context.l10n.tytulAplikacji,
      theme: motyw(Brightness.light),
      darkTheme: motyw(Brightness.dark),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: jezykUruchomienia(),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
    );
  }
}
```

### Ekrany

Dopisz teksty do `lib/l10n/app_pl.arb`:

```json
  "adresTytulKarty": "{strona} – {aplikacja}",
  "@adresTytulKarty": {"description": "Tytuł karty przeglądarki: nazwa strony i nazwa aplikacji (moduł 1.2)", "placeholders": {"strona": {"type": "String"}, "aplikacja": {"type": "String"}}},
  "adresListaTytul": "Wszystkie przepisy",
  "@adresListaTytul": {"description": "Tytuł listy przepisów (moduł 1.2)"},
  "adresMinuty": "{minuty} min",
  "@adresMinuty": {"description": "Czas przygotowania przepisu (moduł 1.2)", "placeholders": {"minuty": {"type": "int"}}},
  "adresSkladniki": "Składniki",
  "@adresSkladniki": {"description": "Nagłówek listy składników (moduł 1.2)"},
  "adresKroki": "Przygotowanie",
  "@adresKroki": {"description": "Nagłówek kroków przepisu (moduł 1.2)"},
  "adresBrakStrony": "Nie ma takiej strony",
  "@adresBrakStrony": {"description": "Tytuł strony dla nieznanego adresu (moduł 1.2)"},
  "adresBrakOpis": "Adres {adres} nie prowadzi do żadnego przepisu.",
  "@adresBrakOpis": {"description": "Opis strony dla nieznanego adresu (moduł 1.2)", "placeholders": {"adres": {"type": "String"}}},
  "adresDoListy": "Wróć do listy",
  "@adresDoListy": {"description": "Przycisk powrotu do listy przepisów (moduł 1.2)"}
```

i do `lib/l10n/app_en.arb`:

```json
  "adresTytulKarty": "{strona} – {aplikacja}",
  "adresListaTytul": "All recipes",
  "adresMinuty": "{minuty} min",
  "adresSkladniki": "Ingredients",
  "adresKroki": "Method",
  "adresBrakStrony": "Page not found",
  "adresBrakOpis": "The address {adres} does not lead to any recipe.",
  "adresDoListy": "Back to the list"
```

Ekrany są trzy: lista, przepis i strona „nie ma takiej strony”. Każdy owija swój `Scaffold` w `TytulStrony` (sekcja 4). Lista robi z każdego wiersza link widgetem `Link`. `builder` dostaje funkcję `otworz`, którą wiersz woła po kliknięciu:

```dart nocheck
              Link(
                uri: Uri(path: '/przepis/${przepis.id}'),
                builder: (context, otworz) => ListTile(
                  title: Text(przepis.nazwa),
                  subtitle: Text(l10n.adresMinuty(przepis.minuty)),
                  onTap: otworz,
                ),
              ),
```

Strona przepisu pokazuje całą treść jednym widgetem `Text.rich` wewnątrz `SelectionArea`. Dlaczego jednym, a nie kilkunastoma `Text`, wyjaśni sekcja 5:

```dart nocheck
        body: SelectionArea(
          child: ListView(
            primary: true,
```

`primary: true` w obu listach pozwala przewijać je klawiaturą (ćwiczenie 3).

<details><summary>Pełny plik: <code>lib/m1_2/ekrany.dart</code> (119 linii)</summary>

```dart
// plik: lib/m1_2/ekrany.dart
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/link.dart';

import '../wspolne/aplikacja.dart';
import 'dane.dart';
import 'tytul_strony.dart';

/// Lista przepisów. Każdy wiersz jest prawdziwym linkiem: na webie Link
/// wstawia nad nim element `<a href="/przepis/…">`.
class EkranListy extends StatelessWidget {
  const EkranListy({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return TytulStrony(
      tytul: l10n.adresListaTytul,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.adresListaTytul)),
        body: ListView(
          primary: true,
          children: [
            for (final przepis in przepisy)
              Link(
                uri: Uri(path: '/przepis/${przepis.id}'),
                builder: (context, otworz) => ListTile(
                  title: Text(przepis.nazwa),
                  subtitle: Text(l10n.adresMinuty(przepis.minuty)),
                  onTap: otworz,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Strona przepisu. SelectionArea pozwala zaznaczyć i skopiować tekst.
class EkranPrzepisu extends StatelessWidget {
  const EkranPrzepisu({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final przepis = znajdzPrzepis(id);
    if (przepis == null) return EkranBrakuStrony(adres: '/przepis/$id');
    final l10n = context.l10n;
    final style = TextTheme.of(context);
    return TytulStrony(
      tytul: przepis.nazwa,
      child: Scaffold(
        appBar: AppBar(title: Text(przepis.nazwa)),
        body: SelectionArea(
          child: ListView(
            primary: true,
            padding: const EdgeInsets.all(16),
            children: [
              // Jeden Text.rich zamiast wielu Text: SelectionArea skleja
              // teksty osobnych widgetów bez nowej linii.
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${l10n.adresMinuty(przepis.minuty)}\n\n'),
                    TextSpan(
                      text: '${l10n.adresSkladniki}\n',
                      style: style.titleMedium,
                    ),
                    for (final skladnik in przepis.skladniki)
                      TextSpan(text: '• $skladnik\n'),
                    TextSpan(
                      text: '\n${l10n.adresKroki}\n',
                      style: style.titleMedium,
                    ),
                    for (final (i, krok) in przepis.kroki.indexed)
                      TextSpan(text: '${i + 1}. $krok\n'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Strona dla adresu, który nie prowadzi do żadnego przepisu.
class EkranBrakuStrony extends StatelessWidget {
  const EkranBrakuStrony({super.key, required this.adres});

  final String adres;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return TytulStrony(
      tytul: l10n.adresBrakStrony,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.adresBrakStrony)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.adresBrakOpis(adres)),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/'),
                child: Text(l10n.adresDoListy),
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

## 2. Serwer, który zna adresy aplikacji

Uruchom przykład w trybie debug i otwórz od razu adres przepisu, `http://localhost:8000/przepis/zupa-dyniowa`:

```console
$ flutter run -d web-server --web-port 8000 -t lib/m1_2/adresy.dart
```

Strona pokazuje zupę dyniową, a odświeżenie nic nie psuje. Serwer deweloperski Fluttera oddaje `index.html` dla każdej ścieżki, której nie zna, poza katalogami `assets/`, `packages/` i `canvaskit/` (`web_asset_server.dart` w `flutter_tools/lib/src/isolated/`):

```dart zrodlo
    if (!file.existsSync()) {
      // Paths starting with these prefixes should've been resolved above.
      if (requestPath.startsWith('assets/') ||
          requestPath.startsWith('packages/') ||
          requestPath.startsWith('canvaskit/')) {
        return shelf.Response.notFound('');
      }
      return _serveIndexHtml();
    }
```

Build wystawiony serwerem `dhttpd` z [modułu 0.2](../00-start/02-projekt.md#lokalny-serwer) takiej reguły nie ma:

```console
$ flutter build web -t lib/m1_2/adresy.dart --dart-define=JEZYK=pl
$ dart run dhttpd --path build/web --port 8001
$ curl -si http://localhost:8001/przepis/zupa-dyniowa
HTTP/1.1 404 Not Found
x-powered-by: Dart with package:shelf
date: Mon, 21 Dec 2026 20:24:40 GMT
content-length: 9
x-frame-options: SAMEORIGIN
content-type: text/plain; charset=utf-8
x-xss-protection: 1; mode=block
x-content-type-options: nosniff

Not Found
```

Strona startowa `http://localhost:8001/` działa i nawigacja po kliknięciach też, bo zmienia tylko adres w pasku, bez pytania serwera. Ale link wysłany komuś i każde odświeżenie na stronie przepisu kończą się napisem „Not Found”. Tryb debug ukrywa więc problem, który wyjdzie dopiero po wdrożeniu.

> **Pułapka:** „u mnie działa” w `flutter run` nic nie mówi o adresach na serwerze produkcyjnym. Każdą zmianę tras sprawdzaj na buildzie, wystawionym serwerem z tą samą regułą co produkcja.

### Mały serwer w `tool/`

`dhttpd` nie ma opcji „oddaj `index.html` dla nieznanej ścieżki”, więc napiszesz własny serwer na samym `dart:io`. Reguła jest taka:

- jeśli plik istnieje, serwer go oddaje;
- jeśli nie istnieje, a ostatni fragment ścieżki nie ma kropki (`/przepis/zupa-dyniowa`), oddaje plik startowy, czyli `index.html`;
- w pozostałych przypadkach (brakujący `main.dart.js`, `logo.png`) odpowiada 404.

Gdyby serwer oddawał `index.html` także za brakujący skrypt albo obrazek, przeglądarka dostałaby HTML zamiast JavaScriptu, a błąd składni w konsoli nie wskazałby, że brakuje pliku. Ceną tej reguły jest ograniczenie adresów: identyfikator z kropką w ostatnim fragmencie (`/przepis/zupa-2.0`) dostanie 404. Jeśli takie identyfikatory są możliwe, rozróżniaj po katalogach (`/assets/`, `/canvaskit/`) albo po liście znanych rozszerzeń.

Serwer ustawia też typ odpowiedzi według rozszerzenia. Najważniejszy jest `application/wasm`: bez niego przeglądarka nie skompiluje pliku `.wasm` w trakcie pobierania. Ścieżki z `..` nie wyjdą poza katalog, bo `HttpRequest.uri` ma je już znormalizowane (`curl --path-as-is http://localhost:8001/../pubspec.yaml` dostaje 404 dla `/pubspec.yaml` w katalogu buildu). Utwórz `tool/serwer.dart`:

```dart
// plik: tool/serwer.dart
// Serwer plików aplikacji jednostronicowej (SPA), tylko do pracy lokalnej.
// Użycie: dart run tool/serwer.dart [katalog] [port] [plik_startowy]
//   dart run tool/serwer.dart build/web 8001
//   dart run tool/serwer.dart ../www 8001 przepisy/index.html
import 'dart:io';

/// Typy plików z buildu Fluttera. `.wasm` musi mieć application/wasm,
/// inaczej przeglądarka nie skompiluje go w trakcie pobierania.
const typy = {
  'html': 'text/html; charset=utf-8',
  'js': 'text/javascript',
  'mjs': 'text/javascript',
  'json': 'application/json',
  'wasm': 'application/wasm',
  'png': 'image/png',
  'otf': 'font/otf',
  'ttf': 'font/ttf',
};

/// Uruchamia serwer: istniejący plik oddaje bez zmian, a adres bez
/// rozszerzenia (np. /przepis/zupa-dyniowa) dostaje plik startowy.
/// Pozostałe adresy, np. brakujący plik .js, dostają 404.
Future<HttpServer> uruchomSerwer(
  Directory katalog,
  int port, {
  String plikStartowy = 'index.html',
}) async {
  final serwer = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  serwer.listen((zapytanie) async {
    final odpowiedz = zapytanie.response;
    // HttpRequest.uri ma już usunięte segmenty „..”, także zapisane jako
    // %2E%2E, więc ścieżka nie wyjdzie poza katalog (sprawdza to test).
    final segmenty = zapytanie.uri.pathSegments;
    var plik = File([katalog.path, ...segmenty].join('/'));
    final ostatni = segmenty.isEmpty ? '' : segmenty.last;
    if (!plik.existsSync() && !ostatni.contains('.')) {
      plik = File('${katalog.path}/$plikStartowy');
    }
    if (!plik.existsSync()) {
      odpowiedz.statusCode = HttpStatus.notFound;
      await odpowiedz.close();
      stdout.writeln('404 ${zapytanie.uri.path}');
      return;
    }
    final rozszerzenie = plik.path.split('.').last;
    odpowiedz.headers.contentType = ContentType.parse(
      typy[rozszerzenie] ?? 'application/octet-stream',
    );
    stdout.writeln('200 ${zapytanie.uri.path} → ${plik.path}');
    await odpowiedz.addStream(plik.openRead());
    await odpowiedz.close();
  });
  return serwer;
}

Future<void> main(List<String> argumenty) async {
  final katalog = Directory(argumenty.elementAtOrNull(0) ?? 'build/web');
  final port = int.parse(argumenty.elementAtOrNull(1) ?? '8001');
  final plikStartowy = argumenty.elementAtOrNull(2) ?? 'index.html';
  await uruchomSerwer(katalog, port, plikStartowy: plikStartowy);
  stdout.writeln('Serwuję ${katalog.path} na http://localhost:$port');
}
```

To serwer do pracy na twoim komputerze: nie kompresuje, nie ustawia nagłówków pamięci podręcznej ani bezpieczeństwa i słucha tylko na `127.0.0.1`. Serwer na produkcję, na pakiecie `shelf`, napiszesz w [module 3.2](../03-wdrozenie/02-pwa-i-serwer.md). Test w maszynie wirtualnej uruchamia go na wolnym porcie (`0`) z katalogiem tymczasowym:

```dart
// plik: test/m1_2/serwer_test.dart
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/serwer.dart';

void main() {
  late Directory korzen;
  late Directory katalog;
  late HttpServer serwer;

  setUp(() async {
    korzen = await Directory.systemTemp.createTemp('serwer_test');
    File('${korzen.path}/sekret.txt').writeAsStringSync('tajne');
    katalog = await Directory('${korzen.path}/www').create();
    File('${katalog.path}/index.html').writeAsStringSync('<p>start</p>');
    File('${katalog.path}/main.dart.wasm').writeAsBytesSync([0, 97, 115, 109]);
    serwer = await uruchomSerwer(katalog, 0);
  });

  tearDown(() async {
    await serwer.close(force: true);
    await korzen.delete(recursive: true);
  });

  /// Kod odpowiedzi, typ i treść odpowiedzi serwera na ścieżkę.
  Future<(int, String?, String)> pobierz(String sciezka) async {
    final klient = HttpClient();
    final zapytanie = await klient.open(
      'GET',
      'localhost',
      serwer.port,
      sciezka,
    );
    final odpowiedz = await zapytanie.close();
    final tresc = await odpowiedz.fold<List<int>>([], (a, b) => a..addAll(b));
    klient.close();
    return (
      odpowiedz.statusCode,
      odpowiedz.headers.contentType?.mimeType,
      String.fromCharCodes(tresc),
    );
  }

  test('adres aplikacji dostaje index.html, plik dostaje siebie', () async {
    expect(await pobierz('/'), (200, 'text/html', '<p>start</p>'));
    expect(await pobierz('/przepis/zupa-dyniowa'), (
      200,
      'text/html',
      '<p>start</p>',
    ));
    final (kod, typ, _) = await pobierz('/main.dart.wasm');
    expect((kod, typ), (200, 'application/wasm'));
  });

  test('brakujący plik to 404, a „..” nie wychodzi z katalogu', () async {
    expect((await pobierz('/main.dart.js')).$1, 404);
    expect((await pobierz('/../sekret.txt')).$1, 404);
    expect((await pobierz('/%2E%2E/sekret.txt')).$1, 404);
  });
}
```

Plik testu importuje serwer ścieżką względną (`../../tool/serwer.dart`), bo katalog `tool/` nie należy do pakietu `strona`. Uruchom serwer z buildem przykładu:

```console
$ dart run tool/serwer.dart build/web 8001
Serwuję build/web na http://localhost:8001
200 / → build/web/index.html
200 /flutter_bootstrap.js → build/web/flutter_bootstrap.js
…
200 /przepis/placki-z-cukinii → build/web/index.html
```

### Wstecz, Dalej i odświeżenie w Chrome

Build ma `--dart-define=JEZYK=pl`, bo Chrome w trybie headless ma angielskie ustawienia języka, a tytuły w tabeli mają być po polsku. Skrypt z Puppeteerem otworzył `http://localhost:8001/`, kliknął drugi przepis, a potem użył przycisków przeglądarki (`page.goBack`, `page.goForward`, `page.reload`). Po każdym kroku zapisał adres strony (`page.url()`) i tytuł karty:

| Krok | Adres | Tytuł karty |
|---|---|---|
| start | `http://localhost:8001/` | Wszystkie przepisy – Przepisy |
| klik „Placki z cukinii” | `http://localhost:8001/przepis/placki-z-cukinii` | Placki z cukinii – Przepisy |
| Wstecz | `http://localhost:8001/` | Wszystkie przepisy – Przepisy |
| Dalej | `http://localhost:8001/przepis/placki-z-cukinii` | Placki z cukinii – Przepisy |
| odświeżenie | `http://localhost:8001/przepis/placki-z-cukinii` | Placki z cukinii – Przepisy |

Kliknięcie, Wstecz i Dalej nie przeładowały strony. Skrypt sprawdził to znacznikiem: na starcie ustawił w stronie `window.__znacznik = 1` i po każdym kroku go odczytywał. Znacznik przetrwał kliknięcie, Wstecz i Dalej, a po odświeżeniu był `undefined`. Wstecz i Dalej to zdarzenia historii przeglądarki (`popstate`), które silnik webowy przekazuje routerowi. Odświeżenie pobiera stronę od nowa; serwer oddaje `index.html`, a router czyta trasę z adresu. Adres `/przepis/pizza` otwiera stronę „Nie ma takiej strony” z tytułem karty „Nie ma takiej strony – Przepisy”.

## 3. Aplikacja w podkatalogu: `--base-href`

Aplikacja nie zawsze leży w katalogu głównym serwera. Strona firmy może mieć przepisy pod `https://example.com/przepisy/`, a obok inne rzeczy. Build musi wtedy wiedzieć, skąd ładować swoje pliki. Służy do tego znacznik `<base href>` w `index.html`, który `flutter build` wypełnia wartością opcji `--base-href` (domyślnie `/`, [moduł 0.2](../00-start/02-projekt.md#5-build-i-lokalny-serwer)). Wartość musi zaczynać się i kończyć ukośnikiem.

Zbuduj przykład do podkatalogu `przepisy` katalogu `www`. Trzeci argument serwera to plik startowy względem katalogu, który serwer wystawia:

```console
$ flutter build web -t lib/m1_2/adresy.dart --base-href /przepisy/ -o build/www/przepisy
$ grep "<base" build/www/przepisy/index.html
  <base href="/przepisy/">
$ dart run tool/serwer.dart build/www 8001 przepisy/index.html
```

Opcja `-o` zmienia katalog wyniku; `build/` i tak nie trafia do repozytorium. Dziennik serwera i Chrome pokazują:

- `http://localhost:8001/przepisy/` pokazuje listę, a przeglądarka pobiera `/przepisy/flutter_bootstrap.js`, `/przepisy/main.dart.js` i zasoby spod `/przepisy/assets/`;
- kliknięcie przepisu zmienia adres na `http://localhost:8001/przepisy/przepis/zupa-dyniowa`: strategia ścieżek dokleja `base href` do adresu z routera, a router widzi trasę `/przepis/zupa-dyniowa`, bez przedrostka;
- odświeżenie i wejście wprost na `/przepisy/przepis/risotto-z-pieczarkami` pokazują przepis, bo serwer oddaje `przepisy/index.html`.

Trasy w kodzie się nie zmieniają. O podkatalogu wie tylko build (`--base-href`) i serwer (reguła dla nieznanych ścieżek).

> **Pułapka:** `Link` z `uri: Uri(path: '/przepis/…')` daje na liście element `<a>` z poprawnym adresem `http://localhost:8001/przepisy/przepis/…`, bo `url_launcher_web` przepuszcza go przez strategię adresów. Ale gdy włączysz semantykę (sekcja 5), w drzewie semantyki pojawia się drugi element `<a>` z atrybutem `href="/przepis/zupa-dyniowa"`, bez podkatalogu. Przeglądarka rozwiązuje go na `http://localhost:8001/przepis/zupa-dyniowa`, czyli poza aplikacją. Ten adres zobaczy czytnik ekranu i każde narzędzie, które czyta linki z DOM.

## 4. Tytuł karty dla każdego ekranu

Tytuł karty widać na liście kart, w historii i w zakładkach, więc powinien mówić, który przepis jest otwarty. [Moduł o językach na webie](../../03-jezyki-i-motywy/01-jezyki/06-web.md#2-tytuł-karty) pokazał, jak tytuł trafia do przeglądarki: widget `Title` wysyła go przez `SystemChrome.setApplicationSwitcherDescription`, a silnik webowy ustawia `document.title`. Pokazał też pułapkę: `Title` na stronie ustawia tytuł, gdy powstaje, i nie przywraca poprzedniego, gdy strona znika. Po powrocie z przepisu do listy karta nadal nosiłaby nazwę przepisu.

Tamten moduł liczył tytuł w jednym miejscu, w `onGenerateTitle` aplikacji słuchającej routera. Tu jest krótsza droga: każdy ekran ma swój `Title`, ale tylko wtedy, gdy jest na wierzchu. `ModalRoute.isCurrentOf(context)` mówi, czy trasa tego ekranu jest na wierzchu nawigatora, i przebudowuje widget, gdy to się zmienia. Gdy przepis znika, lista wraca na wierzch, jej `Title` powstaje od nowa i w `initState` wysyła swój tytuł:

```dart
// plik: lib/m1_2/tytul_strony.dart
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

/// Tytuł karty przeglądarki dla jednej strony: „Zupa dyniowa – Przepisy”.
///
/// Widget Title ustawia tytuł tylko wtedy, gdy powstaje albo gdy zmienia się
/// jego tekst. Dlatego wstawiamy go tylko na stronie, która jest na wierzchu:
/// gdy strona wraca na wierzch (Wstecz), Title powstaje od nowa i ustawia
/// jej tytuł ponownie.
class TytulStrony extends StatelessWidget {
  const TytulStrony({super.key, required this.tytul, required this.child});

  final String tytul;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!(ModalRoute.isCurrentOf(context) ?? true)) return child;
    final l10n = context.l10n;
    return Title(
      title: l10n.adresTytulKarty(tytul, l10n.tytulAplikacji),
      color: ColorScheme.of(context).primary,
      child: child,
    );
  }
}
```

`isCurrentOf` zwraca `null`, gdy nad widgetem nie ma żadnej trasy; wtedy tytuł też ustawiamy. `onGenerateTitle` w `AplikacjaAdresow` daje tytuł zapasowy, „Przepisy”. Jego `Title` stoi wyżej w drzewie niż ekrany, więc powstaje pierwszy, a tytuł ekranu go nadpisuje.

> **Pułapka:** czy bez `title` i `onGenerateTitle` zostaje tytuł z `index.html`, zależy od konstruktora. `WidgetsApp` na webie nie tworzy `Title` tylko wtedy, gdy dostaje `title: null` (`widgets/app.dart`, komentarz o trybie osadzonym i wielu widokach). `MaterialApp.router` ma domyślnie `title: null`, więc do pierwszego `TytulStrony` karta nazywałaby się „strona”. Zwykły `MaterialApp` ma domyślnie `title: ''` i na webie ustawia pusty tytuł karty. Poza webem, także w teście w maszynie wirtualnej, `WidgetsApp` zawsze tworzy `Title` z `title ?? ''`: dlatego test niżej, uruchomiony bez `onGenerateTitle`, dostałby na początku listy tytułów pusty napis `''`.

Test w maszynie wirtualnej przechwytuje komunikaty wysyłane do platformy i sprawdza tytuł po każdym kroku, także po powrocie strzałką w pasku aplikacji:

```dart
// plik: test/m1_2/adresy_test.dart
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/m1_2/adresy.dart';
import 'package:strona/m1_2/router.dart';

/// Uruchamia aplikację pod adresem [poczatek] i zwraca listę tytułów,
/// które aplikacja wysłała do platformy (na webie: document.title).
Future<List<String>> uruchom(WidgetTester tester, String poczatek) async {
  final tytuly = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (wywolanie) async {
      if (wywolanie.method ==
          'SystemChrome.setApplicationSwitcherDescription') {
        tytuly.add((wywolanie.arguments as Map)['label'] as String);
      }
      return null;
    },
  );
  await tester.pumpWidget(
    ProviderScope(
      child: AplikacjaAdresow(router: utworzRouter(poczatek: poczatek)),
    ),
  );
  await tester.pumpAndSettle();
  return tytuly;
}

/// Link poza przeglądarką przekazuje adres routerowi komunikatem
/// flutter/navigation, który dochodzi asynchronicznie, poza czasem testu.
Future<void> kliknijLink(WidgetTester tester, String tekst) async {
  await tester.tap(find.text(tekst));
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lista, przepis i powrót: tytuł karty za każdym razem', (
    tester,
  ) async {
    final tytuly = await uruchom(tester, '/');
    expect(tytuly, ['Recipes', 'All recipes – Recipes']);

    await kliknijLink(tester, 'Zupa dyniowa');
    expect(
      find.textContaining('• 1 kg dyni\n', findRichText: true),
      findsOneWidget,
    );
    expect(tytuly.last, 'Zupa dyniowa – Recipes');

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Placki z cukinii'), findsOneWidget);
    expect(tytuly.last, 'All recipes – Recipes');
  });

  testWidgets('wejście wprost na adres przepisu buduje pod nim listę', (
    tester,
  ) async {
    final tytuly = await uruchom(tester, '/przepis/placki-z-cukinii');
    expect(
      find.textContaining('• 2 cukinie\n', findRichText: true),
      findsOneWidget,
    );
    expect(tytuly.last, 'Placki z cukinii – Recipes');

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(tytuly.last, 'All recipes – Recipes');
  });

  testWidgets('nieznany przepis i nieznany adres', (tester) async {
    var tytuly = await uruchom(tester, '/przepis/pizza');
    expect(
      find.text('The address /przepis/pizza does not lead to any recipe.'),
      findsOneWidget,
    );
    expect(tytuly.last, 'Page not found – Recipes');

    tytuly = await uruchom(tester, '/kontakt');
    expect(
      find.text('The address /kontakt does not lead to any recipe.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Back to the list'));
    await tester.pumpAndSettle();
    expect(tytuly.last, 'All recipes – Recipes');
  });
}
```

`kliknijLink` potrzebuje `tester.runAsync`. Poza przeglądarką `Link` przekazuje adres routerowi komunikatem w kanale `flutter/navigation` (`pushRouteNameToFramework` w `url_launcher_platform_interface`), a ten komunikat dochodzi asynchronicznie, poza udawanym czasem testu. Bez prawdziwej chwili czekania test zostaje na liście.

## 5. Zachowanie przeglądarki

### Link: nowa karta i menu linku

Na zwykłej stronie link to element `<a href>`. Przeglądarka sama obsługuje kliknięcie z Cmd albo Shift (nowa karta, nowe okno), środkowy przycisk i prawy klik z poleceniami „Otwórz link w nowej karcie” i „Kopiuj adres linku”. `ListTile` z `onTap` to tylko piksele na płótnie i żadnej z tych rzeczy nie umie.

`Link` z `url_launcher` na webie wstawia nad swoim widgetem prawdziwy element `<a>` jako widok platformy (`flt-platform-view`), przezroczysty i niewidoczny dla czytnika ekranu (`url_launcher_web`, `LinkViewController`). Na liście przepisów są trzy:

```html
<a rel="noreferrer noopener" aria-hidden="true" tabindex="-1" href="/przepis/zupa-dyniowa" target="_self" style="opacity: 0; …">
```

Kliknięcie w ten element obsługuje pakiet i rozstrzyga, kto prowadzi nawigację:

- **zwykłe kliknięcie** w link wewnętrzny (adres bez schematu): pakiet blokuje domyślną akcję przeglądarki i przekazuje adres routerowi Fluttera, więc strona się nie przeładowuje;
- **kliknięcie z Cmd, Ctrl, Shift albo Alt**: pakiet nic nie robi i zostawia je przeglądarce (`_isModifierKey`);
- **link zewnętrzny** (`https://…`): nawigację robi przeglądarka albo `launchUrl`.

W Chrome kliknięcie z Cmd w „Placki z cukinii” otworzyło nową kartę z adresem `http://localhost:8001/przepis/placki-z-cukinii`, a pierwsza karta została na liście. Prawy klik na wierszu trafił w element `<a>` i nikt nie zablokował zdarzenia `contextmenu` (`defaultPrevented` było `false`), więc przeglądarka pokazuje swoje menu linku. Headless Chrome nie rysuje tego menu, więc jego wygląd sprawdzisz tylko w zwykłym oknie.

Każdy `Link` to osobny widok platformy, czyli element HTML, który silnik musi ułożyć nad płótnem. Przy kilku linkach na ekranie to nie problem; ile kosztują widoki platformy, zobaczysz w [module 2.2](../02-interop/02-html-i-osadzanie.md).

> **Na desktopie:** ten sam `Link` w aplikacji macOS nie ma elementu `<a>`. Adres wewnętrzny trafia do routera, a zewnętrzny otwiera `launchUrl` w domyślnej przeglądarce.

### Zaznaczanie i kopiowanie

Bez `SelectionArea` tekstu na płótnie nie da się zaznaczyć ([moduł 0.1](../00-start/01-w-pigulce.md#5-kiedy-web-ma-sens-a-kiedy-nie)). Strona przepisu ma `SelectionArea`, więc przeciągnięcie myszą zaznacza składniki, a Cmd+C kopiuje je do schowka. Podwójne kliknięcie zaznacza słowo, tak jak w przeglądarce:

![Strona przepisu „Zupa dyniowa” w Chrome; składniki od „kg dyni” do „1 l bulionu” zaznaczone myszą, podświetlenie w kolorze motywu](img/m1_2_zaznaczenie.png)

Skrypt odczytał schowek przez `navigator.clipboard.readText()`: `"kg dyni\n• 1 cebula\n• 2 marchewki\n• 1 l bulionu"`. Każdy składnik jest w osobnej linii, bo cała treść przepisu to jeden `Text.rich` z `\n` między liniami.

> **Pułapka:** pierwszy odruch to osobny `Text` dla każdego składnika i kroku:
>
> ```dart
>               Text(l10n.adresSkladniki, style: style.titleMedium),
>               for (final skladnik in przepis.skladniki) Text('• $skladnik'),
> ```
>
> Na ekranie wygląda to tak samo, ale skopiowany tekst jest sklejony bez końców linii: `"kg dyni• 1 cebula• 2 marchewki• 1 l bulionuPrzygotowanie1. Pokrój warzywa w kostkę.2. Zalej bulionem…"`. `SelectionArea` zbiera tekst z kolejnych widgetów i łączy go bez żadnego separatora (`getSelectedContent` w `selectable_region.dart`):
>
> ```dart zrodlo
>     final buffer = StringBuffer();
>     for (final selection in selections) {
>       buffer.write(selection.plainText);
>     }
> ```
>
> Jeśli użytkownik ma kopiować listę, trzymaj ją w jednym `Text` albo `Text.rich` z końcami linii.

Prawy klik w zaznaczony tekst zaznacza słowo pod kursorem, a zdarzenie `contextmenu` nie jest blokowane, więc Chrome pokazuje swoje menu. Tak działa Flutter na webie domyślnie: `BrowserContextMenu.enabled` ma wartość `true` (`browser_context_menu.dart`), a `BrowserContextMenu.disableContextMenu()` wyłącza menu przeglądarki, gdy aplikacja chce pokazać własne. Czy polecenie „Kopiuj” z menu Chrome skopiuje zaznaczenie Fluttera, sprawdź w zwykłym oknie: headless Chrome menu nie rysuje, a zaznaczenie Fluttera nie jest zaznaczeniem przeglądarki (`window.getSelection()` jest puste). Skrót Cmd+C działa.

### Cmd+F i semantyka

Wyszukiwanie Cmd+F przeszukuje DOM, a tekst przepisu jest tylko na płótnie. Bez semantyki `window.find('Risotto')` na liście przepisów zwraca `false`. Zbuduj przykład z włączoną od startu semantyką:

```console
$ flutter build web -t lib/m1_2/adresy.dart --dart-define=SEMANTYKA=true
```

Teraz `window.find('Risotto')` zwraca `true`: w `flt-semantics-host` są elementy z tekstem, a każdy `Link` dostaje w drzewie semantyki własny element `<a href="/przepis/…">`, który czytnik ekranu ogłasza jako link (`SemanticLink` w `lib/web_ui/lib/src/engine/semantics/link.dart`).

> **Pułapka:** z włączoną semantyką kliknięcie myszą trafia w elementy semantyki, które leżą nad płótnem. Kliknięcie z Cmd w „Placki z cukinii” trafiło w `<a>` z drzewa semantyki i otworzyło przepis w tej samej karcie, a nowej karty nie było. Bez semantyki ten sam klik otwiera nową kartę. Włączenie semantyki od startu ma więc dwa koszty: pracę przy każdej klatce ([moduł 0.1](../00-start/01-w-pigulce.md#semantyka-kiedy-tekst-trafia-do-dom)) i zmianę zachowania linków. Domyślnie przykład semantyki nie włącza; użytkownik czytnika ekranu włącza ją sam przyciskiem „Enable accessibility”.

### Powiększenie i rozmiar tekstu

Przeglądarka ma dwa sposoby na większy tekst i Flutter rozróżnia je tak samo jak zwykła strona:

- **Rozmiar czcionki w ustawieniach Chrome** zmienia rozmiar czcionki elementu `<html>`. Silnik webowy liczy z niego współczynnik skalowania tekstu (`findBrowserTextScaleFactor` w `platform_dispatcher.dart`: rozmiar czcionki `<html>` podzielony przez 16 px) i aktualizuje go także w trakcie działania. Rośnie tylko tekst.
- **Powiększenie Cmd+plus** zmienia `devicePixelRatio` i rozmiar okna w pikselach CSS. Flutter dostaje mniejsze okno o gęstszych pikselach, więc rośnie wszystko: tekst, ikony, odstępy, pasek aplikacji.

```dart zrodlo
double findBrowserTextScaleFactor() {
  final num fontSize = parseFontSize(domDocument.documentElement!) ?? _defaultRootFontSize;
  return fontSize / _defaultRootFontSize;
}
```

Headless Chrome nie obsługuje skrótu Cmd+plus (`devicePixelRatio` zostało równe 1), więc oba przypadki na zrzucie są zasymulowane. Po lewej rozmiar czcionki `<html>` ustawiony w trakcie działania na 24 px (150%), po prawej okno 600 × 333 pikseli CSS z `devicePixelRatio` 1,5, czyli to, co daje powiększenie 150% okna 900 × 500:

![Ta sama strona przepisu dwa razy, po angielsku w ciemnym motywie. Po lewej powiększony tylko tekst, strzałka i pasek aplikacji bez zmian. Po prawej powiększone wszystko: tekst, strzałka, pasek i odstępy](img/m1_2_tekst_i_powiekszenie.png)

Oba sposoby działają bez kodu w aplikacji, o ile układ się nie sypie przy większym tekście.

> **Tylko według dokumentacji:** że Cmd+plus w Chrome zmienia `devicePixelRatio` i szerokość okna w pikselach CSS, mówi dokumentacja MDN o `Window.devicePixelRatio`. Zrzut pokazuje reakcję Fluttera na takie wartości, ustawione przez protokół DevTools.

### Przewijanie

Kółko myszy i gładzik przewijają listy Fluttera tak jak stronę. Z klawiaturą jest trudniej. Na webie `WidgetsApp` ma skróty przewijania: strzałki, PageUp, PageDown i spacja wysyłają `ScrollIntent` (`_defaultWebShortcuts` w `widgets/app.dart`). Intencję obsługuje główny kontroler przewijania ekranu, ale na platformach desktopowych `ListView` nie podłącza się do niego sam: domyślnie robi to tylko na Androidzie, iOS i Fuchsii (`_kMobilePlatforms` w `primary_scroll_controller.dart`). Chrome na Macu to dla Fluttera platforma macOS, więc lista z [modułu 1.1](01-js-czy-wasm.md#lista-przepisów-do-pomiarów) nie reaguje na PageDown. Listy w tym module mają `primary: true`; sprawdzisz to w ćwiczeniu 3.

## 6. Wyszukiwarki: co widzi robot

Pobierzmy adres przepisu tak, jak pobiera go robot, który nie wykonuje JavaScriptu:

```console
$ curl -s http://localhost:8001/przepis/zupa-dyniowa
<!DOCTYPE html>
<html>
<head>
  …
  <base href="/">

  <meta charset="UTF-8">
  <meta content="IE=Edge" http-equiv="X-UA-Compatible">
  <meta name="description" content="A new Flutter project.">
  …
  <title>strona</title>
  <link rel="manifest" href="manifest.json">
</head>
<body>
  …
  <script src="flutter_bootstrap.js" async></script>
</body>
</html>
```

Ten sam plik dostaje każdy adres: listę, każdy przepis i `/przepis/pizza`. Nie ma w nim nazwy przepisu, składników ani linków do innych przepisów. Tytuł „Zupa dyniowa – Przepisy” i treść powstają dopiero w przeglądarce, po pobraniu i uruchomieniu programu. Do tego serwer odpowiada kodem 200 także dla `/przepis/pizza`, którego nie ma; o tym, że strony nie ma, mówi dopiero aplikacja. Wyszukiwarki nazywają to „miękkim 404”.

Co z tego widzą różni czytelnicy strony:

| Kto | Co widzi |
|---|---|
| robot bez JavaScriptu, podgląd linku w komunikatorze | `index.html`: tytuł „strona”, opis z `<meta name="description">`, ten sam dla każdego adresu |
| przeglądarka po starcie aplikacji | tytuł z `Title` i tekst na płótnie; w DOM tylko z włączoną semantyką |
| robot, który wykonuje JavaScript | (wniosek, bez testu z robotem) dostałby DOM taki jak przeglądarka, a więc tekst tylko z semantyką i tytuł karty |

Flutter nie generuje HTML z treścią po stronie serwera i nie ma trybu „wyrenderuj stronę wcześniej”. Zostają takie możliwości:

- **Treść do znalezienia w zwykłym HTML, aplikacja we Flutterze.** Przepisy jako statyczne strony HTML (z generatora stron albo z serwera), a lista zakupów, ulubione i edytor jako aplikacja Fluttera pod `/app/` albo osadzona w stronie ([moduł 0.1](../00-start/01-w-pigulce.md#5-kiedy-web-ma-sens-a-kiedy-nie), [moduł 2.2](../02-interop/02-html-i-osadzanie.md)).
- **Serwer, który zna adresy.** Serwer i tak oddaje `index.html` dla każdego adresu aplikacji, więc może przed wysłaniem wstawić do niego `<title>`, `<meta name="description">` i znaczniki Open Graph dla konkretnego przepisu, a dla nieznanego przepisu odpowiedzieć kodem 404. Podgląd linku w komunikatorze pokaże wtedy nazwę przepisu. Treści na płótnie to nie zmienia, ale tytuł i opis w wynikach wyszukiwania już tak.
- **Mapa strony** (`sitemap.xml`) z adresami wszystkich przepisów pomaga robotom znaleźć adresy, do których nie prowadzą zwykłe linki w HTML.
- **Język strony** w `<html lang>` i w adresie: [moduł o językach na webie](../../03-jezyki-i-motywy/01-jezyki/06-web.md#3-język-w-adresie).

Jeśli strona ma żyć z wyszukiwarki, Flutter na webie jest złym wyborem dla jej treści, a dobrym dla części, z której korzysta się po wejściu.

## Ćwiczenia

### Ćwiczenie 1: Pizza i obrazek (Przewidź wynik)

Serwer z sekcji 2 wystawia build przykładu. Co zobaczysz po otwarciu w Chrome `http://localhost:8001/przepis/pizza`, a co po otwarciu `http://localhost:8001/przepis/pizza.png`? Jaki kod odpowiedzi dostanie przeglądarka?

<details>
<summary>Odpowiedź</summary>

`/przepis/pizza` dostaje kod 200 i `index.html` (ostatni fragment nie ma kropki). Aplikacja startuje, router dopasowuje trasę `przepis/:id`, a `EkranPrzepisu` nie znajduje przepisu i pokazuje „Nie ma takiej strony” z tytułem karty „Nie ma takiej strony – Przepisy”.

`/przepis/pizza.png` ma kropkę w ostatnim fragmencie i nie ma takiego pliku, więc serwer odpowiada 404 z pustą treścią. Aplikacja w ogóle nie startuje; Chrome pokazuje swoją stronę błędu.

Oba kody pokaże `curl -s -o /dev/null -w "%{http_code}"` z adresem na końcu.

</details>

### Ćwiczenie 2: Opis dla wszystkich (Pytanie)

Żeby podgląd linku w komunikatorze wyglądał lepiej, ktoś z zespołu zmienił w `web/index.html` opis na `<meta name="description" content="Zupa dyniowa: rozgrzewająca zupa w 40 minut">`. Co pokaże podgląd linku do placków z cukinii? Jak zrobić to dobrze?

<details>
<summary>Odpowiedź</summary>

Też „Zupa dyniowa: rozgrzewająca zupa w 40 minut”. `web/index.html` trafia do buildu bez zmian (poza `<base href>`), a serwer oddaje ten sam plik dla każdego adresu. Robot, który robi podgląd linku, nie uruchamia aplikacji, więc widzi tylko ten opis.

Dobrze jest tak: w `web/index.html` zostaje ogólny opis całej strony, a opis konkretnego przepisu wstawia serwer, który zna adres (sekcja 6), albo przepisy mają własne strony w zwykłym HTML.

</details>

### Ćwiczenie 3: PageDown na liście (Zadanie)

Lista 2000 przepisów z [modułu 1.1](01-js-czy-wasm.md#lista-przepisów-do-pomiarów) nie reaguje w Chrome na PageDown ani spację. Napisz w `lib/m1_2/cwiczenie_przewijanie.dart` ekran z tą samą listą, który przewija się klawiaturą, i test w przeglądarce `test/m1_2/cwiczenia_test.dart`, który pokaże różnicę. Pamiętaj, że testy domyślnie udają Androida.

<details>
<summary>Rozwiązanie referencyjne</summary>

Dodaj `primary: true`. Lista staje się główną listą ekranu i to do niej trafia `ScrollIntent` ze skrótów klawiatury, także gdy nic nie ma fokusu:

```dart
// plik: lib/m1_2/cwiczenie_przewijanie.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_1/lista_przepisow.dart';
import '../wspolne/aplikacja.dart';

void main() {
  runApp(
    const ProviderScope(
      child: AplikacjaPrzykladu(ekran: ListaPrzewijanaKlawiatura()),
    ),
  );
}

/// Lista z modułu 1.1, którą przewijają też PageDown, PageUp, spacja
/// i strzałki, jak zwykłą stronę w przeglądarce.
class ListaPrzewijanaKlawiatura extends StatelessWidget {
  const ListaPrzewijanaKlawiatura({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.wasmListaTytul(przepisy.length))),
      body: ListView.builder(
        // Główna lista ekranu: skróty przewijania trafiają do niej
        // także wtedy, gdy nic nie ma fokusu.
        primary: true,
        itemCount: przepisy.length,
        itemBuilder: (context, i) => ListTile(
          title: Text(przepisy[i].nazwa),
          subtitle: Text(
            l10n.wasmOpisPrzepisu(przepisy[i].skladniki, przepisy[i].minuty),
          ),
        ),
      ),
    );
  }
}
```

Skróty przewijania z PageDown istnieją tylko na webie, więc test ma `@TestOn('browser')`. Wariant `TargetPlatformVariant.only(TargetPlatform.macOS)` ustawia platformę jak w Chrome na Macu. Bez niego test zobaczyłby Androida, na którym `ListView` podłącza się do głównego kontrolera sam, i obie listy przewinęłyby się tak samo:

```dart
// plik: test/m1_2/cwiczenia_test.dart
@TestOn('browser')
library;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/m1_1/lista_przepisow.dart';
import 'package:strona/m1_2/cwiczenie_przewijanie.dart';
import 'package:strona/wspolne/aplikacja.dart';

/// Przesunięcie listy po naciśnięciu PageDown.
Future<double> poPageDown(WidgetTester tester, Widget ekran) async {
  await tester.pumpWidget(
    ProviderScope(child: AplikacjaPrzykladu(ekran: ekran)),
  );
  await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
  await tester.pumpAndSettle();
  return tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;
}

void main() {
  // Chrome na Macu to platforma macOS; testy domyślnie udają Androida.
  final mac = TargetPlatformVariant.only(TargetPlatform.macOS);

  testWidgets('lista z 1.1: PageDown nic nie robi', (tester) async {
    expect(await poPageDown(tester, const ListaPrzepisow()), 0);
  }, variant: mac);

  testWidgets('lista z primary: true: PageDown przewija', (tester) async {
    expect(
      await poPageDown(tester, const ListaPrzewijanaKlawiatura()),
      greaterThan(0),
    );
  }, variant: mac);
}
```

```console
$ flutter test --platform chrome test/m1_2/cwiczenia_test.dart
…
00:00 +0: lista z 1.1: PageDown nic nie robi (variant: TargetPlatform.macOS)
00:00 +1: lista z primary: true: PageDown przewija (variant: TargetPlatform.macOS)
00:00 +2: All tests passed!
```

W Chrome, w buildzie ekranu z `primary: true`, PageDown przesunął listę o mniej więcej jeden ekran, a spacja o kolejny.

</details>

## Ściągawka

| Pojęcie / API | Co robi / kiedy |
|---|---|
| `usePathUrlStrategy()` | adresy bez `#`; wołaj przed `runApp`, wymaga `flutter_web_plugins` |
| reguła serwera dla SPA | nieznana ścieżka bez rozszerzenia → `index.html`, brakujący plik → 404 |
| `flutter run` a build | serwer deweloperski ma regułę SPA, `dhttpd` nie: sprawdzaj adresy na buildzie |
| `tool/serwer.dart` | `dart run tool/serwer.dart KATALOG PORT [PLIK_STARTOWY]`, do pracy lokalnej |
| `--base-href /przepisy/` | aplikacja w podkatalogu; trasy w kodzie bez zmian |
| `Title` + `ModalRoute.isCurrentOf` | tytuł karty ekranu, ustawiany ponownie po powrocie na wierzch |
| `onGenerateTitle` | tytuł zapasowy; bez niego `MaterialApp` ustawia pusty tytuł |
| `Link` (`url_launcher`) | prawdziwy `<a href>` nad widgetem: Cmd+klik, prawy klik, nowa karta |
| `SelectionArea` | zaznaczanie i Cmd+C; teksty osobnych widgetów skleja bez `\n` |
| `BrowserContextMenu` | menu przeglądarki domyślnie włączone; `disableContextMenu()` je wyłącza |
| `SemanticsBinding.instance.ensureSemantics()` | tekst w DOM: Cmd+F, czytniki ekranu; koszt klatek, Cmd+klik w link w tej samej karcie |
| rozmiar czcionki przeglądarki | skaluje tylko tekst (`textScaleFactor` z rozmiaru czcionki `<html>`) |
| powiększenie Cmd+plus | zmienia `devicePixelRatio` i rozmiar okna: skaluje wszystko |
| `ListView(primary: true)` | PageDown, PageUp, spacja i strzałki przewijają listę na desktopie i w przeglądarce |
| SEO | robot bez JS widzi tylko `index.html`; treść do wyszukiwania w HTML, meta tagi z serwera |

## Podsumowanie

1. Strategia ścieżek daje adresy `/przepis/zupa-dyniowa`, a router `go_router` obsługuje Wstecz, Dalej i odświeżenie bez przeładowania aplikacji. Serwer musi dla takich adresów oddawać `index.html`; serwer deweloperski robi to sam, zwykły serwer plików nie.
2. Własny serwer w `tool/serwer.dart` stosuje regułę „plik albo `index.html` dla ścieżki bez rozszerzenia” i obsługuje aplikację w podkatalogu zbudowaną z `--base-href`.
3. Tytuł karty ustawia każdy ekran widgetem `Title`, wstawianym tylko wtedy, gdy ekran jest na wierzchu; `onGenerateTitle` daje tytuł zapasowy.
4. `Link` z `url_launcher` daje prawdziwe linki: Cmd+klik otwiera nową kartę, a prawy klik menu linku. `SelectionArea` daje zaznaczanie i kopiowanie, a semantyka wyszukiwanie Cmd+F, za cenę pracy przy klatkach i innego zachowania linków.
5. Rozmiar czcionki przeglądarki skaluje tekst, powiększenie skaluje całą aplikację. Przewijanie klawiaturą na desktopie wymaga `primary: true`.
6. Robot bez JavaScriptu widzi tylko `index.html`, ten sam dla każdego adresu. Treść, która ma być znaleziona, umieść w HTML, a tytuły i opisy przepisów może wstawiać serwer.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.1 JavaScript czy WebAssembly](01-js-czy-wasm.md) · **Następny moduł:** [2.1 JavaScript z Darta: dart:js_interop i package:web](../02-interop/01-js-interop.md) · [Spis treści](../../README.md#część-5-flutter-w-przeglądarce)
