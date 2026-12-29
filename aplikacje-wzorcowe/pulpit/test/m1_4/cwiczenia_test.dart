import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_4/cwiczenie_menu.dart';

void main() {
  const obie = TargetPlatformVariant({
    TargetPlatform.macOS,
    TargetPlatform.linux,
  });

  Future<void> pokaz(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ZMenuKontekstowym(
            menuChildren: [
              MenuItemButton(onPressed: () {}, child: const Text('Kopiuj')),
            ],
            child: ListTile(title: const Text('Pozycja'), onTap: () {}),
          ),
        ),
      ),
    );
  }

  testWidgets('prawy przycisk i Ctrl+klik na macOS', (tester) async {
    await pokaz(tester);
    await tester.tap(
      find.text('Pozycja'),
      buttons: kSecondaryMouseButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(find.text('Kopiuj'), findsOneWidget);

    await tester.tapAt(const Offset(400, 500)); // klik obok zamyka menu
    await tester.pumpAndSettle();
    expect(find.text('Kopiuj'), findsNothing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.tap(find.text('Pozycja'), kind: PointerDeviceKind.mouse);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    final mac = defaultTargetPlatform == TargetPlatform.macOS;
    expect(find.text('Kopiuj'), mac ? findsOneWidget : findsNothing);
  }, variant: obie);

  testWidgets('Shift+F10 i klawisz Menu', (tester) async {
    await pokaz(tester);
    Focus.of(tester.element(find.text('Pozycja'))).requestFocus();
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.f10);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(find.text('Kopiuj'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Kopiuj'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
    await tester.pumpAndSettle();
    expect(find.text('Kopiuj'), findsOneWidget);
  }, variant: obie);
}
