import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../golden/fonty.dart';
import '../golden/pomocnicze.dart';
import '../pomocnicze.dart';

/// Ekrany do sprawdzenia: adres i czy trzeba się zalogować.
const ekrany = [
  ('/logowanie', false),
  ('/projekty', true),
  ('/projekty/1', true),
  ('/projekty/1?zadanie=1', true),
  ('/projekty/1/czlonkowie', true),
  ('/ustawienia', true),
];

/// Teksty poza paskiem aplikacji ucięte wielokropkiem albo limitem linii
/// (moduł 2.6). Tytuł paska Flutter ogranicza celowo.
List<String> ucieteTeksty(WidgetTester tester) {
  final naPasku = tester
      .renderObjectList<RenderParagraph>(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byType(RichText),
        ),
      )
      .toSet();
  return [
    for (final akapit in tester.renderObjectList<RenderParagraph>(
      find.byType(RichText),
    ))
      if (akapit.didExceedMaxLines && !naPasku.contains(akapit))
        akapit.text.toPlainText(),
  ];
}

/// Przewija ekran do końca i zbiera wyjątki oraz ucięte teksty.
Future<({List<Object> wyjatki, Set<String> uciete})> przejrzyjEkran(
  WidgetTester tester,
) async {
  final wyjatki = <Object>[];
  final uciete = <String>{};
  final listy = find.byType(Scrollable);
  while (true) {
    if (tester.takeException() case final wyjatek?) wyjatki.add(wyjatek);
    uciete.addAll(ucieteTeksty(tester));
    if (listy.evaluate().isEmpty) break;
    final pozycja = tester.state<ScrollableState>(listy.first).position;
    if (pozycja.pixels >= pozycja.maxScrollExtent) break;
    await tester.drag(listy.first, const Offset(0, -300));
    await tester.pumpAndSettle();
  }
  return (wyjatki: wyjatki, uciete: uciete);
}

/// Warianty: pseudolokalizacja przy zwykłym tekście i trzy języki przy
/// tekście 200%.
const warianty = [
  (jezyk: 'pl', pseudo: true, skala: 1.0),
  (jezyk: 'pl', pseudo: false, skala: 2.0),
  (jezyk: 'en', pseudo: false, skala: 2.0),
  (jezyk: 'ar', pseudo: false, skala: 2.0),
];

void main() {
  // Prawdziwe kroje: w Ahem każdy znak jest kwadratem, a tekst dużo
  // szerszy niż w Roboto (moduł 2.6).
  setUpAll(wczytajFonty);

  for (final (adres, zalogowana) in ekrany) {
    for (final (:jezyk, :pseudo, :skala) in warianty) {
      final opis = pseudo ? 'pseudo' : '$jezyk ${(skala * 100).round()}%';
      testWidgets('$adres: $opis', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = skala;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pokaz(
          tester,
          adres: adres,
          rozmiar: const Size(400, 800),
          jezyk: jezyk,
          pseudo: pseudo,
          zalogowana: zalogowana,
        );
        final wynik = await przejrzyjEkran(tester);
        expect(wynik.wyjatki, isEmpty);
        expect(wynik.uciete, isEmpty);
        await rozbierz(tester);
      });
    }
  }
}
