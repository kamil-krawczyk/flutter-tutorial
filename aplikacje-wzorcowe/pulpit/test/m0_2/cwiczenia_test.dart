import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/main.dart';
import 'package:pulpit/wspolne/aplikacja.dart';

void main() {
  testWidgets('ekran Retina: 1600 × 1200 pikseli to 800 × 600 punktów', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    final kontekst = tester.element(find.byType(EkranStartowy));
    expect(MediaQuery.sizeOf(kontekst), const Size(800, 600));
    expect(MediaQuery.devicePixelRatioOf(kontekst), 2);
  });
}
