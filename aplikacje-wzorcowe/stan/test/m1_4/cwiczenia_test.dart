import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stan/m1_3/repozytorium.dart';
import 'package:stan/m1_4/cwiczenie_strona.dart';
import 'package:stan/m1_4/cwiczenie_tylko_dane.dart';

void main() {
  test('strona zadań: rekord jako argument', () async {
    final repo = RepozytoriumZadan(opoznienie: Duration.zero);
    final c = ProviderContainer.test(
      overrides: [repozytoriumProvider.overrideWithValue(repo)],
    );
    c.listen(stronaZadanProvider((od: 1, ile: 2)), (_, _) {});
    final strona = await c.read(stronaZadanProvider((od: 1, ile: 2)).future);
    expect(strona.map((z) => z.id), [2, 3]);
    expect(repo.liczbaPobran, 1);
  });

  testWidgets('tylko dane: błąd nie jest zapamiętany', (tester) async {
    final repo = RepozytoriumZadan(szansaBledu: 1);
    final c = ProviderContainer.test(
      overrides: [repozytoriumProvider.overrideWithValue(repo)],
    );
    final sub = c.listen(zadanieTylkoDaneProvider(1), (_, _) {});
    await tester.pump(const Duration(seconds: 7));
    expect(c.read(zadanieTylkoDaneProvider(1)), isA<AsyncError<Object?>>());
    sub.close();
    await tester.pump(const Duration(seconds: 1));
    expect(c.allProviders(family: zadanieTylkoDaneProvider), isEmpty);
  });

  testWidgets('tylko dane: udane pobranie zostaje 30 s', (tester) async {
    final repo = RepozytoriumZadan();
    final c = ProviderContainer.test(
      overrides: [repozytoriumProvider.overrideWithValue(repo)],
    );
    final sub = c.listen(zadanieTylkoDaneProvider(1), (_, _) {});
    await tester.pump(const Duration(seconds: 1));
    expect(c.read(zadanieTylkoDaneProvider(1)).value?.tytul, 'Kupić mleko');
    sub.close();
    await tester.pump(const Duration(seconds: 29));
    expect(c.allProviders(family: zadanieTylkoDaneProvider), hasLength(1));
    await tester.pump(const Duration(seconds: 2));
    expect(c.allProviders(family: zadanieTylkoDaneProvider), isEmpty);
  });
}
