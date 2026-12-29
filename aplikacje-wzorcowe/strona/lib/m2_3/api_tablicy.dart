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
