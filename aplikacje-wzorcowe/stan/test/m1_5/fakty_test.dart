// Sprawdzenie twierdzeń z modułu 1.5 o providerach z generatora.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stan/m1_3/repozytorium.dart' show RepozytoriumZadan;
import 'package:stan/m1_5/licznik.dart';
import 'package:stan/m1_5/zadania.dart';

void main() {
  test('domyślnie autoDispose, keepAlive: true wyłącza', () {
    expect(celProvider.isAutoDispose, isTrue);
    expect(postepProvider.isAutoDispose, isTrue);
    expect(zrobioneProvider.isAutoDispose, isFalse);
    expect(repozytoriumProvider.isAutoDispose, isFalse);
    expect(zadanieProvider.isAutoDispose, isTrue);
    expect(zadanieProvider(1).isAutoDispose, isTrue);
    expect(szczegolyZadaniaProvider(1).isAutoDispose, isTrue);
  });

  test('typy i nazwy wygenerowanych providerów', () {
    expect(celProvider, isA<CelProvider>());
    expect(zrobioneProvider, isA<ZrobioneProvider>());
    // Wygenerowany notifier nie dziedziczy po Notifier, tylko po $Notifier.
    expect(
      zrobioneProvider,
      isNot(isA<NotifierProvider<Notifier<int>, int>>()),
    );
    expect(zadanieProvider(1), isA<ZadanieProvider>());
    expect(zadanieProvider(1), isNot(isA<FutureProvider<Object?>>()));
    expect(zadanieProvider(1).toString(), 'zadanieProvider(1)');
    expect(celProvider.toString(), startsWith('celProvider'));
    expect(zadanieProvider(1), zadanieProvider(1));
    expect(szczegolyZadaniaProvider(2), szczegolyZadaniaProvider(2));
  });

  testWidgets('retry z adnotacji: 4 próby przy zawodnym serwerze', (
    tester,
  ) async {
    final repo = RepozytoriumZadan(szansaBledu: 1);
    final c = ProviderContainer.test(
      overrides: [repozytoriumProvider.overrideWithValue(repo)],
    );
    c.listen(zadanieProvider(1), (_, _) {});
    await tester.pump(const Duration(seconds: 10));
    expect(repo.liczbaPobran, 4);
    expect(c.read(zadanieProvider(1)), isA<AsyncError<Object?>>());
  });

  test('notifier z rodziny: id z parametru build', () async {
    final repo = RepozytoriumZadan(opoznienie: Duration.zero);
    final c = ProviderContainer.test(
      overrides: [repozytoriumProvider.overrideWithValue(repo)],
    );
    c.listen(szczegolyZadaniaProvider(2), (_, _) {});
    final z = await c.read(szczegolyZadaniaProvider(2).future);
    expect(z.tytul, 'Napisać testy');
    await c.read(szczegolyZadaniaProvider(2).notifier).przelacz();
    expect(c.read(szczegolyZadaniaProvider(2)).value?.zrobione, isFalse);
  });
}
