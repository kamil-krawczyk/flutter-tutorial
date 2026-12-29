import 'dart:js_interop';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../wspolne/aplikacja.dart';
import 'przegladarka_web.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranWyjatkow())),
  );
}

@JS()
external void rzucError();

@JS()
external void rzucRangeError();

@JS()
external void brakTakiejFunkcji();

@JS()
external JSPromise<JSAny?> odrzucDomException();

/// Funkcje JS, które rzucają różne wyjątki. Wstawiamy je do strony sami,
/// żeby przykład nie zależał od web/index.html.
void wstawSkrypt() {
  web.document.head!.append(
    web.HTMLScriptElement()
      ..text = '''
        function rzucError() {
          const blad = new Error('lista zakupów jest pusta');
          blad.name = 'PustaLista';
          throw blad;
        }
        function rzucRangeError() { throw new RangeError('za mało porcji'); }
        function odrzucDomException() {
          return Promise.reject(new DOMException('brak zgody', 'NotAllowedError'));
        }
      ''',
  );
}

/// Co Dart widzi po złapaniu wyjątku z JavaScriptu.
String opisz(Object blad) =>
    'isA<BladJs>: ${blad.isA<BladJs>()}, toString: $blad';

/// Łapie po kolei cztery wyjątki JS i opisuje każdy.
Future<Map<String, String>> zbadajWyjatki() async {
  wstawSkrypt();
  final wyniki = <String, String>{};
  for (final (nazwa, akcja) in [
    ('Error z name', () => rzucError()),
    ('RangeError', () => rzucRangeError()),
    ('TypeError (brak funkcji)', () => brakTakiejFunkcji()),
  ]) {
    try {
      akcja();
    } catch (blad) {
      wyniki[nazwa] = opisz(blad);
    }
  }
  try {
    await odrzucDomException().toDart;
  } catch (blad) {
    wyniki['DOMException (Promise)'] = opisz(blad);
  }
  return wyniki;
}

/// Wyniki liczone raz, przy pierwszym użyciu (zmienna globalna jest leniwa).
final wyniki = zbadajWyjatki().then((w) {
  // Kopia w konsoli przeglądarki, łatwa do porównania między kompilatorami.
  w.forEach((nazwa, opis) => web.console.log('$nazwa → $opis'.toJS));
  return w;
});

class EkranWyjatkow extends StatelessWidget {
  const EkranWyjatkow({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder(
        future: wyniki,
        builder: (context, stan) => ListView(
          children: [
            for (final MapEntry(:key, :value) in (stan.data ?? {}).entries)
              ListTile(title: Text(key), subtitle: Text(value)),
          ],
        ),
      ),
    );
  }
}
