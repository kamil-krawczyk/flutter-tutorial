@TestOn('browser')
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/m2_2/wideo.dart';
import 'package:strona/wspolne/aplikacja.dart';

void main() {
  testWidgets('osłona to drugi HtmlElementView, wyłączenie ją usuwa', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranFilmu())),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HtmlElementView), findsNWidgets(2));

    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(find.byType(HtmlElementView), findsOneWidget);

    await tester.tap(find.byTooltip('Add to favourites'));
    await tester.pump();
    expect(find.byIcon(Icons.favorite), findsOneWidget);
  });
}
