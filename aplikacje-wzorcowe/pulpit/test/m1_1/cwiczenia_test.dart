import 'dart:ui' show AppExitResponse, AppExitType;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_1/cwiczenie_zamknij.dart';
import 'package:pulpit/wspolne/aplikacja.dart';

void main() {
  testWidgets('PrzyciskZamknij: podpowiedź i bezpieczne kliknięcie', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: AplikacjaPrzykladu(ekran: Scaffold(body: PrzyciskZamknij())),
      ),
    );
    await tester.tap(find.byTooltip('Close the app'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  test('w testach prośba o wyjście z pytaniem zawsze jest anulowana', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(
      await ServicesBinding.instance.exitApplication(AppExitType.cancelable),
      AppExitResponse.cancel,
    );
  });
}
