import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Lista 50 pozycji na całym ekranie.
Widget lista({ScrollController? kontroler}) => MaterialApp(
  home: Scaffold(
    body: ListView(
      controller: kontroler,
      children: [for (var i = 0; i < 50; i++) ListTile(title: Text('$i'))],
    ),
  ),
);

void main() {
  const desktop = TargetPlatformVariant({
    TargetPlatform.macOS,
    TargetPlatform.linux,
  });

  testWidgets('Ctrl+klik w polu tekstowym nie otwiera menu kontekstowego', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: TextField())),
    );
    await tester.enterText(find.byType(TextField), 'abc');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.tap(find.byType(TextField), kind: PointerDeviceKind.mouse);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);

    await tester.tap(
      find.byType(TextField),
      buttons: kSecondaryMouseButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(find.byType(AdaptiveTextSelectionToolbar), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('kółko dostaje najgłębszy chętny: lista przed przodkiem', (
    tester,
  ) async {
    var przodek = 0;
    await tester.pumpWidget(
      Listener(
        onPointerSignal: (zdarzenie) => GestureBinding
            .instance
            .pointerSignalResolver
            .register(zdarzenie, (_) => przodek++),
        child: lista(),
      ),
    );
    final wskaznik = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(wskaznik.hover(const Offset(400, 300)));
    final pozycja = tester.state<ScrollableState>(find.byType(Scrollable));

    await tester.sendEventToBinding(wskaznik.scroll(const Offset(0, 100)));
    expect(pozycja.position.pixels, 100); // przewinęła się lista
    expect(przodek, 0);

    await tester.sendEventToBinding(wskaznik.scroll(const Offset(0, -500)));
    expect(pozycja.position.pixels, 0); // lista na górze, wyżej nie pójdzie
    await tester.sendEventToBinding(wskaznik.scroll(const Offset(0, -100)));
    expect(przodek, 1); // teraz lista nie chce zdarzenia
  }, variant: desktop);

  testWidgets('przeciąganie myszą nie przewija listy, touchpad tak', (
    tester,
  ) async {
    await tester.pumpWidget(lista());
    final pozycja = tester.state<ScrollableState>(find.byType(Scrollable));
    await tester.drag(
      find.byType(ListView),
      const Offset(0, -200),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(pozycja.position.pixels, 0);

    final palce = await tester.createGesture(kind: PointerDeviceKind.trackpad);
    await palce.panZoomStart(const Offset(400, 300));
    await palce.panZoomUpdate(
      const Offset(400, 300),
      pan: const Offset(0, -200),
    );
    await palce.panZoomEnd();
    await tester.pumpAndSettle();
    expect(pozycja.position.pixels, greaterThan(0));
  }, variant: desktop);

  testWidgets(
    'pasek przewijania: sam na desktopie, przeciągany myszą',
    (tester) async {
      await tester.pumpWidget(lista());
      final desktop = defaultTargetPlatform != TargetPlatform.android;
      expect(find.byType(Scrollbar), desktop ? findsOneWidget : findsNothing);
      if (!desktop) return;

      await tester.pumpAndSettle(); // pasek zna rozmiar listy po klatce
      final pozycja = tester.state<ScrollableState>(find.byType(Scrollable));
      // Kciuk leży przy prawej krawędzi, na górze. Ukryty pasek nie reaguje
      // na wciśnięcie, a najechanie myszą go pokazuje.
      final mysz = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mysz.addPointer(location: const Offset(700, 20));
      addTearDown(mysz.removePointer);
      await mysz.moveTo(const Offset(796, 20));
      await tester.pumpAndSettle();
      await mysz.down(const Offset(796, 20));
      await tester.pumpAndSettle();
      await mysz.moveBy(const Offset(0, 10)); // pierwszy ruch: start
      await tester.pumpAndSettle();
      await mysz.moveBy(const Offset(0, 90));
      await tester.pumpAndSettle();
      await mysz.up();
      await tester.pumpAndSettle();
      // 100 punktów na pasku to 400 punktów listy (2400 - 600 na 450).
      expect(pozycja.position.pixels, 400);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.linux,
      TargetPlatform.android,
    }),
  );

  testWidgets('własny pasek bez kontrolera na desktopie: wyjątek', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Scrollbar(
            thumbVisibility: true,
            child: ListView(
              children: [for (var i = 0; i < 50; i++) Text('$i')],
            ),
          ),
        ),
      ),
    );
    expect(
      tester.takeException().toString(),
      contains("The Scrollbar's ScrollController has no ScrollPosition"),
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets(
    'gęstość: pozycja listy niższa na desktopie',
    (tester) async {
      await tester.pumpWidget(lista());
      final wysokosc = tester.getSize(find.byType(ListTile).first).height;
      final desktop = defaultTargetPlatform != TargetPlatform.android;
      expect(wysokosc, desktop ? 48 : 56);
      expect(
        Theme.of(tester.element(find.byType(ListTile).first)).visualDensity,
        desktop ? VisualDensity.compact : VisualDensity.standard,
      );
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.linux,
      TargetPlatform.android,
    }),
  );

  testWidgets('SelectionArea skleja osobne Text bez końców linii', (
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
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SelectionArea(
            child: Column(children: [Text('Znaki: 3'), Text('Słowa: 1')]),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Znaki: 3'), kind: PointerDeviceKind.mouse);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(schowek, 'Znaki: 3Słowa: 1');
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
