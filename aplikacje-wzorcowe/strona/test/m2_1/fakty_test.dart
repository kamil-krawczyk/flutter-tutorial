@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strona/m2_1/przegladarka_web.dart';
import 'package:web/web.dart' as web;

@JS()
external JSAny? zwrocNull();

@JS()
external JSAny? zwrocUndefined();

@JS()
external JSPromise<JSAny?> odrzucObietnice();

void main() {
  setUpAll(() {
    // Strona testu nie wczytuje plików z web/, więc funkcje JS wstawiamy
    // sami: skrypt w <script> wykonuje się od razu po dodaniu do strony.
    web.document.head!.append(
      web.HTMLScriptElement()
        ..text = '''
          function zwrocNull() { return null; }
          function zwrocUndefined() { return undefined; }
          function odrzucObietnice() {
            return Promise.reject(new DOMException('nie wolno', 'NotAllowedError'));
          }
        ''',
    );
  });

  test('konwersje: toJS, toDart, jsify, dartify', () {
    expect('zupa'.toJS.toDart, 'zupa');
    expect(40.toJS.toDartInt, 40);
    final tablica = ['dynia'.toJS, 'cebula'.toJS].toJS;
    expect(tablica.length, 2);
    expect(tablica.toDart.map((s) => s.toDart), ['dynia', 'cebula']);
    final obiekt = {'nazwa': 'zupa', 'minuty': 40}.jsify();
    expect(obiekt.dartify(), {'nazwa': 'zupa', 'minuty': 40});
  });

  test('isA sprawdza typ JavaScriptu', () {
    expect('zupa'.toJS.isA<JSString>(), isTrue);
    expect(40.toJS.isA<JSString>(), isFalse);
    expect(
      web.document.createElement('p').isA<web.HTMLParagraphElement>(),
      isTrue,
    );
    expect(web.DOMException('x', 'AbortError').isA<BladJs>(), isTrue);
  });

  test('null i undefined z JavaScriptu to w Darcie null', () {
    expect(zwrocNull(), isNull);
    expect(zwrocUndefined(), isNull);
  });

  test('isUndefined działa tylko w JavaScripcie', () {
    expect(zwrocUndefined().isUndefined, isTrue);
    expect(zwrocNull().isUndefined, isFalse);
  }, skip: kIsWasm);

  test('isUndefined w WebAssembly rzuca', () {
    expect(
      () => zwrocUndefined().isUndefined,
      throwsA(
        isA<UnimplementedError>().having(
          (e) => e.message,
          'message',
          startsWith("JS 'null' and 'undefined' are internalized as Dart null"),
        ),
      ),
    );
  }, skip: !kIsWasm);

  test('odrzucona obietnica: błąd w Future', () async {
    try {
      await odrzucObietnice().toDart;
      fail('powinien być wyjątek');
    } catch (blad) {
      final wyjatek = blad as web.DOMException;
      expect((wyjatek.name, wyjatek.message), ('NotAllowedError', 'nie wolno'));
    }
  });

  test('każde toJS to nowa funkcja JavaScriptu', () {
    final cel = web.EventTarget();
    var wywolania = 0;
    void sluchacz(web.Event _) => wywolania++;
    cel.addEventListener('zmiana', sluchacz.toJS);
    // Inna funkcja JS niż ta dodana wyżej, więc nic nie usuwa.
    cel.removeEventListener('zmiana', sluchacz.toJS);
    cel.dispatchEvent(web.Event('zmiana'));
    expect(wywolania, 1);
  });
}
