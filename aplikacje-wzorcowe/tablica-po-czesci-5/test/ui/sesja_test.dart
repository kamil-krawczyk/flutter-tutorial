import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/ui/aplikacja.dart';
import 'package:tablica/ui/nawigacja/trasy.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';

Future<void> uruchom(WidgetTester tester, AtrapaSerwera serwer) async {
  tester.platformDispatcher.localesTestValue = [const Locale('pl')];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  await tester.pumpWidget(
    ProviderScope(
      retry: bezPonawiania,
      overrides: [polaczenieTestowe(serwer.obsluz), bazaTestowa()],
      child: const AplikacjaTablicy(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> zaloguj(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).at(0), 'ala@example.com');
  await tester.enterText(find.byType(TextField).at(1), AtrapaSerwera.haslo);
  await tester.tap(find.text('Zaloguj'));
  await tester.pumpAndSettle();
}

/// Router z kontenera, w którym działa aplikacja.
void idz(WidgetTester tester, String adres) =>
    ProviderScope.containerOf(tester.element(find.byType(AplikacjaTablicy)))
        .read(routerProvider)
        .go(adres);

void main() {
  testWidgets('sesja przetrwa ponowne uruchomienie', (tester) async {
    final serwer = AtrapaSerwera();
    await uruchom(tester, serwer);
    await zaloguj(tester);
    expect(
      find.text('Zalogowano jako \u2068ala@example.com\u2069'),
      findsOneWidget,
    );

    // Zamknięcie aplikacji: znika cały ProviderScope razem z pamięcią.
    await tester.pumpWidget(const SizedBox());
    await uruchom(tester, serwer);
    expect(
      find.text('Zalogowano jako \u2068ala@example.com\u2069'),
      findsOneWidget,
    );
    expect(serwer.zapytania.where((z) => z == 'POST /api/auth/login'), [
      'POST /api/auth/login',
    ]);
    await rozbierz(tester);
  });

  testWidgets('wygasły token: odświeżenie w tle, bez wylogowania', (
    tester,
  ) async {
    final serwer = AtrapaSerwera();
    await uruchom(tester, serwer);
    await zaloguj(tester);

    serwer.wygasToken();
    await tester.tap(find.byTooltip('Odśwież'));
    await tester.pumpAndSettle();
    expect(find.text('Dom'), findsOneWidget);
    expect(serwer.zapytania, contains('POST /api/auth/refresh'));
    await rozbierz(tester);
  });

  testWidgets('koniec sesji: logowanie z komunikatem i powrót na miejsce', (
    tester,
  ) async {
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    await uruchom(tester, serwer);
    await zaloguj(tester);
    await tester.tap(find.text('Dom'));
    await tester.pumpAndSettle();

    serwer.zakonczSesje(); // np. „wyloguj wszędzie” na innym urządzeniu
    await tester.tap(find.byTooltip('Synchronizuj'));
    await tester.pumpAndSettle();
    expect(find.text('Sesja wygasła. Zaloguj się ponownie.'), findsOneWidget);
    expect(find.text('Mleko'), findsNothing);

    await zaloguj(tester);
    expect(find.text('Mleko'), findsOneWidget); // z powrotem w projekcie Dom
    await rozbierz(tester);
  });

  testWidgets('wylogowanie to nie wygaśnięcie', (tester) async {
    await uruchom(tester, AtrapaSerwera());
    await zaloguj(tester);
    await tester.tap(find.byTooltip('Wyloguj'));
    await tester.pumpAndSettle();
    expect(find.text('Logowanie'), findsOneWidget);
    expect(find.text('Sesja wygasła. Zaloguj się ponownie.'), findsNothing);
    await rozbierz(tester);
  });

  testWidgets('nieznany adres i nieznany projekt', (tester) async {
    await uruchom(tester, AtrapaSerwera());
    await zaloguj(tester);

    idz(tester, '/projekty/abc');
    await tester.pumpAndSettle();
    expect(find.text('Nie ma takiej strony'), findsOneWidget);
    expect(
      find.text(
        'Adres \u2068/projekty/abc\u2069 nie prowadzi do żadnego ekranu.',
      ),
      findsOneWidget,
    );

    idz(tester, '/projekty/99');
    await tester.pumpAndSettle();
    expect(
      find.text('Nie ma takiego projektu albo nie masz do niego dostępu'),
      findsOneWidget,
    );

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Projekty'), findsOneWidget);
    await rozbierz(tester);
  });

  testWidgets('bez sesji każdy adres prowadzi do logowania', (tester) async {
    await uruchom(tester, AtrapaSerwera()..dodajZadanie('Mleko'));
    idz(tester, '/projekty/1');
    await tester.pumpAndSettle();
    expect(find.text('Logowanie'), findsOneWidget);

    await zaloguj(tester);
    expect(find.text('Mleko'), findsOneWidget);
    await rozbierz(tester);
  });
}
