import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stan/m1_3/repozytorium.dart';
import 'package:stan/m1_4/szczegoly.dart';
import 'package:stan/wspolne/aplikacja.dart';

const sekunda = Duration(seconds: 1);

Widget aplikacja(RepozytoriumZadan repo, {Widget ekran = const EkranListy()}) =>
    ProviderScope(
      overrides: [repozytoriumProvider.overrideWithValue(repo)],
      child: AplikacjaPrzykladu(ekran: ekran),
    );

void main() {
  testWidgets('szczegóły zostają w pamięci przez 30 s po wyjściu', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final repo = RepozytoriumZadan();
    await tester.pumpWidget(aplikacja(repo));
    await tester.pump(sekunda);
    expect(repo.liczbaPobran, 1); // lista

    debugPrint('--- otwieram zadanie 1');
    await tester.tap(find.text('Kupić mleko'));
    await tester.pump();
    await tester.pump(sekunda);
    expect(find.text('Zadanie nr 1'), findsOneWidget);
    expect(find.text('Do zrobienia'), findsOneWidget);
    expect(repo.liczbaPobran, 2);

    debugPrint('--- wracam i po 10 s otwieram ponownie');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    await tester.tap(find.text('Kupić mleko'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // Dane są od razu, bez kółka i bez zapytania do serwera.
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Do zrobienia'), findsOneWidget);
    expect(repo.liczbaPobran, 2);

    debugPrint('--- wracam i czekam 31 s');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 31));
    debugPrint('--- otwieram ponownie');
    await tester.tap(find.text('Kupić mleko'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(sekunda);
    expect(find.text('Do zrobienia'), findsOneWidget);
    expect(repo.liczbaPobran, 3);
  });

  testWidgets('przełączenie w szczegółach odświeża listę', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final repo = RepozytoriumZadan();
    await tester.pumpWidget(aplikacja(repo));
    await tester.pump(sekunda);
    await tester.tap(find.text('Umyć okna'));
    await tester.pump();
    await tester.pump(sekunda);

    await tester.tap(find.text('Oznacz jako zrobione'));
    await tester.pump();
    await tester.pump(sekunda);
    expect(find.text('Zrobione'), findsOneWidget);
    expect(find.text('Oznacz jako niezrobione'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.pump(sekunda);
    final ikona = find.descendant(
      of: find.byKey(const ValueKey(3)),
      matching: find.byIcon(Icons.check_circle),
    );
    expect(ikona, findsOneWidget);
  });

  testWidgets('nieistniejące zadanie: bez ponawiania', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final repo = RepozytoriumZadan();
    await tester.pumpWidget(
      aplikacja(repo, ekran: const EkranSzczegolow(id: 99)),
    );
    await tester.pump(sekunda);
    expect(find.text('Nie ma takiego zadania'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    expect(repo.liczbaPobran, 1);
  });

  testWidgets('„Spróbuj ponownie” z asReload: ponawianie od nowa', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final repo = RepozytoriumZadan(szansaBledu: 1);
    await tester.pumpWidget(
      aplikacja(repo, ekran: const EkranSzczegolow(id: 1)),
    );
    // 4 próby po 0,8 s i 3 przerwy po 1 s
    await tester.pump(const Duration(seconds: 7));
    expect(find.text('Nie udało się pobrać zadania'), findsOneWidget);
    expect(repo.liczbaPobran, 4);

    await tester.tap(find.text('Spróbuj ponownie'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    expect(find.text('Nie udało się pobrać zadania'), findsOneWidget);
    expect(repo.liczbaPobran, 8);
  });

  testWidgets('po angielsku', (tester) async {
    final repo = RepozytoriumZadan();
    await tester.pumpWidget(
      aplikacja(repo, ekran: const EkranSzczegolow(id: 2)),
    );
    await tester.pump(sekunda);
    expect(find.text('Task #2'), findsOneWidget);
    expect(find.text('Napisać testy'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Mark as not done'), findsOneWidget);
  });
}
