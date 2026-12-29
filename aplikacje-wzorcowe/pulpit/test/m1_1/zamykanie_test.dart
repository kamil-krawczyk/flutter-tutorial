import 'dart:ui' show AppExitResponse;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_1/okno.dart';
import 'package:pulpit/m1_1/preferencje.dart';
import 'package:pulpit/wspolne/aplikacja.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pokazEkran(WidgetTester tester) async {
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencjeProvider.overrideWithValue(preferencje),
        // W teście nie ma natywnego okna.
        oknoProvider.overrideWithValue(null),
      ],
      child: const AplikacjaPrzykladu(ekran: EkranOkna()),
    ),
  );
}

void main() {
  testWidgets('bez zmian: wyjście bez pytania', (tester) async {
    await pokazEkran(tester);
    expect(await tester.binding.handleRequestAppExit(), AppExitResponse.exit);
  });

  testWidgets('niezapisane zmiany: pytanie, Anuluj zatrzymuje wyjście', (
    tester,
  ) async {
    await pokazEkran(tester);
    await tester.enterText(find.byType(TextField), 'Lista zakupów');
    await tester.pump();

    final odpowiedz = tester.binding.handleRequestAppExit();
    await tester.pumpAndSettle();
    expect(find.text('Close without saving?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await odpowiedz, AppExitResponse.cancel);
    expect(find.text('Unsaved changes'), findsOneWidget);
  });

  testWidgets('niezapisane zmiany: „Zamknij bez zapisu” pozwala wyjść', (
    tester,
  ) async {
    await pokazEkran(tester);
    await tester.enterText(find.byType(TextField), 'Lista zakupów');
    await tester.pump();

    final odpowiedz = tester.binding.handleRequestAppExit();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close without saving'));
    await tester.pumpAndSettle();
    expect(await odpowiedz, AppExitResponse.exit);
  });
}
