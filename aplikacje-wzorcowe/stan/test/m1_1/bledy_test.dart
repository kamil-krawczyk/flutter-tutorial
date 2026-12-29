import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stan/m1_1/bledy.dart';
import 'package:stan/m1_1/postep.dart';
import 'package:stan/wspolne/aplikacja.dart';

Widget aplikacja(Widget ekran) => ProviderScope(
  child: AplikacjaPrzykladu(ekran: Scaffold(body: ekran)),
);

void main() {
  testWidgets('read w build: tekst się nie zmienia', (tester) async {
    await tester.pumpWidget(aplikacja(const ZleReadWBuild()));
    await tester.tap(find.text('Done!'));
    await tester.pump();
    final kontener = ProviderScope.containerOf(
      tester.element(find.byType(ZleReadWBuild)),
    );
    expect(kontener.read(zrobioneProvider), 1);
    expect(find.text('Done: 0 of 5'), findsOneWidget);
  });

  testWidgets('listen w obsłudze zdarzenia: asercja', (tester) async {
    await tester.pumpWidget(aplikacja(const ZleListenWZdarzeniu()));
    await tester.tap(find.text('Done!'));
    final blad = tester.takeException();
    expect(blad, isA<AssertionError>());
    expect(
      '$blad',
      "'package:flutter_riverpod/src/core/consumer.dart': Failed assertion: "
          "line 538 pos 7: 'debugDoingBuild': ref.listen can only be used "
          'within the build method of a ConsumerWidget',
    );
  });

  testWidgets('watch w obsłudze zdarzenia: zbędne przebudowy', (tester) async {
    final budowy = <String>[];
    final staryDebugPrint = debugPrint;
    debugPrint = (wiadomosc, {wrapWidth}) {
      if (wiadomosc == 'build: ZleWatchWZdarzeniu') budowy.add(wiadomosc!);
    };
    try {
      await tester.pumpWidget(aplikacja(const ZleWatchWZdarzeniu()));
      expect(budowy, hasLength(1));
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Done!'));
        await tester.pump();
      }
      // widget nie pokazuje licznika, a przebudował się po każdym kliknięciu
      expect(budowy, hasLength(4));
    } finally {
      debugPrint = staryDebugPrint;
    }
  });

  testWidgets('ekran błędów buduje się po polsku', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranBledow())),
    );
    expect(find.text('Zrobione!'), findsNWidgets(3));
  });
}
