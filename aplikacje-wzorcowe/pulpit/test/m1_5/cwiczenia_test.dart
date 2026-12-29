import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_2/notatnik.dart';
import 'package:pulpit/m1_5/cwiczenie_klawiatura.dart';
import 'package:pulpit/m1_5/cwiczenie_katalog.dart';

void main() {
  testWidgets('Alt+↑ i Alt+↓ przenoszą wybraną notatkę', (tester) async {
    final kontener = ProviderContainer();
    addTearDown(kontener.dispose);
    kontener.read(notatnikProvider.notifier)
      ..nowa()
      ..nowa()
      ..wybierz(0);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: kontener,
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => CallbackShortcuts(
              bindings: skrotyPrzenoszenia(ref),
              child: const Focus(autofocus: true, child: SizedBox()),
            ),
          ),
        ),
      ),
    );
    List<int> numery() => [
      for (final n in kontener.read(notatnikProvider).notatki) n.numer,
    ];

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp); // już na górze
    expect(numery(), [1, 2, 3]);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); // już na dole
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    expect(numery(), [2, 3, 1]);
    expect(kontener.read(notatnikProvider).biezaca!.numer, 1);
  });

  test('upuszczony katalog daje swoje pliki .txt i .md', () async {
    final katalog = Directory.systemTemp.createTempSync('pulpit_m15_');
    addTearDown(() => katalog.deleteSync(recursive: true));
    for (final nazwa in ['b.md', 'a.txt', 'obraz.png', 'pod/c.txt']) {
      File('${katalog.path}/$nazwa')
        ..createSync(recursive: true)
        ..writeAsStringSync(nazwa);
    }
    final osobny = '${katalog.path}/pod/c.txt';
    Future<List<String>> nazwy(DropItem element) async => [
      for (final plik in await rozwinKatalogi([element, DropItemFile(osobny)]))
        plik.name,
    ];

    // Linux przysyła katalog jako DropItemFile, macOS jako DropItemDirectory.
    expect(await nazwy(DropItemFile(katalog.path)), ['a.txt', 'b.md', 'c.txt']);
    expect(await nazwy(DropItemDirectory(katalog.path, const [])), [
      'a.txt',
      'b.md',
      'c.txt',
    ]);
  });
}
