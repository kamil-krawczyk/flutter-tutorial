import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strona/m1_1/cwiczenie_ilosc.dart';

/// Program z dart2js albo dartdevc: liczby to double JavaScriptu.
const javaScript = kIsWeb && !kIsWasm;

void main() {
  test('ćwiczenie 1: 10 / 2, 0.1 + 0.2 i 2.0 == 2', () {
    expect('${10 / 2}', javaScript ? '5' : '5.0');
    expect('${0.1 + 0.2}', '0.30000000000000004');
    expect(2.0 == 2, isTrue);
  });

  test('ćwiczenie 3: formatujIlosc wszędzie tak samo', () {
    expect(formatujIlosc(2.0), '2');
    expect(formatujIlosc(2), '2');
    expect(formatujIlosc(2.5), '2.5');
    expect(formatujIlosc(0.25), '0.25');
    // Naiwna wersja zależy od kompilatora.
    expect('${2.0}', javaScript ? '2' : '2.0');
  });
}
