import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stan/m1_3/ekran_zadan.dart';
import 'package:stan/m1_3/repozytorium.dart';
import 'package:stan/wspolne/aplikacja.dart';

const sekunda = Duration(seconds: 1);

Widget aplikacja(RepozytoriumZadan repo) => ProviderScope(
  overrides: [repozytoriumProvider.overrideWithValue(repo)],
  child: const AplikacjaPrzykladu(ekran: EkranZadanSerwera()),
);

Future<void> przeczekajSnackBar(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('dodawanie, przełączanie, usuwanie i błąd zapisu', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final repo = RepozytoriumZadan();
    await tester.pumpWidget(aplikacja(repo));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(sekunda);
    expect(find.byType(CheckboxListTile), findsNWidgets(3));

    await tester.enterText(find.byType(TextField), 'Podlać kwiaty');
    await tester.tap(find.text('Dodaj'));
    await tester.pump();
    final dodaj = find.widgetWithText(FilledButton, 'Dodaj');
    expect(tester.widget<FilledButton>(dodaj).onPressed, isNull);
    await tester.pump(sekunda);
    expect(find.text('Podlać kwiaty'), findsOneWidget);
    expect(tester.widget<FilledButton>(dodaj).onPressed, isNotNull);

    await tester.tap(find.text('Kupić mleko'));
    await tester.pump(sekunda);
    expect(
      tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, 'Kupić mleko'),
          )
          .value,
      isTrue,
    );

    await tester.tap(find.byIcon(Icons.delete_outline).at(1));
    await tester.pump(sekunda);
    expect(find.text('Napisać testy'), findsNothing);

    repo.szansaBledu = 1;
    await tester.tap(find.text('Umyć okna'));
    await tester.pump(sekunda);
    await tester.pump();
    expect(
      find.text('Serwer nie odpowiada. Zmiana nie została zapisana.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, 'Umyć okna'),
          )
          .value,
      isFalse,
    );
    await przeczekajSnackBar(tester);
  });

  testWidgets('nieudane odświeżenie: stare dane zostają, potem SnackBar', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final repo = RepozytoriumZadan();
    await tester.pumpWidget(aplikacja(repo));
    await tester.pump(sekunda);

    repo.szansaBledu = 1;
    await tester.tap(find.byTooltip('Odśwież'));
    await tester.pump();
    await tester.pump(sekunda);
    // trwa ponawianie: lista widoczna, nad nią pasek postępu
    expect(find.text('Kupić mleko'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    // 3 ponowienia co sekundę, każda próba 0,8 s
    await tester.pump(const Duration(seconds: 6));
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('Kupić mleko'), findsOneWidget);
    expect(
      find.text(
        'Nie udało się odświeżyć listy. Widzisz ostatnie pobrane dane.',
      ),
      findsOneWidget,
    );
    expect(repo.liczbaPobran, 5);
    await przeczekajSnackBar(tester);
  });

  testWidgets('błąd pierwszego pobrania i ponowienie', (tester) async {
    final repo = RepozytoriumZadan(szansaBledu: 1);
    await tester.pumpWidget(aplikacja(repo));
    await tester.pump(const Duration(seconds: 7));
    expect(find.text('Could not load tasks'), findsOneWidget);
    expect(repo.liczbaPobran, 4);

    repo.szansaBledu = 0;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(sekunda);
    expect(
      find.text('Buy milk'),
      findsNothing,
    ); // dane z serwera: bez tłumaczenia
    expect(find.text('Kupić mleko'), findsOneWidget);
    expect(find.text('Tasks from the server'), findsOneWidget);
  });
}
