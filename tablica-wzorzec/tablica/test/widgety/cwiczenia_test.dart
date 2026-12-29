import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/ui/projekty/projekty.dart';
import 'package:tablica/ui/zadania/ekran_zadan.dart';

import '../pomocnicze.dart';

void main() {
  testWidgets('ćwiczenie 2: projektu nie ma na liście', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projektProvider(1).overrideWithValue(const AsyncData(null)),
        ],
        child: ramaTestu(const EkranZadan(projektId: 1)),
      ),
    );

    expect(
      find.text('Nie ma takiego projektu albo nie masz do niego dostępu'),
      findsOneWidget,
    );
  });

  testWidgets('ćwiczenie 3: kolor z motywu, ale za słaby kontrast', (
    tester,
  ) async {
    final semantyka = tester.ensureSemantics();
    await tester.pumpWidget(
      ramaTestu(
        Builder(
          builder: (context) => Scaffold(
            body: Text(
              'Zadania na dziś',
              style: TextStyle(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
            ),
          ),
        ),
      ),
    );

    final wynik = await textContrastGuideline.evaluate(tester);
    expect(wynik.passed, isFalse);
    expect(wynik.reason, contains('at least 4.5 but found 1.23'));
    semantyka.dispose();
  });
}
