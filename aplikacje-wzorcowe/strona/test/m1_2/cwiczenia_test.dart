@TestOn('browser')
library;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/m1_1/lista_przepisow.dart';
import 'package:strona/m1_2/cwiczenie_przewijanie.dart';
import 'package:strona/wspolne/aplikacja.dart';

/// Przesunięcie listy po naciśnięciu PageDown.
Future<double> poPageDown(WidgetTester tester, Widget ekran) async {
  await tester.pumpWidget(
    ProviderScope(child: AplikacjaPrzykladu(ekran: ekran)),
  );
  await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
  await tester.pumpAndSettle();
  return tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;
}

void main() {
  // Chrome na Macu to platforma macOS; testy domyślnie udają Androida.
  final mac = TargetPlatformVariant.only(TargetPlatform.macOS);

  testWidgets('lista z 1.1: PageDown nic nie robi', (tester) async {
    expect(await poPageDown(tester, const ListaPrzepisow()), 0);
  }, variant: mac);

  testWidgets('lista z primary: true: PageDown przewija', (tester) async {
    expect(
      await poPageDown(tester, const ListaPrzewijanaKlawiatura()),
      greaterThan(0),
    );
  }, variant: mac);
}
