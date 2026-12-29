import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class LiczIntent extends Intent {
  const LiczIntent();
}

/// Ekran testowy: skrót na całym ekranie i (opcjonalnie) pole tekstowe.
Widget ekran({
  required ShortcutActivator aktywator,
  required VoidCallback licz,
  required bool zPolem,
  bool zZakresem = false,
}) {
  Widget tresc = Column(
    children: [
      if (zPolem) const TextField(autofocus: true),
      const Text('ekran'),
    ],
  );
  if (zZakresem) tresc = FocusScope(autofocus: true, child: tresc);
  return MaterialApp(
    home: Scaffold(
      body: Shortcuts(
        shortcuts: {aktywator: const LiczIntent()},
        child: Actions(
          actions: {
            LiczIntent: CallbackAction<LiczIntent>(onInvoke: (_) => licz()),
          },
          child: tresc,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('skrót bez modyfikatora zabiera klawisz polu tekstowemu', (
    tester,
  ) async {
    var ile = 0;
    await tester.pumpWidget(
      ekran(
        aktywator: const SingleActivator(LogicalKeyboardKey.backspace),
        licz: () => ile++,
        zPolem: true,
      ),
    );
    await tester.enterText(find.byType(TextField), 'abc');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(ile, 1);
    expect(find.text('abc'), findsOneWidget); // znak nie zniknął
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('bez fokusu pod Shortcuts skrót nie działa', (tester) async {
    var ile = 0;
    Future<void> pokaz({required bool zPolem, bool zZakresem = false}) =>
        tester.pumpWidget(
          ekran(
            aktywator: const SingleActivator(
              LogicalKeyboardKey.keyN,
              control: true,
            ),
            licz: () => ile++,
            zPolem: zPolem,
            zZakresem: zZakresem,
          ),
        );
    Future<void> ctrlN() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    }

    await pokaz(zPolem: true);
    await tester.pump();
    await ctrlN();
    expect(ile, 1); // fokus w polu, pole jest pod Shortcuts

    await pokaz(zPolem: false); // pole znika razem z fokusem
    await tester.pump();
    await ctrlN();
    expect(ile, 1); // skrót nie zadziałał
    expect(FocusManager.instance.primaryFocus, isA<FocusScopeNode>());

    await pokaz(zPolem: false, zZakresem: true);
    await tester.pump();
    await ctrlN();
    expect(ile, 2); // własny FocusScope pod Shortcuts trzyma fokus
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('Ctrl+F na macOS: skrót wygrywa z przesuwaniem kursora', (
    tester,
  ) async {
    var ile = 0;
    await tester.pumpWidget(
      ekran(
        aktywator: const SingleActivator(
          LogicalKeyboardKey.keyF,
          control: true,
        ),
        licz: () => ile++,
        zPolem: true,
      ),
    );
    await tester.enterText(find.byType(TextField), 'abc');
    final pole = tester.widget<EditableText>(find.byType(EditableText));
    pole.controller.selection = const TextSelection.collapsed(offset: 0);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(ile, 1);
    expect(pole.controller.selection.baseOffset, 0); // kursor nie ruszył
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
