import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:tablica/dane/api.dart';
import 'package:tablica/domena/repozytoria.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:tablica/ui/zadania/zadania_projektu.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';

void main() {
  test('nowe zadanie: od razu w kopii, po synchronizacji z id '
      'serwera', () async {
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    final container = ProviderContainer.test(
      retry: bezPonawiania,
      overrides: [polaczenieTestowe(serwer.obsluz), bazaTestowa()],
    );
    await container
        .read(sesjaProvider.notifier)
        .zaloguj('ala@example.com', AtrapaSerwera.haslo);
    final zadania = zadaniaProjektuProvider(1);
    final synchronizacja = synchronizacjaProvider(1);
    // autoDispose: ktoś musi słuchać
    container.listen(zadania, (_, _) {});
    container.listen(synchronizacja, (_, _) {});
    await container.read(synchronizacja.future); // pierwsza: Mleko

    serwer.bezSieci = true;
    await container.read(zadania.notifier).dodaj('Jajka');
    // Synchronizacja w tle się nie uda: dodaj() na nią nie czekał.
    await expectLater(
      container.read(synchronizacja.future),
      throwsA(isA<http.ClientException>()),
    );

    final bezSieci = container.read(zadania).requireValue;
    expect(bezSieci.zadania.map((z) => z.id), [1, -1]);
    expect(bezSieci.niewyslane, {-1});

    serwer.bezSieci = false;
    final ponownie = container.read(synchronizacja.notifier).synchronizuj();
    // Riverpod 3: AsyncLoading ustawione w notifierze zachowuje poprzedni
    // stan, tu błąd z próby bez sieci.
    final wTrakcie = container.read(synchronizacja);
    expect(wTrakcie, isA<AsyncLoading<WynikSynchronizacji>>());
    expect(wTrakcie.error, isA<http.ClientException>());
    await ponownie;
    await pumpEventQueue(); // drift powiadamia o zmianie asynchronicznie

    final potem = container.read(zadania).requireValue;
    expect(potem.zadania.map((z) => z.id), [1, 2]);
    expect(potem.niewyslane, isEmpty);
    expect(serwer.zadania[2]!.title, 'Jajka');
  });
}
