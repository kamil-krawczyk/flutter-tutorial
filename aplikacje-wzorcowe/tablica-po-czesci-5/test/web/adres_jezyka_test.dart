import 'package:flutter_test/flutter_test.dart';
import 'package:tablica/web/adres_jezyka.dart';

void main() {
  test('język z pierwszego segmentu, router dostaje resztę', () {
    expect(rozbierzAdres('/pl/projekty/1?zadanie=3'), (
      jezyk: 'pl',
      adres: '/projekty/1?zadanie=3',
    ));
    expect(rozbierzAdres('/ar'), (jezyk: 'ar', adres: '/'));
    expect(rozbierzAdres('/en?dalej=x'), (jezyk: 'en', adres: '/?dalej=x'));
  });

  test('znacznik z regionem: sam kod języka', () {
    expect(rozbierzAdres('/en-GB/projekty'), (jezyk: 'en', adres: '/projekty'));
  });

  test('język, którego aplikacja nie zna: znika z adresu', () {
    expect(rozbierzAdres('/de/projekty'), (jezyk: null, adres: '/projekty'));
  });

  test('adres bez języka zostaje bez zmian', () {
    expect(rozbierzAdres('/projekty/1'), (jezyk: null, adres: '/projekty/1'));
    expect(rozbierzAdres('/'), (jezyk: null, adres: '/'));
  });

  test('złożenie odwraca rozbiór', () {
    expect(
      zlozAdres('pl', '/projekty/1?zadanie=3'),
      '/pl/projekty/1?zadanie=3',
    );
    expect(zlozAdres('en', '/'), '/en');
    expect(zlozAdres(null, '/projekty'), '/projekty');
    for (final adres in ['/pl/projekty/1?zadanie=3', '/ar', '/en/ustawienia']) {
      final (:jezyk, adres: reszta) = rozbierzAdres(adres);
      expect(zlozAdres(jezyk, reszta), adres);
    }
  });
}
