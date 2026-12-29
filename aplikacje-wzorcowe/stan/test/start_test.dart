import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stan/main.dart';
import 'package:stan/wspolne/aplikacja.dart';

void main() {
  testWidgets('ekran startowy po polsku', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    expect(find.text('Stan w Riverpodzie'), findsOneWidget);
    expect(find.text('Projekt gotowy. Czas na stan!'), findsOneWidget);
  });

  testWidgets('ekran startowy po angielsku', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    expect(find.text('State with Riverpod'), findsOneWidget);
    expect(find.text('The project is ready. Time for state!'), findsOneWidget);
  });
}
