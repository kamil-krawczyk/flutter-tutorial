import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stan/m1_3/repozytorium.dart';
import 'package:stan/m1_4/sprzatanie.dart';

void main() {
  test('cykl życia providera autoDispose', () async {
    final container = ProviderContainer.test(
      overrides: [
        repozytoriumProvider.overrideWithValue(
          RepozytoriumZadan(opoznienie: Duration.zero),
        ),
      ],
    );
    final rodzina = zadanieSprzataneProvider;

    debugPrint('--- pierwszy słuchacz');
    final sub = container.listen(rodzina(1), (_, _) {});
    await container.read(rodzina(1).future);

    debugPrint('--- wstrzymanie i wznowienie');
    sub.pause();
    sub.resume();

    debugPrint('--- ostatni słuchacz znika');
    sub.close();
    expect(container.allProviders(family: rodzina), hasLength(1));
    await container.pump();
    expect(container.allProviders(family: rodzina), isEmpty);
  });
}
