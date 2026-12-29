import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/l10n/app_localizations.dart';
import 'package:pulpit/m1_2/cwiczenie_notatki.dart';
import 'package:pulpit/m1_2/notatnik.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('pl'));
  const dwie = StanNotatnika(
    notatki: [Notatka(numer: 1), Notatka(numer: 2)],
    wybrana: 0,
  );

  test('natywnie: wybrana notatka wyłączona, puste menu bez pozycji', () {
    final menu = notatkiNatywnie(l10n, dwie, (_) {});
    expect(menu.label, 'Notatki');
    expect(
      [for (final p in menu.menus) p.label],
      ['Bez nazwy 1', 'Bez nazwy 2'],
    );
    expect(menu.menus[0].onSelected, isNull);
    expect(menu.menus[1].onSelected, isNotNull);

    const pusto = StanNotatnika(notatki: [], wybrana: null);
    expect(notatkiNatywnie(l10n, pusto, (_) {}).menus, isEmpty);
  });

  testWidgets('w oknie: wybór notatki z menu', (tester) async {
    int? wybrana;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MenuBar(
            children: [notatkiWOknie(l10n, dwie, (i) => wybrana = i)],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Notatki'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bez nazwy 2'));
    await tester.pumpAndSettle();
    expect(wybrana, 1);
  });
}
