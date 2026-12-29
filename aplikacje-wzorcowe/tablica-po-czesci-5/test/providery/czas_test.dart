import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:tablica/dane/api.dart';

import '../pomocnicze.dart';

void main() {
  var zapytania = 0;

  /// Serwer, który nie odpowiada: każde zapytanie to błąd połączenia.
  Future<http.Response> nieodpowiada(http.Request zapytanie) async {
    zapytania++;
    throw http.ClientException('Connection refused', zapytanie.url);
  }

  setUp(() => zapytania = 0);

  test('TaskboardApi: trzy próby, przerwy do 200 i 400 ms', () {
    fakeAsync((czas) {
      final kontener = ProviderContainer.test(
        retry: bezPonawiania,
        overrides: [polaczenieTestowe(nieodpowiada)],
      );
      kontener.listen(infoSerweraProvider, (_, _) {});
      czas.flushMicrotasks();
      expect(zapytania, 1);

      czas.elapse(const Duration(milliseconds: 200));
      expect(zapytania, 2);
      czas.elapse(const Duration(milliseconds: 400));
      expect(zapytania, 3);
      expect(kontener.read(infoSerweraProvider), isA<AsyncError<Object>>());

      czas.elapse(const Duration(minutes: 1));
      expect(zapytania, 3); // nikt już nie ponawia
    });
  });

  test('bez bezPonawiania: Riverpod ponawia jeszcze 10 razy', () {
    fakeAsync((czas) {
      final kontener = ProviderContainer.test(
        overrides: [polaczenieTestowe(nieodpowiada)],
      );
      kontener.listen(infoSerweraProvider, (_, _) {});
      czas.elapse(const Duration(seconds: 1));
      final stan = kontener.read(infoSerweraProvider);
      expect(stan, isA<AsyncLoading<Object>>());
      expect(stan.retrying, isTrue);
      expect(stan.error, isA<http.ClientException>());

      czas.elapse(const Duration(minutes: 1));
      expect(zapytania, 33);
      expect(kontener.read(infoSerweraProvider), isA<AsyncError<Object>>());
    });
  });
}
