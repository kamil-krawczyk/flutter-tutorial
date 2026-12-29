import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Przeglądarka: jedna operacja naraz we wszystkich kartach aplikacji.
Future<T> zBlokada<T>(String nazwa, Future<T> Function() operacja) async {
  // Po zwykłym HTTP poza localhost `navigator.locks` nie istnieje.
  if (!web.window.isSecureContext) return operacja();

  // Wyjątek Darta, który przejdzie przez obietnicę JS, traci swój typ.
  // Dlatego wynik albo błąd zapamiętujemy i oddajemy po zwolnieniu blokady.
  late T Function() wynik;
  Future<void> wykonaj() async {
    try {
      final wartosc = await operacja();
      wynik = () => wartosc;
    } catch (blad, slad) {
      wynik = () => Error.throwWithStackTrace(blad, slad);
    }
  }

  JSPromise<JSAny?> wBlokadzie(web.Lock? _) => wykonaj().toJS;
  await web.window.navigator.locks.request(nazwa, wBlokadzie.toJS).toDart;
  return wynik();
}
