import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:tablica/ui/zadania/zadania_projektu.dart';

import '../atrapa_serwera.dart';
import '../atrapy.dart';
import '../pomocnicze.dart';

void main() {
  late AtrapaSerwera serwer;
  late DziennikProviderow dziennik;
  late ProviderContainer kontener;

  int synchronizacje() =>
      serwer.zapytania.where((z) => z == 'GET /api/projects/1/changes').length;

  setUp(() async {
    serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    dziennik = DziennikProviderow({'synchronizacjaProvider'});
    kontener = ProviderContainer.test(
      retry: bezPonawiania,
      observers: [dziennik],
      overrides: [polaczenieTestowe(serwer.obsluz), bazaTestowa()],
    );
    await kontener
        .read(sesjaProvider.notifier)
        .zaloguj('ala@example.com', AtrapaSerwera.haslo);
  });

  test(
    'read bez słuchacza: provider znika, następny read liczy od nowa',
    () async {
      await kontener.read(synchronizacjaProvider(1).future);
      await kontener.pump();
      expect(kontener.allProviders(family: synchronizacjaProvider), isEmpty);

      await kontener.read(synchronizacjaProvider(1).future);
      expect(synchronizacje(), 2);
      expect(dziennik.wpisy, [
        'synchronizacjaProvider(1): utworzony',
        'synchronizacjaProvider(1): zmiana',
        'synchronizacjaProvider(1): usunięty',
        'synchronizacjaProvider(1): utworzony',
        'synchronizacjaProvider(1): zmiana',
      ]);
    },
  );

  test('słuchacz trzyma provider; po close znika', () async {
    final ekran = kontener.listen(synchronizacjaProvider(1), (_, _) {});
    await kontener.read(synchronizacjaProvider(1).future);
    await kontener.pump();
    await kontener.read(synchronizacjaProvider(1).future);
    expect(synchronizacje(), 1);

    ekran.close(); // ekran zamknięty
    await kontener.pump();
    expect(kontener.allProviders(family: synchronizacjaProvider), isEmpty);
    expect(dziennik.wpisy.last, 'synchronizacjaProvider(1): usunięty');
  });
}
