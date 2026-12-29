import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stan/m1_1/przebudowy.dart';
import 'package:stan/wspolne/aplikacja.dart';

void main() {
  testWidgets('kliknięcia przebudowują tylko to, co trzeba', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    final budowy = <String>[];
    final przeliczenia = <String>[];
    final staryDebugPrint = debugPrint;
    debugPrint = (wiadomosc, {wrapWidth}) {
      if (wiadomosc == null) return;
      if (wiadomosc.startsWith('build: ')) budowy.add(wiadomosc.substring(7));
      if (wiadomosc.startsWith('postepProvider')) przeliczenia.add(wiadomosc);
    };
    try {
      await tester.pumpWidget(
        const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranPrzebudow())),
      );
      expect(
        budowy,
        unorderedEquals([
          'EkranPrzebudow',
          'Consumer z pucharem',
          'KartaPostepu',
          'PrzyciskCofnij',
          'PrzyciskDodaj',
        ]),
      );

      Future<List<String>> po(Future<void> Function() akcja) async {
        budowy.clear();
        await akcja();
        await tester.pump();
        return [...budowy];
      }

      Future<void> dodaj() => tester.tap(find.text('Zrobione!'));

      // 0 → 1: zmienia się licznik i warunek „można cofnąć”.
      expect(await po(dodaj), ['KartaPostepu', 'PrzyciskCofnij']);
      // 1 → 2: zmienia się tylko licznik.
      expect(await po(dodaj), ['KartaPostepu']);
      expect(await po(dodaj), ['KartaPostepu']);
      expect(await po(dodaj), ['KartaPostepu']);
      // 4 → 5: cel osiągnięty, pojawia się puchar.
      expect(
        await po(dodaj),
        unorderedEquals(['Consumer z pucharem', 'KartaPostepu']),
      );
      expect(find.byIcon(Icons.emoji_events), findsOneWidget);
      expect(find.text('Zrobione: 5 z 5'), findsOneWidget);

      // Przełącznik to stan lokalny: przebudowuje tylko kartę,
      // a postęp nie jest liczony od nowa.
      przeliczenia.clear();
      expect(await po(() => tester.tap(find.byType(Switch))), ['KartaPostepu']);
      expect(find.text('Zrobione: 100%'), findsOneWidget);
      expect(przeliczenia, isEmpty);
    } finally {
      debugPrint = staryDebugPrint;
    }
  });

  testWidgets('procenty po angielsku', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranPrzebudow())),
    );
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Done!'));
      await tester.pump();
    }
    expect(find.text('Done: 3 of 5'), findsOneWidget);
    await tester.tap(find.text('Show percentages'));
    await tester.pump();
    expect(find.text('Done: 60%'), findsOneWidget);
  });
}
