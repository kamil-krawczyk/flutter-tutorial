import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stan/m1_3/repozytorium.dart' show RepozytoriumZadan;
import 'package:stan/m1_5/cwiczenie_strona.dart';
import 'package:stan/m1_5/cwiczenie_zadania_serwera.dart';
import 'package:stan/m1_5/zadania.dart';

void main() {
  ProviderContainer kontener(RepozytoriumZadan repo) => ProviderContainer.test(
    overrides: [repozytoriumProvider.overrideWithValue(repo)],
  );

  test('strona zadań: dwa parametry nazwane', () async {
    final repo = RepozytoriumZadan(opoznienie: Duration.zero);
    final c = kontener(repo);
    c.listen(stronaZadanProvider(od: 1, ile: 2), (_, _) {});
    final strona = await c.read(stronaZadanProvider(od: 1, ile: 2).future);
    expect(strona.map((z) => z.id), [2, 3]);
    expect(
      stronaZadanProvider(od: 1, ile: 2),
      stronaZadanProvider(od: 1, ile: 2),
    );
    expect(repo.liczbaPobran, 1);
  });

  test('ZadaniaSerwera z generatora: dodaj, przełącz, usuń', () async {
    final c = kontener(RepozytoriumZadan(opoznienie: Duration.zero));
    expect(zadaniaSerweraProvider.isAutoDispose, isFalse);
    await c.read(zadaniaSerweraProvider.future);
    final notifier = c.read(zadaniaSerweraProvider.notifier);
    await notifier.dodaj('Podlać kwiaty');
    await notifier.przelacz(1);
    await notifier.usun(2);
    final lista = c.read(zadaniaSerweraProvider).requireValue;
    expect(lista.map((z) => z.id), [1, 3, 4]);
    expect(lista.first.zrobione, isTrue);
  });

  testWidgets('ZadaniaSerwera z generatora: retry z adnotacji', (tester) async {
    final repo = RepozytoriumZadan(szansaBledu: 1);
    final c = kontener(repo);
    c.listen(zadaniaSerweraProvider, (_, _) {});
    await tester.pump(const Duration(seconds: 10));
    expect(repo.liczbaPobran, 4);
    expect(c.read(zadaniaSerweraProvider), isA<AsyncError<Object?>>());
  });
}
