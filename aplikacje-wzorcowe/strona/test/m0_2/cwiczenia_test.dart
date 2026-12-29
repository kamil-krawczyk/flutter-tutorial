@TestOn('browser')
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/main.dart';
import 'package:strona/wspolne/aplikacja.dart';

void main() {
  testWidgets('w Chrome test widzi 800 × 600 i platformę android', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    final kontekst = tester.element(find.byType(EkranStartowy));
    expect(MediaQuery.sizeOf(kontekst), const Size(800, 600));
    expect(defaultTargetPlatform, TargetPlatform.android);
    expect(Theme.of(kontekst).platform, TargetPlatform.android);
  });
}
