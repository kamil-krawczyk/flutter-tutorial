import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stan/m1_3/cwiczenie_optymistycznie.dart';
import 'package:stan/m1_3/cwiczenie_pozostalo.dart';
import 'package:stan/m1_3/repozytorium.dart';
import 'package:stan/m1_3/zadania_serwera.dart';

void main() {
  late RepozytoriumZadan repo;
  late ProviderContainer container;

  setUp(() {
    repo = RepozytoriumZadan(opoznienie: const Duration(milliseconds: 50));
    container = ProviderContainer.test(
      overrides: [repozytoriumProvider.overrideWithValue(repo)],
    );
  });

  test('ćwiczenie 2: pozostało przelicza się po zmianie listy', () async {
    expect(await container.read(pozostaloSerweraProvider.future), 2);
    await container.read(zadaniaSerweraProvider.notifier).przelacz(1);
    expect(await container.read(pozostaloSerweraProvider.future), 1);
  });

  test('ćwiczenie 4: zmiana widoczna od razu, cofnięta po błędzie', () async {
    final przed = await container.read(zadaniaOptymistycznieProvider.future);
    final notifier = container.read(zadaniaOptymistycznieProvider.notifier);

    final udane = notifier.przelacz(1);
    expect(
      container.read(zadaniaOptymistycznieProvider).value!.first.zrobione,
      isTrue,
    );
    await udane;
    expect(
      container.read(zadaniaOptymistycznieProvider).value!.first.zrobione,
      isTrue,
    );

    repo.szansaBledu = 1;
    final nieudane = notifier.przelacz(3);
    expect(
      container.read(zadaniaOptymistycznieProvider).value!.last.zrobione,
      isTrue,
    );
    await expectLater(nieudane, throwsA(isA<BladSerwera>()));
    expect(
      container.read(zadaniaOptymistycznieProvider).value!.last,
      przed.last,
    );
  });
}
