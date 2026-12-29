import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stan/m1_3/repozytorium.dart' show RepozytoriumZadan;
import 'package:stan/m1_5/szczegoly.dart';
import 'package:stan/m1_5/zadania.dart';
import 'package:stan/wspolne/aplikacja.dart';

const sekunda = Duration(seconds: 1);

/// ProviderScope musi stać bezpośrednio w pumpWidget, inaczej riverpod_lint
/// uzna go za zagnieżdżony (scoped_providers_should_specify_dependencies).
Future<void> uruchom(
  WidgetTester tester,
  RepozytoriumZadan repo, {
  Widget ekran = const EkranListy(),
}) => tester.pumpWidget(
  ProviderScope(
    overrides: [repozytoriumProvider.overrideWithValue(repo)],
    child: AplikacjaPrzykladu(ekran: ekran),
  ),
);

void main() {
  testWidgets('lista, szczegóły i pamięć podręczna', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final repo = RepozytoriumZadan();
    await uruchom(tester, repo);
    await tester.pump(sekunda);

    await tester.tap(find.text('Umyć okna'));
    await tester.pump();
    await tester.pump(sekunda);
    expect(find.text('Zadanie nr 3'), findsOneWidget);
    await tester.tap(find.text('Oznacz jako zrobione'));
    await tester.pump(sekunda);
    expect(find.text('Zrobione'), findsOneWidget);
    expect(repo.liczbaPobran, 2);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.pump(sekunda);
    expect(repo.liczbaPobran, 3); // lista pobrana ponownie po przełączeniu
    await tester.tap(find.text('Umyć okna'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Zrobione'), findsOneWidget);
    expect(repo.liczbaPobran, 3);
  });

  testWidgets('po angielsku', (tester) async {
    final repo = RepozytoriumZadan();
    await uruchom(tester, repo, ekran: const EkranSzczegolow(id: 1));
    await tester.pump(sekunda);
    expect(find.text('Task #1'), findsOneWidget);
    expect(find.text('To do'), findsOneWidget);
    expect(find.text('Mark as done'), findsOneWidget);
  });
}
