@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:tablica/web/przegladarka_web.dart';
import 'package:web/web.dart' as web;

/// Pasek adresu i historia bez prawdziwej przeglądarki.
class AtrapaAdresu implements PlatformLocation {
  AtrapaAdresu(this.pathname, [this.search = '']);

  @override
  String pathname;
  @override
  String search;
  @override
  Object? state;
  final wpisy = <String>[];
  final _sluchacze = <EventListener>[];

  /// Przycisk Wstecz: przeglądarka zmienia adres i zgłasza popstate.
  void wstecz(String adres, int stan) {
    state = stan;
    _ustaw(adres);
    final zdarzenie = web.PopStateEvent(
      'popstate',
      web.PopStateEventInit(state: stan.toJS),
    );
    for (final sluchacz in _sluchacze) {
      sluchacz(zdarzenie);
    }
  }

  void _ustaw(String adres) {
    final [sciezka, ...zapytanie] = adres.split('?');
    pathname = sciezka;
    search = zapytanie.isEmpty ? '' : '?${zapytanie.single}';
  }

  @override
  void pushState(Object? state, String title, String url) {
    this.state = state;
    wpisy.add('push $url');
    _ustaw(url);
  }

  @override
  void replaceState(Object? state, String title, String url) {
    this.state = state;
    wpisy.add('replace $url');
    _ustaw(url);
  }

  @override
  String get hash => '';
  @override
  String? getBaseHref() => '/';
  @override
  void addPopStateListener(EventListener fn) => _sluchacze.add(fn);
  @override
  void removePopStateListener(EventListener fn) {}
  @override
  void go(int count) {}
}

void main() {
  test('router dostaje adres bez języka, przeglądarka z językiem', () {
    final pasek = AtrapaAdresu('/en/projekty/1', '?zadanie=3');
    final adresy = AdresyZJezykiem(pasek);
    expect(adresy.jezykZAdresu, 'en');
    expect(adresy.getPath(), '/projekty/1?zadanie=3');

    adresy.jezyk = 'en';
    adresy.pushState(null, '', '/projekty/1/czlonkowie');
    expect(pasek.wpisy, ['push /en/projekty/1/czlonkowie']);
  });

  test('zmiana języka: ten sam wpis historii, nowy kod w adresie', () {
    final pasek = AtrapaAdresu('/projekty/1', '?zadanie=3')..state = 7;
    final adresy = AdresyZJezykiem(pasek);
    expect(adresy.jezykZAdresu, isNull);

    adresy.zmienJezyk('pl');
    adresy.zmienJezyk('pl'); // ten sam język: nic
    adresy.zmienJezyk('ar');
    expect(pasek.wpisy, [
      'replace /pl/projekty/1?zadanie=3',
      'replace /ar/projekty/1?zadanie=3',
    ]);
    expect(pasek.state, 7);
  });

  test('Wstecz do wpisu z dawnym językiem poprawia adres', () {
    final pasek = AtrapaAdresu('/pl/ustawienia');
    final adresy = AdresyZJezykiem(pasek)..jezyk = 'pl';
    final trasy = <String>[];
    adresy.addPopStateListener((_) => trasy.add(adresy.getPath()));

    pasek.wstecz('/en/projekty/1', 3);
    expect(trasy, ['/projekty/1']); // router widzi adres bez języka
    expect(pasek.wpisy, ['replace /pl/projekty/1']);
  });
}
