import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_1/okno.dart';
import 'package:pulpit/m1_2/notatnik_z_menu.dart';

Future<void> pokazNotatnik(WidgetTester tester) => tester.pumpWidget(
  ProviderScope(
    overrides: [oknoProvider.overrideWithValue(null)],
    child: const AplikacjaNotatnika(ekran: EkranNotatnika()),
  ),
);

/// Otwiera menu na pasku w oknie i zwraca pozycję o podanym tekście.
Future<MenuItemButton> pozycja(
  WidgetTester tester,
  String menu,
  String tekst,
) async {
  await tester.tap(find.text(menu));
  await tester.pumpAndSettle();
  return tester.widget<MenuItemButton>(
    find.widgetWithText(MenuItemButton, tekst),
  );
}

void main() {
  const linux = TargetPlatformVariant({TargetPlatform.linux});

  testWidgets('menu w oknie: Zapisz wyłączone do pierwszej zmiany', (
    tester,
  ) async {
    await pokazNotatnik(tester);
    expect((await pozycja(tester, 'File', 'Save')).onPressed, isNull);
    expect(find.text('Ctrl+S'), findsOneWidget);
    await tester.tapAt(Offset.zero); // zamyka menu
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Lista zakupów');
    await tester.pump();
    expect((await pozycja(tester, 'File', 'Save')).onPressed, isNotNull);
  }, variant: linux);

  testWidgets('menu w oknie: język z menu Widok', (tester) async {
    await pokazNotatnik(tester);
    await tester.tap(find.text('View'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Polski'));
    await tester.pumpAndSettle();

    expect(find.text('Plik'), findsOneWidget);
    expect(find.text('Bez nazwy 1'), findsOneWidget);
  }, variant: linux);

  testWidgets('menu w oknie: skrót przy pozycji to tylko etykieta', (
    tester,
  ) async {
    await pokazNotatnik(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    // Ctrl+N nic nie zrobiło: nadal jedna notatka.
    expect(find.text('Untitled 1'), findsOneWidget);
    expect(find.text('Untitled 2'), findsNothing);
  }, variant: linux);
}
