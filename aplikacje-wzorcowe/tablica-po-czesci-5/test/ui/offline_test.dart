import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/dane/baza.dart';
import 'package:tablica/ui/aplikacja.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';
import 'aplikacja_test.dart' show otworzDom;

void main() {
  testWidgets('bez sieci po ponownym uruchomieniu: projekt z pamięci', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    // Ta sama baza w obu uruchomieniach, jak plik albo IndexedDB.
    final baza = BazaTablicy(NativeDatabase.memory());
    addTearDown(baza.close);

    Future<void> uruchom() async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(), // nowy kontener: nowe uruchomienie
          retry: bezPonawiania,
          overrides: [
            polaczenieTestowe(serwer.obsluz),
            bazaProvider.overrideWithValue(baza),
          ],
          child: const AplikacjaTablicy(),
        ),
      );
      await tester.pumpAndSettle();
    }

    await uruchom();
    await otworzDom(tester);
    expect(find.text('Mleko'), findsOneWidget);
    await rozbierz(tester);

    serwer.bezSieci = true;
    await uruchom(); // sesja z preferencji: od razu lista projektów
    await tester.tap(find.text('Dom'));
    await tester.pumpAndSettle();
    expect(find.text('Mleko'), findsOneWidget);
    expect(find.text('Nie udało się połączyć z serwerem'), findsOneWidget);
    await rozbierz(tester);
  });
}
