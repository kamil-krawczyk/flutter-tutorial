import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_6/web.dart';
import 'package:material_ui/material_ui.dart';

/// Uruchamia aplikację pod adresem [adres], jak wpisanie go w przeglądarce.
/// Zwraca listę tytułów karty w kolejności ustawiania.
Future<List<String>> otworz(
  WidgetTester tester,
  String adres, {
  List<Locale> jezyki = const [Locale('pl', 'PL'), Locale('en', 'US')],
}) async {
  tester.platformDispatcher.localesTestValue = jezyki;
  tester.platformDispatcher.defaultRouteNameTestValue = adres;
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  final tytuly = <String>[];
  final komunikator = tester.binding.defaultBinaryMessenger;
  komunikator.setMockMethodCallHandler(SystemChannels.platform, (
    wywolanie,
  ) async {
    if (wywolanie.method == 'SystemChrome.setApplicationSwitcherDescription') {
      tytuly.add((wywolanie.arguments as Map)['label'] as String);
    }
    return null;
  });
  addTearDown(
    () => komunikator.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  await tester.pumpWidget(const ProviderScope(child: AplikacjaWeb()));
  await tester.pumpAndSettle();
  return tytuly;
}

void main() {
  testWidgets('pusty adres: język przeglądarki w adresie', (tester) async {
    final tytuly = await otworz(tester, '/');
    expect(find.text('/pl'), findsOneWidget);
    expect(find.text('Język w adresie'), findsOneWidget);
    expect(find.text("pl-PL, en-US"), findsOneWidget);
    expect(tytuly.last, 'Język w adresie – Języki i motywy');
  });

  testWidgets('/en/dziennik po angielsku mimo polskiej przeglądarki', (
    tester,
  ) async {
    final tytuly = await otworz(tester, '/en/dziennik');
    expect(find.text('Team log'), findsOneWidget);
    expect(tytuly.last, 'Team log – Languages and themes');
  });

  testWidgets('/de/dziennik: dziennik w języku domyślnym', (tester) async {
    await otworz(tester, '/de/dziennik');
    expect(find.text('Dziennik zespołu'), findsOneWidget);
  });

  testWidgets('pasek języków: ten sam adres w innym języku', (tester) async {
    final tytuly = await otworz(tester, '/pl/dziennik');
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    expect(find.text('سجل الفريق'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('سجل الفريق'))),
      TextDirection.rtl,
    );
    expect(tytuly.last, 'سجل الفريق – اللغات والسمات');
  });

  testWidgets('powrót z dziennika: tytuł karty strony startowej', (
    tester,
  ) async {
    final tytuly = await otworz(tester, '/pl');
    await tester.tap(find.text('Dziennik zespołu'));
    await tester.pumpAndSettle();
    expect(tytuly.last, 'Dziennik zespołu – Języki i motywy');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Język w adresie'), findsOneWidget);
    expect(tytuly.last, 'Język w adresie – Języki i motywy');
  });

  testWidgets('nieznany adres: strona błędu w języku z adresu', (tester) async {
    final tytuly = await otworz(tester, '/en/nie-ma');
    expect(find.text('Page not found'), findsOneWidget);
    expect(tytuly.last, 'Page not found – Languages and themes');
    await tester.tap(find.text('Go to the start page'));
    await tester.pumpAndSettle();
    expect(find.text('/pl'), findsOneWidget);
  });

  testWidgets('podgląd: inne języki, region z przeglądarki', (tester) async {
    await otworz(
      tester,
      '/en',
      jezyki: const [Locale('en', 'GB'), Locale('pl', 'PL')],
    );
    expect(find.text('en-GB'), findsOneWidget);
    expect(find.text('\u2068Ala\u2069 dodała 3 zadania'), findsOneWidget);
    expect(find.text('Polski'), findsWidgets);
  });
}
