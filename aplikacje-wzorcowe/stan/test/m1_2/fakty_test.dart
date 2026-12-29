// Sprawdzenie twierdzeń z modułu 1.2 o cyklu życia Notifier.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class Zrodlo extends Notifier<int> {
  @override
  int build() => 1;
  void ustaw(int n) => state = n;
}

final zrodloProvider = NotifierProvider<Zrodlo, int>(Zrodlo.new);

final egzemplarze = <Object>[];

class Zalezny extends Notifier<int> {
  @override
  int build() {
    egzemplarze.add(this);
    return ref.watch(zrodloProvider) * 10;
  }
}

final zaleznyProvider = NotifierProvider<Zalezny, int>(Zalezny.new);

class StanWKonstruktorze extends Notifier<int> {
  StanWKonstruktorze() {
    state = 0;
  }

  @override
  int build() => 0;
}

final konstruktorProvider = NotifierProvider<StanWKonstruktorze, int>(
  StanWKonstruktorze.new,
);

void main() {
  test('build wykonuje się ponownie na tym samym obiekcie', () {
    final c = ProviderContainer.test();
    expect(c.read(zaleznyProvider), 10);
    c.read(zrodloProvider.notifier).ustaw(2);
    expect(c.read(zaleznyProvider), 20);
    expect(egzemplarze, hasLength(2));
    expect(identical(egzemplarze[0], egzemplarze[1]), isTrue);
  });

  test('state w konstruktorze: błąd', () {
    final c = ProviderContainer.test();
    expect(
      () => c.read(konstruktorProvider),
      throwsA(
        predicate(
          (e) => e.toString().contains(
            'Tried to use a notifier in an uninitialized state.',
          ),
        ),
      ),
    );
  });
}
