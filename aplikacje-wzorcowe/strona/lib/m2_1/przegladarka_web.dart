import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'kuchnia.dart';
import 'przegladarka.dart';

Przegladarka utworzPrzegladarke() => PrzegladarkaWeb();

/// Błąd JavaScriptu: obiekt, dla którego `instanceof Error` jest prawdą.
/// Należą do nich wyjątki DOMException (NotAllowedError, AbortError…).
@JS('Error')
extension type BladJs._(JSObject _) implements JSObject {
  external String get name;
  external String get message;
}

/// Wykonuje [akcja] i zamienia wyjątek JavaScriptu na [BladPrzegladarki].
Future<T> _poJs<T>(Future<T> Function() akcja) async {
  try {
    return await akcja();
  } catch (blad, stos) {
    if (blad.isA<BladJs>()) {
      final js = blad as BladJs;
      Error.throwWithStackTrace(BladPrzegladarki(js.name, js.message), stos);
    }
    rethrow;
  }
}

class PrzegladarkaWeb implements Przegladarka {
  final _ciemny = web.window.matchMedia('(prefers-color-scheme: dark)');

  @override
  Future<void> kopiujListe(ListaZakupow lista) => _poJs(() async {
    final tekst = [lista.tytul, for (final p in lista.pozycje) '• $p'];
    final html = listaZakupowHtml(lista.tytul, lista.pozycje);
    // Jeden element schowka w dwóch formatach: edytor tekstu wklei HTML,
    // a pole tekstowe zwykły tekst.
    final formaty = {
      'text/plain': _blob(tekst.join('\n'), 'text/plain'),
      'text/html': _blob(html, 'text/html'),
    };
    // jsify() robi z mapy obiekt JS; wartości, które już są obiektami JS
    // (tu Blob), przepisuje bez zmian.
    final element = web.ClipboardItem(formaty.jsify()! as JSObject);
    await web.window.navigator.clipboard.write([element].toJS).toDart;
  });

  static web.Blob _blob(String tresc, String typ) =>
      web.Blob([tresc.toJS].toJS, web.BlobPropertyBag(type: typ));

  // has() z dart:js_interop_unsafe sprawdza, czy obiekt ma taką właściwość.
  @override
  bool get umieUdostepniac => web.window.navigator.has('share');

  @override
  Future<void> udostepnij({required String tytul, required Uri adres}) =>
      _poJs(() async {
        final dane = web.ShareData(title: tytul, url: adres.toString());
        await web.window.navigator.share(dane).toDart;
      });

  @override
  void drukuj(ListaZakupow lista) {
    // Płótno Fluttera drukuje się jako obrazek ekranu. Zamiast niego
    // drukujemy zwykły HTML; reguły @media print są w web/index.html.
    // Poprzedni wydruk mógł zostać, jeśli nie przyszło zdarzenie afterprint.
    web.document.getElementById('wydruk')?.remove();
    final wydruk = web.document.createElement('section')..id = 'wydruk';
    wydruk.innerHTML = listaZakupowHtml(lista.tytul, lista.pozycje).toJS;
    web.document.body!.append(wydruk);
    void sprzataj(web.Event _) => wydruk.remove();
    web.window.addEventListener(
      'afterprint',
      sprzataj.toJS,
      web.AddEventListenerOptions(once: true),
    );
    web.window.print();
  }

  @override
  bool get ciemnyMotyw => _ciemny.matches;

  @override
  Stream<bool> get zmianyMotywu {
    late final StreamController<bool> kontroler;
    void zmiana(web.MediaQueryListEvent zdarzenie) =>
        kontroler.add(zdarzenie.matches);
    // Jedna funkcja JS na całe życie strumienia: każde .toJS tworzy nową,
    // a removeEventListener musi dostać tę samą, którą dostał add.
    final sluchacz = zmiana.toJS;
    kontroler = StreamController<bool>(
      onListen: () => _ciemny.addEventListener('change', sluchacz),
      onCancel: () => _ciemny.removeEventListener('change', sluchacz),
    );
    return kontroler.stream;
  }
}
