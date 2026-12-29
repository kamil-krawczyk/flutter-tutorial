@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:strona/m2_1/cwiczenie_siec.dart';
import 'package:web/web.dart' as web;

void main() {
  test('stan sieci: wartość od razu, potem zdarzenia', () async {
    final stany = <bool>[];
    final subskrypcja = stanSieci().listen(stany.add);
    web.window.dispatchEvent(web.Event('offline'));
    web.window.dispatchEvent(web.Event('online'));
    await Future<void>.delayed(Duration.zero);
    expect(stany, [true, false, true]);

    // Po anulowaniu słuchacze są zdjęte: kolejne zdarzenie nic nie dodaje.
    await subskrypcja.cancel();
    web.window.dispatchEvent(web.Event('offline'));
    await Future<void>.delayed(Duration.zero);
    expect(stany, [true, false, true]);
  });
}
