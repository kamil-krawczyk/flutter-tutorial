@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_web/shared_preferences_web.dart';
import 'package:strona/m2_4/cwiczenie_sesja.dart';
import 'package:strona/m2_4/ulubione.dart';
import 'package:web/web.dart' as web;

void main() {
  SharedPreferencesPlugin.registerWith(null);
  setUp(() {
    web.window.localStorage.clear();
    web.window.sessionStorage.clear();
  });

  test('ćwiczenie 1: clear z allowList zostawia cudze klucze', () async {
    final localStorage = web.window.localStorage;
    localStorage.setItem('_ga', 'GA1.1.123');
    localStorage.setItem('czat', '{"otwarty":false}');
    await SharedPreferencesAsync().setStringList(kluczUlubionych, ['zupa']);
    await SharedPreferencesAsync().clear(allowList: {kluczUlubionych});
    expect(localStorage.getItem(kluczUlubionych), isNull);
    expect(localStorage.getItem('_ga'), 'GA1.1.123');
    expect(localStorage.getItem('czat'), '{"otwarty":false}');
  });

  test('policz zwiększa licznik zapisany jako tekst', () {
    final magazyn = web.window.localStorage;
    expect(policz(magazyn), 1);
    expect(policz(magazyn), 2);
    expect(magazyn.getItem(kluczWizyt), '2');
  });

  test('localStorage i sessionStorage liczą osobno', () {
    web.window.localStorage.setItem(kluczWizyt, '5');
    expect(policz(web.window.localStorage), 6);
    expect(policz(web.window.sessionStorage), 1);
  });
}
