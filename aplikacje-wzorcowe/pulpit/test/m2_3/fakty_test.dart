// Wewnętrzne API Fluttera: tylko po to, żeby sprawdzić jego stan.
// ignore_for_file: implementation_imports, invalid_use_of_internal_member
import 'dart:ui' show Size;

import 'package:flutter/src/foundation/_features.dart';
import 'package:flutter/src/widgets/_window.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('API wielu okien jest we Flutterze 3.50 stable wyłączone', () {
    expect(isWindowingEnabled, isFalse);
    expect(
      () => WindowController(size: const Size(400, 300)),
      throwsA(
        isA<UnsupportedError>().having(
          (e) => e.message,
          'message',
          contains('Windowing APIs are not enabled.'),
        ),
      ),
    );
  });
}
