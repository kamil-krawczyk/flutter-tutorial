import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:tablica/domena/model.dart';
import 'package:taskboard_shared/taskboard_shared.dart'
    show
        Authenticate,
        Authenticated,
        ClientMessage,
        ResyncRequired,
        Subscribe,
        Subscribed,
        TaskChange,
        TaskChanged,
        Welcome;
import 'package:web_socket_channel/web_socket_channel.dart';

import 'kanal_testowy.dart';
import 'pomocnicze.dart';

/// Serwer tablicy w pamięci. Umie tylko to, czego używa aplikacja:
/// logowanie, projekt nr 1 i jego zadania, po dwa na stronie, z wersjami
/// i dziennikiem zmian do synchronizacji, oraz kanał na żywo.
class AtrapaSerwera {
  AtrapaSerwera({this.rola = ProjectRole.owner});

  /// Rola zalogowanego użytkownika w projekcie.
  final ProjectRole rola;

  static const haslo = 'dobre hasło 123';
  static const rozmiarStrony = 2;

  final zadania = <int, Task>{};
  var _noweId = 1;

  /// Metoda i ścieżka każdego zapytania, np. `GET /api/projects`.
  final zapytania = <String>[];

  /// Ważne tokeny; null: brak ważnego (wygasł albo sesja się skończyła).
  String? _token;
  String? _odswiezajacy;
  var _numerTokenu = 0;

  /// Minęło 15 minut: token dostępu wygasł, ale odświeżenie się uda.
  void wygasToken() => _token = null;

  /// Sesję zakończono na innym urządzeniu: odświeżenie też się nie uda.
  void zakonczSesje() => _token = _odswiezajacy = null;

  /// Ile kolejnych odpowiedzi na utworzenie zadania „zginie w sieci”:
  /// serwer wykonuje operację, a klient dostaje błąd połączenia.
  var gubOdpowiedzi = 0;

  /// Serwer z MIN_APP_VERSION wyższym niż wersja aplikacji: 426.
  var odrzucWersje = false;

  /// Za dużo nieudanych prób logowania: 429.
  var ograniczLogowanie = false;

  /// Serwer nieosiągalny: każde zapytanie kończy się błędem połączenia,
  /// a otwarte kanały na żywo się zrywają.
  bool get bezSieci => _bezSieci;
  set bezSieci(bool wartosc) {
    _bezSieci = wartosc;
    if (wartosc) zerwijKanaly();
  }

  var _bezSieci = false;

  /// Przy subskrypcji z `since`: resyncRequired zamiast zaległych zdarzeń,
  /// jak serwer po przycięciu dziennika (moduł 5.4 backendu).
  var wymagajResynchronizacji = false;

  /// Kanały na żywo subskrybujące projekt 1.
  final _subskrybenci = <KanalTestowy>[];

  /// Ile kanałów na żywo otworzyła aplikacja.
  var otwarteKanaly = 0;

  /// Dziennik zmian zadań, jak task_events na serwerze (moduł 6.2).
  final dziennik = <TaskChanged>[];

  /// Klucz idempotencji → treść żądania i zapamiętana odpowiedź.
  final _klucze = <String, (String, http.Response)>{};

  void dodajZadanie(String tytul, {bool zrobione = false}) {
    final id = _noweId++;
    zadania[id] = _zadanie(id, tytul, zrobione, 1);
    _zapisz(TaskChange.created, zadania[id]!);
  }

  /// Ktoś inny zmienia zadanie: na serwerze powstaje nowa wersja.
  void zmienZadanie(int id, {bool? zrobione, String? tytul}) {
    final z = zadania[id]!;
    zadania[id] = _zadanie(
      id,
      tytul ?? z.title,
      zrobione ?? z.done,
      z.version + 1,
      termin: z.due,
    );
    _zapisz(TaskChange.updated, zadania[id]!);
  }

  /// Członkowie projektu 1: e-mail → rola. Konta istnieją tylko dla
  /// adresów z [konta].
  final czlonkowie = <String, ProjectRole>{
    'ala@example.com': ProjectRole.owner,
  };
  final konta = ['ala@example.com', 'olek@example.com', 'ewa@example.com'];

  Future<http.Response> obsluz(http.Request zapytanie) async {
    final metoda = zapytanie.method;
    final sciezka = zapytanie.url.pathSegments;
    zapytania.add('$metoda ${zapytanie.url.path}');
    if (bezSieci) throw http.ClientException('Brak połączenia z serwerem');
    if ((metoda, sciezka) case ('GET', ['api', 'info'])) {
      return odpowiedzJson({
        'apiVersion': 1,
        'serverTime': '2026-12-14T12:00:00.000Z',
        if (odrzucWersje) 'minAppVersion': '0.2.0',
      });
    }
    if (odrzucWersje) {
      return odpowiedzProblem(426, 'Upgrade Required', typ: 'upgrade-required');
    }
    if ((metoda, sciezka) case ('POST', ['api', 'auth', 'login'])) {
      if (ograniczLogowanie) return odpowiedzProblem(429, 'Too Many Requests');
      final dane = jsonDecode(zapytanie.body) as Map;
      return dane['password'] == haslo
          ? _noweTokeny()
          : odpowiedzProblem(401, 'Zły e-mail lub hasło');
    }
    if ((metoda, sciezka) case ('POST', ['api', 'auth', 'refresh'])) {
      // Rotacja: każde odświeżenie unieważnia poprzedni token odświeżający.
      final dane = jsonDecode(zapytanie.body) as Map;
      return _odswiezajacy != null && dane['refreshToken'] == _odswiezajacy
          ? _noweTokeny()
          : odpowiedzProblem(401, 'Sesja wygasła');
    }
    if (_token == null ||
        zapytanie.headers['authorization'] != 'Bearer $_token') {
      return odpowiedzProblem(401, 'Unauthorized');
    }
    return switch ((metoda, sciezka)) {
      ('POST', ['api', 'auth', 'logout']) => http.Response('', 204),
      ('GET', ['api', 'projects']) => odpowiedzJson([
        {
          'id': 1,
          'name': 'Dom',
          'createdAt': '2026-12-14T10:00:00.000Z',
          'role': rola.name,
        },
      ]),
      ('GET', ['api', 'projects', '1', 'members']) => odpowiedzJson([
        for (final MapEntry(key: email, value: rola) in czlonkowie.entries)
          {
            'userId': konta.indexOf(email) + 1,
            'email': email,
            'role': rola.name,
          },
      ]),
      ('POST', ['api', 'projects', '1', 'members']) => _ustawCzlonka(
        jsonDecode(zapytanie.body) as Map,
      ),
      ('DELETE', ['api', 'projects', '1', 'members', final id]) => _usunCzlonka(
        konta[int.parse(id) - 1],
      ),
      ('GET', ['api', 'projects', '1', 'changes']) => _zmiany(
        int.tryParse(zapytanie.url.queryParameters['since'] ?? ''),
      ),
      ('GET', ['api', 'projects', '1', 'tasks']) => _strona(
        int.tryParse(zapytanie.url.queryParameters['cursor'] ?? '') ?? 0,
      ),
      ('POST', ['api', 'projects', '1', 'tasks']) => _idempotentnie(zapytanie),
      ('GET', ['api', 'tasks', final id]) => odpowiedzJson(
        zadania[int.parse(id)]!.toJson(),
      ),
      ('PATCH', ['api', 'tasks', final id]) => _zmien(int.parse(id), zapytanie),
      ('DELETE', ['api', 'tasks', final id]) =>
        usunZadanie(int.parse(id))
            ? http.Response('', 204)
            : odpowiedzProblem(404, 'Nie ma zadania'),
      _ => odpowiedzProblem(404, 'Nie ma'),
    };
  }

  /// Jak serwer: 422 przy polu `email` dla nieznanego adresu, 409, gdy
  /// projekt zostałby bez właściciela.
  http.Response _ustawCzlonka(Map dane) {
    final email = dane['email'] as String;
    if (!konta.contains(email)) {
      return odpowiedzProblem(
        422,
        'Unprocessable Content',
        typ: 'validation',
        bledy: {'email': 'nie ma konta z tym adresem'},
      );
    }
    final rola = ProjectRole.fromJson(dane['role']);
    if (rola != ProjectRole.owner && _ostatniWlasciciel(email)) {
      return odpowiedzProblem(409, 'Konflikt', typ: 'conflict');
    }
    czlonkowie[email] = rola;
    return odpowiedzJson({
      'userId': konta.indexOf(email) + 1,
      'email': email,
      'role': rola.name,
    });
  }

  http.Response _usunCzlonka(String email) {
    if (_ostatniWlasciciel(email)) {
      return odpowiedzProblem(409, 'Konflikt', typ: 'conflict');
    }
    return czlonkowie.remove(email) == null
        ? odpowiedzProblem(404, 'Nie ma')
        : http.Response('', 204);
  }

  bool _ostatniWlasciciel(String email) =>
      czlonkowie[email] == ProjectRole.owner &&
      czlonkowie.values.where((r) => r == ProjectRole.owner).length == 1;

  /// Usuwa zadanie (także „ktoś inny usuwa”); false: nie było go.
  bool usunZadanie(int id) {
    final usuniete = zadania.remove(id);
    if (usuniete == null) return false;
    _zapisz(TaskChange.deleted, usuniete);
    return true;
  }

  void _zapisz(TaskChange zmiana, Task zadanie) {
    final zdarzenie = TaskChanged(
      seq: dziennik.length + 1,
      projectId: 1,
      change: zmiana,
      taskId: zadanie.id,
      task: zmiana == TaskChange.deleted ? null : zadanie,
    );
    dziennik.add(zdarzenie);
    for (final kanal in _subskrybenci) {
      kanal.wyslij(zdarzenie);
    }
  }

  /// Kanał na żywo (`polaczenieTestowe(…, kanal: serwer.otworzKanal)`).
  WebSocketChannel otworzKanal(Uri adres) {
    if (bezSieci) return KanalTestowy.nieudany();
    otwarteKanaly++;
    return KanalTestowy(_naZywo)..wyslij(const Welcome(1));
  }

  /// Zrywa wszystkie kanały na żywo, jak restart serwera.
  void zerwijKanaly() {
    for (final kanal in _subskrybenci) {
      kanal.zamknij();
    }
    _subskrybenci.clear();
  }

  /// Protokół z modułu 5.2 backendu, w skrócie: tylko projekt 1.
  void _naZywo(KanalTestowy kanal, ClientMessage wiadomosc) {
    switch (wiadomosc) {
      case Authenticate() when odrzucWersje:
        kanal.zamknij(4426);
      case Authenticate(:final accessToken)
          when _token != null && accessToken == _token:
        kanal.wyslij(const Authenticated(1));
      case Authenticate():
        kanal.zamknij(4401);
      case Subscribe(since: _?) when wymagajResynchronizacji:
        kanal.wyslij(const ResyncRequired(1));
        _subskrybuj(kanal);
      case Subscribe(since: final od):
        dziennik.skip(od ?? dziennik.length).forEach(kanal.wyslij);
        _subskrybuj(kanal);
      case _:
        break;
    }
  }

  void _subskrybuj(KanalTestowy kanal) {
    _subskrybenci
      ..removeWhere((k) => k.zamkniety)
      ..add(kanal);
    kanal.wyslij(Subscribed(1, lastSeq: dziennik.length));
  }

  /// GET /changes: bez [od] pełny stan, inaczej zmiany po numerze [od].
  http.Response _zmiany(int? od) => odpowiedzJson({
    'lastSeq': dziennik.length,
    if (od == null)
      'snapshot': [for (final z in zadania.values) z.toJson()]
    else ...{
      'changes': [for (final zmiana in dziennik.skip(od)) zmiana.toJson()],
      'hasMore': false,
    },
  });

  http.Response _noweTokeny() {
    _numerTokenu++;
    _token = 'token$_numerTokenu';
    _odswiezajacy = 'odswiezajacy$_numerTokenu';
    return odpowiedzJson({
      'tokenType': 'Bearer',
      'accessToken': _token,
      'refreshToken': _odswiezajacy,
      'expiresIn': 900,
    });
  }

  /// Kursor to po prostu id ostatniego zadania poprzedniej strony.
  http.Response _strona(int poId) {
    final dalsze = zadania.values.where((z) => z.id > poId).toList();
    final strona = dalsze.take(rozmiarStrony).toList();
    return odpowiedzJson({
      'items': [for (final z in strona) z.toJson()],
      'nextCursor': dalsze.length > rozmiarStrony ? '${strona.last.id}' : null,
    });
  }

  /// Jak prawdziwy serwer: ten sam klucz i ta sama treść to zapamiętana
  /// odpowiedź, bez ponownego wykonania; inna treść to 422.
  http.Response _idempotentnie(http.Request zapytanie) {
    final klucz = zapytanie.headers['idempotency-key'];
    final zapamietane = klucz == null ? null : _klucze[klucz];
    final http.Response odpowiedz;
    if (zapamietane case (final tresc, final stara)) {
      if (tresc != zapytanie.body) {
        return odpowiedzProblem(
          422,
          'Unprocessable Content',
          typ: 'validation',
          bledy: {'Idempotency-Key': 'Klucz użyty już z innym żądaniem'},
        );
      }
      odpowiedz = stara;
    } else {
      odpowiedz = _utworz(zapytanie);
      if (klucz != null) _klucze[klucz] = (zapytanie.body, odpowiedz);
    }
    if (gubOdpowiedzi > 0) {
      gubOdpowiedzi--;
      throw http.ClientException('Połączenie zerwane, odpowiedź zginęła');
    }
    return odpowiedz;
  }

  http.Response _utworz(http.Request zapytanie) {
    final dane = jsonDecode(zapytanie.body) as Map;
    final tytul = (dane['title'] as String).trim();
    if (tytul.isEmpty || tytul.length > maxTaskTitleLength) {
      return odpowiedzProblem(
        422,
        'Unprocessable Content',
        typ: 'validation',
        bledy: {'title': 'może mieć najwyżej $maxTaskTitleLength znaków'},
      );
    }
    dodajZadanie(dane['title'] as String);
    return odpowiedzJson(zadania[_noweId - 1]!.toJson(), 201);
  }

  http.Response _zmien(int id, http.Request zapytanie) {
    final dane = jsonDecode(zapytanie.body) as Map;
    final z = zadania[id]!;
    if (dane['version'] != z.version) {
      return odpowiedzProblem(409, 'Konflikt wersji');
    }
    final zmienione = _zadanie(
      id,
      dane['title'] as String? ?? z.title,
      dane['done'] as bool? ?? z.done,
      z.version + 1,
      termin: dane.containsKey('due')
          ? (dane['due'] == null ? null : DateTime.parse(dane['due'] as String))
          : z.due,
    );
    zadania[id] = zmienione;
    _zapisz(TaskChange.updated, zmienione);
    return odpowiedzJson(zmienione.toJson());
  }

  Task _zadanie(
    int id,
    String tytul,
    bool zrobione,
    int wersja, {
    DateTime? termin,
  }) => Task(
    id: id,
    projectId: 1,
    title: tytul,
    done: zrobione,
    due: termin,
    version: wersja,
    updatedAt: DateTime.utc(2026, 12, 14, 12),
  );
}
