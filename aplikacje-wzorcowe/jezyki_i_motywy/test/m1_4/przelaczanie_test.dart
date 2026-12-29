import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:jezyki_i_motywy/m1_4/jezyk.dart';
import 'package:material_ui/material_ui.dart';

import 'pomocnicze.dart';

void main() {
  tearDown(() => Intl.defaultLocale = null);

  testWidgets('bez zapisu: jak w systemie, z regionem systemu', (tester) async {
    await uruchom(tester, [const Locale('pl', 'PL')]);
    expect(find.text('Język aplikacji'), findsOneWidget);
    expect(find.text('Teraz: Polski'), findsOneWidget);
    expect(
      wartosc(tester, 'Język aplikacji (Localizations.localeOf)'),
      'pl-PL',
    );
    expect(
      wartosc(tester, 'Domyślny język intl (Intl.defaultLocale)'),
      'pl_PL',
    );
    // Podgląd: to samo zdarzenie po angielsku, w środku polskiego ekranu.
    expect(find.text('Ala added 3 tasks'), findsOneWidget);
    expect(find.text('Thursday, December 24, 2026'), findsOneWidget);
  });

  testWidgets('przełączenie w locie: notatka zostaje, wybór zapisany', (
    tester,
  ) async {
    final preferencje = await preferencjeTestowe();
    await uruchom(tester, [const Locale('pl')], preferencje: preferencje);
    await tester.enterText(find.byType(TextField), 'Spotkanie o 10');

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('App language'), findsOneWidget);
    expect(find.text('Spotkanie o 10'), findsOneWidget);
    expect(find.text('Log note'), findsOneWidget);
    expect(find.text('Ala dodała 3 zadania'), findsOneWidget);
    expect(preferencje.getString(WybranyJezyk.klucz), 'en');

    await tester.tap(find.text('System language'));
    await tester.pumpAndSettle();
    expect(find.text('Język aplikacji'), findsOneWidget);
    expect(preferencje.getString(WybranyJezyk.klucz), jakWSystemie);
  });

  testWidgets('wybrany angielski bierze region z listy systemu', (
    tester,
  ) async {
    await uruchom(tester, [const Locale('pl', 'PL'), const Locale('en', 'GB')]);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(wartosc(tester, 'App language (Localizations.localeOf)'), 'en-GB');
    expect(find.text('Ala dodała 3 zadania'), findsOneWidget);
  });

  testWidgets('zmiana języków systemu dociera do ekranu', (tester) async {
    await uruchom(tester, [const Locale('pl')]);
    await tester.tap(find.text('Polski'));
    await tester.pumpAndSettle();
    expect(find.text('Teraz: Polski'), findsOneWidget);

    // Wybrany polski: aplikacja zostaje po polsku, ale podpis się zmienia.
    tester.platformDispatcher.localesTestValue = [const Locale('en', 'US')];
    await tester.pump();
    expect(find.text('Teraz: English'), findsOneWidget);
    expect(wartosc(tester, 'Języki systemu (didChangeLocales)'), 'en-US');
  });

  testWidgets('zapis przetrwa ponowne uruchomienie', (tester) async {
    final preferencje = await preferencjeTestowe();
    await preferencje.setString(WybranyJezyk.klucz, 'en');
    // „Restart”: nowe preferencje z pamięcią podręczną, ten sam magazyn.
    await uruchom(tester, [
      const Locale('pl'),
    ], preferencje: await preferencjeTestowe());
    expect(find.text('App language'), findsOneWidget);
  });

  testWidgets('nieznany zapisany język: jak w systemie', (tester) async {
    final preferencje = await preferencjeTestowe();
    await preferencje.setString(WybranyJezyk.klucz, 'de');
    await uruchom(tester, [const Locale('pl')], preferencje: preferencje);
    expect(find.text('Język aplikacji'), findsOneWidget);
  });
}
