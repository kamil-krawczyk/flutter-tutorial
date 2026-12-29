import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_1/okno.dart';
import 'package:pulpit/m1_2/notatnik.dart';
import 'package:pulpit/m1_2/notatnik_z_menu.dart';
import 'package:pulpit/m1_5/notatnik_przeciagany.dart';
import 'package:pulpit/m1_5/upuszczanie.dart';

Future<ProviderContainer> pokazNotatnik(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [oknoProvider.overrideWithValue(null)],
      child: const AplikacjaNotatnika(
        ekran: UpuszczaniePlikow(child: EkranPrzeciagania()),
      ),
    ),
  );
  await tester.pump();
  return ProviderScope.containerOf(tester.element(find.byType(Scaffold)));
}

/// Kolejność pozycji na liście, od góry.
List<String> kolejnosc(WidgetTester tester) {
  final tytuly = tester
      .widgetList<ListTile>(find.byType(ListTile))
      .map((pozycja) => (pozycja.title! as Text).data!)
      .toList();
  return tytuly;
}

void main() {
  const obie = TargetPlatformVariant({
    TargetPlatform.macOS,
    TargetPlatform.linux,
  });

  testWidgets('przeciąganie myszą zmienia kolejność notatek', (tester) async {
    final kontener = await pokazNotatnik(tester);
    kontener.read(notatnikProvider.notifier)
      ..nowa()
      ..nowa();
    await tester.pump();
    expect(kolejnosc(tester), ['Untitled 1', 'Untitled 2', 'Untitled 3']);

    // Klik bez ruchu dalej wybiera notatkę.
    await tester.tap(find.text('Untitled 1'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(kontener.read(notatnikProvider).wybrana, 0);

    final mysz = await tester.startGesture(
      tester.getCenter(find.text('Untitled 1')),
      kind: PointerDeviceKind.mouse,
    );
    await mysz.moveBy(const Offset(0, 5));
    await tester.pump();
    // Podgląd (feedback) i przyciemniony oryginał.
    expect(find.text('Untitled 1'), findsNWidgets(2));

    await mysz.moveTo(tester.getCenter(find.text('Untitled 3')));
    await tester.pump();
    final ramka = tester.widget<DecoratedBox>(
      find
          .ancestor(
            of: find.text('Untitled 3'),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final krawedz = (ramka.decoration as BoxDecoration).border! as Border;
    expect(krawedz.bottom.width, 2); // w dół listy: linia pod pozycją

    await mysz.up();
    await tester.pump();
    expect(kolejnosc(tester), ['Untitled 2', 'Untitled 3', 'Untitled 1']);
    // Wybrana notatka jedzie razem z pozycją.
    expect(kontener.read(notatnikProvider).biezaca!.numer, 1);
  }, variant: obie);

  testWidgets('upuszczone pliki otwierają się jako notatki', (tester) async {
    final katalog = Directory.systemTemp.createTempSync('pulpit_m15_');
    addTearDown(() => katalog.deleteSync(recursive: true));
    String plik(String nazwa, List<int> bajty) =>
        (File('${katalog.path}/$nazwa')..writeAsBytesSync(bajty)).path;
    final pliki = [
      plik('lista.txt', 'Mleko\nChleb'.codeUnits),
      plik('plan.md', '# Plan'.codeUnits),
      plik('obraz.png', [0x89, 0x50, 0x4e, 0x47]),
      plik('zepsuty.txt', [0xff, 0xfe, 0x41]),
    ];

    final kontener = await pokazNotatnik(tester);
    final cel = tester.widget<DropTarget>(find.byType(DropTarget));
    final miejsce = DropEventDetails(
      localPosition: Offset.zero,
      globalPosition: Offset.zero,
    );

    // Pliki nad oknem: podpowiedź.
    cel.onDragEntered!(miejsce);
    await tester.pump();
    expect(find.text('Drop .txt or .md files to open them'), findsOneWidget);

    // Upuszczenie: pakiet woła onDragExited, a potem onDragDone.
    cel.onDragExited!(miejsce);
    await tester.runAsync(() async {
      cel.onDragDone!(
        DropDoneDetails(
          files: [for (final sciezka in pliki) DropItemFile(sciezka)],
          localPosition: Offset.zero,
          globalPosition: Offset.zero,
        ),
      );
      // onDragDone nie zwraca Future: czekamy poza zegarem testu,
      // aż prawdziwy odczyt plików się skończy.
      for (var i = 0; i < 100; i++) {
        if (kontener.read(notatnikProvider).notatki.length == 3) break;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump();

    expect(find.text('Drop .txt or .md files to open them'), findsNothing);
    final notatki = kontener.read(notatnikProvider).notatki;
    expect(notatki.map((n) => n.tekst), ['', 'Mleko\nChleb', '# Plan']);
    expect(notatki.last.niezapisana, isFalse);
    expect(
      find.text('Skipped 2 files: obraz.png, zepsuty.txt'),
      findsOneWidget,
    );
  });

  testWidgets('pod dialogiem upuszczanie jest wyłączone', (tester) async {
    await pokazNotatnik(tester);
    bool wlaczone() =>
        tester.widget<DropTarget>(find.byType(DropTarget)).enable;
    expect(wlaczone(), isTrue);

    showDialog<void>(
      context: tester.element(find.byType(Scaffold)),
      builder: (context) => const AlertDialog(content: Text('dialog')),
    );
    await tester.pumpAndSettle();
    expect(wlaczone(), isFalse);

    Navigator.of(tester.element(find.text('dialog'))).pop();
    await tester.pumpAndSettle();
    expect(wlaczone(), isTrue);
  });
}
