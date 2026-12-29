import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/l10n/app_localizations.dart';
import 'package:jezyki_i_motywy/m1_7/generator_pseudo.dart';
import 'package:jezyki_i_motywy/m1_7/proces.dart';
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';
import 'package:jezyki_i_motywy/wspolne/pseudo.dart';
import 'package:material_ui/material_ui.dart';

/// Ekran w języku [jezyk] na szerokość [szerokosc], z pseudolokalizacją
/// albo bez.
Future<void> uruchom(
  WidgetTester tester,
  Widget ekran, {
  required String jezyk,
  required bool pseudo,
  double szerokosc = 800,
}) async {
  tester.view.physicalSize = Size(szerokosc, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(jezyk),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        if (pseudo) const PseudoDelegat() else AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: ekran,
    ),
  );
}

/// Przyciski karty w zwykłym rzędzie: wersja przed poprawką.
class RzadPrzyciskow extends StatelessWidget {
  const RzadPrzyciskow({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(onPressed: () {}, child: Text(l10n.procesOdrzuc)),
          TextButton(onPressed: () {}, child: Text(l10n.procesSzkic)),
          FilledButton(onPressed: () {}, child: Text(l10n.procesWyslij)),
        ],
      ),
    );
  }
}

void main() {
  test('pseudo: akcenty, nawiasy i dopełnienie', () {
    expect(pseudo('Zapisz'), '[Zápísz ~~~]');
    expect(pseudo('Send to translator'), '[Séñd tó tráñslátór ~~~~~~~~]');
  });

  test('pseudo_lokalizacje.dart jest aktualny', () {
    final zrodlo = File('lib/l10n/app_localizations.dart').readAsStringSync();
    final plik = File('lib/wspolne/pseudo_lokalizacje.dart');
    expect(
      plik.readAsStringSync(),
      generujPseudo(zrodlo),
      reason: 'Uruchom: dart run tool/generuj_pseudo.dart',
    );
  });

  testWidgets('rząd przycisków: po polsku się mieści, pseudo nie', (
    tester,
  ) async {
    await uruchom(tester, const RzadPrzyciskow(), jezyk: 'pl', pseudo: false);
    expect(tester.takeException(), isNull);
    // Czcionka testowa Ahem: każdy znak to kwadrat o boku równym rozmiarowi
    // czcionki (14 px w przyciskach, plus 0,1 px odstępu między literami).
    expect(
      tester.getSize(find.text('Odrzuć')).width,
      moreOrLessEquals(6 * 14.1, epsilon: 0.01),
    );

    await uruchom(tester, const RzadPrzyciskow(), jezyk: 'pl', pseudo: true);
    expect('${tester.takeException()}', contains('A RenderFlex overflowed by'));
  });

  testWidgets('OverflowBar: przyciski schodzą pod spód', (tester) async {
    double wiersz(String tekst) => tester.getCenter(find.text(tekst).first).dy;

    await uruchom(tester, const EkranProcesu(), jezyk: 'pl', pseudo: false);
    expect(wiersz('Wyślij do tłumacza'), wiersz('Odrzuć'));

    await uruchom(tester, const EkranProcesu(), jezyk: 'pl', pseudo: true);
    expect(tester.takeException(), isNull);
    expect(
      wiersz(pseudo('Wyślij do tłumacza')),
      greaterThan(wiersz(pseudo('Odrzuć'))),
    );
  });
}
