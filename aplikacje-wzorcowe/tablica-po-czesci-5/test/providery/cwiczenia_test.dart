import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/dane/repozytoria_api.dart';
import 'package:tablica/dane/wersja.dart';
import 'package:tablica/domena/model.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:tablica/ui/projekty/projekty.dart';

import '../atrapy.dart';
import '../pomocnicze.dart';

void main() {
  test(
    'ćwiczenie 2: 426 z dowolnego zapytania to wymagana aktualizacja',
    () async {
      final kontener = ProviderContainer.test(
        retry: bezPonawiania,
        overrides: [
          polaczenieTestowe(
            (_) async => odpowiedzProblem(
              426,
              'Upgrade Required',
              typ: 'upgrade-required',
            ),
          ),
        ],
      );
      final stany = <bool>[];
      kontener.listen(
        wymaganaAktualizacjaProvider,
        (_, wymagana) => stany.add(wymagana),
        fireImmediately: true,
      );
      kontener.listen(infoSerweraProvider, (_, _) {});

      await expectLater(
        kontener.read(infoSerweraProvider.future),
        throwsA(isA<ApiException>()),
      );
      expect(stany, [false, true]);
    },
  );

  test(
    'ćwiczenie 3: bez czekania na sesję projekty pobrane trzy razy',
    () async {
      final repozytorium = RepozytoriumProjektowTestowe([
        nowyProjekt(1, 'Dom'),
      ]);
      final kontener = ProviderContainer.test(
        overrides: [
          repozytoriumProjektowProvider.overrideWithValue(repozytorium),
          sesjaProvider.overrideWith(
            () => SesjaTestowa(const Zalogowany('ala@example.com')),
          ),
        ],
      );
      kontener.listen(projektyProvider, (_, _) {});
      await kontener.read(projektyProvider.future);
      await kontener
          .read(sesjaProvider.notifier)
          .zaloguj('olek@example.com', 'dowolne');
      await kontener.read(projektyProvider.future);

      expect(repozytorium.pobrania, 3);
    },
  );
}
