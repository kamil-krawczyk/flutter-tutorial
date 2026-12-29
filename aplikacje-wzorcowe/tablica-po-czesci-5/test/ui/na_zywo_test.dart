import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/dane/repozytorium_zadan.dart';
import 'package:tablica/ui/aplikacja.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';

/// Aplikacja z kanałem na żywo atrapy, zalogowana, na ekranie Domu.
Future<void> otworzDom(WidgetTester tester, AtrapaSerwera serwer) async {
  tester.platformDispatcher.localesTestValue = [const Locale('pl')];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  await tester.pumpWidget(
    ProviderScope(
      retry: bezPonawiania,
      overrides: [
        polaczenieTestowe(serwer.obsluz, kanal: serwer.otworzKanal),
        bazaTestowa(),
      ],
      child: const AplikacjaTablicy(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).at(0), 'ala@example.com');
  await tester.enterText(find.byType(TextField).at(1), AtrapaSerwera.haslo);
  await tester.tap(find.text('Zaloguj'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Dom'));
  await tester.pumpAndSettle();
}

/// Czas na ponowne połączenie: pierwsza próba po 250–500 ms.
Future<void> poczekajNaPolaczenie(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

int ileSynchronizacji(AtrapaSerwera serwer) =>
    serwer.zapytania.where((z) => z == 'GET /api/projects/1/changes').length;

void main() {
  testWidgets('zmiany innych na liście bez klikania', (tester) async {
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    await otworzDom(tester, serwer);
    expect(find.byTooltip('Zmiany innych widać na bieżąco'), findsOneWidget);
    // Jedna synchronizacja przy otwarciu; połączenie jej nie powtarza.
    expect(ileSynchronizacji(serwer), 1);

    // Olek dodaje zadanie i odznacza Mleko na swoim urządzeniu.
    serwer
      ..dodajZadanie('Chleb')
      ..zmienZadanie(1, zrobione: true);
    await tester.pumpAndSettle();

    expect(find.text('Chleb'), findsOneWidget);
    expect(
      tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, 'Mleko'),
          )
          .value,
      isTrue,
    );

    serwer.usunZadanie(2);
    await tester.pumpAndSettle();

    expect(find.text('Chleb'), findsNothing);
    expect(ileSynchronizacji(serwer), 1); // wszystko przyszło kanałem
    await rozbierz(tester);
  });

  testWidgets('kanał wraca: zmiany bez sieci wysłane bez klikania', (
    tester,
  ) async {
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    await otworzDom(tester, serwer);

    serwer.bezSieci = true;
    await tester.tap(find.text('Mleko'));
    await tester.pumpAndSettle();
    expect(find.text('Czeka na wysłanie'), findsOneWidget);
    expect(
      find.byTooltip('Brak połączenia na żywo. Łączę ponownie…'),
      findsOneWidget,
    );

    serwer.bezSieci = false;
    // Kolejne próby co 0,5 s, 1 s, 2 s…: najpóźniej po 4 s jest połączenie.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.text('Czeka na wysłanie'), findsNothing);
    expect(serwer.zadania[1]!.done, isTrue);
    expect(find.byTooltip('Zmiany innych widać na bieżąco'), findsOneWidget);
    await rozbierz(tester);
  });

  testWidgets('resyncRequired: zaległości przez synchronizację', (
    tester,
  ) async {
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    await otworzDom(tester, serwer);

    serwer
      ..zerwijKanaly()
      ..wymagajResynchronizacji = true
      ..dodajZadanie('Chleb');
    await poczekajNaPolaczenie(tester);

    expect(find.text('Chleb'), findsOneWidget);
    expect(ileSynchronizacji(serwer), 2);
    await rozbierz(tester);
  });

  testWidgets('kanał odrzuca wersję: ekran aktualizacji', (tester) async {
    final serwer = AtrapaSerwera();
    await otworzDom(tester, serwer);

    serwer
      ..odrzucWersje = true
      ..zerwijKanaly();
    await poczekajNaPolaczenie(tester);

    expect(find.text('Potrzebna nowsza wersja'), findsOneWidget);
    await rozbierz(tester);
  });

  testWidgets('zasłonięty ekran: kopia aktualna, lista stoi, kanał zostaje', (
    tester,
  ) async {
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    await otworzDom(tester, serwer);
    // Podgląd bazy z pominięciem providerów: co jest w kopii.
    final kontener = ProviderScope.containerOf(
      tester.element(find.text('Mleko')),
    );
    final wKopii = <List<String>>[];
    final podglad = kontener
        .read(repozytoriumZadanProvider)
        .obserwuj(1)
        .listen(
          (kopia) => wKopii.add([for (final z in kopia.zadania) z.title]),
        );

    // Inny ekran zasłania listę, np. ustawienia.
    final nawigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    unawaited(
      nawigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Zasłona')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    serwer.dodajZadanie('Chleb');
    await tester.pumpAndSettle();

    expect(wKopii.last, ['Mleko', 'Chleb']); // zdarzenie zapisane w kopii
    // Lista jest w drzewie, ale poza sceną, i stoi w miejscu.
    expect(find.text('Mleko', skipOffstage: false), findsOneWidget);
    expect(find.text('Chleb', skipOffstage: false), findsNothing);

    nawigator.pop();
    await tester.pumpAndSettle();

    expect(find.text('Chleb'), findsOneWidget);
    expect(serwer.otwarteKanaly, 1); // to samo połączenie przez cały czas
    unawaited(podglad.cancel()); // dokończy się w rozbierz
    await rozbierz(tester);
  });
}
