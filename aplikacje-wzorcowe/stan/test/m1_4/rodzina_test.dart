import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stan/m1_3/repozytorium.dart';
import 'package:stan/m1_4/zadanie_po_id.dart';

void main() {
  test('każde id to osobny provider z własnym stanem', () async {
    final repo = RepozytoriumZadan(opoznienie: Duration.zero);
    final container = ProviderContainer.test(
      overrides: [repozytoriumProvider.overrideWithValue(repo)],
    );

    final pierwsze = await container.read(zadanieProvider(1).future);
    final drugie = await container.read(zadanieProvider(2).future);
    final znowuPierwsze = await container.read(zadanieProvider(1).future);

    expect(pierwsze.tytul, 'Kupić mleko');
    expect(drugie.tytul, 'Napisać testy');
    expect(znowuPierwsze, same(pierwsze));
    expect(repo.liczbaPobran, 2);
    expect(container.allProviders(family: zadanieProvider), hasLength(2));
  });

  test('równe argumenty dają równe providery', () {
    expect(zadanieProvider(1), equals(zadanieProvider(1)));
    expect(zadanieProvider(1), isNot(equals(zadanieProvider(2))));
  });
}
