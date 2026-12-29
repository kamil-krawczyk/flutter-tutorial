import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Draggable obok kliku: myszy wystarczy 2 px, palcowi nie', (
    tester,
  ) async {
    for (final (rodzaj, oczekiwany) in [
      (PointerDeviceKind.mouse, 1),
      (PointerDeviceKind.touch, 0),
    ]) {
      var starty = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: Draggable<int>(
              data: 1,
              feedback: const Text('podgląd'),
              onDragStarted: () => starty++,
              // Klik konkuruje z przeciąganiem, jak ListTile na liście notatek.
              child: GestureDetector(onTap: () {}, child: const Text('chwyć')),
            ),
          ),
        ),
      );
      final gest = await tester.startGesture(
        tester.getCenter(find.text('chwyć')),
        kind: rodzaj,
      );
      await gest.moveBy(const Offset(2, 0));
      await tester.pump();
      expect(starty, oczekiwany, reason: '$rodzaj');
      await gest.up();
      await gest.removePointer();
      await tester.pump();
    }
  });

  testWidgets('LongPressDraggable: mysz musi przytrzymać', (tester) async {
    var starty = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: LongPressDraggable<int>(
            data: 1,
            feedback: const Text('podgląd'),
            onDragStarted: () => starty++,
            child: const Text('chwyć'),
          ),
        ),
      ),
    );
    final mysz = await tester.startGesture(
      tester.getCenter(find.text('chwyć')),
      kind: PointerDeviceKind.mouse,
    );
    await mysz.moveBy(const Offset(40, 0));
    await tester.pump(const Duration(seconds: 1));
    expect(starty, 0); // ruch przed upływem czasu anuluje długie wciśnięcie
    await mysz.up();
    await tester.pump();

    // Przytrzymanie bez ruchu dłużej niż kLongPressTimeout (500 ms).
    final druga = await tester.startGesture(
      tester.getCenter(find.text('chwyć')),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(const Duration(seconds: 1));
    await druga.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(starty, 1);
    await druga.up();
    await tester.pump();
  });

  testWidgets(
    'ReorderableListView: na desktopie uchwyt, na telefonie przytrzymanie',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReorderableListView(
              onReorderItem: (z, na) {},
              children: [
                for (final tytul in ['a', 'b'])
                  ListTile(key: ValueKey(tytul), title: Text(tytul)),
              ],
            ),
          ),
        ),
      );
      final desktop = {
        TargetPlatform.macOS,
        TargetPlatform.linux,
        TargetPlatform.windows,
      }.contains(defaultTargetPlatform);
      expect(
        find.byIcon(Icons.drag_handle),
        desktop ? findsNWidgets(2) : findsNothing,
      );
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.linux,
      TargetPlatform.android,
    }),
  );

  test(
    'zły UTF-8 w XFile to FileSystemException, nie FormatException',
    () async {
      final katalog = Directory.systemTemp.createTempSync('pulpit_m15_');
      addTearDown(() => katalog.deleteSync(recursive: true));
      final sciezka = '${katalog.path}/zepsuty.txt';
      File(sciezka).writeAsBytesSync([0xff, 0xfe, 0x41]);
      await expectLater(
        DropItemFile(sciezka).readAsString(),
        throwsA(
          isA<FileSystemException>().having(
            (wyjatek) => wyjatek.message,
            'message',
            "Failed to decode data using encoding 'utf-8'",
          ),
        ),
      );
    },
  );
}
