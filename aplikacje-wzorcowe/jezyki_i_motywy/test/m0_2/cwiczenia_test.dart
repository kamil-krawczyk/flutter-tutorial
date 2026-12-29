import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/main.dart';
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('ciemny system: ciemny motyw', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
    );
    final motyw = Theme.of(tester.element(find.byType(EkranStartowy)));
    expect(motyw.brightness, Brightness.dark);
  });
}
