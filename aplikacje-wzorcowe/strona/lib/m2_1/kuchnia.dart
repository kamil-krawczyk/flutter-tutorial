import 'dart:js_interop';

/// Obiekt `window.kuchnia` ze skryptu web/kuchnia.js. Gdy skrypt się nie
/// wczytał, JavaScript daje `undefined`, a Dart widzi null.
@JS()
external Kuchnia? get kuchnia;

/// Widok Darta na obiekt JavaScriptu. Typ rozszerzenia nie tworzy nowego
/// obiektu: w czasie działania to ten sam obiekt JS, a `external` mówi
/// kompilatorowi, że implementacja jest po stronie JavaScriptu.
extension type Kuchnia._(JSObject _) implements JSObject {
  external String get wersja;

  /// Rzuca błąd PustaLista, gdy [pozycje] są puste.
  external String listaZakupowHtml(String tytul, JSArray<JSString> pozycje);
}

/// Lista zakupów jako HTML, zrobiona przez skrypt strony.
String listaZakupowHtml(String tytul, List<String> pozycje) {
  final skrypt = kuchnia;
  if (skrypt == null) {
    throw StateError(
      'Brak window.kuchnia: czy index.html wczytuje kuchnia.js?',
    );
  }
  return skrypt.listaZakupowHtml(tytul, [for (final p in pozycje) p.toJS].toJS);
}
