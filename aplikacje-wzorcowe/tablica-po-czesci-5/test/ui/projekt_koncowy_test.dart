import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/dane/baza.dart';
import 'package:tablica/domena/model.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:tablica/ui/aplikacja.dart';
import 'package:tablica/ui/nawigacja/trasy.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';

/// Okno o szerokości [szerokosc], po polsku, aplikacja pod [adres].
void przygotujOkno(WidgetTester tester, double szerokosc, String adres) {
  tester.view
    ..physicalSize = Size(szerokosc, 800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher
    ..localesTestValue = [const Locale('pl')]
    ..defaultRouteNameTestValue = adres;
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
}

void main() {
  late AtrapaSerwera serwer;
  late ProviderContainer kontener;

  Future<void> uruchom(WidgetTester tester, {ProjectRole? rola}) async {
    serwer = AtrapaSerwera(rola: rola ?? ProjectRole.owner)
      ..dodajZadanie('Mleko')
      ..dodajZadanie('Chleb');
    kontener = ProviderContainer.test(
      retry: bezPonawiania,
      overrides: [polaczenieTestowe(serwer.obsluz), bazaTestowa()],
    );
    await kontener
        .read(sesjaProvider.notifier)
        .zaloguj('ala@example.com', AtrapaSerwera.haslo);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: kontener,
        child: const AplikacjaTablicy(),
      ),
    );
    await tester.pumpAndSettle();
  }

  String adres() => kontener.read(routerProvider).state.uri.toString();

  testWidgets('szeroko: szczegóły obok listy, tytuł i termin na serwer', (
    tester,
  ) async {
    przygotujOkno(tester, 1280, '/projekty/1');
    await uruchom(tester);
    expect(find.text('Wybierz zadanie z listy'), findsOneWidget);

    await tester.tap(find.byTooltip('Szczegóły').first);
    await tester.pumpAndSettle();
    expect(adres(), '/projekty/1?zadanie=1');
    expect(find.text('Chleb'), findsOneWidget); // lista nadal widoczna
    expect(find.text('Bez terminu'), findsOneWidget);

    await tester.tap(find.byTooltip('Zmień tytuł'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Mleko 2%');
    await tester.tap(find.text('Zapisz'));
    await tester.pumpAndSettle();
    expect(serwer.zadania[1]!.title, 'Mleko 2%');
    expect(find.text('Mleko 2%'), findsNWidgets(2)); // lista i szczegóły

    // Kalendarz po polsku; dzień 21 bieżącego miesiąca.
    await tester.tap(find.byTooltip('Ustaw termin'));
    await tester.pumpAndSettle();
    expect(find.text('Wybierz datę'), findsOneWidget);
    await tester.tap(find.text('21'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    final teraz = DateTime.now();
    expect(serwer.zadania[1]!.due, DateTime.utc(teraz.year, teraz.month, 21));
    expect(find.textContaining('Termin: '), findsOneWidget);
    await rozbierz(tester);
  });

  testWidgets('wąsko: zadanie zamiast listy, strzałka wraca do listy', (
    tester,
  ) async {
    przygotujOkno(tester, 500, '/projekty/1?zadanie=1');
    await uruchom(tester);
    expect(find.text('Mleko'), findsOneWidget);
    expect(find.text('Chleb'), findsNothing);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(adres(), '/projekty/1');
    expect(find.text('Chleb'), findsOneWidget);
    await rozbierz(tester);
  });

  testWidgets('przeglądający: szczegóły bez edycji, członkowie bez '
      'formularza', (tester) async {
    przygotujOkno(tester, 1280, '/projekty/1?zadanie=1');
    await uruchom(tester, rola: ProjectRole.viewer);
    expect(find.byTooltip('Zmień tytuł'), findsNothing);
    expect(find.byTooltip('Ustaw termin'), findsNothing);

    await tester.tap(find.byTooltip('Członkowie'));
    await tester.pumpAndSettle();
    expect(adres(), '/projekty/1/czlonkowie');
    expect(find.text('\u2068ala@example.com\u2069 (ty)'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.byTooltip('Usuń z projektu'), findsNothing);
    await rozbierz(tester);
  });

  testWidgets('właściciel: dodaje i usuwa członka, błędy z serwera', (
    tester,
  ) async {
    przygotujOkno(tester, 1280, '/projekty/1/czlonkowie');
    await uruchom(tester);
    // Własny wiersz bez przycisku usuwania.
    expect(find.byTooltip('Usuń z projektu'), findsNothing);

    await tester.enterText(find.byType(TextField), 'nikt@example.com');
    await tester.tap(find.text('Dodaj'));
    await tester.pumpAndSettle();
    expect(find.text('Nie ma konta z takim adresem'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'olek@example.com');
    await tester.tap(find.text('tylko odczyt'));
    await tester.tap(find.text('Dodaj'));
    await tester.pumpAndSettle();
    expect(serwer.czlonkowie['olek@example.com'], ProjectRole.viewer);
    expect(find.text('olek@example.com'), findsOneWidget);

    // Ala odbiera sobie rolę właściciela: serwer odpowiada 409.
    await tester.enterText(find.byType(TextField), 'ala@example.com');
    await tester.tap(find.text('edytor'));
    await tester.tap(find.text('Dodaj'));
    await tester.pumpAndSettle();
    expect(
      find.text('Projekt musi mieć co najmniej jednego właściciela'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Usuń z projektu'));
    await tester.pumpAndSettle();
    expect(find.text('olek@example.com'), findsNothing);
    await rozbierz(tester);
  });

  testWidgets('wylogowanie z niewysłaną zmianą: pytanie, potem kopia '
      'znika', (tester) async {
    przygotujOkno(tester, 1280, '/projekty/1');
    await uruchom(tester);
    serwer.bezSieci = true;
    await tester.enterText(find.byType(TextField), 'Jajka');
    await tester.tap(find.text('Dodaj'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Wyloguj'));
    await tester.pumpAndSettle();
    expect(
      find.text('1 zmiana nie dotarła na serwer. Po wylogowaniu przepadnie.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Anuluj'));
    await tester.pumpAndSettle();
    expect(adres(), '/projekty');

    await tester.tap(find.byTooltip('Wyloguj'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Wyloguj'));
    await tester.pumpAndSettle();
    expect(adres(), startsWith('/logowanie'));
    final kopia = await kontener
        .read(bazaProvider)
        .wczytaj(1, 'ala@example.com');
    expect(kopia.tasks, isEmpty);
    expect(kopia.pending, isEmpty);
    await rozbierz(tester);
  });
}
