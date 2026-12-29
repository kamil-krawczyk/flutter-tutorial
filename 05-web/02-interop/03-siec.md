---
id: "2.3"
title: "Sieć z przeglądarki"
difficulty: "advanced"
section: "02-interop"
prerequisites:
  - "Elementy HTML i Flutter osadzony w stronie"
  - "Klient REST: logowanie, projekty i zadania"
  - "Na żywo: kanał WebSocket w providerze"
---

# 2.3 Sieć z przeglądarki

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** [Elementy HTML i Flutter osadzony w stronie](02-html-i-osadzanie.md); z części 2 [Warstwy aplikacji i providery infrastruktury](../../02-riverpod/02-aplikacja/01-warstwy.md), [Klient REST: logowanie, projekty i zadania](../../02-riverpod/02-aplikacja/02-klient-rest.md) i [Na żywo: kanał WebSocket w providerze](../../02-riverpod/02-aplikacja/06-na-zywo.md)
- **Cele nauki:**
  1. Odróżniać origin od witryny i wiedzieć, co z nich wynika dla CORS i dla ciasteczek
  2. Przewidzieć, które zapytanie wywoła preflight, i odczytać w Chrome, co przeglądarka wysłała i odebrała
  3. Wiedzieć, co z odpowiedzi widzi Dart: nagłówki, kody, pamięć podręczna przeglądarki i jeden błąd „Failed to fetch” na wszystko
  4. Porównać token w pamięci, w `localStorage` i sesję w ciasteczku `HttpOnly` z `SameSite`, i użyć `BrowserClient` z `credentials: include`
  5. Znać ograniczenia WebSocketu w przeglądarce: brak własnych nagłówków, nagłówek `Origin`, błąd bez kodu odpowiedzi

---

Aplikacja tablicy z części 2 działa w Chrome tak samo jak na desktopie, ale po drodze do serwera stoi przeglądarka. To ona decyduje, czy zapytanie w ogóle wyjdzie, które nagłówki dostanie serwer, co z odpowiedzi zobaczy Dart i jakie ciasteczka dołączy. Riverpod pokazał jeden objaw: aplikacja spoza listy `CORS_ORIGINS` dostaje błąd sieci bez szczegółów. Ten moduł pokazuje mechanizm, który za tym stoi.

Typowy scenariusz wygląda tak: aplikacja desktopowa i testy przechodzą, a w przeglądarce zapytanie kończy się `ClientException` „Failed to fetch”. Ten sam komunikat oznacza brak sieci i odmowę CORS, więc czytanie kodu Darta niewiele daje. Przyczynę widać dopiero w narzędziach przeglądarki i na serwerze.

Zbudujesz dwa małe ekrany-laboratoria. Pierwszy wysyła do serwera tablicy, uruchomionego na innym porcie, cztery zapytania i pokazuje, co z każdej odpowiedzi dostał Dart. Drugi loguje się do kilkudziesięciolinijkowego serwera z sesją w ciasteczku. Każdy wynik porównasz z tym, co widział Chrome w protokole DevTools.

## 1. Origin i witryna

Przeglądarka ocenia zapytania według dwóch różnych pojęć:

- **origin** to schemat, host i port: `http://localhost:8000`. Od niego zależy CORS, czyli to, czy skrypt strony może odczytać odpowiedź;
- **witryna** (site) to schemat i domena rejestrowalna, bez portu: `http://localhost`. Od niej zależy atrybut `SameSite` ciasteczek.

Aplikacja w tym module działa pod `http://localhost:8000`, a serwer tablicy pod `http://localhost:8080`. To dwa originy, ale jedna witryna. Chrome przekazuje tę ocenę serwerowi w nagłówku `Sec-Fetch-Site`, który dołącza do każdego zapytania:

| Strona | Adres zapytania | Ten sam origin | Ta sama witryna | `Sec-Fetch-Site` w Chrome |
|---|---|---|---|---|
| `http://localhost:8000` | `http://localhost:8000/flutter_bootstrap.js` | tak | tak | `same-origin` |
| `http://localhost:8000` | `http://localhost:8080/api/info` | nie | tak | `same-site` |
| `http://127.0.0.1:8000` | `http://localhost:8081/kto` | nie | nie | `cross-site` |

`127.0.0.1` i `localhost` to dla przeglądarki dwa różne hosty, choć prowadzą do tego samego komputera. Dlatego w tym module `http://127.0.0.1:8000` służy za „obcą stronę”: ten sam build aplikacji, ale z originu, którego serwer nie zna.

> **Na desktopie:** aplikacja macOS czy Linux łączy się z serwerem bezpośrednio i niczego z tego nie sprawdza. CORS to mechanizm przeglądarek ([moduł 4.6 o backendzie w tutorialu Darta](../../../dart-tutorial/03-backend/04-security/06-bezpieczenstwo-w-praktyce.md#4-cors)), więc dotyczy tylko aplikacji webowej.

## 2. Serwer tablicy na drugim porcie

Serwer to ten sam workspace `taskboard` co w części 2; gotowy leży w katalogu [`serwer/`](../../serwer/README.md) repozytorium, więc nie musisz go pisać. Uruchom go w wersji HTTP do ćwiczeń i wpuść origin aplikacji. W tej części aplikacja działa na porcie 8000 (moduł [0.2](../00-start/02-projekt.md)), więc to on trafia do `CORS_ORIGINS`:

```console
$ cd taskboard/packages/taskboard_server
$ CORS_ORIGINS=http://localhost:8000 dart run bin/server.dart
2026-12-27T11:35:40.289707Z INFO    migrations applied=[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]
2026-12-27T11:35:40.323491Z INFO    listening url=http://127.0.0.1:8080
```

Linia z migracjami pojawia się tylko przy nowej bazie. Konto Ali i projekt Dom zakładasz tak jak w [Riverpodzie 2.2](../../02-riverpod/02-aplikacja/02-klient-rest.md#1-konta-i-dane-na-serwerze); jeśli zostały ci z tamtej części, nic nie rób.

Serwer zgadza się na originy z listy middleware `cors`, opisany w [module 4.6 o backendzie](../../../dart-tutorial/03-backend/04-security/06-bezpieczenstwo-w-praktyce.md#4-cors) w tutorialu Darta. Dwie stałe z tego pliku przydadzą się w całym module, bo mówią, jakie nagłówki aplikacja może wysłać i które z odpowiedzi może odczytać:

```dart zrodlo
const _allowedHeaders =
    'authorization, content-type, if-none-match, idempotency-key, '
    'x-app-version, x-request-id';
const _exposedHeaders = 'etag, location, retry-after, x-request-id';
```

### Pakiety

Aplikacja tablicy rozmawia z serwerem przez `package:http` i `web_socket_channel`. Laboratorium używa ich bezpośrednio, bez `TaskboardApi`, żeby każde zapytanie było widać w kodzie:

```console
$ flutter pub add http web_socket_channel
Resolving dependencies...
Downloading packages...
+ http 1.7.0
…
  web_socket_channel 3.0.3 (from transitive dependency to direct dependency)
Changed 2 dependencies!
```

Oba pakiety wydaje zespół Darta (`dart.dev` i `tools.dart.dev`), oba mają na pub.dev znaczniki `platform:web` i `is:wasm-ready` oraz licencję BSD-3-Clause. `http` 1.7.0 wyszedł 10 grudnia 2026, `web_socket_channel` 3.0.3 w kwietniu 2025. Ten drugi był już w projekcie jako zależność pośrednia, teraz jest bezpośrednia:

```diff
   flutter_web_plugins:
     sdk: flutter
   go_router: ^18.2.1
+  http: ^1.7.0
   intl: ^0.20.3
   material_ui: ^1.1.0
   riverpod_annotation: ^4.0.8
   shared_preferences: ^2.5.6
   url_launcher: ^6.3.3
   web: ^1.1.2
+  web_socket_channel: ^3.0.3
 
 dev_dependencies:
   flutter_test:
```

## 3. Laboratorium: cztery zapytania

`ApiTablicy` w `lib/m2_3/api_tablicy.dart` ma po jednej metodzie na przypadek, który chcesz zobaczyć w przeglądarce. Każda zwraca kod odpowiedzi i posortowane nazwy nagłówków, które dostał Dart.

Pierwsza metoda wysyła `GET` bez żadnych własnych nagłówków:

```dart nocheck
  /// GET bez własnych nagłówków: zapytanie proste, bez preflightu.
  Future<Odpowiedz> wersja() async {
    final (odpowiedz, _) = await _wyslij(
      http.Request('GET', adres.resolve('/api/info')),
    );
    return odpowiedz;
  }
```

Logowanie wysyła JSON, więc ustawia `content-type`. Lista projektów wymaga tokenu, więc dokłada `authorization`. Token żyje tylko w polu obiektu, w pamięci, jak w [Riverpodzie 2.2](../../02-riverpod/02-aplikacja/02-klient-rest.md): odświeżenie strony go kasuje (sekcja 7 porównuje to z innymi miejscami):

```dart nocheck
    final zapytanie = http.Request('POST', adres.resolve('/api/auth/login'))
      ..headers['content-type'] = 'application/json'
```

```dart nocheck
    final zapytanie = http.Request('GET', adres.resolve('/api/projects'))
      ..headers['authorization'] = 'Bearer $_token';
```

Wszystkie trzy przechodzą przez `_wyslij`, które składa odpowiedź ze strumienia (`Response.fromStream`) i wyciąga z niej nazwy nagłówków:

```dart nocheck
  Future<(Odpowiedz, String)> _wyslij(http.BaseRequest zapytanie) async {
    final odpowiedz = await http.Response.fromStream(
      await _klient.send(zapytanie),
    );
    final naglowki = odpowiedz.headers.keys.toList()..sort();
    return ((status: odpowiedz.statusCode, naglowki: naglowki), odpowiedz.body);
  }
```

Klient HTTP jest providerem `keepAlive`, zamykanym razem z kontenerem, tak jak `polaczenieProvider` w [Riverpodzie 2.1](../../02-riverpod/02-aplikacja/01-warstwy.md). Dzięki temu test widgetu podmieni go na `MockClient`, a reszta kodu zostanie prawdziwa:

```dart nocheck
@Riverpod(keepAlive: true)
http.Client klientHttp(Ref ref) {
  final klient = http.Client();
  ref.onDispose(klient.close);
  return klient;
}
```

Czwarta metoda, `naZywo`, otwiera kanał WebSocket; omawia ją sekcja 8.

<details><summary>Pełny plik: <code>lib/m2_3/api_tablicy.dart</code> (117 linii)</summary>

```dart
// plik: lib/m2_3/api_tablicy.dart
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

part 'api_tablicy.g.dart';

/// Adres API tablicy zadań: --dart-define=API=http://localhost:8080
const adresApi = String.fromEnvironment(
  'API',
  defaultValue: 'http://localhost:8080',
);

/// Kod odpowiedzi i nazwy nagłówków, które dostał Dart.
typedef Odpowiedz = ({int status, List<String> naglowki});

/// Serwer zamknął kanał na żywo, np. 4401 przy złym tokenie.
class KanalZamkniety implements Exception {
  const KanalZamkniety(this.kod, this.powod);

  final int? kod;
  final String? powod;
}

/// Kilka zapytań do API tablicy. Każde pokazuje inny przypadek CORS.
class ApiTablicy {
  ApiTablicy(this._klient, {Uri? adres}) : adres = adres ?? Uri.parse(adresApi);

  final http.Client _klient;
  final Uri adres;

  /// Token dostępu tylko w pamięci: odświeżenie strony go kasuje.
  String? _token;

  /// GET bez własnych nagłówków: zapytanie proste, bez preflightu.
  Future<Odpowiedz> wersja() async {
    final (odpowiedz, _) = await _wyslij(
      http.Request('GET', adres.resolve('/api/info')),
    );
    return odpowiedz;
  }

  /// POST z JSON-em: `content-type: application/json` wymaga preflightu.
  Future<Odpowiedz> zaloguj(String email, String haslo) async {
    final zapytanie = http.Request('POST', adres.resolve('/api/auth/login'))
      ..headers['content-type'] = 'application/json'
      ..body = jsonEncode({
        'email': email,
        'password': haslo,
        'device': 'Przepisy (web)',
      });
    final (odpowiedz, tresc) = await _wyslij(zapytanie);
    if (odpowiedz.status == 200) {
      final json = jsonDecode(tresc) as Map<String, Object?>;
      _token = json['accessToken'] as String?;
    }
    return odpowiedz;
  }

  /// GET z nagłówkiem `authorization`: też wymaga preflightu.
  Future<Odpowiedz> projekty() async {
    final zapytanie = http.Request('GET', adres.resolve('/api/projects'))
      ..headers['authorization'] = 'Bearer $_token';
    final (odpowiedz, _) = await _wyslij(zapytanie);
    return odpowiedz;
  }

  Future<(Odpowiedz, String)> _wyslij(http.BaseRequest zapytanie) async {
    final odpowiedz = await http.Response.fromStream(
      await _klient.send(zapytanie),
    );
    final naglowki = odpowiedz.headers.keys.toList()..sort();
    return ((status: odpowiedz.statusCode, naglowki: naglowki), odpowiedz.body);
  }

  /// Kanał na żywo do wiadomości `authenticated`. Przeglądarka nie dodaje
  /// do połączenia WebSocket własnych nagłówków, więc token idzie
  /// w pierwszej wiadomości od klienta.
  Stream<String> naZywo() async* {
    final kanal = WebSocketChannel.connect(
      adres.replace(
        scheme: adres.scheme == 'https' ? 'wss' : 'ws',
        path: '/api/live',
      ),
    );
    await kanal.ready;
    var uwierzytelniony = false;
    await for (final wiadomosc in kanal.stream) {
      yield wiadomosc as String;
      final typ = (jsonDecode(wiadomosc) as Map<String, Object?>)['type'];
      if (typ == 'welcome') {
        kanal.sink.add(
          jsonEncode({'type': 'authenticate', 'accessToken': _token}),
        );
      } else if (typ == 'authenticated') {
        uwierzytelniony = true;
        break;
      }
    }
    await kanal.sink.close();
    if (!uwierzytelniony) {
      throw KanalZamkniety(kanal.closeCode, kanal.closeReason);
    }
  }
}

/// Jeden klient HTTP na całą aplikację; zamykany razem z kontenerem.
@Riverpod(keepAlive: true)
http.Client klientHttp(Ref ref) {
  final klient = http.Client();
  ref.onDispose(klient.close);
  return klient;
}

@Riverpod(keepAlive: true)
ApiTablicy apiTablicy(Ref ref) => ApiTablicy(ref.watch(klientHttpProvider));
```

</details>

Ekran ma pola e-maila i hasła, cztery przyciski i dziennik, w którym najnowszy wpis jest na górze. Dziennik to lokalny stan ekranu (`setState`), a `ApiTablicy` przychodzi z providera. Błąd sieci to w `package:http` zawsze `ClientException`, więc `_zapytaj` łapie tylko ten typ:

```dart nocheck
    } on http.ClientException catch (e) {
      _dopisz(l10n.siecBrakOdpowiedzi(opis, e.message));
    }
```

Dopisz do `lib/l10n/app_pl.arb` klucze całego modułu:

```json
  "siecTytul": "Sieć z przeglądarki: {adres}",
  "@siecTytul": {"description": "Tytuł ekranu zapytań do API tablicy; adres API (moduł 2.3)", "placeholders": {"adres": {"type": "String"}}},
  "siecEmail": "E-mail",
  "@siecEmail": {"description": "Pole adresu e-mail do logowania w API tablicy (moduł 2.3)"},
  "siecHaslo": "Hasło",
  "@siecHaslo": {"description": "Pole hasła do logowania w API tablicy (moduł 2.3)"},
  "siecWersja": "Wersja API",
  "@siecWersja": {"description": "Przycisk zapytania GET /api/info (moduł 2.3)"},
  "siecZaloguj": "Zaloguj",
  "@siecZaloguj": {"description": "Przycisk logowania (moduł 2.3)"},
  "siecProjekty": "Projekty",
  "@siecProjekty": {"description": "Przycisk zapytania GET /api/projects z tokenem (moduł 2.3)"},
  "siecNaZywo": "Kanał na żywo",
  "@siecNaZywo": {"description": "Przycisk połączenia WebSocket z /api/live (moduł 2.3)"},
  "siecOdpowiedz": "{zapytanie} → {status}: {szczegoly}",
  "@siecOdpowiedz": {"description": "Wpis dziennika: zapytanie, kod odpowiedzi i szczegóły (nagłówki albo treść) (moduł 2.3)", "placeholders": {"zapytanie": {"type": "String"}, "status": {"type": "int"}, "szczegoly": {"type": "String"}}},
  "siecBrakOdpowiedzi": "{zapytanie}: brak odpowiedzi ({komunikat})",
  "@siecBrakOdpowiedzi": {"description": "Wpis dziennika: zapytanie bez odpowiedzi dla aplikacji, komunikat ClientException (moduł 2.3)", "placeholders": {"zapytanie": {"type": "String"}, "komunikat": {"type": "String"}}},
  "siecWiadomosc": "Kanał: {tresc}",
  "@siecWiadomosc": {"description": "Wpis dziennika: wiadomość z kanału WebSocket (moduł 2.3)", "placeholders": {"tresc": {"type": "String"}}},
  "siecBrakKanalu": "Kanał: brak połączenia ({komunikat})",
  "@siecBrakKanalu": {"description": "Wpis dziennika: nieudane połączenie WebSocket (moduł 2.3)", "placeholders": {"komunikat": {"type": "String"}}},
  "siecKanalZamkniety": "Kanał zamknięty: {kod} {powod}",
  "@siecKanalZamkniety": {"description": "Wpis dziennika: serwer zamknął kanał; kod i powód zamknięcia (moduł 2.3)", "placeholders": {"kod": {"type": "String"}, "powod": {"type": "String"}}},
  "siecCiasteczkaTytul": "Sesja w ciasteczku: {adres}",
  "@siecCiasteczkaTytul": {"description": "Tytuł ekranu z serwerem sesji w ciasteczku; adres serwera (moduł 2.3)", "placeholders": {"adres": {"type": "String"}}},
  "siecWysylajCiasteczka": "Wysyłaj ciasteczka (credentials: include)",
  "@siecWysylajCiasteczka": {"description": "Przełącznik trybu credentials zapytań fetch (moduł 2.3)"},
  "siecKto": "Kto jestem?",
  "@siecKto": {"description": "Przycisk zapytania GET /kto (moduł 2.3)"},
  "siecPokazCiasteczka": "Ciasteczka strony",
  "@siecPokazCiasteczka": {"description": "Przycisk, który pokazuje document.cookie (moduł 2.3)"},
  "siecCiasteczkaStrony": "document.cookie: „{wartosc}”",
  "@siecCiasteczkaStrony": {"description": "Wpis dziennika: wartość document.cookie (moduł 2.3)", "placeholders": {"wartosc": {"type": "String"}}}
```

i do `lib/l10n/app_en.arb`:

```json
  "siecTytul": "Network from the browser: {adres}",
  "siecEmail": "Email",
  "siecHaslo": "Password",
  "siecWersja": "API version",
  "siecZaloguj": "Log in",
  "siecProjekty": "Projects",
  "siecNaZywo": "Live channel",
  "siecOdpowiedz": "{zapytanie} → {status}: {szczegoly}",
  "siecBrakOdpowiedzi": "{zapytanie}: no response ({komunikat})",
  "siecWiadomosc": "Channel: {tresc}",
  "siecBrakKanalu": "Channel: no connection ({komunikat})",
  "siecKanalZamkniety": "Channel closed: {kod} {powod}",
  "siecCiasteczkaTytul": "Session in a cookie: {adres}",
  "siecWysylajCiasteczka": "Send cookies (credentials: include)",
  "siecKto": "Who am I?",
  "siecPokazCiasteczka": "Page cookies",
  "siecCiasteczkaStrony": "document.cookie: “{wartosc}”"
```

<details><summary>Pełny plik: <code>lib/m2_3/siec.dart</code> (136 linii)</summary>

```dart
// plik: lib/m2_3/siec.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../wspolne/aplikacja.dart';
import 'api_tablicy.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranSieci())));
}

/// Przyciski z zapytaniami do API tablicy i dziennik ich wyników.
class EkranSieci extends ConsumerStatefulWidget {
  const EkranSieci({super.key});

  @override
  ConsumerState<EkranSieci> createState() => _EkranSieciState();
}

class _EkranSieciState extends ConsumerState<EkranSieci> {
  final _email = TextEditingController();
  final _haslo = TextEditingController();
  final _dziennik = <String>[];

  @override
  void dispose() {
    _email.dispose();
    _haslo.dispose();
    super.dispose();
  }

  void _dopisz(String wpis) => setState(() => _dziennik.insert(0, wpis));

  /// Wysyła zapytanie i dopisuje wynik albo błąd do dziennika.
  Future<void> _zapytaj(
    String opis,
    Future<Odpowiedz> Function() wyslij,
  ) async {
    final l10n = context.l10n;
    try {
      final odpowiedz = await wyslij();
      _dopisz(
        l10n.siecOdpowiedz(
          opis,
          odpowiedz.status,
          odpowiedz.naglowki.join(', '),
        ),
      );
    } on http.ClientException catch (e) {
      _dopisz(l10n.siecBrakOdpowiedzi(opis, e.message));
    }
  }

  Future<void> _naZywo() async {
    final l10n = context.l10n;
    try {
      await for (final wiadomosc in ref.read(apiTablicyProvider).naZywo()) {
        _dopisz(l10n.siecWiadomosc(wiadomosc));
      }
    } on WebSocketChannelException catch (e) {
      _dopisz(l10n.siecBrakKanalu(e.message ?? ''));
    } on KanalZamkniety catch (e) {
      _dopisz(l10n.siecKanalZamkniety('${e.kod}', e.powod ?? ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final api = ref.watch(apiTablicyProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.siecTytul(api.adres.toString()))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _email,
                    decoration: InputDecoration(labelText: l10n.siecEmail),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextField(
                    controller: _haslo,
                    obscureText: true,
                    decoration: InputDecoration(labelText: l10n.siecHaslo),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: () => _zapytaj('GET /api/info', api.wersja),
                  child: Text(l10n.siecWersja),
                ),
                FilledButton.tonal(
                  onPressed: () => _zapytaj(
                    'POST /api/auth/login',
                    () => api.zaloguj(_email.text.trim(), _haslo.text),
                  ),
                  child: Text(l10n.siecZaloguj),
                ),
                FilledButton.tonal(
                  onPressed: () => _zapytaj('GET /api/projects', api.projekty),
                  child: Text(l10n.siecProjekty),
                ),
                FilledButton.tonal(
                  onPressed: _naZywo,
                  child: Text(l10n.siecNaZywo),
                ),
              ],
            ),
            const Divider(height: 32),
            Expanded(
              child: SelectionArea(
                child: ListView(
                  children: [for (final wpis in _dziennik) Text(wpis)],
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

Uruchom aplikację na porcie z `CORS_ORIGINS`:

```console
$ flutter run -d chrome --web-port 8000 -t lib/m2_3/siec.dart
```

Kliknij „Wersja API”, zaloguj się jako Ala, kliknij dwa razy „Projekty”, a na koniec „Kanał na żywo”:

![Ekran Sieć z przeglądarki: pola e-mail i hasło wypełnione, cztery przyciski, a pod nimi dziennik: dwie wiadomości kanału, dwa razy GET /api/projects → 200, POST /api/auth/login → 200 i GET /api/info → 200, każde z listą nagłówków](img/m2_3_siec.png)

Wszystkie odpowiedzi to `200`, a Dart widział w każdej najwyżej cztery nagłówki. Dwie następne sekcje wyjaśniają, co działo się po drodze.

## 4. Zapytanie proste i preflight

Chrome dzieli zapytania do innego originu na dwa rodzaje. **Zapytanie proste** wysyła od razu, z nagłówkiem `Origin`. Proste jest zapytanie `GET`, `HEAD` albo `POST`, które ma tylko nagłówki z krótkiej listy standardu Fetch (m.in. `accept`, `accept-language`, `content-language`), a `content-type`, jeśli jest, ma jedną z trzech wartości: `text/plain`, `multipart/form-data` albo `application/x-www-form-urlencoded`. Każde inne zapytanie poprzedza **preflight**: `OPTIONS` z pytaniem o metodę i nagłówki. Właściwe zapytanie wychodzi dopiero po zgodzie serwera.

Tak wyglądało w protokole DevTools kliknięcie „Wersja API” (nagłówki skrócone do tych, które mają tu znaczenie):

```
GET http://localhost:8080/api/info
  Origin: http://localhost:8000
  Sec-Fetch-Mode: cors
  Sec-Fetch-Site: same-site
→ 200
  access-control-allow-origin: http://localhost:8000
  access-control-expose-headers: etag, location, retry-after, x-request-id
```

A tak „Projekty”, z tokenem w nagłówku:

```
OPTIONS http://localhost:8080/api/projects
  Access-Control-Request-Headers: authorization
  Access-Control-Request-Method: GET
  Origin: http://localhost:8000
→ 204
  access-control-allow-headers: authorization, content-type, if-none-match, idempotency-key, x-app-version, x-request-id
  access-control-allow-methods: GET, HEAD, POST, PUT, PATCH, DELETE
  access-control-allow-origin: http://localhost:8000
  access-control-max-age: 600
GET http://localhost:8080/api/projects
  Origin: http://localhost:8000
  authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9…
→ 200
```

Preflight nie niesie tokenu, dlatego serwer odpowiada na niego, zanim sprawdzi uwierzytelnienie. Cztery przyciski dały w Chrome:

| Zapytanie | Co je wyróżnia | Preflight |
|---|---|---|
| `GET /api/info` | brak własnych nagłówków | nie |
| `POST /api/auth/login` | `content-type: application/json` | tak, `Access-Control-Request-Headers: content-type` |
| `GET /api/projects` (pierwsze) | `authorization` | tak, `Access-Control-Request-Headers: authorization` |
| `GET /api/projects` (drugie) | to samo | nie: Chrome pamięta zgodę przez `access-control-max-age: 600` sekund |
| `GET /api/info` z `x-app-version` (ćwiczenie 2) | własny nagłówek | tak |

Pamięć zgód działa dla konkretnego adresu: `/api/info` i `/api/projects` dostają osobne preflighty. Aplikacja, która wysyła `x-app-version` do każdego zapytania (jak `TaskboardApi`), płaci więc jednym dodatkowym zapytaniem przy pierwszym użyciu każdego adresu w ciągu 10 minut. Adresy dwóch różnych zadań to też dwa adresy, więc przy wolnym łączu preflighty widać w czasie otwierania kolejnych ekranów. Znikają, gdy aplikacja i API mają jeden origin; tak ustawisz to w [projekcie 4.1](../04-projekt/01-tablica-w-przegladarce.md).

> **Pułapka:** zapytanie proste wychodzi bez pytania o zgodę, także z obcego originu. Z `http://127.0.0.1:8000` kliknięcie „Wersja API” skończyło się w Darcie błędem, ale dziennik serwera pokazał obsłużone zapytanie: `request method=GET path=/api/info status=200`. CORS chroni odpowiedź przed odczytem, a nie serwer przed zapytaniem. Ćwiczenie 1 pokazuje, co to znaczy dla `POST`.

## 5. Co widzi Dart

### Nagłówki odpowiedzi

`curl` widzi w odpowiedzi na `GET /api/info` czternaście nagłówków, m.in. `content-security-policy`, `server-timing`, `x-content-type-options`. Dart w Chrome dostał cztery: `content-length`, `content-type`, `etag`, `x-request-id`. Skrypt strony widzi z odpowiedzi innego originu tylko nagłówki z listy bezpiecznych (m.in. `content-type`, `content-length`, `cache-control`, `last-modified`) i te, które serwer wymienił w `access-control-expose-headers`. Dlatego logowanie, które nie ma `etag`, pokazało trzy nagłówki. Dokumentacja `BaseResponse.headers` w `package:http` uprzedza o tym:

```dart zrodlo
  /// Some headers may be excluded by the [Client] for security or privacy
  /// reasons. For example, browser-based clients can only return headers in the
  /// CORS safelist or specifically allowed by the server. The server can
  /// control which headers are exposed to clients running in the browser by
  /// setting the
```

Nagłówek, którego serwer nie odsłonił, w Darcie nie istnieje: `odpowiedz.headers['server-timing']` to `null`, bez żadnego ostrzeżenia. Tak samo zniknąłby `idempotent-replayed` z odpowiedzi na powtórzone zapytanie z kluczem idempotencji, bo serwer tablicy nie ma go na liście `_exposedHeaders`.

### Pamięć podręczna przeglądarki

Drugie kliknięcie „Projekty” pokazało w dzienniku `200`. W protokole DevTools wyglądało to inaczej: Chrome sam dołożył `If-None-Match: W/"3c2f93be02e8d367"` z poprzedniej odpowiedzi, serwer odpowiedział `304` bez treści, a Chrome oddał aplikacji `200` z treścią ze swojej pamięci podręcznej. Aplikacja na webie dostaje więc warunkowy `GET` bez własnego kodu, ale nie widzi, że odpowiedź przyszła z pamięci. Na desktopie `IOClient` nie ma pamięci podręcznej, a `304` zobaczysz tylko po własnym `If-None-Match`.

### Jeden błąd na wszystko

Ten sam build otwarty z `http://127.0.0.1:8000`, czyli z originu spoza `CORS_ORIGINS`, zapisał w dzienniku przy każdym przycisku to samo:

```
GET /api/info: brak odpowiedzi (Failed to fetch)
```

Konsola Chrome mówi więcej, ale tylko człowiekowi. Dla zapytania prostego i dla zapytania z preflightem komunikaty są różne:

```
Access to fetch at 'http://localhost:8080/api/info' from origin 'http://127.0.0.1:8000' has been blocked by CORS policy: No 'Access-Control-Allow-Origin' header is present on the requested resource.
Access to fetch at 'http://localhost:8080/api/projects' from origin 'http://127.0.0.1:8000' has been blocked by CORS policy: Response to preflight request doesn't pass access control check: No 'Access-Control-Allow-Origin' header is present on the requested resource.
```

Wyłączony serwer daje w konsoli `Failed to load resource: net::ERR_CONNECTION_REFUSED`, a w Darcie znowu `ClientException` z komunikatem `Failed to fetch`. To komunikat błędu `TypeError`, którym `fetch` odrzuca obietnicę; `BrowserClient` obcina tylko przedrostek (`browser_client.dart`):

```dart zrodlo
    var message = e.toString();
    if (message.startsWith('TypeError: ')) {
      message = message.substring('TypeError: '.length);
    }
    e = ClientException(message, requestUrl);
```

Komunikat był taki sam w buildzie JavaScript, w WebAssembly i w teście w Chrome (dartdevc). Aplikacja nie odróżni więc braku sieci, wyłączonego serwera i odmowy CORS. Rozróżnić je możesz tylko ty, w konsoli i w zakładce Network.

## 6. `package:http` w przeglądarce

`http.Client()` to fabryka, która wybiera implementację importem warunkowym (`client.dart`):

```dart zrodlo
import 'client_stub.dart'
    if (dart.library.js_interop) 'browser_client.dart'
    if (dart.library.io) 'io_client.dart';
```

W przeglądarce dostajesz `BrowserClient` (test w Chrome w sekcji 9 to sprawdza), który od wersji 1.3 wysyła zapytania przez `fetch`. Kod, który używa tylko `http.Client`, działa wszędzie, ale przeglądarka zmienia kilka rzeczy:

| Sprawa | `IOClient` (desktop, testy w VM) | `BrowserClient` (Chrome) |
|---|---|---|
| nagłówki `cookie`, `origin`, `referer`, `host`, `user-agent` | wysyła to, co ustawisz | pomija po cichu: Chrome wysłał własne `Origin`, `Referer`, `Host`, `User-Agent` i żadnego `Cookie`, bez błędu |
| nagłówki odpowiedzi | wszystkie | tylko bezpieczne i odsłonięte (sekcja 5) |
| `304` i pamięć podręczna | brak pamięci | pamięć przeglądarki, `304` zamienia się w `200` |
| ciasteczka | nikt ich nie zapisuje ani nie wysyła sam | przeglądarka, zależnie od `credentials` (sekcja 7) |
| certyfikaty | `SecurityContext`, własne CA (Riverpod 2.1) | magazyn zaufania systemu i przeglądarki; z Darta nic nie ustawisz |
| błędy | `ClientException` z przyczyną od systemu, np. `Connection refused` | zawsze `Failed to fetch` |

Dokumentacja klasy `BrowserClient` dodaje kilka ograniczeń samego `fetch`:

```dart zrodlo
/// This client inherits some limitations of `window.fetch`:
///
/// - [BaseRequest.persistentConnection] is ignored;
/// - Setting [BaseRequest.followRedirects] to `false` will cause
///   [ClientException] when a redirect is encountered;
/// - The value of [BaseRequest.maxRedirects] is ignored.
///
/// Responses are streamed but requests are not. A request will only be sent
/// once all the data is available.
```

> **Pułapka:** `http.Request` z treścią ustawioną przez `body` i bez `content-type` dostaje `text/plain; charset=utf-8` (`request.dart`). To wartość z listy zapytań prostych, więc takie zapytanie nie ma preflightu, a serwer tablicy odpowiada na nie `415` „Oczekiwano application/json”. Zawsze ustawiaj `content-type` jawnie.

## 7. Ciasteczka a tokeny

### Gdzie trzymać token

Aplikacja tablicy z Riverpoda trzyma tokeny w `shared_preferences`, czyli w przeglądarce w `localStorage` ([Riverpod 2.3](../../02-riverpod/02-aplikacja/03-sesja.md#1-gdzie-trzymać-tokeny); format wpisów pokazuje [moduł 2.4](04-dane.md)). Laboratorium z sekcji 3 trzyma token tylko w pamięci. Trzecia możliwość to sesja w ciasteczku, które ustawia serwer. Każda ma inną cenę:

| | Token w pamięci | Token w `localStorage` | Sesja w ciasteczku `HttpOnly` |
|---|---|---|---|
| przetrwa odświeżenie strony | nie | tak | tak |
| odczyta go skrypt wstrzyknięty na stronę (XSS) | tylko z pamięci działającej aplikacji, co jest trudniejsze | tak, jednym wywołaniem | nie |
| przeglądarka dołącza go sama | nie, dokłada go kod | nie, dokłada go kod | tak, do każdego zapytania do serwera |
| zagrożenie CSRF (cudza strona wysyła zapytanie w imieniu użytkownika) | brak | brak | jest; ogranicza je `SameSite` |
| wymaga od serwera | nagłówka `authorization` w `allow-headers` | to samo | `allow-credentials: true` i dokładnego originu |

Ciasteczko `HttpOnly` chroni przed kradzieżą, ale nie przed użyciem: wstrzyknięty skrypt nie odczyta sesji, a mimo to może wysyłać zapytania, do których przeglądarka ją dołączy. Żadne miejsce w przeglądarce nie jest więc bezpieczne przy luce XSS; różnią się tym, czy napastnik może zabrać token ze sobą. Serwer tablicy używa tokenów w nagłówku, a ciasteczek nie obsługuje ([CSRF i XSS w module 4.6 tutorialu Darta](../../../dart-tutorial/03-backend/04-security/06-bezpieczenstwo-w-praktyce.md#5-csrf-i-xss)). Zachowanie ciasteczek sprawdzisz na osobnym serwerze.

### Serwer sesji w ciasteczku

`tool/ciasteczka.dart` to serwer na `dart:io`, napisany tak jak `tool/serwer.dart` z [modułu 1.2](../01-przegladarka/02-adres.md). Ma dwa adresy. `POST /zaloguj` ustawia dwa ciasteczka: `sesja` z `HttpOnly` i `motyw` bez niego. `GET /kto` odpowiada `zalogowany`, gdy przyszło ciasteczko znanej sesji. CORS z ciasteczkami wymaga od serwera dwóch rzeczy: `access-control-allow-credentials: true` i dokładnego originu w `access-control-allow-origin`, bez gwiazdki (ćwiczenie 3):

```dart
// plik: tool/ciasteczka.dart
// Serwer sesji w ciasteczku, tylko do sprawdzania przeglądarki (moduł 2.3).
// Użycie: dart run tool/ciasteczka.dart [port] [origin_aplikacji]
//   dart run tool/ciasteczka.dart 8081 http://localhost:8000
import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// POST /zaloguj ustawia dwa ciasteczka: `sesja` (HttpOnly) i `motyw`
/// (bez HttpOnly). GET /kto mówi, czy przyszło ciasteczko znanej sesji.
/// CORS z ciasteczkami: dokładny origin aplikacji (nie `*`)
/// i `access-control-allow-credentials: true`.
Future<HttpServer> uruchomSerwerCiasteczek(int port, String origin) async {
  final sesje = <String>{};
  final losowe = Random.secure();
  final serwer = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  serwer.listen((zapytanie) async {
    final odpowiedz = zapytanie.response;
    if (zapytanie.headers.value('origin') == origin) {
      odpowiedz.headers
        ..set('access-control-allow-origin', origin)
        ..set('access-control-allow-credentials', 'true')
        ..set('vary', 'origin');
    }
    switch ((zapytanie.method, zapytanie.uri.path)) {
      case ('POST', '/zaloguj'):
        final sesja = base64Url.encode(
          List.generate(16, (_) => losowe.nextInt(256)),
        );
        sesje.add(sesja);
        odpowiedz.statusCode = HttpStatus.noContent;
        odpowiedz.cookies
          // Konstruktor Cookie ustawia httpOnly = true sam.
          ..add(
            Cookie('sesja', sesja)
              ..path = '/'
              ..sameSite = SameSite.lax,
          )
          ..add(
            Cookie('motyw', 'ciemny')
              ..path = '/'
              ..sameSite = SameSite.lax
              ..httpOnly = false,
          );
      case ('GET', '/kto'):
        final ciasteczko = zapytanie.cookies
            .where((c) => c.name == 'sesja')
            .firstOrNull;
        odpowiedz.headers.contentType = ContentType.text;
        odpowiedz.write(
          sesje.contains(ciasteczko?.value) ? 'zalogowany' : 'anonim',
        );
      default:
        odpowiedz.statusCode = HttpStatus.notFound;
    }
    await odpowiedz.close();
  });
  return serwer;
}

Future<void> main(List<String> argumenty) async {
  final port = argumenty.isNotEmpty ? int.parse(argumenty[0]) : 8081;
  final origin = argumenty.length > 1 ? argumenty[1] : 'http://localhost:8000';
  final serwer = await uruchomSerwerCiasteczek(port, origin);
  stdout.writeln(
    'Ciasteczka: http://localhost:${serwer.port}, aplikacja: $origin',
  );
}
```

> **Pułapka:** konstruktor `Cookie` z `dart:io` ustawia `httpOnly = true` (`http_headers.dart`), choć pole ma domyślnie `false`. `Cookie('motyw', 'ciemny').toString()` daje `motyw=ciemny; HttpOnly`. Ciasteczko, które ma być widoczne dla skryptu strony, potrzebuje jawnego `..httpOnly = false`.

Uruchom go w drugim terminalu:

```console
$ dart run tool/ciasteczka.dart
Ciasteczka: http://localhost:8081, aplikacja: http://localhost:8000
```

### `credentials: include`

`fetch` ma trzy tryby ciasteczek: `omit`, `same-origin` (domyślny) i `include`. Tylko w trybie `include` przeglądarka dołącza ciasteczka do zapytania pod inny origin i zapisuje te, które przyszły w odpowiedzi. `BrowserClient` przyjmuje tryb w konstruktorze. To API przeglądarki, więc żyje za importem warunkowym, jak `Przegladarka` w [module 2.1](01-js-interop.md):

```dart
// plik: lib/m2_3/klient_web.dart
import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

/// Klient, który dołącza ciasteczka także do zapytań pod inny origin
/// i zapisuje ciasteczka z ich odpowiedzi (fetch z credentials: include).
http.Client klientZCiasteczkami() =>
    BrowserClient(requestCredentials: .include);

/// Ciasteczka, które widzi skrypt strony (bez tych z HttpOnly).
String ciasteczkaStrony() => web.document.cookie;
```

```dart
// plik: lib/m2_3/klient_vm.dart
import 'package:http/http.dart' as http;

/// Poza przeglądarką ciasteczkami nikt nie zarządza: IOClient ich
/// nie zapisuje ani nie wysyła sam.
http.Client klientZCiasteczkami() => http.Client();

/// Poza przeglądarką nie ma document.cookie.
String ciasteczkaStrony() => '';
```

`.include` to skrót kropkowy z Darta 3.10: kompilator zna typ parametru i sam dopisuje nazwę typu wyliczeniowego.

> **Pułapka:** w `http` 1.7.0 typ trybu nazywa się `RequestCredentials` (lista zmian mówi o `BrowserCredentialsMode`) i `package:http/browser_client.dart` go nie eksportuje. `BrowserClient(requestCredentials: RequestCredentials.include)` kończy się błędem analizatora: „Undefined name 'RequestCredentials'.”. Zostają dwie drogi: skrót kropkowy jak wyżej albo starsze `BrowserClient()..withCredentials = true`, które według komentarza w źródle ma zostać oznaczone jako przestarzałe.

Ekran ciasteczek ma przełącznik trybu i trzy przyciski: logowanie, „Kto jestem?” i podgląd `document.cookie`. Przy wyłączonym przełączniku wysyła zapytania zwykłym `http.Client()`, czyli w trybie `same-origin`:

<details><summary>Pełny plik: <code>lib/m2_3/ciasteczka.dart</code> (106 linii)</summary>

```dart
// plik: lib/m2_3/ciasteczka.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'klient_vm.dart' if (dart.library.js_interop) 'klient_web.dart';

/// Serwer z tool/ciasteczka.dart: --dart-define=CIASTECZKA=http://…
const adresCiasteczek = String.fromEnvironment(
  'CIASTECZKA',
  defaultValue: 'http://localhost:8081',
);

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranCiasteczek())),
  );
}

/// Logowanie do serwera, który trzyma sesję w ciasteczku HttpOnly.
class EkranCiasteczek extends StatefulWidget {
  const EkranCiasteczek({super.key});

  @override
  State<EkranCiasteczek> createState() => _EkranCiasteczekState();
}

class _EkranCiasteczekState extends State<EkranCiasteczek> {
  final _zwykly = http.Client();
  final _zCiasteczkami = klientZCiasteczkami();
  var _wysylajCiasteczka = false;
  final _dziennik = <String>[];

  @override
  void dispose() {
    _zwykly.close();
    _zCiasteczkami.close();
    super.dispose();
  }

  void _dopisz(String wpis) => setState(() => _dziennik.insert(0, wpis));

  Future<void> _zapytaj(String metoda, String sciezka) async {
    final l10n = context.l10n;
    final klient = _wysylajCiasteczka ? _zCiasteczkami : _zwykly;
    final opis = '$metoda $sciezka';
    try {
      final odpowiedz = await klient.send(
        http.Request(metoda, Uri.parse(adresCiasteczek).resolve(sciezka)),
      );
      final tresc = await odpowiedz.stream.bytesToString();
      _dopisz(l10n.siecOdpowiedz(opis, odpowiedz.statusCode, tresc));
    } on http.ClientException catch (e) {
      _dopisz(l10n.siecBrakOdpowiedzi(opis, e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.siecCiasteczkaTytul(adresCiasteczek))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              title: Text(l10n.siecWysylajCiasteczka),
              value: _wysylajCiasteczka,
              onChanged: (wartosc) =>
                  setState(() => _wysylajCiasteczka = wartosc),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: () => _zapytaj('POST', '/zaloguj'),
                  child: Text(l10n.siecZaloguj),
                ),
                FilledButton.tonal(
                  onPressed: () => _zapytaj('GET', '/kto'),
                  child: Text(l10n.siecKto),
                ),
                FilledButton.tonal(
                  onPressed: () =>
                      _dopisz(l10n.siecCiasteczkaStrony(ciasteczkaStrony())),
                  child: Text(l10n.siecPokazCiasteczka),
                ),
              ],
            ),
            const Divider(height: 32),
            Expanded(
              child: SelectionArea(
                child: ListView(
                  children: [for (final wpis in _dziennik) Text(wpis)],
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

```console
$ flutter run -d chrome --web-port 8000 -t lib/m2_3/ciasteczka.dart
```

![Ekran po angielsku w ciemnym motywie: Session in a cookie, włączony przełącznik Send cookies, przyciski Log in, Who am I?, Page cookies, a w dzienniku od dołu: POST /zaloguj 204, GET /kto 200 anonim, POST /zaloguj 204, GET /kto 200 zalogowany, document.cookie motyw=ciemny](img/m2_3_ciasteczka_en_ciemny.png)

Zrzut pokazuje dwa podejścia, od dołu: logowanie i „Kto jestem?” bez ciasteczek, potem to samo z włączonym przełącznikiem. Protokół DevTools i dziennik dały:

| Krok | Co zrobił Chrome | Wynik |
|---|---|---|
| `POST /zaloguj`, tryb `same-origin` | odpowiedź z dwoma `Set-Cookie` przyszła, ale ciasteczek nie zapisał | `document.cookie` puste |
| `GET /kto`, tryb `same-origin` | bez nagłówka `Cookie` | `anonim` |
| `POST /zaloguj`, tryb `include` | zapisał oba ciasteczka | |
| `GET /kto`, tryb `include` | `Cookie: sesja=xH2X7Y-XweAf5nyqWO3zTA==; motyw=ciemny` | `zalogowany` |
| `document.cookie` na `http://localhost:8000` | | `motyw=ciemny` |
| to samo z `http://127.0.0.1:8000` (serwer z tym originem) | oba ciasteczka zablokowane, powód `SchemefulSameSiteLax` | `anonim` |

`document.cookie` strony z portu 8000 pokazał ciasteczko, które ustawił serwer z portu 8081: ciasteczka należą do hosta, a nie do originu, i port ich nie rozdziela. Nie pokazał za to `sesja`, bo ma `HttpOnly`. Ostatni wiersz to `SameSite=Lax` w działaniu: z innej witryny (`cross-site`) przeglądarka nie zapisała ciasteczek z odpowiedzi na `fetch`, choć CORS się zgodził.

Wniosek dla aplikacji Fluttera na webie: sesja w ciasteczku `HttpOnly` i `SameSite` to dobry wybór, gdy aplikacja i API leżą w jednej witrynie (`app.example.com` i `api.example.com`) i gdy serwer jest na nią przygotowany. Wymaga `credentials: include`, CORS z `allow-credentials` i ochrony przed CSRF, a poza `localhost` także atrybutu `Secure`, żeby ciasteczko nie poszło zwykłym HTTP. Gdy API leży w innej witrynie, potrzebne byłoby `SameSite=None; Secure`, ale na takie ciasteczka nie można liczyć: przeglądarki coraz częściej blokują je jako ciasteczka stron trzecich. Gdy API ma obsługiwać także aplikacje desktopowe i mobilne, tokeny w nagłówku są prostsze, a ryzyko `localStorage` ogranicza krótki czas życia tokenu dostępu i rotacja tokenu odświeżającego (Riverpod 2.3).

## 8. WebSocket w przeglądarce

Kanał na żywo z [Riverpoda 2.6](../../02-riverpod/02-aplikacja/06-na-zywo.md) otwiera na webie `WebSocketChannel.connect`, a pod spodem obiekt `WebSocket` przeglądarki. Jego konstruktor przyjmuje tylko adres i listę podprotokołów. Nie ma parametru nagłówków ani pingu; te ma tylko `IOWebSocketChannel.connect` (`headers`, `pingInterval`), dostępny poza przeglądarką. Dlatego token nie może iść w `authorization` i serwer tablicy czyta go z pierwszej wiadomości ([moduł 5.3 o backendzie w tutorialu Darta](../../../dart-tutorial/03-backend/05-live/03-rozglaszanie.md#1-jak-uwierzytelnić-websocket)). Robi to `naZywo`:

```dart nocheck
    await for (final wiadomosc in kanal.stream) {
      yield wiadomosc as String;
      final typ = (jsonDecode(wiadomosc) as Map<String, Object?>)['type'];
      if (typ == 'welcome') {
        kanal.sink.add(
          jsonEncode({'type': 'authenticate', 'accessToken': _token}),
        );
      } else if (typ == 'authenticated') {
        uwierzytelniony = true;
        break;
      }
    }
```

Jeden nagłówek przeglądarka dokłada sama: `Origin`. W protokole DevTools uzgadnianie z `http://localhost:8000` miało `Origin: http://localhost:8000` i dostało `101`. CORS nie dotyczy WebSocketów, ale serwer tablicy sprawdza `Origin` według tej samej listy `CORS_ORIGINS`. Z `http://127.0.0.1:8000` konsola pokazała:

```
WebSocket connection to 'ws://localhost:8080/api/live' failed: Error during WebSocket handshake: Unexpected response code: 403
```

Dart dostał z `kanal.ready` wyjątek `WebSocketChannelException` z komunikatem `WebSocketException: Failed to connect WebSocket`, a dziennik ekranu „Kanał: brak połączenia (WebSocketException: Failed to connect WebSocket)”. Kodu `403` w nim nie ma: API przeglądarki go nie udostępnia. Taki sam wyjątek daje wyłączony serwer (test w sekcji 9).

Inaczej jest, gdy połączenie już działa i to serwer je zamyka. Kod i powód zamknięcia przychodzą w ramce zamykającej, więc `closeCode` i `closeReason` są dostępne także w przeglądarce. Kliknij „Kanał na żywo” bez logowania. Token to wtedy `null`, serwer odpowiada na `authenticate` wiadomością `error`, a po 5 sekundach zamyka kanał. W Chrome dziennik pokazał kolejno:

```
Kanał: {"type":"welcome","protocolVersion":1}
Kanał: {"type":"error","code":"bad_message","message":"Nieznana wiadomość"}
Kanał zamknięty: 4408 Brak uwierzytelnienia
```

Przy złym tokenie serwer zamyka kanał od razu, kodem 4401 i powodem „Nieprawidłowy token” (test w sekcji 9).

> **W przeglądarce:** adres `wss://` sprawdza przeglądarka, według swojego magazynu certyfikatów, tak jak `https://` w `fetch`. Własnego CA, które desktopowa wersja tablicy przekazuje w `SecurityContext` ([Riverpod 2.1](../../02-riverpod/02-aplikacja/01-warstwy.md)), w przeglądarce nie przekażesz z Darta.

## 9. Testy

### Maszyna wirtualna

Logikę `ApiTablicy` sprawdza `MockClient` z `package:http/testing.dart`, jak w Riverpodzie: sprawdź, że logowanie ustawia `content-type`, a token trafia do `authorization`. Kanał na żywo testuje prawdziwy serwer WebSocket z `dart:io`, uruchomiony w teście na wolnym porcie. Mówi protokołem `/api/live` i wpuszcza tylko token „dobry”. Niżej najciekawszy przypadek z tego testu; `zalogowane` to pomocnik, który tworzy `ApiTablicy` z podanym tokenem:

```dart nocheck
    test('zły token: serwer zamyka kanał kodem 4401', () async {
      final api = await zalogowane('zly');
      await expectLater(
        api.naZywo().drain<void>(),
        throwsA(
          isA<KanalZamkniety>()
              .having((e) => e.kod, 'kod', 4401)
              .having((e) => e.powod, 'powod', 'Nieprawidłowy token'),
        ),
      );
    });
```

> **Pułapka:** w teście metody `wersja` nie porównuj całego wyniku naraz: `expect(await api.wersja(), (status: 200, naglowki: ['content-type', 'etag']))`. Taki test nie przechodzi, choć komunikat pokazuje dwa identyczne rekordy: „Expected: … (naglowki: [content-type, etag], status: 200) Actual: … (naglowki: [content-type, etag], status: 200)”. Rekordy porównują pola przez `==`, a listy w Darcie przez tożsamość, tak jak w pułapce z atrapą serwera w [Riverpodzie 2.2](../../02-riverpod/02-aplikacja/02-klient-rest.md#8-testy-na-atrapie-serwera). Rozłóż rekord i porównaj pola osobno.

Serwer ciasteczek uruchomisz w teście tak samo, na wolnym porcie. Warto sprawdzić, że `Set-Cookie` ma `HttpOnly` tylko przy sesji, nagłówki CORS są tylko dla znanego originu, a `zalogowany` tylko z ciasteczkiem. W teście ekranu podmień `klientHttpProvider` na `MockClient` i sprawdź wpisy dziennika, także ten po `ClientException`. Wynik niżej pochodzi z kompletu dziesięciu testów; u ciebie liczba będzie inna:

```console
$ flutter test test/m2_3
…
00:01 +10: All tests passed!
```

### Chrome

Fakty o przeglądarce sprawdza test w Chrome: jaki klient daje `http.Client()`, jaki tryb ma klient z ciasteczkami i jakie komunikaty dostaje Dart, gdy serwera nie ma. Port 8099 jest celowo pusty:

```dart
// plik: test/m2_3/fakty_test.dart
@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;
import 'package:strona/m2_3/klient_web.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  test('http.Client() w przeglądarce to BrowserClient', () {
    final klient = http.Client();
    addTearDown(klient.close);
    expect(klient, isA<BrowserClient>());
    expect((klient as BrowserClient).withCredentials, isFalse);
  });

  test('klient z ciasteczkami ma credentials: include', () {
    final klient = klientZCiasteczkami();
    addTearDown(klient.close);
    expect((klient as BrowserClient).withCredentials, isTrue);
  });

  test('brak serwera: ClientException „Failed to fetch”', () async {
    final klient = http.Client();
    addTearDown(klient.close);
    await expectLater(
      klient.get(Uri.parse('http://localhost:8099/api/info')),
      throwsA(
        isA<http.ClientException>().having(
          (e) => e.message,
          'message',
          'Failed to fetch',
        ),
      ),
    );
  });

  test(
    'brak serwera WebSocket: ready rzuca WebSocketChannelException',
    () async {
      final kanal = WebSocketChannel.connect(
        Uri.parse('ws://localhost:8099/api/live'),
      );
      await expectLater(
        kanal.ready,
        throwsA(
          isA<WebSocketChannelException>().having(
            (e) => e.message,
            'message',
            'WebSocketException: Failed to connect WebSocket',
          ),
        ),
      );
    },
  );
}
```

```console
$ flutter test --platform chrome test/m2_3/fakty_test.dart
…
00:00 +4: All tests passed!
$ flutter test --platform chrome --wasm test/m2_3/fakty_test.dart
…
00:00 +4: All tests passed!
```

CORS, preflightu ani ciasteczek ten test nie sprawdzi: strona testu ma inny origin niż serwer tablicy, a test nie może zależeć od uruchomionego serwera. Te zachowania widać tylko w prawdziwym Chrome, w protokole DevTools.

## Ćwiczenia

### Ćwiczenie 1: Zapomniany `content-type` (Przewidź wynik)

Ktoś usunął z `zaloguj` linię `..headers['content-type'] = 'application/json'`. Aplikację otwarto z `http://127.0.0.1:8000`, czyli z originu, którego serwer nie wpuszcza. Czy serwer dostanie `POST /api/auth/login`? Co zobaczy Dart?

<details>
<summary>Odpowiedź</summary>

Serwer dostanie zapytanie i je obsłuży. Bez jawnego `content-type` treść dostaje `text/plain; charset=utf-8`, a takie zapytanie jest proste, więc Chrome wysyła je bez preflightu. Serwer odrzuca je kodem `415`; w dzienniku serwera pojawiła się linia `request method=POST path=/api/auth/login status=415`. Odpowiedź nie ma `access-control-allow-origin`, więc Chrome nie oddaje jej aplikacji: Dart dostaje `ClientException` „Failed to fetch”, a konsola „No 'Access-Control-Allow-Origin' header is present on the requested resource.” bez słowa o preflighcie.

Gdyby endpoint przyjmował `text/plain`, zapytanie z obcej strony zmieniłoby stan na serwerze. Dlatego serwer tablicy wymaga `application/json` dla `POST` i `PATCH` (inaczej `415`): każde zapytanie z JSON-em musi przejść przez preflight.

</details>

### Ćwiczenie 2: Wersja aplikacji w każdym zapytaniu (Zadanie)

Napisz w `lib/m2_3/cwiczenie_wersja.dart` klienta `KlientZWersja`, który dokleja `x-app-version` do każdego zapytania innego klienta, i uruchom z nim ekran laboratorium. Ile zapytań wyśle Chrome po trzech kliknięciach „Wersja API”? Dopisz test w `test/m2_3/cwiczenia_test.dart`.

<details>
<summary>Rozwiązanie referencyjne</summary>

Klient rozszerza `http.BaseClient`, jak radzi dokumentacja `Client` w `package:http`, i nadpisuje tylko `send`. `main` podmienia `klientHttpProvider` przez `overrideWith`, a reszta ekranu zostaje bez zmian:

```dart
// plik: lib/m2_3/cwiczenie_wersja.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'api_tablicy.dart';
import 'siec.dart';

/// Dokleja nagłówek x-app-version do każdego zapytania.
class KlientZWersja extends http.BaseClient {
  KlientZWersja(this._wewnetrzny, this.wersja);

  final http.Client _wewnetrzny;
  final String wersja;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['x-app-version'] = wersja;
    return _wewnetrzny.send(request);
  }

  @override
  void close() => _wewnetrzny.close();
}

void main() {
  runApp(
    ProviderScope(
      overrides: [
        klientHttpProvider.overrideWith((ref) {
          final klient = KlientZWersja(http.Client(), '1.0.0');
          ref.onDispose(klient.close);
          return klient;
        }),
      ],
      child: const AplikacjaPrzykladu(ekran: EkranSieci()),
    ),
  );
}
```

Test sprawdza nagłówek na `MockClient`:

```dart
// plik: test/m2_3/cwiczenia_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:strona/m2_3/api_tablicy.dart';
import 'package:strona/m2_3/cwiczenie_wersja.dart';

void main() {
  test('KlientZWersja dokleja x-app-version do każdego zapytania', () async {
    final wyslane = <Map<String, String>>[];
    final api = ApiTablicy(
      KlientZWersja(
        MockClient((zapytanie) async {
          wyslane.add(zapytanie.headers);
          return http.Response('{}', 200);
        }),
        '1.0.0',
      ),
      adres: Uri.parse('http://localhost:8080'),
    );
    await api.wersja();
    await api.zaloguj('ala@example.com', 'hasło');
    expect(wyslane.map((n) => n['x-app-version']), ['1.0.0', '1.0.0']);
    expect(wyslane[1]['content-type'], 'application/json');
  });
}
```

Chrome wysłał cztery zapytania: `OPTIONS /api/info` z `Access-Control-Request-Headers: x-app-version` i trzy razy `GET /api/info`. Bez `KlientZWersja` były trzy `GET` bez preflightu. Drugi i trzeci `GET` nie miały preflightu, bo zgoda z `access-control-max-age: 600` była jeszcze ważna.

</details>

### Ćwiczenie 3: Gwiazdka (Przewidź wynik)

W kopii `tool/ciasteczka.dart` ktoś zmienił `..set('access-control-allow-origin', origin)` na `..set('access-control-allow-origin', '*')`, bo „gwiazdka wpuszcza wszystkich”. Co pokaże ekran ciasteczek po kliknięciu „Zaloguj” z włączonym przełącznikiem? Czy ciasteczka zostaną zapisane?

<details>
<summary>Odpowiedź</summary>

Dziennik pokazał „POST /zaloguj: brak odpowiedzi (Failed to fetch)”, a konsola:

```
Access to fetch at 'http://localhost:8083/zaloguj' from origin 'http://localhost:8000' has been blocked by CORS policy: The value of the 'Access-Control-Allow-Origin' header in the response must not be the wildcard '*' when the request's credentials mode is 'include'.
```

Kopia działała na porcie 8083, stąd adres. Mimo błędu ciasteczka zostały zapisane: zaraz potem „Ciasteczka strony” pokazały `motyw=ciemny`. Serwer zalogował użytkownika i wysłał `Set-Cookie`, a przeglądarka je przyjęła; CORS zablokował tylko oddanie odpowiedzi skryptowi. Z wyłączonym przełącznikiem (tryb `same-origin`) gwiazdka działa, ale wtedy ciasteczka nie są ani wysyłane, ani zapisywane.

</details>

## Ściągawka

| Pojęcie / API | Co robi / kiedy |
|---|---|
| origin | schemat + host + port; od niego zależy CORS |
| witryna (site) | schemat + domena bez portu; od niej zależy `SameSite`; `Sec-Fetch-Site` w zapytaniu |
| zapytanie proste | `GET`/`HEAD`/`POST` z bezpiecznymi nagłówkami; wychodzi od razu, także z obcego originu |
| preflight | `OPTIONS` przed zapytaniem z JSON-em, `authorization` albo własnym nagłówkiem; pamiętany przez `access-control-max-age` dla adresu |
| `access-control-expose-headers` | nagłówki odpowiedzi, które oprócz bezpiecznych zobaczy Dart |
| `ClientException('Failed to fetch')` | w przeglądarce: brak sieci, brak serwera i odmowa CORS wyglądają tak samo |
| `http.Client()` | w przeglądarce `BrowserClient` na `fetch`; zakazane nagłówki znikają po cichu |
| `BrowserClient(requestCredentials: .include)` | ciasteczka także pod inny origin; serwer: `allow-credentials: true` i dokładny origin |
| `HttpOnly` | ciasteczka nie widać w `document.cookie`; przeglądarka i tak je wysyła |
| `SameSite=Lax` | Chrome nie zapisał ciasteczka z odpowiedzi na `fetch` z innej witryny |
| `WebSocketChannel.connect` w przeglądarce | bez nagłówków i pingu; `Origin` dokłada przeglądarka; błąd uzgadniania bez kodu |
| `closeCode` / `closeReason` | kod zamknięcia od serwera, np. 4401; dostępny także w przeglądarce |

## Podsumowanie

1. Origin to schemat, host i port, a witryna to schemat i domena bez portu. `localhost:8000` i `localhost:8080` to dwa originy jednej witryny; `127.0.0.1` to inna witryna.
2. Zapytanie z JSON-em, tokenem albo własnym nagłówkiem poprzedza preflight, pamiętany osobno dla każdego adresu. Zapytanie proste wychodzi zawsze; CORS chroni tylko odczyt odpowiedzi.
3. Dart widzi z odpowiedzi tylko nagłówki bezpieczne i odsłonięte, dostaje `200` zamiast `304` z pamięci przeglądarki, a każdy błąd sieci i CORS to `ClientException` „Failed to fetch”. Przyczynę widać w konsoli Chrome.
4. Token w pamięci, w `localStorage` i sesja w ciasteczku `HttpOnly` różnią się trwałością i odpornością na kradzież; żadne nie chroni przed XSS. Ciasteczka pod inny origin wymagają `credentials: include` i zgody serwera z dokładnym originem, a `SameSite` blokuje je między witrynami.
5. WebSocket w przeglądarce nie ma własnych nagłówków, więc token idzie w wiadomości. Przeglądarka dokłada `Origin`, a odmowa przy uzgadnianiu nie mówi Dartowi nic poza „Failed to connect WebSocket”; kody zamknięcia działającego kanału docierają normalnie.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.2 Elementy HTML i Flutter osadzony w stronie](02-html-i-osadzanie.md) · **Następny moduł:** [2.4 Dane w przeglądarce](04-dane.md) · [Spis treści](../../README.md#część-5-flutter-w-przeglądarce)
