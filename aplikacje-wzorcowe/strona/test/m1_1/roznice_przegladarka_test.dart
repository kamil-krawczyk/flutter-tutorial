@TestOn('browser')
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strona/m1_1/roznice.dart';

void main() {
  test('JavaScript: liczby to double, int ma 53 bity', () async {
    final wyniki = await zbadajRoznice();
    expect(wyniki['dwaDo53 + 1'], '9007199254740992');
    expect(wyniki['identical(1, 1.0)'], 'true');
    expect(wyniki['1.0.toString()'], '1');
    expect(wyniki['(1.0 as Object) is int'], 'true');
    expect(wyniki['~0'], '4294967295');
    expect(wyniki["bool.fromEnvironment('dart.library.html')"], 'true');
  }, skip: kIsWasm);

  test('WebAssembly: liczby jak w maszynie wirtualnej', () async {
    final wyniki = await zbadajRoznice();
    expect(wyniki['dwaDo53 + 1'], '9007199254740993');
    expect(wyniki['identical(1, 1.0)'], 'false');
    expect(wyniki['1.0.toString()'], '1.0');
    expect(wyniki['(1.0 as Object) is int'], 'false');
    expect(wyniki['~0'], '-1');
    expect(wyniki["bool.fromEnvironment('dart.library.html')"], 'false');
  }, skip: !kIsWasm);

  test('w przeglądarce compute działa, a Isolate.run rzuca', () async {
    final wyniki = await zbadajRoznice();
    expect(wyniki['compute(_kwadrat, 7)'], '49');
    expect(
      wyniki['Isolate.run(…)'],
      startsWith('UnsupportedError: Unsupported operation:'),
    );
    expect(wyniki['catch (_, stos)'], contains('rzucBlad'));
  });
}
