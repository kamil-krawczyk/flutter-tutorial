import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_1/wybor.dart';
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

/// Uruchamia ekran wyboru tak, jakby system podał listę [jezyki].
Future<void> uruchom(WidgetTester tester, List<Locale> jezyki) async {
  tester.platformDispatcher.localesTestValue = jezyki;
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  await tester.pumpWidget(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranWyboru())),
  );
}

/// Wartość z wiersza ekranu o podanej etykiecie.
String wartosc(WidgetTester tester, String etykieta) {
  final wiersz = tester.widget<ListTile>(
    find.ancestor(of: find.text(etykieta), matching: find.byType(ListTile)),
  );
  return (wiersz.title! as Text).data!;
}

void main() {
  testWidgets('de, pl: niemieckiego brak, więc polski', (tester) async {
    await uruchom(tester, [const Locale('de'), const Locale('pl')]);
    expect(find.text('Skąd ten język?'), findsOneWidget);
    expect(wartosc(tester, 'Języki systemu lub przeglądarki'), 'de, pl');
    expect(wartosc(tester, 'Wybrany język (Localizations.localeOf)'), 'pl');
  });

  testWidgets('de: nic nie pasuje, więc język zapasowy en', (tester) async {
    await uruchom(tester, [const Locale('de')]);
    expect(find.text('Where does this language come from?'), findsOneWidget);
    expect(wartosc(tester, 'Chosen language (Localizations.localeOf)'), 'en');
  });

  testWidgets('pl_PL: region zostaje, data po polsku', (tester) async {
    await uruchom(tester, [const Locale('pl', 'PL')]);
    expect(wartosc(tester, 'Wybrany język (Localizations.localeOf)'), 'pl-PL');
    expect(
      wartosc(tester, 'Język tekstów (AppLocalizations.localeName)'),
      'pl',
    );
    expect(
      wartosc(tester, 'Krótka data (MaterialLocalizations)'),
      '24.12.2026',
    );
  });

  testWidgets('en_GB: teksty angielskie, data po brytyjsku', (tester) async {
    await uruchom(tester, [const Locale('en', 'GB')]);
    expect(
      wartosc(tester, 'Chosen language (Localizations.localeOf)'),
      'en-GB',
    );
    expect(
      wartosc(tester, 'Text language (AppLocalizations.localeName)'),
      'en',
    );
    expect(wartosc(tester, 'Short date (MaterialLocalizations)'), '24/12/2026');
  });

  testWidgets('zmiana języka systemu w trakcie działania', (tester) async {
    await uruchom(tester, [const Locale('pl', 'PL')]);
    expect(find.text('Skąd ten język?'), findsOneWidget);

    tester.platformDispatcher.localesTestValue = [const Locale('en', 'US')];
    await tester.pump();
    expect(find.text('Where does this language come from?'), findsOneWidget);
    expect(wartosc(tester, 'System or browser languages'), 'en-US');
  });
}
