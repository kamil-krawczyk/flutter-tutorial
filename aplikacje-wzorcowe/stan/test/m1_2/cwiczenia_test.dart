import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stan/m1_2/cwiczenie_postep.dart';
import 'package:stan/m1_2/zadanie.dart';
import 'package:stan/m1_2/zadania.dart';

/// Ćwiczenie 1: zmiana w miejscu, a potem kopia.
class ZadaniaKopiaPoZmianie extends Notifier<List<Zadanie>> {
  @override
  List<Zadanie> build() => [];

  void dodaj(Zadanie zadanie) {
    state.add(zadanie);
    state = [...state];
  }

  @override
  bool updateShouldNotify(List<Zadanie> previous, List<Zadanie> next) =>
      !listEquals(previous, next);
}

final zadaniaKopiaProvider =
    NotifierProvider<ZadaniaKopiaPoZmianie, List<Zadanie>>(
      ZadaniaKopiaPoZmianie.new,
    );

void main() {
  test('ćwiczenie 1: kopia po zmianie w miejscu nie powiadamia', () {
    final container = ProviderContainer.test();
    var powiadomienia = 0;
    container.listen(zadaniaKopiaProvider, (_, _) => powiadomienia++);
    container
        .read(zadaniaKopiaProvider.notifier)
        .dodaj(const Zadanie(id: 1, tytul: 'A'));
    expect(container.read(zadaniaKopiaProvider), hasLength(1));
    expect(powiadomienia, 0);
  });

  test('ćwiczenie 2: postęp listy', () {
    final container = ProviderContainer.test();
    expect(container.read(postepListyProvider), 0);
    final zadania = container.read(zadaniaProvider.notifier);
    for (final t in ['A', 'B', 'C', 'D']) {
      zadania.dodaj(t);
    }
    zadania.przelacz(1);
    expect(container.read(postepListyProvider), 0.25);
  });

  testWidgets('ćwiczenie 2: pasek tylko przy niepustej liście', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: PasekPostepuListy())),
      ),
    );
    expect(find.byType(LinearProgressIndicator), findsNothing);
    final kontener = ProviderScope.containerOf(
      tester.element(find.byType(PasekPostepuListy)),
    );
    kontener.read(zadaniaProvider.notifier)
      ..dodaj('A')
      ..dodaj('B')
      ..przelacz(2);
    await tester.pump();
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0.5,
    );
  });
}
