import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tablica/dane/preferencje.dart';
import 'package:tablica/dane/tokeny.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

const para = TokenPair(accessToken: 'a', refreshToken: 'r', expiresIn: 900);

void main() {
  test('tokeny w preferencjach przetrwają nowy kontener', () async {
    final pierwszy = ProviderContainer.test();
    await pierwszy.read(magazynTokenowProvider).write(para);
    expect(
      await pierwszy.read(preferencjeProvider).getString('tokeny'),
      contains('"refreshToken":"r"'),
    );

    // Nowy kontener to jak ponowne uruchomienie aplikacji.
    final drugi = ProviderContainer.test();
    final odczytane = await drugi.read(magazynTokenowProvider).read();
    expect(odczytane?.accessToken, 'a');
  });

  test('usunięcie tokenów: zdarzenie i pusty magazyn', () async {
    final container = ProviderContainer.test();
    final magazyn = container.read(magazynTokenowProvider);
    await magazyn.write(para);

    final zdarzenia = <void>[];
    magazyn.usuniete.listen(zdarzenia.add);
    await magazyn.write(null);
    await Future<void>.delayed(Duration.zero);

    expect(zdarzenia, hasLength(1));
    expect(await container.read(preferencjeProvider).getString('tokeny'), null);
  });
}
