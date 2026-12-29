import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stan/m1_2/zadanie.dart';
import 'package:stan/m1_3/repozytorium.dart';
import 'package:stan/m1_3/zadania_serwera.dart';

void main() {
  late RepozytoriumZadan repo;
  late ProviderContainer container;

  setUp(() {
    repo = RepozytoriumZadan(opoznienie: Duration.zero);
    container = ProviderContainer.test(
      overrides: [repozytoriumProvider.overrideWithValue(repo)],
    );
  });

  test('build pobiera listę, metody ją zmieniają', () async {
    expect(container.read(zadaniaSerweraProvider), isA<AsyncLoading>());
    expect(await container.read(zadaniaSerweraProvider.future), hasLength(3));

    final notifier = container.read(zadaniaSerweraProvider.notifier);
    await notifier.dodaj('Podlać kwiaty');
    await notifier.przelacz(1);
    await notifier.usun(2);

    expect(container.read(zadaniaSerweraProvider).value, [
      const Zadanie(id: 1, tytul: 'Kupić mleko', zrobione: true),
      const Zadanie(id: 3, tytul: 'Umyć okna'),
      const Zadanie(id: 4, tytul: 'Podlać kwiaty'),
    ]);
  });

  test('nieudany zapis: wyjątek dla wywołującego, lista bez zmian', () async {
    final przed = await container.read(zadaniaSerweraProvider.future);
    repo.szansaBledu = 1;
    await expectLater(
      container.read(zadaniaSerweraProvider.notifier).dodaj('X'),
      throwsA(isA<BladSerwera>()),
    );
    expect(container.read(zadaniaSerweraProvider), AsyncData(przed));
  });

  test(
    'provider usunięty w trakcie zapisu: ref.mounted chroni przed błędem',
    () async {
      await container.read(zadaniaSerweraProvider.future);
      final zapis = container.read(zadaniaSerweraProvider.notifier).dodaj('X');
      container.dispose();
      await zapis; // bez sprawdzenia ref.mounted: UnmountedRefException
      expect(repo.liczbaPobran, 1);
    },
  );

  test('ponawianie: 3 próby po błędzie serwera, potem AsyncError', () async {
    repo.szansaBledu = 1;
    container.listen(zadaniaSerweraProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(container.read(zadaniaSerweraProvider).retrying, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 3200));
    expect(repo.liczbaPobran, 4);
    expect(container.read(zadaniaSerweraProvider), isA<AsyncError>());
    expect(container.read(zadaniaSerweraProvider).retrying, isFalse);
  });
}
