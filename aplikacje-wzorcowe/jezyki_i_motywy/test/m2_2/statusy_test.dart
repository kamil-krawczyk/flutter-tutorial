import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_2/statusy.dart';
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';
import 'package:jezyki_i_motywy/wspolne/motyw.dart';
import 'package:jezyki_i_motywy/wspolne/tokeny.dart';
import 'package:material_ui/material_ui.dart';

/// Tło znacznika, w którym stoi tekst [etykieta].
Color? tloZnacznika(WidgetTester tester, String etykieta) {
  final znacznik = tester.widget<Container>(
    find.ancestor(of: find.text(etykieta), matching: find.byType(Container)),
  );
  return (znacznik.decoration! as BoxDecoration).color;
}

Color? kolorTekstu(WidgetTester tester, String etykieta) =>
    tester.widget<Text>(find.text(etykieta)).style?.color;

Future<void> uruchom(WidgetTester tester, {required Brightness jasnosc}) async {
  tester.platformDispatcher.platformBrightnessTestValue = jasnosc;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  await tester.pumpWidget(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStatusow())),
  );
}

void main() {
  testWidgets('po polsku, jasny: kolory znaczników z tokenów i z error', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await uruchom(tester, jasnosc: Brightness.light);
    final motywJasny = motyw(Brightness.light);
    final statusy = motywJasny.extension<KoloryStatusow>()!;
    expect(find.text('Statusy projektów'), findsOneWidget);
    expect(find.text('Ukończono 12 z 12 zadań'), findsOneWidget);
    expect(tloZnacznika(tester, 'Gotowe'), statusy.sukces.kontener);
    expect(kolorTekstu(tester, 'Gotowe'), statusy.sukces.naKontenerze);
    expect(tloZnacznika(tester, 'W toku'), statusy.informacja.kontener);
    expect(tloZnacznika(tester, 'Zagrożone'), statusy.ostrzezenie.kontener);
    expect(
      tloZnacznika(tester, 'Zablokowane'),
      motywJasny.colorScheme.errorContainer,
    );
    final pasek = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator).first,
    );
    expect(pasek.color, statusy.sukces.kolor);
  });

  testWidgets('po angielsku, ciemny: ciemne tokeny', (tester) async {
    await uruchom(tester, jasnosc: Brightness.dark);
    final statusy = motyw(Brightness.dark).extension<KoloryStatusow>()!;
    expect(find.text('Project status'), findsOneWidget);
    expect(tloZnacznika(tester, 'Done'), statusy.sukces.kontener);
    expect(kolorTekstu(tester, 'At risk'), statusy.ostrzezenie.naKontenerze);
  });

  testWidgets('karta: odstępy i promienie z Wymiary', (tester) async {
    await uruchom(tester, jasnosc: Brightness.light);
    final karta = tester.widget<Card>(find.byType(Card).first);
    expect(karta.shape, isNull); // kształt daje cardTheme z motywu
    final kontekst = tester.element(find.byType(Card).first);
    final ksztalt =
        Theme.of(kontekst).cardTheme.shape! as RoundedRectangleBorder;
    expect(
      ksztalt.borderRadius,
      BorderRadius.circular(Wymiary.standardowe.promienDuzy),
    );
    final wciecie = find.descendant(
      of: find.byType(Card).first,
      matching: find.byWidgetPredicate(
        (w) =>
            w is Padding &&
            w.padding == EdgeInsets.all(Wymiary.standardowe.odstepDuzy),
      ),
    );
    expect(wciecie, findsOneWidget);
  });
}
