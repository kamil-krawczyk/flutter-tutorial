import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stan/m1_1/cel.dart';
import 'package:stan/m1_1/cwiczenie_puchar.dart';
import 'package:stan/m1_1/postep.dart';
import 'package:stan/wspolne/aplikacja.dart';

void main() {
  testWidgets('ćwiczenie 1: cel 3 przez overrides', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [celProvider.overrideWithValue(3)],
        child: const AplikacjaPrzykladu(ekran: EkranCelu()),
      ),
    );
    expect(find.text('Cel na dziś: 3 zadania'), findsOneWidget);
  });

  testWidgets('ćwiczenie 3: puchar przebudowuje się tylko przy zmianie', (
    tester,
  ) async {
    final budowy = <String>[];
    final staryDebugPrint = debugPrint;
    debugPrint = (wiadomosc, {wrapWidth}) {
      if (wiadomosc == 'build: Puchar') budowy.add(wiadomosc!);
    };
    try {
      await tester.pumpWidget(
        const ProviderScope(
          child: AplikacjaPrzykladu(ekran: Scaffold(body: Puchar())),
        ),
      );
      final kontener = ProviderScope.containerOf(
        tester.element(find.byType(Puchar)),
      );
      for (var i = 0; i < 6; i++) {
        kontener.read(zrobioneProvider.notifier).dodaj();
        await tester.pump();
      }
      expect(find.byIcon(Icons.emoji_events), findsOneWidget);
      expect(find.bySemanticsLabel('Goal reached. Well done!'), findsOneWidget);
      // pierwsze zbudowanie i jedno przy przejściu z 4 na 5
      expect(budowy, hasLength(2));
    } finally {
      debugPrint = staryDebugPrint;
    }
  });
}
