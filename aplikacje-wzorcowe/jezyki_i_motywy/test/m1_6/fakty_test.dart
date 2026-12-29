import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jezyki_i_motywy/l10n/app_localizations.dart';
import 'package:jezyki_i_motywy/m1_6/podglad_jezyka.dart';
import 'package:material_ui/material_ui.dart';

/// Zapisuje tytuły karty, które aplikacja wysyła do platformy.
List<String> nagrywajTytuly(WidgetTester tester) {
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
  return tytuly;
}

void main() {
  testWidgets('ListenableBuilder na routerDelegate nad MaterialApp.router: '
      'powiadomienie w trakcie budowania', (tester) async {
    final router = GoRouter(
      routes: [GoRoute(path: '/', builder: (_, _) => const Text('start'))],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: router.routerDelegate,
        builder: (context, _) => MaterialApp.router(routerConfig: router),
      ),
    );
    final wyjatek = tester.takeException();
    expect(
      '$wyjatek',
      contains('setState() or markNeedsBuild() called during build.'),
    );
  });

  testWidgets('Title na stronie: po powrocie zostaje tytuł zdjętej strony', (
    tester,
  ) async {
    final tytuly = nagrywajTytuly(tester);
    final nawigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: nawigator,
        onGenerateTitle: (_) => 'Aplikacja',
        home: const Text('start'),
      ),
    );
    nawigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (context) => Title(
          title: 'Szczegóły',
          color: Theme.of(context).colorScheme.primary,
          child: const Text('szczegóły'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    nawigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('start'), findsOneWidget);
    expect(tytuly, ['Aplikacja', 'Szczegóły']);
  });

  testWidgets('podgląd w innym języku: semantyka z językiem podglądu', (
    tester,
  ) async {
    final semantyka = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('pl'),
        home: Builder(
          builder: (context) => Column(
            children: [
              Text(AppLocalizations.of(context).tytulAplikacji),
              PodgladJezyka(
                jezyk: const Locale('en'),
                child: Builder(
                  builder: (context) =>
                      Text(AppLocalizations.of(context).tytulAplikacji),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final polski = tester.getSemantics(find.text('Języki i motywy'));
    final angielski = tester.getSemantics(find.text('Languages and themes'));
    expect(polski.getSemanticsData().locale, isNull);
    expect(angielski.getSemanticsData().locale, const Locale('en'));
    semantyka.dispose();
  });
}
