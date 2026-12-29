import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:tablica/ui/aplikacja.dart';
import 'package:tablica/ui/nawigacja/trasy.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';

/// Aplikacja otwarta pod [adres], jak po wpisaniu go w pasek przeglądarki.
void otworzPod(WidgetTester tester, String adres) {
  tester.platformDispatcher.defaultRouteNameTestValue = adres;
  addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  tester.platformDispatcher.localesTestValue = [const Locale('pl')];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
}

void main() {
  late AtrapaSerwera serwer;
  late ProviderContainer kontener;

  setUp(() {
    serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    kontener = ProviderContainer.test(
      retry: bezPonawiania,
      overrides: [polaczenieTestowe(serwer.obsluz), bazaTestowa()],
    );
  });

  String adres() => kontener.read(routerProvider).state.uri.toString();

  testWidgets('zalogowany: od razu projekt spod adresu', (tester) async {
    // Stan przygotowany bez ekranu logowania: wprost przez notifier.
    await kontener
        .read(sesjaProvider.notifier)
        .zaloguj('ala@example.com', AtrapaSerwera.haslo);
    otworzPod(tester, '/projekty/1');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: kontener,
        child: const AplikacjaTablicy(),
      ),
    );
    await tester.pumpAndSettle();

    expect(adres(), '/projekty/1');
    expect(find.text('Mleko'), findsOneWidget);
    await rozbierz(tester);
  });

  testWidgets('bez sesji: logowanie z celem, po nim projekt', (tester) async {
    otworzPod(tester, '/projekty/1');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: kontener,
        child: const AplikacjaTablicy(),
      ),
    );
    await tester.pumpAndSettle();
    expect(adres(), '/logowanie?dalej=%2Fprojekty%2F1');

    await tester.enterText(find.byType(TextField).at(0), 'ala@example.com');
    await tester.enterText(find.byType(TextField).at(1), AtrapaSerwera.haslo);
    await tester.tap(find.text('Zaloguj'));
    await tester.pumpAndSettle();

    expect(adres(), '/projekty/1');
    expect(find.text('Mleko'), findsOneWidget);
    // Stan po interakcji: wprost z kontenera testu.
    expect(
      kontener.read(sesjaProvider).value,
      isA<Zalogowany>().having((s) => s.email, 'email', 'ala@example.com'),
    );
    await rozbierz(tester);
  });
}
