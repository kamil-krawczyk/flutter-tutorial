import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/dane/repozytoria_api.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:tablica/ui/projekty/ekran_projektow.dart';
import 'package:tablica/ui/projekty/projekty.dart';

import '../atrapy.dart';
import '../pomocnicze.dart';

void main() {
  testWidgets('ładowanie, błąd, ponowienie, dane', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final repozytorium = RepozytoriumProjektowTestowe([
      nowyProjekt(1, 'Dom'),
    ], wstrzymaj: true)..blad = http.ClientException('brak sieci');
    await tester.pumpWidget(
      ProviderScope(
        retry: bezPonawiania,
        overrides: [
          repozytoriumProjektowProvider.overrideWithValue(repozytorium),
          sesjaProvider.overrideWith(
            () => SesjaTestowa(const Zalogowany('ala@example.com')),
          ),
        ],
        child: ramaTestu(const EkranProjektow()),
      ),
    );
    await tester.pump(); // sesja z build: jedna klatka później
    expect(
      find.text('Zalogowano jako \u2068ala@example.com\u2069'),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    repozytorium.odpowiedz();
    await tester.pump();
    expect(find.text('Nie udało się pobrać projektów'), findsOneWidget);
    expect(find.text('Nie udało się połączyć z serwerem'), findsOneWidget);

    repozytorium.blad = null;
    final pobrania = repozytorium.pobrania;
    await tester.tap(find.text('Spróbuj ponownie'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    repozytorium.odpowiedz();
    await tester.pump();
    expect(find.text('Dom'), findsOneWidget);
    expect(repozytorium.pobrania, pobrania + 1);
  });

  testWidgets('pusta lista, po angielsku', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projektyProvider.overrideWithValue(const AsyncData([])),
          sesjaProvider.overrideWith(SesjaTestowa.new),
        ],
        child: ramaTestu(const EkranProjektow()),
      ),
    );
    expect(find.text('You have no projects yet'), findsOneWidget);
  });
}
