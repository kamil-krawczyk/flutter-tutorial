import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/l10n/app_localizations.dart';
import 'package:jezyki_i_motywy/m2_2/statusy.dart';
import 'package:jezyki_i_motywy/m2_6/cwiczenie_ikony.dart';
import 'package:jezyki_i_motywy/m2_6/cwiczenie_kafelek.dart';
import 'package:jezyki_i_motywy/m2_6/dostepnosc.dart';
import 'package:jezyki_i_motywy/wspolne/motyw.dart';
import 'package:jezyki_i_motywy/wspolne/pseudo.dart';
import 'package:material_ui/material_ui.dart';

Future<void> pokaz(WidgetTester tester, Widget kafelek) async {
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      theme: motyw(Brightness.light),
      localizationsDelegates: delegatyTekstow,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('pl'),
      home: Scaffold(body: Center(child: kafelek)),
    ),
  );
}

void main() {
  testWidgets('ćwiczenie 2: kafelek o stałej wysokości się przepełnia', (
    tester,
  ) async {
    await pokaz(tester, KafelekZBledem(projektyPrzykladowe[1]));
    final blad = tester.takeException() as FlutterError;
    expect(
      blad.message,
      'A RenderFlex overflowed by 100 pixels on the bottom.',
    );
  });

  testWidgets('ćwiczenie 2: kafelek bez stałej wysokości', (tester) async {
    await pokaz(tester, KafelekPostepu(projektyPrzykladowe[1]));
    expect(tester.takeException(), isNull);
  });

  testWidgets('ćwiczenie 3: ikony rosną z tekstem', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: zIkonamiRosnacymi(motyw(Brightness.light)),
        home: const Scaffold(body: Icon(Icons.star)),
      ),
    );
    expect(tester.getSize(find.byIcon(Icons.star)), const Size(48, 48));
  });
}
