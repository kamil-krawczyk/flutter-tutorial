import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/domena/model.dart';
import 'package:tablica/domena/repozytoria.dart';
import 'package:tablica/ui/aplikacja.dart';
import 'package:tablica/ui/komunikaty.dart';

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

Future<void> otworzDom(WidgetTester tester) async {
  await zaloguj(tester);
  await tester.tap(find.text('Dom'));
  await tester.pumpAndSettle();
}

/// TaskboardApi czeka między próbami (200 ms, 400 ms): przesuń zegar testu.
Future<void> przeczekajPonowienia(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pumpAndSettle();
}

int ile(AtrapaSerwera serwer, String tytul) =>
    serwer.zadania.values.where((z) => z.title == tytul).length;

void main() {
  testWidgets('zgubione odpowiedzi: druga synchronizacja nie dubluje '
      'zadania', (tester) async {
    final serwer = AtrapaSerwera();
    await uruchom(tester, serwer);
    await otworzDom(tester);

    // Wszystkie trzy próby TaskboardApi dochodzą, ale odpowiedzi giną.
    serwer.gubOdpowiedzi = 3;
    await tester.enterText(find.byType(TextField), 'Jajka');
    await tester.tap(find.text('Dodaj'));
    await przeczekajPonowienia(tester);
    expect(find.text('Nie udało się połączyć z serwerem'), findsOneWidget);
    expect(find.text('Czeka na wysłanie'), findsOneWidget);
    expect(ile(serwer, 'Jajka'), 1); // trzy próby, jedno zadanie

    // Klucz jest w kolejce razem ze zmianą: ta sama operacja dla serwera.
    await tester.tap(find.text('Synchronizuj'));
    await przeczekajPonowienia(tester);
    expect(find.text('Czeka na wysłanie'), findsNothing);
    expect(ile(serwer, 'Jajka'), 1);
    expect(
      serwer.zapytania.where((z) => z == 'POST /api/projects/1/tasks'),
      hasLength(4),
    );
    await rozbierz(tester);
  });

  testWidgets('422: komunikat przy polu, zmiana tytułu go usuwa', (
    tester,
  ) async {
    await uruchom(tester, AtrapaSerwera());
    await otworzDom(tester);

    await tester.enterText(find.byType(TextField), 'x' * 201);
    await tester.tap(find.text('Dodaj'));
    await tester.pumpAndSettle();
    expect(find.text('Tytuł musi mieć od 1 do 200 znaków'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    await tester.enterText(find.byType(TextField), 'Jajka');
    await tester.pump();
    expect(find.text('Tytuł musi mieć od 1 do 200 znaków'), findsNothing);
    await rozbierz(tester);
  });

  testWidgets('426: ekran aktualizacji, z którego nie da się wyjść', (
    tester,
  ) async {
    final serwer = AtrapaSerwera();
    await uruchom(tester, serwer);
    await otworzDom(tester);

    serwer.odrzucWersje = true;
    await tester.tap(find.byTooltip('Synchronizuj'));
    await tester.pumpAndSettle();
    expect(find.text('Potrzebna nowsza wersja'), findsOneWidget);
    expect(find.text('Twoja wersja: 0.1.0'), findsOneWidget);
    expect(find.text('Wymagana co najmniej: 0.2.0'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
    await rozbierz(tester);
  });

  testWidgets('429 przy logowaniu', (tester) async {
    await uruchom(tester, AtrapaSerwera()..ograniczLogowanie = true);
    await zaloguj(tester);
    expect(
      find.text('Za dużo prób. Odczekaj chwilę i spróbuj ponownie.'),
      findsOneWidget,
    );
    await rozbierz(tester);
  });

  testWidgets('opisBledu: zdania z ARB, nie z serwera', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    ApiException blad(int status, [String typ = 'about:blank']) => ApiException(
      Problem(type: typ, title: 'tekst serwera', status: status),
    );
    final bledy = [
      blad(403),
      blad(404),
      blad(426, 'upgrade-required'),
      blad(429),
      blad(503),
      blad(418),
      const NiepoprawneDane({'title'}),
    ];
    await tester.pumpWidget(
      ramaTestu(
        Builder(
          builder: (context) => Scaffold(
            body: ListView(
              children: [for (final b in bledy) Text(opisBledu(context, b))],
            ),
          ),
        ),
      ),
    );
    expect(
      [for (final t in tester.widgetList<Text>(find.byType(Text))) t.data],
      [
        'Nie masz uprawnień do tej operacji',
        'Tego już nie ma na serwerze',
        'Ta wersja aplikacji nie jest już obsługiwana',
        'Za dużo prób. Odczekaj chwilę i spróbuj ponownie.',
        'Serwer ma kłopoty. Spróbuj ponownie później.',
        'Serwer odpowiedział błędem 418',
        'Serwer odrzucił wpisane dane',
      ],
    );
    await rozbierz(tester);
  });
}
