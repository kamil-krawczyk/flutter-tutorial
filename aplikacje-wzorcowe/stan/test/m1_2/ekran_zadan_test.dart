import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stan/m1_2/ekran_zadan.dart';
import 'package:stan/wspolne/aplikacja.dart';

Widget aplikacja() =>
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranZadan()));

Future<void> dodaj(WidgetTester tester, String tytul) async {
  await tester.enterText(find.byType(TextField), tytul);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
}

void main() {
  testWidgets('dodawanie, błędy pola, przełączanie, filtr i usuwanie', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(aplikacja());

    expect(find.text('Brak zadań do pokazania'), findsOneWidget);
    expect(find.text('Wszystko zrobione'), findsOneWidget);
    final usunZrobione = find.widgetWithIcon(
      IconButton,
      Icons.delete_sweep_outlined,
    );
    expect(tester.widget<IconButton>(usunZrobione).onPressed, isNull);
    expect(find.byTooltip('Usuń zrobione'), findsOneWidget);

    await tester.tap(find.text('Dodaj'));
    await tester.pump();
    expect(find.text('Wpisz tytuł zadania'), findsOneWidget);

    await dodaj(tester, 'Kupić mleko');
    await dodaj(tester, 'Napisać testy');
    await dodaj(tester, 'Umyć okna');
    expect(find.text('Wpisz tytuł zadania'), findsNothing);
    expect(find.byType(CheckboxListTile), findsNWidgets(3));
    expect(find.text('Zostały 3 zadania'), findsOneWidget);

    await dodaj(tester, 'kupić mleko');
    expect(
      find.text('Zadanie „kupić mleko” już jest na liście'),
      findsOneWidget,
    );
    expect(find.byType(CheckboxListTile), findsNWidgets(3));

    await tester.tap(find.text('Napisać testy'));
    await tester.pump();
    expect(find.text('Zostały 2 zadania'), findsOneWidget);
    expect(tester.widget<IconButton>(usunZrobione).onPressed, isNotNull);

    await tester.tap(find.text('Zrobione').last);
    await tester.pump();
    expect(find.byType(CheckboxListTile), findsOneWidget);
    await tester.tap(find.text('Do zrobienia'));
    await tester.pump();
    expect(find.byType(CheckboxListTile), findsNWidgets(2));

    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pump();
    expect(find.text('Kupić mleko'), findsNothing);
    expect(find.text('Zostało 1 zadanie'), findsOneWidget);

    await tester.tap(usunZrobione);
    await tester.pump();
    await tester.tap(find.text('Wszystkie'));
    await tester.pump();
    expect(find.byType(CheckboxListTile), findsOneWidget);
    expect(find.text('Umyć okna'), findsOneWidget);
  });

  testWidgets('lista zadań po angielsku', (tester) async {
    await tester.pumpWidget(aplikacja());
    expect(find.text('Task list'), findsOneWidget);
    expect(find.text('No tasks to show'), findsOneWidget);
    await dodaj(tester, 'Buy milk');
    await dodaj(tester, 'Write tests');
    expect(find.text('2 tasks left'), findsOneWidget);
    await tester.tap(find.text('Buy milk'));
    await tester.pump();
    expect(find.text('1 task left'), findsOneWidget);
    await dodaj(tester, 'buy milk');
    expect(
      find.text('The task “buy milk” is already on the list'),
      findsOneWidget,
    );
  });
}
