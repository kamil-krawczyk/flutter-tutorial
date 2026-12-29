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
