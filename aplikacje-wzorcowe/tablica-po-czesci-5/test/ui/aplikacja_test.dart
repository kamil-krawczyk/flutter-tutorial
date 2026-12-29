import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/domena/model.dart';
import 'package:tablica/ui/aplikacja.dart';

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
  // Najpierw ekran startu: sesja wczytuje się z magazynu.
  await tester.pumpAndSettle();
}

Future<void> zaloguj(WidgetTester tester, String haslo) async {
  await tester.enterText(find.byType(TextField).at(0), 'ala@example.com');
  await tester.enterText(find.byType(TextField).at(1), haslo);
  await tester.tap(find.text('Zaloguj'));
  await tester.pumpAndSettle();
}

Future<void> otworzDom(WidgetTester tester) async {
  await zaloguj(tester, AtrapaSerwera.haslo);
  await tester.tap(find.text('Dom'));
  await tester.pumpAndSettle();
}

bool zrobione(WidgetTester tester, String tytul) => tester
    .widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, tytul))
    .value!;

void main() {
  testWidgets('złe hasło, dobre hasło, projekty, wylogowanie', (tester) async {
    await uruchom(tester, AtrapaSerwera());

    await zaloguj(tester, 'złe hasło 123');
    expect(find.text('Zły e-mail lub hasło'), findsOneWidget);

    await zaloguj(tester, AtrapaSerwera.haslo);
    expect(
      find.text('Zalogowano jako \u2068ala@example.com\u2069'),
      findsOneWidget,
    );
    expect(find.text('Dom'), findsOneWidget);
    expect(find.text('właściciel'), findsOneWidget);

    await tester.tap(find.byTooltip('Wyloguj'));
    await tester.pumpAndSettle();
    expect(find.text('Logowanie'), findsOneWidget);
    await rozbierz(tester);
  });

  testWidgets('dodawanie, przełączanie i usuwanie', (tester) async {
    final serwer = AtrapaSerwera()
      ..dodajZadanie('Mleko')
      ..dodajZadanie('Chleb', zrobione: true)
      ..dodajZadanie('Masło');
    await uruchom(tester, serwer);
    await otworzDom(tester);

    // Kopia ma cały projekt: bez stron.
    expect(find.text('Masło'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Jajka');
    await tester.tap(find.text('Dodaj'));
    await tester.pumpAndSettle();
    expect(find.text('Jajka'), findsOneWidget);
    expect(serwer.zadania[4]!.title, 'Jajka');

    await tester.tap(find.text('Mleko'));
    await tester.pumpAndSettle();
    expect(zrobione(tester, 'Mleko'), isTrue);
    expect(serwer.zadania[1]!.version, 2);

    await tester.tap(find.byTooltip('Usuń').first);
    await tester.pumpAndSettle();
    expect(find.text('Mleko'), findsNothing);
    expect(serwer.zadania.containsKey(1), isFalse);
    expect(find.text('Czeka na wysłanie'), findsNothing);
    await rozbierz(tester);
  });

  testWidgets('bez sieci: zmiany w kopii, wysłane po powrocie', (tester) async {
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    await uruchom(tester, serwer);
    await otworzDom(tester);

    serwer.bezSieci = true;
    await tester.enterText(find.byType(TextField), 'Jajka');
    await tester.tap(find.text('Dodaj'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mleko'));
    await tester.pumpAndSettle();

    expect(find.text('Czeka na wysłanie'), findsNWidgets(2));
    expect(find.text('Nie udało się połączyć z serwerem'), findsOneWidget);
    expect(find.text('2 zmiany czekają na wysłanie'), findsOneWidget);
    expect(serwer.zadania, hasLength(1));

    serwer.bezSieci = false;
    await tester.tap(find.text('Synchronizuj'));
    await tester.pumpAndSettle();

    expect(find.text('Czeka na wysłanie'), findsNothing);
    expect(find.text('Nie udało się połączyć z serwerem'), findsNothing);
    expect(serwer.zadania[2]!.title, 'Jajka');
    expect(serwer.zadania[1]!.done, isTrue);
    await rozbierz(tester);
  });

  testWidgets('konflikt: zostaje zmiana Ali, a ona o tym wie', (tester) async {
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    await uruchom(tester, serwer);
    await otworzDom(tester);

    // Ala bez sieci odznacza Mleko i zaraz się rozmyśla.
    serwer.bezSieci = true;
    await tester.tap(find.text('Mleko'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mleko'));
    await tester.pumpAndSettle();
    // W tym czasie Olek odznacza je na swoim urządzeniu.
    serwer.zmienZadanie(1, zrobione: true);

    serwer.bezSieci = false;
    await tester.tap(find.text('Synchronizuj'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Ktoś zmienił te same zadania albo serwer odrzucił zmianę. '
        'Sprawdź listę.',
      ),
      findsOneWidget,
    );
    expect(serwer.zadania[1]!.done, isFalse); // zmiana Ali wygrała
    expect(serwer.zapytania, contains('GET /api/tasks/1')); // po 409
    await rozbierz(tester);
  });

  testWidgets('tylko do odczytu: bez pola, bez usuwania', (tester) async {
    final serwer = AtrapaSerwera(rola: ProjectRole.viewer)
      ..dodajZadanie('Mleko');
    await uruchom(tester, serwer);
    await zaloguj(tester, AtrapaSerwera.haslo);
    expect(find.text('tylko odczyt'), findsOneWidget);

    await tester.tap(find.text('Dom'));
    await tester.pumpAndSettle();
    expect(find.text('Mleko'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.byTooltip('Usuń'), findsNothing);

    await tester.tap(find.text('Mleko'));
    await tester.pumpAndSettle();
    expect(serwer.zapytania.where((z) => z.startsWith('PATCH')), isEmpty);
    await rozbierz(tester);
  });

  testWidgets('po angielsku', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: bezPonawiania,
        overrides: [polaczenieTestowe(AtrapaSerwera().obsluz)],
        child: const AplikacjaTablicy(),
      ),
    );
    // Najpierw ekran startu: sesja wczytuje się z magazynu.
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'ala@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'złe hasło 123');
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Wrong email or password'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(1), AtrapaSerwera.haslo);
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();
    expect(
      find.text('Logged in as \u2068ala@example.com\u2069'),
      findsOneWidget,
    );
    expect(find.text('owner'), findsOneWidget);
    await rozbierz(tester);
  });
}
