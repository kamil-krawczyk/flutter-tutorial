import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_3/cwiczenie_powieksz.dart';

void main() {
  testWidgets(
    'Cmd/Ctrl z „+” i „-” zmienia skalę tekstu',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ZPowiekszeniem(child: TextField(autofocus: true)),
          ),
        ),
      );
      await tester.pump();
      double skala() =>
          MediaQuery.textScalerOf(tester.element(find.byType(TextField)))
              .scale(1);
      final modyfikator = defaultTargetPlatform == TargetPlatform.macOS
          ? LogicalKeyboardKey.metaLeft
          : LogicalKeyboardKey.controlLeft;

      // „+” to na wielu układach Shift z klawiszem „=”: liczy się znak.
      await tester.sendKeyDownEvent(modyfikator);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.equal, character: '+');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(modyfikator);
      await tester.pump();
      expect(skala(), closeTo(1.1, 1e-9));

      await tester.sendKeyDownEvent(modyfikator);
      await tester.sendKeyEvent(LogicalKeyboardKey.minus, character: '-');
      await tester.sendKeyEvent(LogicalKeyboardKey.minus, character: '-');
      await tester.sendKeyUpEvent(modyfikator);
      await tester.pump();
      expect(skala(), closeTo(0.9, 1e-9));
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.linux,
    }),
  );
}
