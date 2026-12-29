import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stan/m1_5/licznik.dart';

void main() {
  test('postęp rośnie razem z licznikiem', () {
    final container = ProviderContainer.test();
    container.read(zrobioneProvider.notifier).dodaj();
    container.read(zrobioneProvider.notifier).dodaj();
    expect(container.read(zrobioneProvider), 2);
    expect(container.read(postepProvider), 0.4);
  });

  test('inny cel przez nadpisanie', () {
    final container = ProviderContainer.test(
      overrides: [celProvider.overrideWithValue(2)],
    );
    container.read(zrobioneProvider.notifier).dodaj();
    expect(container.read(postepProvider), 0.5);
  });

  test('bez słuchaczy: licznik zostaje, postęp znika', () async {
    final container = ProviderContainer.test();
    container.read(zrobioneProvider.notifier).dodaj();
    container.read(postepProvider);
    await container.pump();

    final zywe = container.allProviders().map((p) => p.provider);
    expect(zywe, [zrobioneProvider]);
    expect(container.read(zrobioneProvider), 1);
  });
}
