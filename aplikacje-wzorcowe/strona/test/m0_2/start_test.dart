@TestOn('vm')
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/main.dart';
import 'package:strona/wspolne/aplikacja.dart';

void main() {
  testWidgets('ekran startowy po polsku', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl', 'PL')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    expect(find.text('Przepisy'), findsOneWidget);
    expect(find.text('Projekt gotowy. Działa w przeglądarce!'), findsOneWidget);
    expect(
      find.text('Kod działa w maszynie wirtualnej Darta, poza przeglądarką.'),
      findsOneWidget,
    );
  });

  testWidgets('ekran startowy po angielsku', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    expect(find.text('Recipes'), findsOneWidget);
    expect(
      find.text('The project is ready. It runs in the browser!'),
      findsOneWidget,
    );
    expect(
      find.text('The code runs in the Dart VM, outside the browser.'),
      findsOneWidget,
    );
  });
}
