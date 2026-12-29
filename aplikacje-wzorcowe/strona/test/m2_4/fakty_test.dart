@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_web/shared_preferences_web.dart';
import 'package:strona/m2_4/magazyn_web.dart';
import 'package:web/web.dart' as web;

void main() {
  // flutter test nie rejestruje wtyczek webowych (w aplikacji robi to
  // wygenerowany web_plugin_registrant.dart), więc test robi to sam.
  // registerWith ustawia implementację starego i nowego API.
  SharedPreferencesPlugin.registerWith(null);
  final localStorage = web.window.localStorage;
  setUp(() => localStorage.clear());

  test(
    'SharedPreferencesAsync: klucz bez przedrostka, wartość w JSON-ie',
    () async {
      await SharedPreferencesAsync().setStringList('ulubione', [
        'risotto',
        'zupa',
      ]);
      expect(localStorage.getItem('ulubione'), '["risotto","zupa"]');
    },
  );

  test('SharedPreferences (stare API): przedrostek flutter.', () async {
    final preferencje = await SharedPreferences.getInstance();
    await preferencje.setInt('licznik', 3);
    expect(localStorage.getItem('flutter.licznik'), '3');
  });

  test(
    'SharedPreferencesAsync widzi i czyści cudze klucze localStorage',
    () async {
      localStorage.setItem('cudzy', '{"a":1}');
      localStorage.setItem('nie-json', 'abc');
      final preferencje = SharedPreferencesAsync();
      expect(await preferencje.getKeys(), {'cudzy'});
      await preferencje.clear();
      expect(localStorage.length, 0);
    },
  );

  test('magazyn: szacunek, trwałość, klucze', () async {
    localStorage.setItem('b', '1');
    localStorage.setItem('a', '2');
    final magazyn = utworzMagazyn();
    final (:zajete, :limit) = await magazyn.szacunek();
    expect(limit, greaterThan(zajete));
    expect(await magazyn.trwaly(), isFalse);
    expect(magazyn.kluczeLocalStorage(), ['a', 'b']);
  });
}
