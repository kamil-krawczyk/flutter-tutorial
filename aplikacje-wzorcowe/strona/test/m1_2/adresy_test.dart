import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/m1_2/adresy.dart';
import 'package:strona/m1_2/router.dart';

/// Uruchamia aplikację pod adresem [poczatek] i zwraca listę tytułów,
/// które aplikacja wysłała do platformy (na webie: document.title).
Future<List<String>> uruchom(WidgetTester tester, String poczatek) async {
  final tytuly = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (wywolanie) async {
      if (wywolanie.method ==
          'SystemChrome.setApplicationSwitcherDescription') {
        tytuly.add((wywolanie.arguments as Map)['label'] as String);
      }
      return null;
    },
  );
  await tester.pumpWidget(
    ProviderScope(
      child: AplikacjaAdresow(router: utworzRouter(poczatek: poczatek)),
    ),
  );
  await tester.pumpAndSettle();
  return tytuly;
}

/// Link poza przeglądarką przekazuje adres routerowi komunikatem
/// flutter/navigation, który dochodzi asynchronicznie, poza czasem testu.
Future<void> kliknijLink(WidgetTester tester, String tekst) async {
  await tester.tap(find.text(tekst));
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lista, przepis i powrót: tytuł karty za każdym razem', (
    tester,
  ) async {
    final tytuly = await uruchom(tester, '/');
    expect(tytuly, ['Recipes', 'All recipes – Recipes']);

    await kliknijLink(tester, 'Zupa dyniowa');
    expect(
      find.textContaining('• 1 kg dyni\n', findRichText: true),
      findsOneWidget,
    );
    expect(tytuly.last, 'Zupa dyniowa – Recipes');

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Placki z cukinii'), findsOneWidget);
    expect(tytuly.last, 'All recipes – Recipes');
  });

  testWidgets('wejście wprost na adres przepisu buduje pod nim listę', (
    tester,
  ) async {
    final tytuly = await uruchom(tester, '/przepis/placki-z-cukinii');
    expect(
      find.textContaining('• 2 cukinie\n', findRichText: true),
      findsOneWidget,
    );
    expect(tytuly.last, 'Placki z cukinii – Recipes');

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(tytuly.last, 'All recipes – Recipes');
  });

  testWidgets('nieznany przepis i nieznany adres', (tester) async {
    var tytuly = await uruchom(tester, '/przepis/pizza');
    expect(
      find.text('The address /przepis/pizza does not lead to any recipe.'),
      findsOneWidget,
    );
    expect(tytuly.last, 'Page not found – Recipes');

    tytuly = await uruchom(tester, '/kontakt');
    expect(
      find.text('The address /kontakt does not lead to any recipe.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Back to the list'));
    await tester.pumpAndSettle();
    expect(tytuly.last, 'All recipes – Recipes');
  });
}
