import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/ui/aplikacja.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';

typedef Wariant = ({String jezyk, Brightness jasnosc});

/// Każdy test z tym wariantem uruchamia się cztery razy.
final warianty = ValueVariant<Wariant>({
  for (final jezyk in ['pl', 'en'])
    for (final jasnosc in Brightness.values) (jezyk: jezyk, jasnosc: jasnosc),
});

const tytulLogowania = {'pl': 'Logowanie', 'en': 'Log in'};

void main() {
  testWidgets('logowanie w każdym języku i motywie', (tester) async {
    final (:jezyk, :jasnosc) = warianty.currentValue!;
    tester.platformDispatcher.localesTestValue = [Locale(jezyk)];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = jasnosc;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final semantyka = tester.ensureSemantics();

    await tester.pumpWidget(
      ProviderScope(
        retry: bezPonawiania,
        overrides: [polaczenieTestowe(AtrapaSerwera().obsluz)],
        child: const AplikacjaTablicy(),
      ),
    );
    await tester.pumpAndSettle();

    final tytul = find.widgetWithText(AppBar, tytulLogowania[jezyk]!);
    expect(tytul, findsOneWidget);
    expect(Theme.of(tester.element(tytul)).brightness, jasnosc);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantyka.dispose();
  }, variant: warianty);

  testWidgets('duży tekst: logowanie bez przepełnień', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      ProviderScope(
        retry: bezPonawiania,
        overrides: [polaczenieTestowe(AtrapaSerwera().obsluz)],
        child: const AplikacjaTablicy(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Logowanie'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
