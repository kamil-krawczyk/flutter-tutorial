@TestOn('browser')
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strona/m2_1/wyjatki.dart';

void main() {
  test('Error z własną nazwą i DOMException: obiekty JS', () async {
    final wyniki = await zbadajWyjatki();
    expect(
      wyniki['Error z name'],
      'isA<BladJs>: true, toString: PustaLista: lista zakupów jest pusta',
    );
    expect(
      wyniki['DOMException (Promise)'],
      'isA<BladJs>: true, toString: NotAllowedError: brak zgody',
    );
  });

  test('dartdevc: obiekt JS, ale toString jak błąd Darta', () async {
    final wyniki = await zbadajWyjatki();
    expect(
      wyniki['RangeError'],
      'isA<BladJs>: true, toString: Invalid argument: za mało porcji',
    );
    expect(
      wyniki['TypeError (brak funkcji)'],
      startsWith('isA<BladJs>: true, toString: NoSuchMethodError:'),
    );
  }, skip: kIsWasm);

  test('dart2wasm: obiekt JS i jego własny opis', () async {
    final wyniki = await zbadajWyjatki();
    expect(
      wyniki['RangeError'],
      'isA<BladJs>: true, toString: RangeError: za mało porcji',
    );
    expect(
      wyniki['TypeError (brak funkcji)'],
      'isA<BladJs>: true, toString: TypeError: '
      'globalThis.brakTakiejFunkcji is not a function',
    );
  }, skip: !kIsWasm);
}
