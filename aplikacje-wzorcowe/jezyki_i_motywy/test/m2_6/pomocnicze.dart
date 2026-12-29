import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_4/jezyk.dart';
import 'package:jezyki_i_motywy/m1_4/preferencje.dart';
import 'package:jezyki_i_motywy/m2_3/tryb_motywu.dart';
import 'package:jezyki_i_motywy/m2_4/wybrany_akcent.dart';
import 'package:jezyki_i_motywy/m2_5/wybrana_skorka.dart';
import 'package:jezyki_i_motywy/m2_6/aplikacja_dostepnosci.dart';
import 'package:jezyki_i_motywy/m2_6/dostepnosc.dart';
import 'package:jezyki_i_motywy/m2_6/ustawienia_dostepnosci.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m2_5/pomocnicze.dart';

export '../m2_5/pomocnicze.dart' show wbudowane, wczytajSkorkiRaz;

/// Preferencje jak w main() modułu 2.6.
Future<SharedPreferencesWithCache> preferencjeDostepnosci() =>
    SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {
          WybranyJezyk.klucz,
          WybranyMotyw.klucz,
          ...WybranyAkcent.klucze,
          WybranaSkorka.klucz,
          SkorkaZAdresu.klucz,
          ...UstawieniaDostepnosci.klucze,
        },
      ),
    );

/// Uruchamia ekran dostępności w danym języku, skórce i trybie motywu.
Future<SharedPreferencesWithCache> uruchom(
  WidgetTester tester, {
  String jezyk = 'pl',
  String skorka = 'domyslna',
  ThemeMode tryb = ThemeMode.light,
  Size rozmiar = const Size(800, 1600),
  SharedPreferencesWithCache? preferencje,
}) async {
  tester.platformDispatcher.localesTestValue = [Locale(jezyk)];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  tester.view.physicalSize = rozmiar;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final zapis = preferencje ?? await preferencjeDostepnosci();
  await zapis.setString(WybranaSkorka.klucz, skorka);
  await zapis.setString(WybranyMotyw.klucz, tryb.name);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencjeProvider.overrideWithValue(zapis),
        wbudowaneSkorkiProvider.overrideWithValue(wbudowane),
      ],
      child: const AplikacjaDostepnosci(ekran: EkranDostepnosci()),
    ),
  );
  await tester.pumpAndSettle();
  return zapis;
}

/// Kontekst ekranu: motyw i MediaQuery, które on widzi.
BuildContext ekran(WidgetTester tester) =>
    tester.element(find.byType(EkranDostepnosci));

/// Motywy z providera, z którego korzysta rama.
MotywyDostepnosci motywy(WidgetTester tester) =>
    ProviderScope.containerOf(ekran(tester)).read(motywyDostepnosciProvider);

/// Teksty w treści ekranu (bez paska aplikacji) ucięte wielokropkiem
/// albo limitem linii.
List<String> ucieteTeksty(WidgetTester tester) {
  final teksty = find.descendant(
    of: find.byType(ListView),
    matching: find.byType(RichText),
  );
  return [
    for (final akapit in tester.renderObjectList<RenderParagraph>(teksty))
      if (akapit.didExceedMaxLines) akapit.text.toPlainText(),
  ];
}

/// Paleta motywu, który widzi ekran.
ColorScheme schemat(WidgetTester tester) => Theme.of(ekran(tester)).colorScheme;

/// Przewija listę ekranu od góry do końca i przy każdym kroku zbiera
/// wyjątki oraz ucięte teksty. Lista buduje tylko widoczne elementy.
Future<({List<Object> wyjatki, Set<String> uciete})> przejrzyjEkran(
  WidgetTester tester,
) async {
  final wyjatki = <Object>[];
  final uciete = <String>{};
  final lista = find.byType(Scrollable).first;
  while (true) {
    if (tester.takeException() case final wyjatek?) wyjatki.add(wyjatek);
    uciete.addAll(ucieteTeksty(tester));
    final pozycja = tester.state<ScrollableState>(lista).position;
    if (pozycja.pixels >= pozycja.maxScrollExtent) break;
    await tester.drag(lista, const Offset(0, -300));
    await tester.pumpAndSettle();
  }
  return (wyjatki: wyjatki, uciete: uciete);
}
