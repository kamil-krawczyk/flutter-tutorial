import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_2/dziennik.dart';
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

Future<void> uruchom(WidgetTester tester, Locale jezyk) async {
  tester.platformDispatcher.localesTestValue = [jezyk];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  // Wyższe okno, żeby cała lista zmieściła się bez przewijania.
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranDziennika())),
  );
}

void main() {
  testWidgets('dziennik po polsku', (tester) async {
    await uruchom(tester, const Locale('pl'));
    expect(find.text('Dziennik zespołu'), findsOneWidget);
    expect(find.text('Ala dodała 3 zadania'), findsOneWidget);
    expect(find.text('Olek dodał jedno zadanie'), findsOneWidget);
    expect(find.text('Ktoś dodał 5 zadań'), findsOneWidget);
    expect(find.text('Ala zamknęła projekt Strona'), findsOneWidget);
    expect(find.text('Zarejestrowano 1,5 godziny pracy'), findsOneWidget);
    expect(find.text('Ostatnia zmiana: 24 gru 2026 15:30'), findsOneWidget);
    expect(find.text('Budżet projektu: 1,25 mln zł'), findsOneWidget);
  });

  testWidgets('dziennik po angielsku', (tester) async {
    await uruchom(tester, const Locale('en', 'US'));
    expect(find.text('Team log'), findsOneWidget);
    expect(find.text('Ala added 3 tasks'), findsOneWidget);
    expect(find.text('Olek added a task'), findsOneWidget);
    expect(find.text('Someone added 5 tasks'), findsOneWidget);
    expect(find.text('Logged 1.5 hours of work'), findsOneWidget);
    expect(find.text('Project budget: zł1.25M'), findsOneWidget);
  });
}
