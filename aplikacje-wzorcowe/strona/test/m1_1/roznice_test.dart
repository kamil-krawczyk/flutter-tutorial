@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:strona/m1_1/roznice.dart';

void main() {
  test('maszyna wirtualna: 64-bitowe int, osobne double, pełny stos', () async {
    final wyniki = await zbadajRoznice();
    expect(wyniki['dwaDo53 + 1'], '9007199254740993');
    expect(wyniki['identical(1, 1.0)'], 'false');
    expect(wyniki['1.0.toString()'], '1.0');
    expect(wyniki['(1.0 as Object) is int'], 'false');
    expect(wyniki['~0'], '-1');
    expect(wyniki["bool.fromEnvironment('dart.library.html')"], 'false');
    expect(wyniki['Przepis(…).runtimeType'], 'Przepis');
    expect(
      wyniki['catch (_, stos)'],
      '#0      rzucBlad (package:strona/m1_1/roznice.dart:16:21)',
    );
    expect(wyniki['compute(_kwadrat, 7)'], '49');
    expect(wyniki['Isolate.run(…)'], '49');
  });
}
