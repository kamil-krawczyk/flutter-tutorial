import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_4/aplikacja_jezyka.dart';
import 'package:jezyki_i_motywy/m1_4/jezyk.dart';
import 'package:jezyki_i_motywy/m1_4/preferencje.dart';
import 'package:jezyki_i_motywy/m1_4/przelaczanie.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencje jak w main(): z pamięcią podręczną, wczytane przed startem.
Future<SharedPreferencesWithCache> preferencjeTestowe() =>
    SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {WybranyJezyk.klucz},
      ),
    );

/// Uruchamia ekran wyboru języka tak, jakby system podał listę [jezyki].
Future<void> uruchom(
  WidgetTester tester,
  List<Locale> jezyki, {
  SharedPreferencesWithCache? preferencje,
  Widget ekran = const EkranJezyka(),
}) async {
  tester.platformDispatcher.localesTestValue = jezyki;
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  // Wysoki ekran: wszystkie wiersze listy są zbudowane.
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final zapis = preferencje ?? await preferencjeTestowe();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [preferencjeProvider.overrideWithValue(zapis)],
      child: AplikacjaJezyka(ekran: ekran),
    ),
  );
}

/// Wartość z wiersza ekranu o podanej etykiecie.
String wartosc(WidgetTester tester, String etykieta) {
  final wiersz = tester.widget<ListTile>(
    find.ancestor(of: find.text(etykieta), matching: find.byType(ListTile)),
  );
  return (wiersz.title! as Text).data!;
}
