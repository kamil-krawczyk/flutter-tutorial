import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_1/okno.dart';
import 'package:pulpit/m1_2/notatnik_z_menu.dart';
import 'package:pulpit/m1_3/notatnik_ze_skrotami.dart';

Future<void> pokazNotatnik(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [oknoProvider.overrideWithValue(null)],
      child: const AplikacjaNotatnika(ekran: EkranSkrotow()),
    ),
  );
  await tester.pump();
}

/// Cmd+klawisz na macOS, Ctrl+klawisz na pozostałych systemach.
Future<void> skrot(WidgetTester tester, LogicalKeyboardKey klawisz) async {
  final modyfikator = defaultTargetPlatform == TargetPlatform.macOS
      ? LogicalKeyboardKey.metaLeft
      : LogicalKeyboardKey.controlLeft;
  await tester.sendKeyDownEvent(modyfikator);
  await tester.sendKeyEvent(klawisz);
  await tester.sendKeyUpEvent(modyfikator);
  await tester.pump();
}

/// Pole tekstowe, które ma teraz fokus (albo null).
EditableText? poleZFokusem(WidgetTester tester) {
  for (final pole in tester.widgetList<EditableText>(
    find.byType(EditableText),
  )) {
    if (pole.focusNode.hasFocus) return pole;
  }
  return null;
}

void main() {
  const obie = TargetPlatformVariant({
    TargetPlatform.macOS,
    TargetPlatform.linux,
  });

  testWidgets('nowa notatka, zapis i zamknięcie z klawiatury', (tester) async {
    await pokazNotatnik(tester);
    await skrot(tester, LogicalKeyboardKey.keyN);
    expect(find.text('Untitled 2'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'Lista zakupów');
    await tester.pump();
    expect(find.byIcon(Icons.circle), findsOneWidget);
    await skrot(tester, LogicalKeyboardKey.keyS);
    expect(find.byIcon(Icons.circle), findsNothing);

    await skrot(tester, LogicalKeyboardKey.keyW);
    expect(find.text('Untitled 2'), findsNothing);
    await tester.pump();
    // Po zamknięciu można od razu pisać w sąsiedniej notatce.
    expect(poleZFokusem(tester)?.controller.text, isEmpty);
    expect(poleZFokusem(tester)?.focusNode.debugLabel, isNot('szukaj'));
  }, variant: obie);

  testWidgets('po zamknięciu ostatniej notatki skróty dalej działają', (
    tester,
  ) async {
    await pokazNotatnik(tester);
    await skrot(tester, LogicalKeyboardKey.keyW);
    expect(
      find.text('No open notes. Create one from the File menu.'),
      findsOneWidget,
    );
    await skrot(tester, LogicalKeyboardKey.keyN);
    expect(find.text('Untitled 1'), findsOneWidget);
  }, variant: obie);

  testWidgets('szukanie: skrót przenosi fokus, Escape wraca do edytora', (
    tester,
  ) async {
    await pokazNotatnik(tester);
    await skrot(tester, LogicalKeyboardKey.keyF);
    expect(poleZFokusem(tester)?.focusNode.debugLabel, 'szukaj');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(poleZFokusem(tester)?.controller.text, '');
    // Fokus w edytorze: jedyne inne pole tekstowe na ekranie.
    expect(poleZFokusem(tester), isNotNull);
    expect(poleZFokusem(tester)!.focusNode.debugLabel, isNot('szukaj'));
  }, variant: obie);

  testWidgets('Delete w edytorze usuwa znak, na liście zamyka notatkę', (
    tester,
  ) async {
    await pokazNotatnik(tester);
    await tester.enterText(find.byType(TextField).last, 'abc');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(find.text('ab'), findsOneWidget);
    expect(find.text('Untitled 1'), findsOneWidget);

    // Fokus na pozycji listy: ten sam klawisz zamyka notatkę.
    Focus.of(tester.element(find.text('Untitled 1'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(find.text('Untitled 1'), findsNothing);
  }, variant: obie);

  testWidgets('kliknięcie obok pola szukania nie wyłącza skrótów', (
    tester,
  ) async {
    await pokazNotatnik(tester);
    await skrot(tester, LogicalKeyboardKey.keyF);
    // Na desktopie kliknięcie poza polem tekstowym zdejmuje z niego fokus.
    await tester.tapAt(const Offset(120, 500));
    await tester.pump();
    expect(poleZFokusem(tester), isNull);

    await skrot(tester, LogicalKeyboardKey.keyN);
    expect(find.text('Untitled 2'), findsOneWidget);
  }, variant: obie);

  testWidgets('pod dialogiem skróty ekranu nie działają', (tester) async {
    await pokazNotatnik(tester);
    showAboutDialog(context: tester.element(find.byType(EkranSkrotow)));
    await tester.pumpAndSettle();
    // Fokus jest w dialogu, a Shortcuts ekranu nie leżą nad nim.
    await skrot(tester, LogicalKeyboardKey.keyW);
    expect(find.text('Untitled 1'), findsOneWidget);
  }, variant: obie);
}
