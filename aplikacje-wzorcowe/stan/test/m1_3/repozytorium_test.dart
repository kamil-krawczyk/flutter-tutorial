import 'package:flutter_test/flutter_test.dart';
import 'package:stan/m1_2/zadanie.dart';
import 'package:stan/m1_3/repozytorium.dart';

void main() {
  test('szansa 0: operacje działają', () async {
    final repo = RepozytoriumZadan(opoznienie: Duration.zero);
    expect(await repo.pobierz(), hasLength(3));
    expect(
      await repo.dodaj('Podlać kwiaty'),
      const Zadanie(id: 4, tytul: 'Podlać kwiaty'),
    );
    expect((await repo.przelacz(1)).zrobione, isTrue);
    await repo.usun(2);
    expect((await repo.pobierz()).map((z) => z.id), [1, 3, 4]);
    expect(repo.liczbaPobran, 2);
  });

  test('szansa 1: każda operacja kończy się BladSerwera', () async {
    final repo = RepozytoriumZadan(opoznienie: Duration.zero, szansaBledu: 1);
    await expectLater(repo.pobierz(), throwsA(isA<BladSerwera>()));
    await expectLater(repo.dodaj('X'), throwsA(isA<BladSerwera>()));
    repo.szansaBledu = 0;
    expect(await repo.pobierz(), hasLength(3));
  });
}
