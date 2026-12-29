import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/m1_1/lista_przepisow.dart';
import 'package:strona/wspolne/aplikacja.dart';

void main() {
  testWidgets('lista buduje tylko widoczne przepisy', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: ListaPrzepisow())),
    );
    expect(find.text('Recipes (2000)'), findsOneWidget);
    expect(find.text('Zupa z dyni #1'), findsOneWidget);
    expect(find.text('Ingredients: 3 · time: 10 min'), findsOneWidget);
    // 2000 przepisów, ale w drzewie tylko te, które mieszczą się na ekranie.
    expect(find.byType(ListTile).evaluate().length, lessThan(20));

    await tester.scrollUntilVisible(find.text('Tarta po góralsku #300'), 500);
    expect(find.text('Tarta po góralsku #300'), findsOneWidget);
  });
}
