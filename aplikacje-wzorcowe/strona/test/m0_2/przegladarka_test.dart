@TestOn('browser')
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strona/main.dart';
import 'package:strona/wspolne/aplikacja.dart';

void main() {
  testWidgets('w Chrome kod działa jako JavaScript z dartdevc', (tester) async {
    expect(kIsWeb, isTrue);
    expect(kIsWasm, isFalse);
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    expect(find.text('Recipes'), findsOneWidget);
    expect(
      find.text(
        'The code runs as JavaScript from the dartdevc development compiler.',
      ),
      findsOneWidget,
    );
  });
}
