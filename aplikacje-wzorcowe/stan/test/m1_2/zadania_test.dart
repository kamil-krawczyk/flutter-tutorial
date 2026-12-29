import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stan/m1_2/zadanie.dart';
import 'package:stan/m1_2/zadania.dart';

void main() {
  test('dodaj: wynik dla poprawnego, pustego i powtórzonego tytułu', () {
    final container = ProviderContainer.test();
    final zadania = container.read(zadaniaProvider.notifier);

    expect(
      zadania.dodaj('  Kupić mleko '),
      const WynikDodania.dodano(Zadanie(id: 1, tytul: 'Kupić mleko')),
    );
    expect(zadania.dodaj('   '), const WynikDodania.pustyTytul());
    expect(
      zadania.dodaj('kupić MLEKO'),
      const WynikDodania.duplikat('kupić MLEKO'),
    );
    expect(container.read(zadaniaProvider), [
      const Zadanie(id: 1, tytul: 'Kupić mleko'),
    ]);
  });

  test('przełącz, usuń, filtr i licznik', () {
    final container = ProviderContainer.test();
    final zadania = container.read(zadaniaProvider.notifier);
    zadania.dodaj('A');
    zadania.dodaj('B');
    zadania.dodaj('C');
    zadania.przelacz(2);

    expect(container.read(pozostaloProvider), 2);
    container.read(filtrProvider.notifier).ustaw(Filtr.zrobione);
    expect(container.read(widoczneZadaniaProvider).map((z) => z.tytul), ['B']);
    container.read(filtrProvider.notifier).ustaw(Filtr.aktywne);
    expect(container.read(widoczneZadaniaProvider).map((z) => z.tytul), [
      'A',
      'C',
    ]);

    zadania.usun(1);
    zadania.usunZrobione();
    expect(container.read(zadaniaProvider), [const Zadanie(id: 3, tytul: 'C')]);
    expect(
      zadania.dodaj('D'),
      const WynikDodania.dodano(Zadanie(id: 4, tytul: 'D')),
    );
  });

  test('updateShouldNotify: ta sama zawartość nie powiadamia', () {
    final container = ProviderContainer.test();
    final zadania = container.read(zadaniaProvider.notifier);
    zadania.dodaj('A');
    var powiadomienia = 0;
    container.listen(zadaniaProvider, (_, _) => powiadomienia++);

    zadania.usunZrobione(); // nic nie jest zrobione: nowa lista, ta sama treść
    zadania.przelacz(99); // nie ma takiego id
    expect(powiadomienia, 0);

    zadania.przelacz(1);
    expect(powiadomienia, 1);
  });

  test('Provider bez updateShouldNotify: nowa lista zawsze powiadamia', () {
    final container = ProviderContainer.test();
    container.read(zadaniaProvider.notifier).dodaj('A');
    var powiadomienia = 0;
    container.listen(widoczneZadaniaProvider, (_, _) => powiadomienia++);

    // Nic nie jest zrobione, więc „aktywne” to te same zadania co „wszystkie”.
    container.read(filtrProvider.notifier).ustaw(Filtr.aktywne);
    container.read(widoczneZadaniaProvider);
    expect(powiadomienia, 1);
  });
}
