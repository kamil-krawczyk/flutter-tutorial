import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stan/m1_3/podglad.dart';
import 'package:stan/m1_3/repozytorium.dart';
import 'package:stan/wspolne/aplikacja.dart';

const sekunda = Duration(seconds: 1);

Widget aplikacja(RepozytoriumZadan repo) => ProviderScope(
  overrides: [repozytoriumProvider.overrideWithValue(repo)],
  child: const AplikacjaPrzykladu(ekran: EkranPodgladu()),
);

void main() {
  testWidgets('ładowanie, dane i odświeżanie ze starymi danymi', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final repo = RepozytoriumZadan();
    await tester.pumpWidget(aplikacja(repo));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(sekunda);
    expect(find.text('Kupić mleko'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await tester.tap(find.byTooltip('Odśwież'));
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('Kupić mleko'), findsOneWidget);
    await tester.pump(sekunda);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(repo.liczbaPobran, 2);
  });

  testWidgets('błąd: domyślne ponawianie, potem widok błędu', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final repo = RepozytoriumZadan(szansaBledu: 1);
    await tester.pumpWidget(aplikacja(repo));

    await tester.pump(sekunda);
    expect(find.text('Serwer nie odpowiada. Ponawiam…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // 38,2 s przerw między próbami + 11 prób po 0,8 s = 47 s
    await tester.pump(const Duration(seconds: 45));
    expect(find.text('Nie udało się pobrać zadań'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Nie udało się pobrać zadań'), findsOneWidget);
    expect(repo.liczbaPobran, 11);

    repo.szansaBledu = 0;
    await tester.tap(find.text('Spróbuj ponownie'));
    await tester.pump();
    await tester.pump(sekunda);
    expect(find.text('Kupić mleko'), findsOneWidget);
  });

  testWidgets('nieudane odświeżenie: switch po typach chowa stare dane', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final repo = RepozytoriumZadan();
    await tester.pumpWidget(aplikacja(repo));
    await tester.pump(sekunda);
    expect(find.text('Kupić mleko'), findsOneWidget);

    repo.szansaBledu = 1;
    await tester.tap(find.byTooltip('Odśwież'));
    await tester.pump();
    await tester.pump(sekunda);
    // AsyncLoading z poprzednią wartością: gałąź AsyncLoading() wygrywa
    expect(find.text('Kupić mleko'), findsNothing);
    expect(find.text('Serwer nie odpowiada. Ponawiam…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 60));
  });

  testWidgets('podgląd po angielsku', (tester) async {
    await tester.pumpWidget(aplikacja(RepozytoriumZadan(szansaBledu: 1)));
    await tester.pump(sekunda);
    expect(find.text('Tasks from the server'), findsOneWidget);
    expect(
      find.text('The server is not responding. Retrying…'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 50));
    expect(find.text('Could not load tasks'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
}
