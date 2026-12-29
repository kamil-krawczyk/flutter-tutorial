import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_3/aplikacja_motywu.dart';
import 'package:jezyki_i_motywy/m2_3/tryb_motywu.dart';
import 'package:jezyki_i_motywy/wspolne/motyw.dart';
import 'package:jezyki_i_motywy/wspolne/tokeny.dart';
import 'package:material_ui/material_ui.dart';

import 'pomocnicze.dart';

void main() {
  final jasny = motyw(Brightness.light);
  final ciemny = motyw(Brightness.dark);
  KolorStatusu sukces(ThemeData m) => m.extension<KoloryStatusow>()!.sukces;

  testWidgets('Ciemny: 400 ms przenikania z krzywą easeInOut', (tester) async {
    final preferencje = await uruchom(tester);
    expect(motywEkranu(tester).colorScheme, jasny.colorScheme);

    await tester.tap(find.text('Ciemny'));
    await tester.pump(); // klatka, w której startuje animacja
    await tester.pump(czasPrzejscia ~/ 4);
    final t = Curves.easeInOut.transform(0.25);
    expect(t, closeTo(0.1287, 0.0001));
    var m = motywEkranu(tester);
    expect(
      m.colorScheme.surface,
      Color.lerp(jasny.colorScheme.surface, ciemny.colorScheme.surface, t),
    );
    expect(
      sukces(m).kontener,
      Color.lerp(sukces(jasny).kontener, sukces(ciemny).kontener, t),
    );
    expect(m.brightness, Brightness.light);

    await tester.pump(czasPrzejscia ~/ 4); // połowa: t = 0,5
    m = motywEkranu(tester);
    expect(m.brightness, Brightness.dark); // przeskok w połowie
    expect(
      m.colorScheme.surface,
      Color.lerp(jasny.colorScheme.surface, ciemny.colorScheme.surface, 0.5),
    );

    await tester.pump(czasPrzejscia ~/ 2);
    expect(motywEkranu(tester).colorScheme, ciemny.colorScheme);
    expect(sukces(motywEkranu(tester)), sukces(ciemny));
    expect(preferencje.getString(WybranyMotyw.klucz), 'dark');
  });

  testWidgets('disableAnimations: przejście skrócone do 5%', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await uruchom(tester);
    expect(
      find.text(
        'System prosi o ograniczenie animacji, więc motyw zmienia się od razu.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Ciemny'));
    await tester.pump();
    // AnimationController skraca czas do 5%: 400 ms → 20 ms.
    await tester.pump(czasPrzejscia * 0.05);
    expect(motywEkranu(tester).colorScheme, ciemny.colorScheme);
    expect(sukces(motywEkranu(tester)), sukces(ciemny));
  });

  testWidgets('zapisany tryb: ciemny od pierwszej klatki', (tester) async {
    final preferencje = await preferencjeTestowe();
    await preferencje.setString(WybranyMotyw.klucz, 'dark');
    await uruchom(tester, preferencje: preferencje);
    expect(motywEkranu(tester).colorScheme, ciemny.colorScheme);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('nieznany zapis: wartość początkowa', (tester) async {
    final preferencje = await preferencjeTestowe();
    await preferencje.setString(WybranyMotyw.klucz, 'sepia');
    await uruchom(tester, preferencje: preferencje);
    // Bez --dart-define=MOTYW wartość początkowa to „jak w systemie”.
    final przycisk = tester.widget<SegmentedButton<ThemeMode>>(
      find.byType(SegmentedButton<ThemeMode>),
    );
    expect(przycisk.selected, {ThemeMode.system});
  });

  testWidgets('jak w systemie: zmiana jasności systemu też się przenika', (
    tester,
  ) async {
    await uruchom(tester);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();
    await tester.pump(czasPrzejscia ~/ 2);
    expect(
      motywEkranu(tester).colorScheme.surface,
      Color.lerp(jasny.colorScheme.surface, ciemny.colorScheme.surface, 0.5),
    );
    await tester.pumpAndSettle();
    expect(motywEkranu(tester).colorScheme, ciemny.colorScheme);
  });
}
