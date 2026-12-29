import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jezyki_i_motywy/m1_4/jezyk.dart';
import 'package:jezyki_i_motywy/m1_4/preferencje.dart';
import 'package:jezyki_i_motywy/m2_3/tryb_motywu.dart';
import 'package:jezyki_i_motywy/m2_4/aplikacja_akcentu.dart';
import 'package:jezyki_i_motywy/m2_4/wybrany_akcent.dart';
import 'package:jezyki_i_motywy/m2_5/skorka.dart';
import 'package:jezyki_i_motywy/m2_5/skorki.dart';
import 'package:jezyki_i_motywy/m2_5/wybrana_skorka.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencje jak w main(): wszystkie klucze na liście allowList.
Future<SharedPreferencesWithCache> preferencjeTestowe() =>
    SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {
          WybranyJezyk.klucz,
          WybranyMotyw.klucz,
          ...WybranyAkcent.klucze,
          WybranaSkorka.klucz,
          SkorkaZAdresu.klucz,
        },
      ),
    );

/// Skórki z assets/skorki, wczytane raz dla pliku testów.
late List<Skorka> wbudowane;

void wczytajSkorkiRaz() {
  setUpAll(() async => wbudowane = await wczytajWbudowane(rootBundle));
}

Skorka skorka(String id) => wbudowane.firstWhere((s) => s.id == id);

/// Uruchamia ekran skórek po polsku.
Future<SharedPreferencesWithCache> uruchom(
  WidgetTester tester, {
  SharedPreferencesWithCache? preferencje,
  http.Client? klient,
}) async {
  tester.platformDispatcher.localesTestValue = [const Locale('pl')];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final zapis = preferencje ?? await preferencjeTestowe();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencjeProvider.overrideWithValue(zapis),
        wbudowaneSkorkiProvider.overrideWithValue(wbudowane),
        if (klient != null) klientHttpProvider.overrideWithValue(klient),
      ],
      child: AplikacjaAkcentu(
        motywy: motywySkorkiProvider,
        ekran: const EkranSkorek(),
      ),
    ),
  );
  return zapis;
}

/// Motyw, który widzi ekran w tej klatce.
ThemeData motywEkranu(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(EkranSkorek)));
