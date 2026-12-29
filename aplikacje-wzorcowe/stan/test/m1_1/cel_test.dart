import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stan/m1_1/cel.dart';
import 'package:stan/wspolne/aplikacja.dart';

Widget aplikacja({int cel = 5}) => ProviderScope(
  overrides: [celProvider.overrideWithValue(cel)],
  child: const AplikacjaPrzykladu(ekran: EkranCelu()),
);

void main() {
  testWidgets('cel po polsku, z odmianą', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(aplikacja());
    expect(find.text('Dzisiejsze zadania'), findsOneWidget);
    expect(find.text('Cel na dziś: 5 zadań'), findsOneWidget);

    for (final (cel, tekst) in [
      (0, 'Cel na dziś: brak zadań'),
      (1, 'Cel na dziś: 1 zadanie'),
      (3, 'Cel na dziś: 3 zadania'),
      (12, 'Cel na dziś: 12 zadań'),
      (22, 'Cel na dziś: 22 zadania'),
    ]) {
      await tester.pumpWidget(aplikacja(cel: cel));
      expect(find.text(tekst), findsOneWidget);
    }
  });

  testWidgets('cel po angielsku', (tester) async {
    await tester.pumpWidget(aplikacja());
    expect(find.text("Today's tasks"), findsOneWidget);
    expect(find.text("Today's goal: 5 tasks"), findsOneWidget);
  });

  testWidgets('bez ProviderScope: StateError', (tester) async {
    await tester.pumpWidget(const AplikacjaPrzykladu(ekran: EkranCelu()));
    final blad = tester.takeException();
    expect(blad, isA<StateError>());
    expect('$blad', 'Bad state: No ProviderScope found');
  });
}
