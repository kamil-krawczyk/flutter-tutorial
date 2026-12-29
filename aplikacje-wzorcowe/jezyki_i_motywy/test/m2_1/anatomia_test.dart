import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_1/anatomia.dart';
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';
import 'package:jezyki_i_motywy/wspolne/motyw.dart';
import 'package:material_ui/material_ui.dart';

Future<void> uruchom(WidgetTester tester) async {
  tester.platformDispatcher.localesTestValue = [const Locale('pl')];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  tester.view.physicalSize = const Size(800, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranAnatomii())),
  );
}

/// Motyw, który widzi podgląd.
ThemeData motywPodgladu(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(PodgladMotywu)));

void main() {
  testWidgets('domyślnie: tonalSpot, kontrast 0', (tester) async {
    await uruchom(tester);
    expect(find.text('Anatomia motywu'), findsOneWidget);
    expect(find.text('Poziom kontrastu: 0'), findsOneWidget);
    expect(find.text('primary\n#3F5F90'), findsOneWidget);
    expect(find.text('Ala dodała 3 zadania'), findsOneWidget);
  });

  testWidgets('suwak zmienia tylko lokalny motyw', (tester) async {
    await uruchom(tester);
    await tester.drag(find.byType(Slider), const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(find.text('Poziom kontrastu: 1'), findsOneWidget);
    final wysoki = ColorScheme.fromSeed(
      seedColor: kolorZrodlowy,
      contrastLevel: 1,
    );
    expect(motywPodgladu(tester).colorScheme.primary, wysoki.primary);
    // Reszta ekranu ma motyw z MaterialApp.
    final zewnetrzny = Theme.of(tester.element(find.byType(Slider)));
    expect(zewnetrzny.colorScheme.primary, const Color(0xFF3F5F90));
  });

  testWidgets('wariant z listy', (tester) async {
    await uruchom(tester);
    await tester.tap(find.byIcon(Icons.arrow_drop_down).hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.text('monochrome').hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('primary\n#000000'), findsOneWidget);
  });

  testWidgets('podgląd: motywy komponentów z motywZeSchematu', (tester) async {
    await uruchom(tester);
    final motyw = motywPodgladu(tester);
    final schemat = motyw.colorScheme;
    expect(motyw.cardTheme.color, schemat.surfaceContainerLow);
    // Ramka OutlinedButton: domyślna, a pod kursorem primary.
    final side = motyw.outlinedButtonTheme.style!.side!;
    expect(side.resolve({}), isNull);
    expect(side.resolve({WidgetState.hovered})!.color, schemat.primary);
    final mysz = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mysz.removePointer);
    await mysz.moveTo(tester.getCenter(find.byType(OutlinedButton)));
    await tester.pumpAndSettle();
    final ksztalt =
        tester
                .widget<Material>(
                  find
                      .descendant(
                        of: find.byType(OutlinedButton),
                        matching: find.byType(Material),
                      )
                      .first,
                )
                .shape!
            as OutlinedBorder;
    expect(ksztalt.side.color, schemat.primary);
  });

  test('szesnastkowo', () {
    expect(szesnastkowo(const Color(0xFF3F5F90)), '#3F5F90');
    expect(szesnastkowo(const Color(0xFF00000A)), '#00000A');
  });
}
