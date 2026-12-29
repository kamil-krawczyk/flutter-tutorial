import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:web/web.dart' as web;

import 'adres_jezyka.dart';

/// Adresy bez `#`, z językiem w pierwszym segmencie: `/pl/projekty/1`.
/// Router widzi adres bez języka (`/projekty/1`), więc trasy, sesja
/// i menu desktopu zostają bez zmian. Język dopisuje się przy każdym
/// nowym adresie, który aplikacja zgłasza przeglądarce.
class AdresyZJezykiem extends PathUrlStrategy {
  AdresyZJezykiem([super.platformLocation]);

  /// Język dopisywany do adresów; null, dopóki aplikacja go nie zna.
  String? jezyk;

  /// Język z adresu, pod którym strona jest otwarta (null: brak).
  String? get jezykZAdresu => rozbierzAdres(super.getPath()).jezyk;

  @override
  String getPath() => rozbierzAdres(super.getPath()).adres;

  @override
  String prepareExternalUrl(String internalUrl) => super.prepareExternalUrl(
    zlozAdres(jezyk, internalUrl.isEmpty ? '/' : internalUrl),
  );

  /// Nowy język w adresie bieżącego wpisu historii, bez nowego wpisu.
  void zmienJezyk(String kod) {
    if (kod == jezyk) return;
    jezyk = kod;
    replaceState(getState(), '', getPath());
  }

  /// Wstecz i Dalej wracają do wpisów historii z dawnym językiem w adresie
  /// (`/en/…` po przełączeniu na polski). Taki adres poprawiamy w miejscu.
  @override
  VoidCallback addPopStateListener(ui_web.PopStateListener fn) =>
      super.addPopStateListener((stan) {
        fn(stan);
        if (jezyk != null && jezykZAdresu != jezyk) {
          replaceState(stan, '', getPath());
        }
      });
}

AdresyZJezykiem? _adresy;

/// Włącza [AdresyZJezykiem] i zwraca język z adresu startowego. Wywołaj
/// przed runApp: silnik czyta adres startowy raz, przy pierwszej trasie.
String? uzyjAdresowZJezykiem() {
  final adresy = _adresy = AdresyZJezykiem();
  setUrlStrategy(adresy);
  return adresy.jezyk = adresy.jezykZAdresu;
}

/// Język aplikacji się zmienił (albo właśnie się ustalił): adres też.
void ustawJezykAdresu(String kod) => _adresy?.zmienJezyk(kod);

/// Rejestruje web/sw.js (web 3.2). Tylko w buildzie release: w trybie
/// debug pliki zmieniają się co chwilę. Bez bezpiecznego kontekstu (http
/// poza localhost) navigator.serviceWorker nie istnieje.
Future<void> zarejestrujSerwisWorker() async {
  if (!kReleaseMode || !web.window.isSecureContext) return;
  final serwisy = web.window.navigator.serviceWorker;
  try {
    await serwisy.register('sw.js'.toJS).toDart;
    final rejestracja = await serwisy.ready.toDart;
    // Pliki pobrane, zanim service worker zaczął działać: dokument i zasoby
    // z własnego źródła, bez zapytań do API (przez serwer z tool/serwer.dart
    // też są z własnego źródła). Service worker zapisze je w pamięci.
    final zrodlo = web.window.location.origin;
    final adresy = [
      web.document.baseURI,
      for (final wpis
          in web.window.performance.getEntriesByType('resource').toDart)
        if (wpis.name.startsWith(zrodlo) &&
            !Uri.parse(wpis.name).path.startsWith('/api/'))
          wpis.name,
    ];
    rejestracja.active?.postMessage([for (final a in adresy) a.toJS].toJS);
  } catch (blad) {
    web.console.warn('Nie udało się zarejestrować sw.js: $blad'.toJS);
  }
}

/// Prosi przeglądarkę, żeby nie usuwała danych strony (kopii projektów
/// w drift) przy braku miejsca (web 2.4). Zwraca, czy dane są chronione.
Future<bool> chronDane() async {
  final magazyn = web.window.navigator.storage;
  if ((await magazyn.persisted().toDart).toDart) return true;
  final zgoda = (await magazyn.persist().toDart).toDart;
  debugPrint('navigator.storage.persist(): $zgoda');
  return zgoda;
}
