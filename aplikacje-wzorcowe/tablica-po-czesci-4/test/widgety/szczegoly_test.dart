import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/domena/model.dart';
import 'package:tablica/domena/repozytoria.dart';
import 'package:tablica/ui/zadania/szczegoly_zadania.dart';
import 'package:tablica/ui/zadania/zadania_projektu.dart';

import '../pomocnicze.dart';
import 'ekran_zadan_test.dart' show kopia;

/// Mleko z terminem: poniedziałek, 21 grudnia 2026, jako północ UTC.
final mleko = Task(
  id: 1,
  projectId: 1,
  title: 'Mleko',
  done: false,
  due: DateTime.utc(2026, 12, 21),
  version: 1,
  updatedAt: DateTime.utc(2026, 12, 14, 12),
);

void main() {
  for (final (jezyk, termin) in [
    ('pl', 'Termin: poniedziałek, 21 grudnia 2026'),
    ('en', 'Due: Monday, December 21, 2026'),
  ]) {
    testWidgets('termin w języku aplikacji: $jezyk', (tester) async {
      tester.platformDispatcher.localesTestValue = [Locale(jezyk)];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await tester.pumpWidget(
        ProviderScope(
          retry: bezPonawiania,
          overrides: [
            zadaniaProjektuProvider.overrideWithBuild(
              (ref, notifier) => Stream.value(kopia([mleko])),
            ),
          ],
          child: ramaTestu(
            const Scaffold(
              body: SzczegolyZadania(
                projektId: 1,
                zadanieId: 1,
                mozeEdytowac: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text(termin), findsOneWidget);
    });
  }

  testWidgets('dialog tytułu: pusty tytuł zostaje z komunikatem', (
    tester,
  ) async {
    String? zapisany;
    await tester.pumpWidget(
      ramaTestu(
        Scaffold(
          body: DialogTytulu(
            tytul: 'Mleko',
            zapisz: (tytul) async {
              if (tytul.isEmpty) throw const NiepoprawneDane({'title'});
              zapisany = tytul;
            },
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), '  ');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('The title must be 1 to 200 characters long'), findsOne);
    expect(zapisany, isNull);

    await tester.enterText(find.byType(TextField), ' Mleko 2% ');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(zapisany, 'Mleko 2%');
  });
}
