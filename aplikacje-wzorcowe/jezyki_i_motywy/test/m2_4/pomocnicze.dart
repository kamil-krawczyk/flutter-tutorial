import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_4/jezyk.dart';
import 'package:jezyki_i_motywy/m1_4/preferencje.dart';
import 'package:jezyki_i_motywy/m2_3/tryb_motywu.dart';
import 'package:jezyki_i_motywy/m2_4/akcent.dart';
import 'package:jezyki_i_motywy/m2_4/aplikacja_akcentu.dart';
import 'package:jezyki_i_motywy/m2_4/wybrany_akcent.dart';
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
        },
      ),
    );

/// Uruchamia ekran akcentu po polsku; [systemowy] udaje kolor akcentu
/// systemu (w testach, jak na desktopie, platforma go nie podaje).
Future<SharedPreferencesWithCache> uruchom(
  WidgetTester tester, {
  SharedPreferencesWithCache? preferencje,
  Color? systemowy,
  Locale jezyk = const Locale('pl'),
}) async {
  tester.platformDispatcher.localesTestValue = [jezyk];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final zapis = preferencje ?? await preferencjeTestowe();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencjeProvider.overrideWithValue(zapis),
        if (systemowy != null)
          kolorSystemuProvider.overrideWithValue(systemowy),
      ],
      child: const AplikacjaAkcentu(ekran: EkranAkcentu()),
    ),
  );
  return zapis;
}

/// Motyw, który widzi ekran w tej klatce.
ThemeData motywEkranu(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(EkranAkcentu)));
