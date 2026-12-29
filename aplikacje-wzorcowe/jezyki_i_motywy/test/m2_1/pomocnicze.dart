import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Kolor tła przycisku [przycisk] po zbudowaniu.
Color? tloPrzycisku(WidgetTester tester, Finder przycisk) => tester
    .widget<Material>(
      find.descendant(of: przycisk, matching: find.byType(Material)).first,
    )
    .color;

/// [dziecko] w MaterialApp z motywem [motyw]; zwraca jego kontekst.
Future<BuildContext> zbuduj(
  WidgetTester tester,
  ThemeData motyw,
  Widget dziecko, {
  Locale jezyk = const Locale('pl'),
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: motyw,
      locale: jezyk,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(body: Center(child: dziecko)),
    ),
  );
  return tester.element(find.byWidget(dziecko));
}
