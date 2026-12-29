import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/ui/serwer/ekran_serwera.dart';

import '../pomocnicze.dart';

final info = {'apiVersion': 1, 'serverTime': '2026-12-14T12:00:00.000Z'};

void main() {
  testWidgets('serwer odpowiada: wersja API i adres', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      ProviderScope(
        retry: bezPonawiania,
        overrides: [polaczenieTestowe((_) async => odpowiedzJson(info))],
        child: ramaTestu(const EkranSerwera()),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('Połączono z serwerem'), findsOneWidget);
    expect(find.text('Wersja API: 1'), findsOneWidget);
    expect(
      find.text('Adres: \u2068http://localhost:8080\u2069'),
      findsOneWidget,
    );
  });

  testWidgets('serwer nie działa, a potem już tak', (tester) async {
    var dziala = false;
    var zapytania = 0;
    await tester.pumpWidget(
      ProviderScope(
        retry: bezPonawiania,
        overrides: [
          polaczenieTestowe((zapytanie) async {
            zapytania++;
            if (!dziala) {
              throw http.ClientException('Connection refused', zapytanie.url);
            }
            return odpowiedzJson(info);
          }),
        ],
        child: ramaTestu(const EkranSerwera()),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Could not connect to the server'), findsOneWidget);
    expect(zapytania, 3); // trzy próby TaskboardApi, żadnej Riverpoda

    dziala = true;
    await tester.tap(find.text('Check again'));
    await tester.pumpAndSettle();
    expect(find.text('Connected to the server'), findsOneWidget);
  });

  testWidgets('serwer odpowiada błędem: kod w komunikacie', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: bezPonawiania,
        overrides: [
          polaczenieTestowe(
            (_) async => odpowiedzProblem(426, 'Wymagana aktualizacja'),
          ),
        ],
        child: ramaTestu(const EkranSerwera()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('The server responded with error 426'), findsOneWidget);
  });

  testWidgets('bez bezPonawiania Riverpod ponawia na dokładkę', (tester) async {
    var zapytania = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          polaczenieTestowe((zapytanie) async {
            zapytania++;
            throw http.ClientException('Connection refused', zapytanie.url);
          }),
        ],
        child: ramaTestu(const EkranSerwera()),
      ),
    );

    await tester.pump(const Duration(seconds: 30));
    expect(find.text('Could not connect to the server'), findsNothing);
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('Could not connect to the server'), findsOneWidget);
    expect(zapytania, 33); // 11 prób Riverpoda, każda to 3 próby API
  });
}
