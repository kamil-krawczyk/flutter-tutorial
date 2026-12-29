import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stan/m1_2/mutacja.dart';

void main() {
  test('zmiana w miejscu: stan inny, powiadomień brak', () {
    final container = ProviderContainer.test();
    final powiadomienia = <List<String>>[];
    container.listen(
      tytulyWMiejscuProvider,
      (_, nowa) => powiadomienia.add(nowa),
    );

    container.read(tytulyWMiejscuProvider.notifier).dodaj('Kupić mleko');

    expect(container.read(tytulyWMiejscuProvider), ['Kupić mleko']);
    expect(powiadomienia, isEmpty);
  });

  test('nowa lista: jedno powiadomienie na zmianę', () {
    final container = ProviderContainer.test();
    final powiadomienia = <List<String>>[];
    container.listen(tytulyProvider, (_, nowa) => powiadomienia.add(nowa));

    container.read(tytulyProvider.notifier).dodaj('Kupić mleko');

    expect(container.read(tytulyProvider), ['Kupić mleko']);
    expect(powiadomienia, [
      ['Kupić mleko'],
    ]);
  });
}
