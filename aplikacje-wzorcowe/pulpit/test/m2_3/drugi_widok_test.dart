import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_1/okno.dart';
import 'package:pulpit/m1_2/notatnik_z_menu.dart';
import 'package:pulpit/m2_3/drugi_widok.dart';

Finder podglad(String tekst) => find.byWidgetPredicate(
  (widget) => widget is SelectableText && widget.data == tekst,
);

Future<void> przelaczWidok(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('drugi widok pokazuje notatkę na żywo, z tego samego stanu', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [oknoProvider.overrideWithValue(null)],
        child: const AplikacjaNotatnika(
          ekran: ZDrugimWidokiem(child: EkranNotatnika()),
        ),
      ),
    );
    expect(find.byType(PodgladNotatki), findsNothing);

    await przelaczWidok(tester); // Ctrl+Shift+P
    expect(find.byType(PodgladNotatki), findsOneWidget);

    // Pisanie w edytorze zmienia stan notatnika, a drugi widok go obserwuje.
    await tester.enterText(find.byType(TextField), 'Lista zakupów');
    await tester.pump();
    expect(podglad('Lista zakupów'), findsOneWidget);

    await tester.tap(find.byTooltip('Close second view'));
    await tester.pumpAndSettle();
    expect(find.byType(PodgladNotatki), findsNothing);
  });

  testWidgets('drugi widok zostaje przy swojej notatce', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [oknoProvider.overrideWithValue(null)],
        child: const AplikacjaNotatnika(
          ekran: ZDrugimWidokiem(child: EkranNotatnika()),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'pierwsza');
    await tester.pump();
    await przelaczWidok(tester);

    // Nowa notatka w edytorze; drugi widok dalej pokazuje pierwszą.
    await tester.tap(find.text('File'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New note'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'druga');
    await tester.pump();
    expect(podglad('pierwsza'), findsOneWidget);
    expect(podglad('druga'), findsNothing);
  });
}
