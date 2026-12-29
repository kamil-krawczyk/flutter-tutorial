@Tags(['golden'])
library;

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_7/przeglad.dart';
import 'package:material_ui/material_ui.dart';

import 'fonty.dart';
import 'pomocnicze.dart';
import 'porownanie.dart';

/// Zdjęcie jednego słowa w danym motywie.
Future<List<int>> slowo(
  WidgetTester tester,
  String tekst,
  ThemeData motyw,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: motyw,
      home: Scaffold(
        body: Center(
          child: RepaintBoundary(
            key: const Key('slowo'),
            child: Text(tekst, textDirection: TextDirection.rtl),
          ),
        ),
      ),
    ),
  );
  // Zmiana motywu w MaterialApp to animacja: poczekaj na jej koniec.
  await tester.pumpAndSettle();
  final element = find.byKey(const Key('slowo')).evaluate().single;
  final png = await tester.runAsync(() async {
    final obraz = await captureImage(element);
    final dane = await obraz.toByteData(format: ui.ImageByteFormat.png);
    obraz.dispose();
    return dane!.buffer.asUint8List();
  });
  return png!;
}

void main() {
  wczytajSkorkiRaz();
  setUpAll(wczytajFonty);

  testWidgets('ćwiczenie 2: bez fontFamilyFallback arabski to puste znaki', (
    tester,
  ) async {
    final motyw = ThemeData();
    // Dwa różne słowa z tych samych czterech liter.
    final bez1 = await slowo(tester, 'مهام', motyw);
    final bez2 = await slowo(tester, 'ممها', motyw);
    expect(await tester.runAsync(() => roznica(bez1, bez2)), 0);

    final z1 = await slowo(tester, 'مهام', zFontamiTestu(motyw));
    final z2 = await slowo(tester, 'ممها', zFontamiTestu(motyw));
    expect(await tester.runAsync(() => roznica(z1, z2)), greaterThan(0));
  });

  testWidgets('ćwiczenie 3: tekst 200%', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pokaz(tester, jezyk: 'ar');
    await expectLater(
      find.byType(EkranPrzegladu),
      matchesGoldenFile('$katalog/przeglad_ar_200.png'),
    );
  }, skip: brakGoldenow);
}
