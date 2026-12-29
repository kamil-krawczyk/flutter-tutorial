import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/l10n/app_localizations.dart';
import 'package:strona/m2_2/licznik_porcji.dart';

Future<List<int>> uruchom(
  WidgetTester tester, {
  required int porcje,
  Locale jezyk = const Locale('en'),
}) async {
  final zmiany = <int>[];
  await tester.pumpWidget(
    MaterialApp(
      locale: jezyk,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Material(
        child: LicznikPorcji(porcje: porcje, poZmianie: zmiany.add),
      ),
    ),
  );
  return zmiany;
}

void main() {
  testWidgets('plus i minus zgłaszają nową liczbę porcji', (tester) async {
    final zmiany = await uruchom(tester, porcje: 4);
    expect(find.text('4 servings'), findsOneWidget);
    await tester.tap(find.byTooltip('More servings'));
    await tester.tap(find.byTooltip('Fewer servings'));
    // Licznik sam niczego nie zmienia: liczbę trzyma ten, kto go użył.
    expect(zmiany, [5, 3]);
    expect(find.text('4 servings'), findsOneWidget);
  });

  testWidgets('na granicach przycisk jest wyłączony', (tester) async {
    final zmiany = await uruchom(tester, porcje: najmniejPorcji);
    await tester.tap(find.byTooltip('Fewer servings'));
    await uruchom(tester, porcje: najwiecejPorcji);
    await tester.tap(find.byTooltip('More servings'));
    expect(zmiany, isEmpty);
  });

  testWidgets('polska odmiana: 1 porcja, 3 porcje, 5 porcji', (tester) async {
    for (final (porcje, tekst) in [
      (1, '1 porcja'),
      (3, '3 porcje'),
      (5, '5 porcji'),
      (12, '12 porcji'),
    ]) {
      await uruchom(tester, porcje: porcje, jezyk: const Locale('pl'));
      expect(find.text(tekst), findsOneWidget);
    }
  });
}
