@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:flutter_test/flutter_test.dart';
import 'package:strona/m2_2/cwiczenie_ramka.dart';
import 'package:web/web.dart' as web;

void main() {
  test(
    'ramka: tekst z creationParams trafia do srcdoc, znaki są zamienione',
    () {
      final element = ramka(1, params: 'sól < pieprz & zioła');
      expect(element.isA<web.HTMLIFrameElement>(), isTrue);
      final srcdoc =
          ((element as web.HTMLIFrameElement).srcdoc as JSString).toDart;
      expect(srcdoc, contains('sól &lt; pieprz &amp; zioła'));
    },
  );
}
