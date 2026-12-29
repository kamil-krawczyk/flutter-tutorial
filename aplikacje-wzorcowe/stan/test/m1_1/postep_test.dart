import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stan/m1_1/cel.dart';
import 'package:stan/m1_1/postep.dart';

void main() {
  test('postęp rośnie razem z licznikiem', () {
    final container = ProviderContainer.test();
    expect(container.read(postepProvider), 0);

    container.read(zrobioneProvider.notifier).dodaj();
    container.read(zrobioneProvider.notifier).dodaj();

    expect(container.read(zrobioneProvider), 2);
    expect(container.read(postepProvider), 0.4);
    expect(container.read(celOsiagnietyProvider), isFalse);
  });

  test('cofnij nie schodzi poniżej zera', () {
    final container = ProviderContainer.test();
    container.read(zrobioneProvider.notifier).cofnij();
    expect(container.read(zrobioneProvider), 0);
  });

  test('inny cel przez nadpisanie', () {
    final container = ProviderContainer.test(
      overrides: [celProvider.overrideWithValue(2)],
    );
    for (var i = 0; i < 3; i++) {
      container.read(zrobioneProvider.notifier).dodaj();
    }
    expect(container.read(zrobioneProvider), 3);
    expect(container.read(postepProvider), 1.0);
    expect(container.read(celOsiagnietyProvider), isTrue);
  });
}
