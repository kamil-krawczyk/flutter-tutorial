import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jezyki_i_motywy/main.dart';
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';

void main() {
  testWidgets('ekran startowy po polsku', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    expect(find.text('Języki i motywy'), findsOneWidget);
    expect(
      find.text('Projekt gotowy. Mów po polsku i po angielsku!'),
      findsOneWidget,
    );
  });

  testWidgets('ekran startowy po angielsku', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    expect(find.text('Languages and themes'), findsOneWidget);
    expect(
      find.text('The project is ready. Speak Polish and English!'),
      findsOneWidget,
    );
  });
}
