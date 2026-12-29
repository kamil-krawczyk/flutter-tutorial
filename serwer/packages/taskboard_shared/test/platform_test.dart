// Plik: packages/taskboard_shared/test/platform_test.dart
import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

/// Biblioteki, których nie ma na wszystkich platformach (VM, web, Flutter).
final _forbidden = RegExp(
  r'''^\s*(?:import|export)\s+['"](dart:io|dart:ffi|dart:isolate|dart:mirrors|dart:html|dart:js_interop|package:flutter/)''',
  multiLine: true,
);

void main() {
  test('lib/ nie importuje bibliotek zależnych od platformy', () async {
    // Katalog lib/ tego pakietu — niezależnie od bieżącego katalogu.
    final libUri = await Isolate.resolvePackageUri(
      Uri.parse('package:taskboard_shared/'),
    );
    final offenders = [
      for (final file in Directory.fromUri(libUri!).listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            _forbidden.hasMatch(file.readAsStringSync()))
          file.uri.pathSegments.last,
    ];
    expect(offenders, isEmpty);
  });
}
