import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_1/okno.dart';
import 'package:pulpit/m1_2/notatnik_z_menu.dart';
import 'package:pulpit/m1_4/lista_myszy.dart';
import 'package:pulpit/m1_4/notatnik_z_mysza.dart';
import 'package:pulpit/m1_4/podzial.dart';

Future<void> pokazNotatnik(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [oknoProvider.overrideWithValue(null)],
      child: const AplikacjaNotatnika(ekran: EkranMyszy()),
    ),
  );
  await tester.pump();
}

/// Mysz w podanym miejscu: zdarzenia najechania bez wciśniętego przycisku.
Future<TestGesture> mysz(WidgetTester tester, Offset gdzie) async {
  final mysz = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mysz.addPointer(location: gdzie);
  addTearDown(mysz.removePointer);
  await tester.pump();
  return mysz;
}

/// Cmd na macOS, Ctrl na pozostałych systemach.
LogicalKeyboardKey modyfikator() =>
    defaultTargetPlatform == TargetPlatform.macOS
    ? LogicalKeyboardKey.metaLeft
    : LogicalKeyboardKey.controlLeft;

void main() {
  const obie = TargetPlatformVariant({
    TargetPlatform.macOS,
    TargetPlatform.linux,
  });

  testWidgets('najechanie pokazuje przycisk zamknięcia', (tester) async {
    await pokazNotatnik(tester);
    expect(find.byIcon(Icons.close), findsNothing);

    final kursor = await mysz(
      tester,
      tester.getCenter(find.text('Untitled 1')),
    );
    expect(find.byIcon(Icons.close), findsOneWidget);
    MouseCursor aktywny() =>
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1)!;
    expect(aktywny(), SystemMouseCursors.click); // ListTile: rączka

    await kursor.moveTo(tester.getCenter(find.byIcon(Icons.close)));
    await tester.pump();
    expect(aktywny(), SystemMouseCursors.basic); // IconButton: strzałka

    await tester.tap(find.byIcon(Icons.close), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(find.text('Untitled 1'), findsNothing);
  }, variant: obie);

  testWidgets('prawy przycisk otwiera menu, a w nim informacje', (
    tester,
  ) async {
    await pokazNotatnik(tester);
    await tester.enterText(find.byType(TextField).last, 'Ala ma\nkota');
    await tester.tap(
      find.text('Untitled 1'),
      buttons: kSecondaryMouseButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(find.text('Save'), findsOneWidget);

    await tester.tap(find.text('Info…'));
    await tester.pumpAndSettle();
    expect(find.text('Characters: 11\nWords: 3\nLines: 2'), findsOneWidget);
  }, variant: obie);

  testWidgets('Ctrl+klik otwiera menu tylko na macOS', (tester) async {
    await pokazNotatnik(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.tap(find.text('Untitled 1'), kind: PointerDeviceKind.mouse);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    final mac = defaultTargetPlatform == TargetPlatform.macOS;
    expect(find.text('Info…'), mac ? findsOneWidget : findsNothing);
  }, variant: obie);

  testWidgets('tekst z okna informacji da się zaznaczyć i skopiować', (
    tester,
  ) async {
    String? schowek;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (wywolanie) async {
        if (wywolanie.method == 'Clipboard.setData') {
          schowek = (wywolanie.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pokazNotatnik(tester);
    await tester.enterText(find.byType(TextField).last, 'abc');
    await tester.tap(
      find.text('Untitled 1'),
      buttons: kSecondaryMouseButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Info…'));
    await tester.pumpAndSettle();

    // Kliknięcie w tekst daje SelectionArea fokus klawiatury.
    await tester.tap(
      find.textContaining('Characters'),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    // Cmd/Ctrl+A zaznacza całą treść, z końcami linii.
    await tester.sendKeyDownEvent(modyfikator());
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(modyfikator());
    await tester.pump();
    expect(schowek, 'Characters: 3\nWords: 1\nLines: 1');
  }, variant: obie);
  testWidgets('uchwyt: kursor, przeciąganie i dwuklik', (tester) async {
    await pokazNotatnik(tester);
    final uchwyt = find.byType(UchwytPodzialu);
    double szerokosc() => tester.getSize(find.byType(ListaMyszy)).width;
    expect(szerokosc(), 240);

    await mysz(tester, tester.getCenter(uchwyt));
    expect(
      RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
      SystemMouseCursors.resizeColumn,
    );

    await tester.drag(
      uchwyt,
      const Offset(100, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    expect(szerokosc(), 340);

    await tester.drag(
      uchwyt,
      const Offset(-500, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    expect(szerokosc(), 160);

    await tester.tap(uchwyt, kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(uchwyt, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(szerokosc(), 240);
  }, variant: obie);

  testWidgets('kółko z Cmd/Ctrl powiększa zamiast przewijać', (tester) async {
    await pokazNotatnik(tester);
    final pole = find.byType(TextField).last;
    await tester.enterText(pole, List.filled(80, 'linia').join('\n'));
    await tester.pump();
    final przewijanie = tester.state<ScrollableState>(
      find.descendant(of: pole, matching: find.byType(Scrollable)),
    );
    double skala() =>
        MediaQuery.textScalerOf(tester.element(find.byType(EditableText).last))
            .scale(1);
    final wskaznik = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(wskaznik.hover(tester.getCenter(pole)));

    // Bez modyfikatora kółko przewija pole.
    await tester.sendEventToBinding(wskaznik.scroll(const Offset(0, 120)));
    await tester.pump();
    expect(przewijanie.position.pixels, 120);
    expect(skala(), 1);

    // Z modyfikatorem kółko w górę powiększa, a pole stoi.
    await tester.sendKeyDownEvent(modyfikator());
    await tester.pump();
    await tester.sendEventToBinding(wskaznik.scroll(const Offset(0, -120)));
    await tester.pump();
    await tester.sendKeyUpEvent(modyfikator());
    await tester.pump();
    expect(przewijanie.position.pixels, 120);
    expect(skala(), closeTo(1.1, 1e-9));
  }, variant: obie);

  testWidgets('szczypanie na touchpadzie powiększa', (tester) async {
    await pokazNotatnik(tester);
    final srodek = tester.getCenter(find.byType(TextField).last);
    final palce = await tester.createGesture(kind: PointerDeviceKind.trackpad);
    await palce.panZoomStart(srodek);
    await palce.panZoomUpdate(srodek, scale: 1.5);
    await palce.panZoomEnd();
    await tester.pump();
    expect(
      MediaQuery.textScalerOf(tester.element(find.byType(EditableText).last))
          .scale(1),
      closeTo(1.5, 1e-9),
    );
  }, variant: obie);
}
