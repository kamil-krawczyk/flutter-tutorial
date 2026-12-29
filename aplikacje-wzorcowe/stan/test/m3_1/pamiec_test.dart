import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stan/m1_3/repozytorium.dart';
import 'package:stan/m1_4/szczegoly.dart';

void main() {
  test('szczegóły zostają w pamięci 30 s po zamknięciu ekranu', () {
    fakeAsync((czas) {
      final repozytorium = RepozytoriumZadan(); // 0,8 s, bez błędów
      final kontener = ProviderContainer.test(
        overrides: [repozytoriumProvider.overrideWithValue(repozytorium)],
      );
      final szczegoly = szczegolyZadaniaProvider(1);

      final ekran = kontener.listen(szczegoly, (_, _) {});
      czas.elapse(const Duration(milliseconds: 800));
      expect(kontener.read(szczegoly).value?.tytul, 'Kupić mleko');

      ekran.close();
      czas.elapse(const Duration(seconds: 29));
      expect(
        kontener.allProviders(family: szczegolyZadaniaProvider),
        hasLength(1),
      );

      // Powrót na ekran przed upływem 30 s: dane od razu, bez pobierania.
      final powrot = kontener.listen(szczegoly, (_, _) {});
      expect(kontener.read(szczegoly).hasValue, isTrue);
      powrot.close();

      czas.elapse(const Duration(seconds: 30));
      expect(kontener.allProviders(family: szczegolyZadaniaProvider), isEmpty);
      expect(repozytorium.liczbaPobran, 1);
    });
  });
}
