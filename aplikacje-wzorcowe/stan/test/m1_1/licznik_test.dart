import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stan/m1_1/licznik.dart';
import 'package:stan/wspolne/aplikacja.dart';

Widget aplikacja() =>
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranLicznika()));

void main() {
  testWidgets('licznik, pasek postępu i SnackBar po polsku', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(aplikacja());
    expect(find.text('Zrobione: 0 z 5'), findsOneWidget);
    final cofnij = find.widgetWithText(OutlinedButton, 'Cofnij');
    expect(tester.widget<OutlinedButton>(cofnij).onPressed, isNull);

    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Zrobione!'));
      await tester.pump();
    }
    expect(find.text('Zrobione: 4 z 5'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0.8,
    );
    expect(tester.widget<OutlinedButton>(cofnij).onPressed, isNotNull);
    expect(find.byType(SnackBar), findsNothing);

    await tester.tap(find.text('Zrobione!'));
    await tester.pump();
    expect(find.text('Zrobione: 5 z 5'), findsOneWidget);
    expect(find.text('Cel osiągnięty. Brawo!'), findsOneWidget);

    // Szósty klik: cel wciąż osiągnięty, więc listener nie dostaje zdarzenia.
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    await tester.tap(find.text('Zrobione!'));
    await tester.pump();
    expect(find.text('Zrobione: 6 z 5'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    await tester.tap(cofnij);
    await tester.pump();
    expect(find.text('Zrobione: 5 z 5'), findsOneWidget);
  });

  testWidgets('licznik po angielsku', (tester) async {
    await tester.pumpWidget(aplikacja());
    expect(find.text('Done: 0 of 5'), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.text('Done!'));
      await tester.pump();
    }
    expect(find.text('Done: 5 of 5'), findsOneWidget);
    expect(find.text('Goal reached. Well done!'), findsOneWidget);
  });
}
