import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_4/jezyk.dart';
import 'package:jezyki_i_motywy/m1_4/preferencje.dart';
import 'package:jezyki_i_motywy/m2_3/animacja.dart';
import 'package:jezyki_i_motywy/m2_3/aplikacja_motywu.dart';
import 'package:jezyki_i_motywy/m2_3/tryb_motywu.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencje jak w main(): obie wartości na liście allowList.
Future<SharedPreferencesWithCache> preferencjeTestowe() =>
    SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {WybranyJezyk.klucz, WybranyMotyw.klucz},
      ),
    );

/// Uruchamia ekran przełącznika motywu po polsku.
Future<SharedPreferencesWithCache> uruchom(
  WidgetTester tester, {
  SharedPreferencesWithCache? preferencje,
}) async {
  tester.platformDispatcher.localesTestValue = [const Locale('pl')];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  tester.view.physicalSize = const Size(800, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final zapis = preferencje ?? await preferencjeTestowe();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [preferencjeProvider.overrideWithValue(zapis)],
      child: const AplikacjaMotywu(ekran: EkranAnimacji()),
    ),
  );
  return zapis;
}

/// Motyw, który widzi ekran w tej klatce.
ThemeData motywEkranu(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(EkranAnimacji)));
